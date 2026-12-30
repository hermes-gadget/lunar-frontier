extends RefCounted
## Beyond the triangle budget, each ray in the solar disc sweeps a strip
## through the height field. Parallel rays share a silhouette. At along
## distance t the highest obstacle projects to h(t) - t * sun.y. Record
## its suffix maxima in world-aligned bins, including the hit point of a
## mirror or a diffuse return. No GPU readback or extra gameplay camera.
const AXES:="""
const int WIDTH=257;
const int BINS=17;

vec3 direction_at(vec3 sun,int slot,int count) {
	if (slot==0) return sun;
	vec3 right=normalize(cross(sun,abs(sun.y)<.999 ? vec3(0.,1.,0.) : vec3(1.,0.,0.)));
	vec3 up=cross(right,sun);
	// Opposite pairs keep a straight edge through the Sun half lit.
	// The annuli are sampled at their mean squared radius.
	int i=slot-1;
	float angle=i<4 ? .19635+1.57079633*float(i) : .589049+.78539816*float(i-4);
	float r2=count==4 ? .5 : i<4 ? 1./6. : 2./3.;
	return normalize(sun+.004625*sqrt(r2)*(right*cos(angle)+up*sin(angle)));
}

// One column per half metre across the beam. Keep the lattice still as
// the observer moves. Only the facing and elevation track the Sun.
vec2 base_at(vec2 eye,vec2 forward,vec2 right) {
	return floor(vec2(dot(eye,forward)/8.,dot(eye,right)*2.))*vec2(8.,.5);
}
"""
const READ:=AXES+"""
layout(set=0,binding=4,std430) readonly buffer Terrain {
	float heights[];
};
bool ridge_blocks(vec3 p,vec3 ray,int slot) {
	if (heights.length()<WIDTH || dot(ray.xz,ray.xz)<.0001) return false;
	vec2 forward=ray.xz/dot(ray.xz,ray.xz);
	vec2 right=normalize(vec2(-ray.z,ray.x));
	vec2 centre=base_at(pc.eye.xz,forward,right);
	float t=dot(p.xz,forward)-centre.x;
	float x=clamp((dot(p.xz,right)-centre.y)*2.+128.,0.,256.);
	// The selected bin starts 80 to 88 metres ahead of this hit.
	// Inside that distance use real triangles, including excavations.
	int j=clamp(int(floor(t/8.))+8,0,BINS-1);
	int i=min(int(x),WIDTH-2);
	int k=(slot*BINS+j)*WIDTH+i;
	float crest=mix(heights[k],heights[k+1],x-float(i));
	return crest>p.y-t*ray.y;
}
"""
const SWEEP:="""
#version 450
layout(local_size_x=32) in;
layout(set=0,binding=0) uniform sampler2D massif;
layout(set=0,binding=1) uniform sampler2D drift;
layout(set=0,binding=2,std430) restrict writeonly buffer Contours {
	float heights[];
};
layout(push_constant,std430) uniform Axis {
	vec4 eye;
	vec4 sun;
} pc;
"""+AXES+"""
float height_at(vec2 axis,vec3 ray,float t) {
	vec2 q=axis+t*ray.xz;
	if (any(greaterThan(abs(q),vec2(8000.)))) return -1.e5;
	return textureLod(massif,q/16004.+.5,0.).r+
		textureLod(drift,(q+.5)/1024.,0.).r-t*ray.y;
}

void main() {
	int i=int(gl_GlobalInvocationID.x);
	if (i>=WIDTH) return;
	int slot=int(gl_GlobalInvocationID.y);
	vec3 ray=direction_at(pc.sun.xyz,slot,int(pc.sun.w));
	vec2 forward=ray.xz/max(dot(ray.xz,ray.xz),.0001);
	vec2 right=vec2(-ray.z,ray.x)*inversesqrt(max(dot(ray.xz,ray.xz),.0001));
	vec2 centre=base_at(pc.eye.xz,forward,right);
	vec2 axis=ray.xz*centre.x+right*(centre.y+float(i-128)*.5);
	float peak=-1.e5;
	float best=152.;
	// The 4 m survey and 1 m drift have a combined maximum below 496 m.
	// Stop as soon as even that summit cannot reach the current silhouette.
	for (int t=152;t<24000;t+=(t<512 ? 1 : t<2048 ? 2 : 4)) {
		float h=height_at(axis,ray,float(t));
		if (h<-9.e4) break;
		if (h>peak) {
			peak=h;
			best=float(t);
		}
		if (ray.y>=0. && peak+float(t)*ray.y>500.) break;
	}
	// A narrow crest can sit between the samples. Halve the interval
	// around the strongest blocker without losing the sampled maximum.
	float step_m=best<512. ? .5 : best<2048. ? 1. : 2.;
	for (int k=0;k<4;k++) {
		float a=max(152.,best-step_m);
		float b=best+step_m;
		float left=height_at(axis,ray,a);
		float right_peak=height_at(axis,ray,b);
		if (max(left,right_peak)>peak) {
			best=left>right_peak ? a : b;
			peak=max(left,right_peak);
		}
		step_m*=.5;
	}
	int start=slot*BINS*WIDTH+i;
	heights[start+16*WIDTH]=peak;
	for (int j=15;j>=0;j--) {
		for (int k=0;k<8;k++) peak=max(peak,height_at(axis,ray,float(24+8*j+k)));
		heights[start+j*WIDTH]=peak;
	}
}
"""
var buffer:=RID()
var error:=""
var _rd:RenderingDevice
var _shader:=RID()
var _pipeline:=RID()
var _clamp:=RID()
var _wrap:=RID()


