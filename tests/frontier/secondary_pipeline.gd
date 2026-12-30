extends SceneTree
## Real RenderingDevice readback. The depth map contains only the
## receiver. No screen-colour buffer, history or pre-rendered input.
const Solar := preload("res://scripts/world/solar_pipeline.gd")
const ReturnPipeline := preload("res://scripts/world/secondary_pipeline.gd")
const Device := preload("res://scripts/core/graphics_device.gd")
const SIZE := Vector2i(128,128)
const EYE := Vector3(3111.4,12.2,-2441.3)
const SUN := Vector3(.70710678,0.,.70710678)
const RED := Color(.8,.05,.01)
const BLUE := Color(.01,.05,.8)
var source := Solar.new()
var rays := ReturnPipeline.new()
var _issues := PackedStringArray()
var _done := false
var _depth := RID()
var _dst := RID()
var _ground:=preload("res://tests/frontier/solar_step.gd").new(EYE)


func _initialize() -> void:
	_start.call_deferred()


func _start() -> void:
	var device:=Device.new()
	device.detect(RenderingServer.get_current_rendering_method()=="forward_plus")
	if not device.secondary:
		printerr("SKIP Vulkan secondary pipeline unavailable")
		quit(77)
		return
	RenderingServer.render_loop_enabled=true
	RenderingServer.call_on_render_thread(_render)
	for i in 180:
		await process_frame
		if _done:return
	printerr("FAIL No secondary readback")
	quit(1)


func _sample(data:PackedByteArray,size:Vector2i,mirror:bool,shift:int=0) -> Color:
	var pixel:=2*size.x*(size.y/2)+size.x/2+shift+(size.x if mirror else 0)
	var at:=pixel*8
	return Color(data.decode_half(at),data.decode_half(at+2),data.decode_half(at+4))


func _step(label:String,move:float,paint:Color,modes:int,scale:float=1.,blocked:=false) -> void:
	if not source.error.is_empty() or not rays.error.is_empty():return
	var a:=Vector3(-.48,-.48,0.)
	var b:=Vector3(.48,-.48,0.)
	var c:=Vector3(.48,.48,0.)
	var d:=Vector3(-.48,.48,0.)
	var panel:=Transform3D(Basis.from_scale(Vector3(scale,scale,1.)),EYE+Vector3(move,0.,-.5))
	var poses:={1:[panel]}
	if blocked:
		# A second, narrow plate intersects the path from the mirror hit
		# towards the Sun, while leaving the camera reflection ray clear.
		poses[1].append(Transform3D(Basis.from_scale(Vector3(.16,.16,1.)),EYE+Vector3(.32,-.07,-.25)))
	if not source.scene({1:PackedVector3Array([a,b,c,a,c,d])},poses):return
	var clip:=Projection.IDENTITY
	clip.y.y=-1.
	var size:=ReturnPipeline.extent(SIZE)
	if not rays.gather(source,{1:[paint]},_depth,_dst,size,Transform3D(Basis.IDENTITY,EYE),clip,SUN,12,modes):return
	var pixels:=rays.rd.texture_get_data(_dst,0)
	if pixels.size()!=size.x*size.y*16:
		_issues.append("Missing floating-point secondary image")
		return
	var diffuse:=_sample(pixels,size,false)
	var mirror:=_sample(pixels,size,true)
	var right:=_sample(pixels,size,true,8)
	print("Secondary ",label," diffuse ",diffuse," mirror ",mirror," right ",right)
	match label:
		"clear","blocked":
			if mirror.r+mirror.g+mirror.b>.002:_issues.append(label+" reflection leak")
		"red":
			if absf(mirror.r-.8*SUN.z)>.005 or mirror.b>.02 or diffuse.r>.001 or right.r>.001:
				_issues.append("Mirror hit, calibrated cosine or independent diffuse switch")
		"blue":
			if mirror.b<.54 or mirror.r>.02:_issues.append("Changed pigment with same geometry")
		"moved":
			if mirror.b>.001 or right.b<.54:_issues.append("Moving geometry did not move reflected light")
		"bounce":
			if diffuse.r<.25 or diffuse.b>.02 or mirror.r>.001:_issues.append("Diffuse bounce without mirror")
		"both":
			if diffuse.b<.25 or mirror.b<.54:_issues.append("Independent rays together")
		"ridge":
			if diffuse.b>.002 or mirror.b>.002:_issues.append("Distant mountains block both return paths")


func _render() -> void:
	var rd:=RenderingServer.get_rendering_device()
	if source.prepare(rd) and rays.prepare(rd):
		var format:=RDTextureFormat.new()
		format.format=RenderingDevice.DATA_FORMAT_R32_SFLOAT
		format.usage_bits=RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
		format.width=SIZE.x
		format.height=SIZE.y
		var plane:=PackedFloat32Array()
		plane.resize(SIZE.x*SIZE.y)
		plane.fill(.5)
		_depth=rd.texture_create(format,RDTextureView.new(),[plane.to_byte_array()])
		_dst=rays.target(ReturnPipeline.extent(SIZE))
		if _depth.is_valid() and _dst.is_valid():
			_step("clear",6.,RED,2)
			_step("red",0.,RED,2)
			_step("blue",0.,BLUE,2)
			_step("moved",.75,BLUE,2)
			_step("blocked",0.,RED,2,1.,true)
			_step("bounce",0.,RED,1,5.)
			_step("both",0.,BLUE,3,5.)
			if _ground.measure(source,SUN,12):_step("ridge",0.,BLUE,3,5.)
			else:_issues.append(source.horizon.error)
		if _depth.is_valid():rd.free_rid(_depth)
		if _dst.is_valid():rd.free_rid(_dst)
	if not source.error.is_empty():_issues.append(source.error)
	if not rays.error.is_empty():_issues.append(rays.error)
	if source.builds!=1 or rays.submissions!=8:_issues.append("BLAS reuse or dispatch count")
	rays.dispose()
	source.dispose()
	_finish.call_deferred()


func _finish() -> void:
	_done=true
	for issue in _issues:printerr("FAIL ",issue)
	if _issues.is_empty():print("Passed secondary rays, moving return, solar occlusion and pigment")
	quit(0 if _issues.is_empty() else 1)
