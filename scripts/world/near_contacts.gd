extends CompositorEffect
## Forward+ opaque, local to the engineer. The native four-cascade map
## handles the entire district. This pass resolves centimetre-sized contacts
## close to the camera, fading out before the grazing horizon.
const GLSL:="""
#version 450
layout(local_size_x=8, local_size_y=8, local_size_z=1) in;
layout(rgba16f, set=0, binding=0) uniform restrict image2D scene;
layout(set=0, binding=1) uniform sampler2D distance_map;
layout(push_constant, std430) uniform Settings {
	vec4 solar;        // unit vector in view space and strength
	vec4 lens;         // reciprocal projection scale and clipping planes
	vec4 display;      // pixel dimensions and reciprocal dimensions
} pc;

float linear_m(ivec2 px) {
	float z=texelFetch(distance_map,px,0).r;
	float n=pc.lens.z;
	float f=pc.lens.w;
	return (n*f)/(n+z*(f-n)); // reverse Z
}
vec3 view_at(ivec2 px,float metres) {
	vec2 xy=(vec2(px)+0.5)*pc.display.zw*2.0-1.0;
	return vec3(xy*pc.lens.xy*vec2(1.0,-1.0),-1.0)*metres;
}
vec3 delta(ivec2 px,ivec2 axis,vec3 p) {
	// At a silhouette use the neighbour that lies on our own surface.
	float left=linear_m(px-axis), right=linear_m(px+axis);
	return (abs(left+p.z)<abs(right+p.z)) ?
		p-view_at(px-axis,left) : view_at(px+axis,right)-p;
}
void main() {
	ivec2 px=ivec2(gl_GlobalInvocationID.xy);
	ivec2 end=ivec2(pc.display.xy)-1;
	if (any(lessThan(px,ivec2(1))) || any(greaterThanEqual(px,end))) return;
	float metres=linear_m(px);
	if (metres>16.0) return;
	vec3 p=view_at(px,metres);
	vec3 normal=normalize(cross(delta(px,ivec2(1,0),p),delta(px,ivec2(0,-1),p)));
	vec3 light=pc.solar.xyz;
	float ndl=dot(normal,light);
	if (ndl<0.017) return;
	float pixel=metres*2.0*pc.lens.y*pc.display.w;
	float reach=clamp(metres*0.049,0.015,0.32);
	float soft=1.0-smoothstep(6.2,16.0,metres);
	float shade=0.0;
	vec2 proj=vec2(1.0,-1.0)/pc.lens.xy;
	float tolerance=max(0.0013,0.33*pixel);
	float thickness=max(0.006,2.9*pixel+0.11*reach);
	for (int i=1; i<=14; i++) {
		float f=float(i)/14.0;
		float run=reach*f*(0.51+0.49*f);
		vec3 q=p+light*run;
		if (-q.z<pc.lens.z) break;
		vec2 screen=(q.xy*proj/(-q.z)*0.5+0.5)*pc.display.xy;
		ivec2 at=ivec2(floor(screen));
		if (any(lessThan(at,ivec2(0))) || any(greaterThan(at,end))) break;
		if (all(equal(at,px))) continue;
		float block=linear_m(at);
		float gap=-q.z-block;
		if (gap<=tolerance || gap>=thickness) continue;
		float clearance=dot(view_at(at,block)-p,normal);
		float rel=smoothstep(tolerance,tolerance+pixel,clearance);
		rel*=smoothstep(tolerance,tolerance+pixel,gap);
		rel*=1.0-smoothstep(0.55,1.0,gap/thickness);
		rel*=1.0-smoothstep(0.55,1.0,run/reach);
		shade=max(shade,rel);
	}
	if (shade<=0.) return;
	vec4 c=imageLoad(scene,px);
	float y=dot(c.rgb,vec3(0.2126,0.7152,0.0722));
	float guard=smoothstep(0.006,0.033,y)*(1.-smoothstep(1.05,2.4,y));
	c.rgb*=1.-shade*soft*pc.solar.w*guard*smoothstep(0.017,0.12,ndl);
	imageStore(scene,px,c);
}
"""

