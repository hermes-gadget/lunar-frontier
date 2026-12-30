extends RefCounted
## RenderingDevice work only. Keep every call on the render thread. The
## receiver comes from the resolved depth prepass, the blockers from a
## separate world-space triangle hierarchy including off-camera geometry.
const Horizon:=preload("res://scripts/world/solar_horizon.gd")
const COMMON := """
#version 460
#extension GL_EXT_ray_tracing : require
"""
const RASTER := """
layout(set=0, binding=0) uniform accelerationStructureEXT terrain;
layout(set=0, binding=1) uniform sampler2D depth_map;
layout(push_constant, std430) uniform Lens {
	mat4 unproject;
	vec4 eye;
	vec4 sun;
} pc;

vec3 relative_pos(ivec2 px) {
	ivec2 size = textureSize(depth_map,0);
	px = clamp(px,ivec2(0),size-1);
	vec2 xy = (vec2(px)+0.5)*2.0/vec2(size)-1.0;
	vec4 q = pc.unproject*vec4(xy,texelFetch(depth_map,px,0).r,1.);
	return q.xyz/max(q.w,1.e-7);
}

vec3 tangent_at(ivec2 px, ivec2 step_px, vec3 p) {
	vec3 a = p-relative_pos(px-step_px);
	vec3 b = relative_pos(px+step_px)-p;
	// Clamped neighbours at the view edge repeat the current receiver.
	if (dot(a,a)<1.e-18) return b;
	if (dot(b,b)<1.e-18) return a;
	return dot(a,a)<dot(b,b) ? a : b;
}

"""
const GENERATE := COMMON + RASTER + Horizon.READ + """
layout(r8, set=0, binding=2) uniform restrict writeonly image2D sunlight;
layout(location=0) rayPayloadEXT float visible;
float disc(ivec2 px, vec3 p) {
	float distance_m = length(p);
	if (distance_m>48.0) return 1.;
	vec3 dx = tangent_at(px,ivec2(1,0),p);
	vec3 dy = tangent_at(px,ivec2(0,1),p);
	vec3 normal = cross(dy,dx);
	normal *= inversesqrt(max(dot(normal,normal),1.e-24));
	if (dot(normal,p)>0.) normal *= -1.;
	// Geometric normals prevent a normal map from lifting a shadow.
	// A millimetre-scale offset also covers world-coordinate rounding
	// near the edge of the 16 km survey.
	float bias = clamp(min(length(dx),length(dy))*.09,.0016,.009);
	vec3 origin = pc.eye.xyz+(p+normal*bias);
	int count = int(pc.sun.w);
	float hits = 0.;
	for(int i=0; i<count; ++i) {
		int slot=count==1 ? 0 : i+1;
		vec3 ray=direction_at(pc.sun.xyz,slot,count);
		if (ridge_blocks(origin,ray,slot)) {
			hits+=1.;
			continue;
		}
		visible = 1.;
		traceRayEXT(terrain,gl_RayFlagsOpaqueEXT|gl_RayFlagsTerminateOnFirstHitEXT,
			0xff,0,0,0,origin,.001,ray,94.,0);
		hits += 1.-visible;
	}
	return 1.-hits/float(count)*(1.-smoothstep(32.,48.,distance_m));
}

void main() {
	ivec2 px = ivec2(gl_LaunchIDEXT.xy);
	imageStore(sunlight,px,vec4(disc(px,relative_pos(px))));
}
"""
const MISS := COMMON + """
layout(location=0) rayPayloadInEXT float visible;
void main() { visible = 1.; }
"""
const HIT := COMMON + """
layout(location=0) rayPayloadInEXT float visible;
void main() { visible = 0.; }
"""
var rd: RenderingDevice
var _shader := RID()
var _pipeline := RID()
var _sampler := RID()
var _sbt := RID()
var _slot := 0
var _tlas := RID()
var _capacity := 0
var _meshes := {}
var _placed := {}
var _instances := {}
var error := ""
var submissions := 0
var builds := 0
var horizon:=Horizon.new()


func prepare(device: RenderingDevice) -> bool:
	if not _program(device,GENERATE,MISS,HIT):return false
	return horizon.start(rd) or _fail(horizon.error)


