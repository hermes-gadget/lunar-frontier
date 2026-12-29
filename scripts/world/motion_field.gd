extends CompositorEffect
## Save the engine's motion and both depths at the 3D resolution. This
## pass never sees the canvas. Scatter first, then resolve per pixel.
const GLSL := """
#version 450
layout(local_size_x=8,local_size_y=8,local_size_z=1) in;
layout(set=0,binding=0) uniform sampler2D motion;
layout(set=0,binding=1) uniform sampler2D depth;
layout(set=0,binding=2,rgba16f) uniform restrict image2D field;
layout(set=0,binding=3,std430) restrict buffer Footprints {
	uint near_sample[];
};
layout(set=0,binding=4,rgba16f) uniform restrict writeonly image2D resolved;
layout(push_constant,std430) uniform Camera {
	mat4 reproject;
	vec4 phase;
} pc;

bool within(vec2 uv) {
	return all(greaterThanEqual(uv,vec2(0.))) && all(lessThan(uv,vec2(1.)));
}

vec4 fetch_flow(vec2 uv,ivec2 size) {
	return imageLoad(field,clamp(ivec2(uv*vec2(size)),ivec2(0),size-1));
}

vec2 camera_flow(vec2 uv,float z) {
	vec4 p=pc.reproject*vec4(uv*2.-1.,z,1.);
	if (p.w<=0.) return vec2(0.);
	return .5*(p.xy/p.w+1.)-uv;
}

void scatter(ivec2 p,ivec2 size,vec2 uv) {
	float raw=texelFetch(depth,p,0).r;
	vec2 camera=camera_flow(uv,raw);
	vec2 flow=texelFetch(motion,p,0).xy;
	// FSR2 leaves static pixels set to (-1,-1) until its later pass.
	// The sky is colour only. Reproject both in the same unjittered lens.
	if (raw<=0. || all(lessThanEqual(flow,vec2(-1.))) || any(isnan(flow)) || any(isinf(flow))) {
		flow=camera;
	} else {
		// The viewport's previous camera is from the last scene render.
		// A moving instance, in contrast, advances on every display.
		vec2 local_motion=flow-camera;
		if (length(local_motion*vec2(size))>.35) flow+=local_motion;
	}
	if (length(flow)>.27) flow=vec2(0.);
	// A logarithmic reverse depth difference measures relative separation.
	float z=log2(max(raw,0.000001));
	float old_z=imageLoad(field,p).z;
	imageStore(field,p,vec4(flow,z,old_z));
	vec2 to=uv+.5*flow;
	if (!within(to)) return;
	ivec2 dest=ivec2(to*vec2(size));
	// Pack just enough address bits for this render size. That leaves
	// 11 bits for log-depth at 1080p and 10 bits at 1440p, preserving
	// separation even for a tool held a few centimetres off a surface.
	uint bits=uint(pc.phase.y);
	uint layer=uint(clamp((z+20.)*.05,0.,1.)*pc.phase.z);
	uint index=uint(p.x+p.y*size.x+1);
	atomicMax(near_sample[dest.x+dest.y*size.x],(layer<<bits)|index);
}

// The last display's velocity can be stale at a start, stop or reversal.
// A swept silhouette straddles two depth edges. Find which edge is closer
// using a bounded cross, with fractional coverage on the bisector.
float edge_history(ivec2 p,ivec2 size,vec2 pair) {
	float cutoff=max(pair.x,pair.y)-.009;
	bvec2 surface=greaterThan(pair,vec2(cutoff));
	for (int r=1;r<=32;r+=1<<max(0,findMSB(r)-1)) {
		ivec2 a=max(p-r,ivec2(0));
		ivec2 b=min(p+r,size-1);
		vec2 l=imageLoad(field,ivec2(a.x,p.y)).zw;
		vec2 h=imageLoad(field,ivec2(b.x,p.y)).zw;
		vec2 u=imageLoad(field,ivec2(p.x,a.y)).zw;
		vec2 d=imageLoad(field,ivec2(p.x,b.y)).zw;
		vec2 lo=min(min(l,h),min(u,d));
		vec2 hi=max(max(l,h),max(u,d));
		bvec2 hit=notEqual(surface,greaterThan(mix(hi,lo,surface),vec2(cutoff)));
		if (any(hit)) return all(hit) ? .5 : hit.x ? 1. : 0.;
	}
	return -1.;
}

void resolve(ivec2 p,ivec2 size,vec2 uv) {
	uint id=near_sample[p.x+p.y*size.x]&((1u<<uint(pc.phase.y))-1u);
	vec2 flow=vec2(0.);
	float history=0.;
	float coverage=1.;
	vec4 here=imageLoad(field,p);
	float drawn=here.z;
	float gap=0.;
	if (id!=0u) {
		int at=int(id)-1;
		vec4 sample_data=imageLoad(field,ivec2(at%size.x,at/size.x));
		flow=sample_data.xy;
		drawn=sample_data.z;
		vec2 back=uv+.5*flow;
		if (within(back)) {
			gap=abs(fetch_flow(back,size).w-sample_data.z);
			history=.5*(1.-smoothstep(.04,.23,gap));
		}
	} else {
		// Hole at a leading edge. The farther of the two surfaces is
		// the uncovered background. Use its own camera displacement.
		flow=camera_flow(uv,exp2(min(here.z,here.w)));
		if (length(flow)>.27) flow=vec2(0.);
		vec2 back=uv+.5*flow;
		vec2 front=uv-.5*flow;
		if (within(back) && (!within(front) || fetch_flow(back,size).w<fetch_flow(front,size).z-.009)) history=1.;
	}
	// Only compare depths at the same texel if the camera holds it
	// still. Otherwise the camera warp accounts for the displacement.
	bool swept=abs(here.z-here.w)>.009;
	bool overshot=gap>.009 && abs(drawn-here.z)>.009;
	if (swept || overshot) {
		vec2 parallax=camera_flow(uv,exp2(max(drawn,max(here.z,here.w))));
		if (all(lessThan(abs(parallax*vec2(size)),vec2(.5)))) {
			float side=swept ? edge_history(p,size,here.zw) : 0.;
			if (side>=0.) {
				// Keep the original reprojected texture on valid surfaces.
				float expected=mix(here.z,here.w,side);
				if (side==.5 || abs(drawn-expected)>.009 || gap>.009 || id==0u) {
					flow=vec2(0.);
					history=side;
					coverage=0.;
				}
			}
		}
	}
	imageStore(resolved,p,vec4(flow,history,coverage));
}

void main() {
	ivec2 p=ivec2(gl_GlobalInvocationID.xy);
	ivec2 size=imageSize(field);
	if (any(greaterThanEqual(p,size))) return;
	vec2 uv=(vec2(p)+.5)/vec2(size);
	if (pc.phase.x==0.) scatter(p,size,uv);
	else resolve(p,size,uv);
}
"""
var _rd: RenderingDevice
var _shader := RID()
var _pipeline := RID()
var _sampler := RID()
var _image := RID()
var _footprints := RID()
var _resolved := RID()
var _last_lens := Projection.IDENTITY
var _last_pose := Transform3D.IDENTITY
var _size := Vector2i.ZERO
var _map: Texture2DRD
var _guard := Mutex.new()
var _draws := 0
var _error := ""