var _device:RenderingDevice
var _shader:=RID()
var _pipeline:=RID()
var _depth_sampler:=RID()
var _attempted:=false
var _guard:=Mutex.new()
var _solar:=Vector4(1.,0.,0.,0.)
var _clips:=Vector2(.043,8500.)
var submissions:=0


func _init() -> void:
	effect_callback_type=EFFECT_CALLBACK_TYPE_POST_OPAQUE
	access_resolved_color=true
	access_resolved_depth=true


func update_camera(camera:Camera3D,world_sun:Vector3,power:float) -> void:
	_guard.lock()
	_solar=Vector4(world_sun.x,world_sun.y,world_sun.z,clampf(power,0.,.75))
	_clips=Vector2(camera.near,camera.far)
	_guard.unlock()


func _notification(what:int) -> void:
	if what!=NOTIFICATION_PREDELETE or not _device:return
	# The pipeline and cached descriptor sets depend on these RIDs.
	if _shader.is_valid():_device.free_rid(_shader)
	if _depth_sampler.is_valid():_device.free_rid(_depth_sampler)


func _prepare() -> void:
	_attempted=true
	_device=RenderingServer.get_rendering_device()
	if not _device:return
	var file:=RDShaderSource.new()
	file.language=RenderingDevice.SHADER_LANGUAGE_GLSL
	file.source_compute=GLSL
	var module:=_device.shader_compile_spirv_from_source(file)
	if module.compile_error_compute!="":
		push_error("Short-range contact shader: "+module.compile_error_compute)
		return
	_shader=_device.shader_create_from_spirv(module)
	if not _shader.is_valid():return
	_pipeline=_device.compute_pipeline_create(_shader)
	var state:=RDSamplerState.new()
	state.min_filter=RenderingDevice.SAMPLER_FILTER_NEAREST
	state.mag_filter=RenderingDevice.SAMPLER_FILTER_NEAREST
	state.repeat_u=RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	state.repeat_v=RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	_depth_sampler=_device.sampler_create(state)


func _render_callback(stage:int,data:RenderData) -> void:
	if stage!=EFFECT_CALLBACK_TYPE_POST_OPAQUE:return
	_guard.lock()
	var sun:=_solar
	var range_m:=_clips
	_guard.unlock()
	if sun.w<.001:return
	var buffers:=data.get_render_scene_buffers() as RenderSceneBuffersRD
	if not buffers:return
	var size:=buffers.get_internal_size()
	if size.x<=2 or size.y<=2:return
	if not _attempted:_prepare()
	if not _pipeline.is_valid() or not _depth_sampler.is_valid():return
	# Resolve the Sun with the rendered basis after camera movement
	# and interpolation, including a mirrored presentation viewport.
	var scene:=data.get_render_scene_data()
	var projection:=scene.get_cam_projection()
	var light:=scene.get_cam_transform().basis.inverse()*Vector3(sun.x,sun.y,sun.z)
	var constants:=PackedFloat32Array([
		light.x,light.y,light.z,sun.w,1./absf(projection.x.x),1./absf(projection.y.y),
		range_m.x,range_m.y,float(size.x),float(size.y),1./size.x,1./size.y]).to_byte_array()
	for view in buffers.get_view_count():
		var color:=buffers.get_color_layer(view)
		var depth:=buffers.get_depth_layer(view)
		if not color.is_valid() or not depth.is_valid():continue
		if _device.texture_get_format(color).format!=RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT:continue
		var dst:=RDUniform.new()
		dst.uniform_type=RenderingDevice.UNIFORM_TYPE_IMAGE
		dst.binding=0
		dst.add_id(color)
		var sampler:=RDUniform.new()
		sampler.uniform_type=RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		sampler.binding=1
		sampler.add_id(_depth_sampler)
		sampler.add_id(depth)
		var descriptor:=UniformSetCacheRD.get_cache(_shader,0,[dst,sampler])
		if not descriptor.is_valid():continue
		var cmd:=_device.compute_list_begin()
		_device.compute_list_bind_compute_pipeline(cmd,_pipeline)
		_device.compute_list_bind_uniform_set(cmd,descriptor,0)
		_device.compute_list_set_push_constant(cmd,constants,constants.size())
		_device.compute_list_dispatch(cmd,ceili(size.x/8.),ceili(size.y/8.),1)
		_device.compute_list_end()
		submissions+=1
