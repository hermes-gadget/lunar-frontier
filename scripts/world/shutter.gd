extends CompositorEffect
## A short, centred shutter in linear scene colour. No canvas pass,
## no prior colour history and no extrapolation across a camera cut.
const SHUTTER := """
#version 450
layout(local_size_x=8,local_size_y=8) in;
layout(set=0,binding=0) uniform sampler2D motion;
layout(set=0,binding=1) uniform sampler2D depth;
layout(set=0,binding=2,rgba16f) uniform restrict image2D colour;
layout(set=0,binding=3,rgba16f) uniform restrict image2D source;
layout(push_constant,std430) uniform Lens {
	mat4 reproject;
	vec4 shutter;
} pc;

void main() {
	ivec2 pixel=ivec2(gl_GlobalInvocationID.xy);
	ivec2 size=imageSize(colour);
	if (any(greaterThanEqual(pixel,size))) return;
	if (pc.shutter.x==0.) {
		imageStore(source,pixel,imageLoad(colour,pixel));
		return;
	}
	float z=texelFetch(depth,pixel,0).r;
	if (!(z>0.)) return;
	vec2 velocity=texelFetch(motion,pixel,0).xy;
	// FSR2 leaves a sentinel in the static part of the velocity buffer.
	if (all(lessThanEqual(velocity,vec2(-1.)))) {
		vec2 uv=(vec2(pixel)+.5)/vec2(size);
		vec4 prev=pc.reproject*vec4(uv*2.-1.,z,1.);
		if (prev.w<=0.) return;
		velocity=.5*(prev.xy/prev.w+1.)-uv;
	}
	float rate=length(velocity);
	if (!(rate>0. && rate<.18)) return;
	vec2 smear=velocity*vec2(size)*pc.shutter.y;
	float travel=length(smear);
	if (travel<1.) return;
	smear*=min(1.,pc.shutter.z/travel);
	vec4 base=imageLoad(source,pixel);
	vec3 sum=base.rgb;
	float weight=1.;
	// Reject samples across silhouettes instead of dragging a bright
	// ridge into black sky or smearing controls over the glove.
	int pairs=clamp(int(ceil(length(smear)*.5)),1,6);
	for (int i=-pairs;i<=pairs;i++) {
		if (i==0) continue;
		float t=.5*float(i)/float(pairs);
		ivec2 q=clamp(pixel+ivec2(round(t*smear)),ivec2(0),size-1);
		float dz=abs(texelFetch(depth,q,0).r-z)/max(z,.000001);
		float k=(1.-.55*abs(t))*(1.-smoothstep(.032,.145,dz));
		sum+=imageLoad(source,q).rgb*k;
		weight+=k;
	}
	imageStore(colour,pixel,vec4(mix(base.rgb,sum/weight,smoothstep(1.,2.,travel)),base.a));
}
"""
var angle := 0
var _rd:RenderingDevice
var _shader:=RID()
var _pipeline:=RID()
var _sampler:=RID()
var _source:=RID()
var _extent:=Vector2i.ZERO
var _projection:=Projection.IDENTITY
var _eye:=Transform3D.IDENTITY
var _ready:=false
var _failed:=false


func _init()->void:
	effect_callback_type=EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	access_resolved_color=true
	access_resolved_depth=true
	needs_motion_vectors=true


func _reject(reason:String)->void:
	_failed=true
	push_warning("Camera shutter disabled for this lens. "+reason)


func _compile()->bool:
	_rd=RenderingServer.get_rendering_device()
	if not _rd:return false
	var code:=RDShaderSource.new()
	code.source_compute=SHUTTER
	var spirv:=_rd.shader_compile_spirv_from_source(code)
	if not spirv.compile_error_compute.is_empty():
		_reject(spirv.compile_error_compute)
		return false
	_shader=_rd.shader_create_from_spirv(spirv)
	if not _shader.is_valid():return false
	_pipeline=_rd.compute_pipeline_create(_shader)
	_sampler=_rd.sampler_create(RDSamplerState.new())
	return _pipeline.is_valid() and _sampler.is_valid()


func _resize(size:Vector2i)->bool:
	if _source.is_valid():_rd.free_rid(_source)
	var format:=RDTextureFormat.new()
	format.width=size.x
	format.height=size.y
	format.format=RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	format.usage_bits=RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
	_source=_rd.texture_create(format,RDTextureView.new())
	_extent=size
	return _source.is_valid()


static func cut(a:Transform3D,b:Transform3D,old_focus:float,new_focus:float)->bool:
	return a.origin.distance_squared_to(b.origin)>4. or a.basis.z.dot(b.basis.z)<.965 \
		or a.basis.y.dot(b.basis.y)<.965 or absf(old_focus-new_focus)>.12


func _render_callback(stage:int, data:RenderData)->void:
	if stage!=EFFECT_CALLBACK_TYPE_POST_TRANSPARENT or _failed or not angle:return
	var buffers:=data.get_render_scene_buffers() as RenderSceneBuffersRD
	if not buffers or buffers.get_view_count()!=1:return
	var size:=buffers.get_internal_size()
	if size.x<2 or size.y<2:return
	var scene:=data.get_render_scene_data()
	var eye:=scene.get_cam_transform()
	var lens:=scene.get_cam_projection()
	lens.z.x=0.
	lens.z.y=0.
	var jump:=not _ready or size!=_extent or cut(_eye,eye,_projection.y.y,lens.y.y)
	var previous:=_projection*Projection(_eye.affine_inverse()*eye)*lens.inverse()
	_projection=lens
	_eye=eye
	_ready=true
	if not _rd and not _compile():
		if not _failed:_reject("No compute support.")
		return
	if _extent!=size and not _resize(size):
		_reject("Unable to allocate the scene copy.")
		return
	if jump:return
	var layout:Array[RDUniform]=[]
	for resource:RID in [buffers.get_velocity_layer(0),buffers.get_depth_layer(0),buffers.get_color_layer(0),_source]:
		if not resource.is_valid():return
		var item:=RDUniform.new()
		item.binding=layout.size()
		if item.binding<2:
			item.uniform_type=RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
			item.add_id(_sampler)
		else:item.uniform_type=RenderingDevice.UNIFORM_TYPE_IMAGE
		item.add_id(resource)
		layout.append(item)
	var uniforms:=UniformSetCacheRD.get_cache(_shader,0,layout)
	if not uniforms.is_valid():
		_reject("Invalid storage image.")
		return
	var params:=PackedFloat32Array()
	for i in 4:
		var c:Vector4=previous[i]
		params.append_array(PackedFloat32Array([c.x,c.y,c.z,c.w]))
	params.append_array(PackedFloat32Array([0.,angle/360.,clampf(size.y*.012,6.,20.),0.]))
	var cmd:=_rd.compute_list_begin()
	if cmd==RenderingDevice.INVALID_ID:
		_reject("Command list unavailable.")
		return
	_rd.compute_list_bind_compute_pipeline(cmd,_pipeline)
	_rd.compute_list_bind_uniform_set(cmd,uniforms,0)
	for step in 2:
		if step:_rd.compute_list_add_barrier(cmd)
		params[16]=float(step)
		_rd.compute_list_set_push_constant(cmd,params.to_byte_array(),params.size()*4)
		_rd.compute_list_dispatch(cmd,ceili(size.x/8.),ceili(size.y/8.),1)
	_rd.compute_list_end()


func dispose()->void:
	_failed=true
	if not _rd:return
	for resource:RID in [_source,_shader,_sampler]:
		if resource.is_valid():_rd.free_rid(resource)
	_rd=null