func _program(device:RenderingDevice, generation:String, miss:String, hit:String) -> bool:
	rd = device
	if not rd or not rd.has_feature(RenderingDevice.SUPPORTS_RAYTRACING_PIPELINE):return _fail("Vulkan ray tracing unavailable")
	var code := RDShaderSource.new()
	code.source_raygen = generation
	code.source_miss = miss
	code.source_closest_hit = hit
	var spirv := rd.shader_compile_spirv_from_source(code)
	for stage in [RenderingDevice.SHADER_STAGE_RAYGEN, RenderingDevice.SHADER_STAGE_MISS, RenderingDevice.SHADER_STAGE_CLOSEST_HIT]:
		var issue := spirv.get_stage_compile_error(stage)
		if not issue.is_empty():return _fail(issue)
	_shader = rd.shader_create_from_spirv(spirv)
	if not _shader.is_valid():return _fail("Solar shader creation")
	# All three stages share a layout. Every mesh is opaque, so each
	# instance can reference the very same one-entry hit table.
	var program := RDPipelineShader.new()
	program.shader = _shader
	var group := RDHitGroup.new()
	group.closest_hit_shader = program
	_pipeline = rd.raytracing_pipeline_create([program],[program],[group],1)
	if not _pipeline.is_valid():return _fail("Solar pipeline creation")
	_sbt = rd.hit_sbt_create(_pipeline,1)
	if not _sbt.is_valid():return _fail("Hit table creation")
	_slot = rd.hit_sbt_range_alloc(_sbt,1)
	if _slot==0 or rd.hit_sbt_range_update(_sbt,_slot,0,PackedInt32Array([0]))!=OK:return _fail("Hit table registration")
	_sampler = rd.sampler_create(RDSamplerState.new())
	return _sampler.is_valid() or _fail("Solar depth sampler")


func _fail(reason: String) -> bool:
	error = reason
	return false


func _build(key: Variant, triangles: PackedVector3Array) -> bool:
	if triangles.is_empty() or triangles.size()%3!=0:return _fail("Invalid triangle mesh")
	var geometry := RDAccelerationStructureGeometry.new()
	geometry.flags = RenderingDevice.ACCELERATION_STRUCTURE_GEOMETRY_OPAQUE_BIT
	var vertices := triangles.to_byte_array()
	# Vulkan builds read a device address. Godot exposes the build-input
	# and address usages independently.
	var flags := RenderingDevice.BUFFER_CREATION_ACCELERATION_STRUCTURE_BUILD_INPUT_READ_ONLY_BIT | RenderingDevice.BUFFER_CREATION_DEVICE_ADDRESS_BIT
	var input := rd.vertex_buffer_create(vertices.size(),vertices,flags)
	if not input.is_valid():return _fail("Solar vertex buffer")
	geometry.vertex_buffer = input
	geometry.vertex_count = triangles.size()
	geometry.vertex_stride = 12
	geometry.vertex_format = RenderingDevice.DATA_FORMAT_R32G32B32_SFLOAT
	var blas := rd.blas_create([geometry],RenderingDevice.ACCELERATION_STRUCTURE_PREFER_FAST_TRACE_BIT)
	if not blas.is_valid() or rd.blas_build(blas)!=OK:
		if blas.is_valid():rd.free_rid(blas)
		rd.free_rid(input)
		return _fail("Solar mesh acceleration structure")
	_meshes[key] = [blas,input,triangles.size()/3]
	builds += 1
	return true


func _drop(key: Variant) -> void:
	rd.free_rid(_meshes[key][0])
	rd.free_rid(_meshes[key][1])
	_meshes.erase(key)