func _init() -> void:
	effect_callback_type=EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	access_resolved_depth=true
	needs_motion_vectors=true


func state() -> Dictionary:
	_guard.lock()
	var packet:={"field":_map,"draws":_draws,"error":_error}
	_guard.unlock()
	return packet


func _fail(message: String) -> bool:
	_guard.lock()
	_error=message
	_guard.unlock()
	return false


func _prepare() -> bool:
	_rd=RenderingServer.get_rendering_device()
	if not _rd:return _fail("No rendering device")
	var code:=RDShaderSource.new()
	code.source_compute=GLSL
	var spirv:=_rd.shader_compile_spirv_from_source(code)
	if spirv.compile_error_compute!="":return _fail(spirv.compile_error_compute)
	_shader=_rd.shader_create_from_spirv(spirv)
	if not _shader.is_valid():return _fail("Missing motion shader")
	_pipeline=_rd.compute_pipeline_create(_shader)
	_sampler=_rd.sampler_create(RDSamplerState.new())
	return (_pipeline.is_valid() and _sampler.is_valid()) or _fail("Motion pipeline creation")


func _render_callback(stage: int, data: RenderData) -> void:
	if stage!=EFFECT_CALLBACK_TYPE_POST_TRANSPARENT or _error!="":return
	if not _rd and not _prepare():return
	var buffers:=data.get_render_scene_buffers() as RenderSceneBuffersRD
	if not buffers or buffers.get_view_count()!=1:
		_fail("Unsupported motion buffer view count")
		return
	var size:=buffers.get_internal_size()
	var velocity:=buffers.get_velocity_layer(0)
	var depth:=buffers.get_depth_layer(0)
	if not velocity.is_valid() or not depth.is_valid():
		_fail("No resolved motion or depth")
		return
	var fresh: Texture2DRD
	if not _image.is_valid():
		if size.x*size.y>=33554432 or size.x<2 or size.y<2:
			_fail("Unsupported motion buffer dimensions")
			return
		var format:=RDTextureFormat.new()
		format.width=size.x
		format.height=size.y
		format.format=RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
		format.usage_bits=RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
		_image=_rd.texture_create(format,RDTextureView.new())
		_resolved=_rd.texture_create(format,RDTextureView.new())
		_footprints=_rd.storage_buffer_create(size.x*size.y*4)
		if not _image.is_valid() or not _resolved.is_valid() or not _footprints.is_valid():
			_fail("Motion buffer allocation")
			return
		_size=size
		_rd.texture_clear(_image,Color(0.,0.,-20.,-20.),0,1,0,1)
		fresh=Texture2DRD.new()
		fresh.texture_rd_rid=_resolved
	elif _size!=size:
		_fail("The 3D buffer changed during presentation")
		return
	var layout: Array[RDUniform]=[]
	for i in 2:
		var src:=RDUniform.new()
		src.uniform_type=RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		src.binding=i
		src.add_id(_sampler)
		src.add_id(velocity if i==0 else depth)
		layout.append(src)
	for target: RID in [_image,_footprints,_resolved]:
		var dst:=RDUniform.new()
		dst.uniform_type=RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER if target==_footprints else RenderingDevice.UNIFORM_TYPE_IMAGE
		dst.binding=layout.size()
		dst.add_id(target)
		layout.append(dst)
	var set_rid:=UniformSetCacheRD.get_cache(_shader,0,layout)
	if not set_rid.is_valid():
		_fail("Motion descriptors")
		return
	var view:=data.get_render_scene_data()
	var next:=view.get_cam_projection()
	# This lens is centred perspective. Drop temporal jitter to match
	# the UV displacement Godot writes to the velocity attachment.
	next.z.x=0.
	next.z.y=0.
	var pose:=view.get_cam_transform()
	var matrix:=Projection.IDENTITY
	if _draws>0:matrix=_last_lens*Projection(_last_pose.affine_inverse()*pose)*next.inverse()
	_last_lens=next
	_last_pose=pose
	var params:=PackedFloat32Array()
	for i in 4:
		var column: Vector4 = matrix[i]
		params.append_array(PackedFloat32Array([column.x,column.y,column.z,column.w]))
	var bits:=8
	while (1<<bits)<=size.x*size.y:bits+=1
	params.append_array(PackedFloat32Array([0.,float(bits),float((1<<(32-bits))-1),0.]))
	if _rd.buffer_clear(_footprints,0,size.x*size.y*4)!=OK:
		_fail("Motion footprint buffer")
		return
	var cmd:=_rd.compute_list_begin()
	if cmd==RenderingDevice.INVALID_ID:
		_fail("Motion command list")
		return
	_rd.compute_list_bind_compute_pipeline(cmd,_pipeline)
	_rd.compute_list_bind_uniform_set(cmd,set_rid,0)
	for phase in 2:
		if phase:_rd.compute_list_add_barrier(cmd)
		params[16]=float(phase)
		_rd.compute_list_set_push_constant(cmd,params.to_byte_array(),params.size()*4)
		_rd.compute_list_dispatch(cmd,ceili(size.x/8.),ceili(size.y/8.),1)
	_rd.compute_list_end()
	_guard.lock()
	if fresh:_map=fresh
	_draws+=1
	_guard.unlock()


func dispose() -> void:
	if not _rd:return
	if _map:_map.texture_rd_rid=RID()
	if _image.is_valid():_rd.free_rid(_image)
	if _resolved.is_valid():_rd.free_rid(_resolved)
	if _footprints.is_valid():_rd.free_rid(_footprints)
	if _shader.is_valid():_rd.free_rid(_shader)
	if _sampler.is_valid():_rd.free_rid(_sampler)
	_rd=null