func _fail(note:String)->bool:
	error=note
	return false


func start(rd:RenderingDevice)->bool:
	_rd=rd
	# A world without a height field only has the local triangle test.
	buffer=rd.storage_buffer_create(4,PackedFloat32Array([0.]).to_byte_array())
	return buffer.is_valid() or _fail("Missing horizon buffer")


func _prepare()->bool:
	var code:=RDShaderSource.new()
	code.source_compute=SWEEP
	var spirv:=_rd.shader_compile_spirv_from_source(code)
	if not spirv.compile_error_compute.is_empty():return _fail(spirv.compile_error_compute)
	_shader=_rd.shader_create_from_spirv(spirv)
	if not _shader.is_valid():return _fail("Horizon shader")
	_pipeline=_rd.compute_pipeline_create(_shader)
	if not _pipeline.is_valid():return _fail("Horizon sweep")
	var sample:=RDSamplerState.new()
	sample.min_filter=RenderingDevice.SAMPLER_FILTER_LINEAR
	sample.mag_filter=RenderingDevice.SAMPLER_FILTER_LINEAR
	sample.repeat_u=RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	sample.repeat_v=sample.repeat_u
	_clamp=_rd.sampler_create(sample)
	sample.repeat_u=RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	sample.repeat_v=sample.repeat_u
	_wrap=_rd.sampler_create(sample)
	if not _clamp.is_valid() or not _wrap.is_valid():return _fail("Horizon samplers")
	_rd.free_rid(buffer)
	# 17 suffix bins per column, 12 disc samples plus the central ray.
	buffer=_rd.storage_buffer_create(257*17*13*4)
	return buffer.is_valid() or _fail("Horizon table")


func survey(massif:RID,drift:RID,eye:Vector3,sun:Vector3,rays:int)->bool:
	if not massif.is_valid() or not drift.is_valid() or rays not in [1,4,12]:
		return _fail("Missing solar ground data")
	if not _pipeline.is_valid() and not _prepare():return false
	var uniforms:Array[RDUniform]=[]
	for i in 2:
		var layer:=RDUniform.new()
		layer.uniform_type=RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		layer.binding=i
		layer.add_id(_wrap if i else _clamp)
		layer.add_id(drift if i else massif)
		uniforms.append(layer)
	var output:=RDUniform.new()
	output.uniform_type=RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	output.binding=2
	output.add_id(buffer)
	uniforms.append(output)
	var bindings:=UniformSetCacheRD.get_cache(_shader,0,uniforms)
	if not bindings.is_valid():return _fail("Horizon descriptors")
	var cmd:=_rd.compute_list_begin()
	if cmd==RenderingDevice.INVALID_ID:return _fail("Horizon dispatch")
	_rd.compute_list_bind_compute_pipeline(cmd,_pipeline)
	_rd.compute_list_bind_uniform_set(cmd,bindings,0)
	var pc:=PackedFloat32Array([eye.x,eye.y,eye.z,0.,sun.x,sun.y,sun.z,float(rays)])
	_rd.compute_list_set_push_constant(cmd,pc.to_byte_array(),32)
	_rd.compute_list_dispatch(cmd,9,rays+1 if rays>1 else 1,1)
	_rd.compute_list_end()
	return true


func dispose()->void:
	if not _rd:return
	for rid:RID in [buffer,_shader,_clamp,_wrap]:
		if rid.is_valid():_rd.free_rid(rid)
	_rd=null