func scene(shapes: Dictionary, poses: Dictionary) -> bool:
	if not poses.is_empty() and poses==_placed:return true
	var instances: Array[RDAccelerationStructureInstance] = []
	for key in poses:
		if not _meshes.has(key) and not _build(key,shapes[key]):return false
		if not _placed.has(key) or poses[key]!=_placed[key]:
			var group: Array[RDAccelerationStructureInstance] = []
			for pose: Transform3D in poses[key]:
				var entry := RDAccelerationStructureInstance.new()
				entry.blas = _meshes[key][0]
				entry.transform = pose
				entry.hit_sbt_range = _slot
				group.append(entry)
			_instances[key]=group
		instances.append_array(_instances[key])
	if instances.is_empty():return false
	if instances.size()>_capacity:
		if _tlas.is_valid():rd.free_rid(_tlas)
		_capacity = nearest_po2(instances.size())
		_tlas = rd.tlas_create(_capacity,RenderingDevice.ACCELERATION_STRUCTURE_PREFER_FAST_BUILD_BIT)
		if not _tlas.is_valid():return _fail("Solar instance buffer")
	if rd.tlas_build(_tlas,instances)!=OK:return _fail("Solar instance acceleration structure")
	for key in _meshes.keys():
		if not poses.has(key):
			_drop(key)
			_instances.erase(key)
	_placed=poses
	return true


func target(size: Vector2i) -> RID:
	var format := RDTextureFormat.new()
	format.width = size.x
	format.height = size.y
	format.format = RenderingDevice.DATA_FORMAT_R8_UNORM
	format.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	return rd.texture_create(format,RDTextureView.new())


func trace(depth: RID, mask: RID, size: Vector2i, view: Transform3D, projection: Projection, solar: Vector3, samples: int) -> bool:
	if samples not in [1,4,12] or not solar.is_normalized():return _fail("Invalid solar disc")
	return _dispatch(_tlas,depth,mask,size,view,projection,solar,samples,horizon.buffer)


func _dispatch(scene_tlas:RID,depth:RID,mask:RID,size:Vector2i,view:Transform3D,projection:Projection,
		solar:Vector3,samples:int,contour:RID,materials:=RID(),modes:=0) -> bool:
	# get_cam_projection already includes Vulkan depth correction and
	# temporal jitter. Keep the origin out of the inverse for precision.
	var matrix := Projection(Transform3D(view.basis,Vector3.ZERO))*projection.inverse()
	var pc := PackedFloat32Array()
	for i in 4:
		var column: Vector4 = matrix[i]
		pc.append_array(PackedFloat32Array([column.x,column.y,column.z,column.w]))
	var p := view.origin
	pc.append_array(PackedFloat32Array([p.x,p.y,p.z,float(modes),solar.x,solar.y,solar.z,float(samples)]))
	var accel := RDUniform.new()
	accel.uniform_type = RenderingDevice.UNIFORM_TYPE_ACCELERATION_STRUCTURE
	accel.binding = 0
	accel.add_id(scene_tlas)
	var src := RDUniform.new()
	src.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	src.binding = 1
	src.add_id(_sampler)
	src.add_id(depth)
	var dst := RDUniform.new()
	dst.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	dst.binding = 2
	dst.add_id(mask)
	var uniforms:Array[RDUniform]=[accel,src,dst]
	if materials.is_valid():
		var palette := RDUniform.new()
		palette.uniform_type=RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		palette.binding=3
		palette.add_id(materials)
		uniforms.append(palette)
	var ridge:=RDUniform.new()
	ridge.uniform_type=RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	ridge.binding=4
	ridge.add_id(contour)
	uniforms.append(ridge)
	var bindings := UniformSetCacheRD.get_cache(_shader,0,uniforms)
	if not bindings.is_valid():return _fail("Solar descriptors")
	var commands := rd.raytracing_list_begin()
	if commands==RenderingDevice.INVALID_ID:return _fail("Solar command list")
	rd.raytracing_list_bind_raytracing_pipeline(commands,_pipeline)
	rd.raytracing_list_bind_uniform_set(commands,bindings,0)
	rd.raytracing_list_set_push_constant(commands,pc.to_byte_array(),pc.size()*4)
	rd.raytracing_list_trace_rays(commands,0,_sbt,size.x,size.y,1)
	rd.raytracing_list_end()
	submissions += 1
	return true


func dispose() -> void:
	if not rd:return
	horizon.dispose()
	if _tlas.is_valid():rd.free_rid(_tlas)
	for key in _meshes.keys():_drop(key)
	# Device owns derived pipelines, descriptors and hit tables.
	if _shader.is_valid():rd.free_rid(_shader)
	if _sampler.is_valid():rd.free_rid(_sampler)
	rd = null
