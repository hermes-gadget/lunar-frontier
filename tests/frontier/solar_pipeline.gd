extends SceneTree
## Actual linked Vulkan pipeline test. A 50 cm plate centred 1.5 m beyond
## the edge of a 2 m receiver casts an off-axis shadow. Moving the
## instance and then reversing the light must move and remove that shadow.
## Run on Forward+ using tools/replay.sh. No image files are required.
const Pipeline := preload("res://scripts/world/solar_pipeline.gd")
const Device := preload("res://scripts/core/graphics_device.gd")
const SIZE := Vector2i(128,128)
const EYE := Vector3(3111.4,12.2,-2441.3)
const SUN := Vector3(.70710678,0.,-.70710678)
var pipeline := Pipeline.new()
var _issues := PackedStringArray()
var _done := false
var _ground:=preload("res://tests/frontier/solar_step.gd").new(EYE)


func _initialize() -> void:
	_start.call_deferred()


func _start() -> void:
	var device := Device.new()
	device.detect(RenderingServer.get_current_rendering_method()=="forward_plus")
	print("Solar RT ",device.rays," DLSS mode ",device.dlss_mode," Frame Generation available ",device.frames)
	if not device.rays:
		printerr("SKIP Vulkan ray tracing pipeline unavailable")
		quit(77)
		return
	RenderingServer.render_loop_enabled = true
	RenderingServer.call_on_render_thread(_render)
	for i in 90:
		await process_frame
		if _done:return
	printerr("FAIL No ray tracing readback")
	quit(1)


func _step(depth: RID, dst: RID, samples: int, move: float, sun: Vector3, far_field:="") -> void:
	var a := Vector3(-.25,-.25,0.)
	var b := Vector3(.25,-.25,0.)
	var c := Vector3(.25,.25,0.)
	var d := Vector3(-.25,.25,0.)
	var pose := Transform3D(Basis.IDENTITY,EYE+Vector3(2.5+move,.3125,-2.))
	if not pipeline.scene({1:PackedVector3Array([a,b,c,a,c,d])},{1:[pose]}):return
	var clip:=Projection.IDENTITY
	clip.y.y=-1.
	if far_field!="" and not _ground.measure(pipeline,sun,samples,far_field=="limb"):
		_issues.append(pipeline.horizon.error)
		return
	if not pipeline.trace(depth,dst,SIZE,Transform3D(Basis.IDENTITY,EYE),clip,sun,samples):return
	var pixels := pipeline.rd.texture_get_data(dst,0)
	if pixels.size()!=SIZE.x*SIZE.y:
		_issues.append("Missing R8 visibility")
		return
	if far_field!="":
		var middle:=int(pixels[SIZE.y/2*SIZE.x+SIZE.x/2])
		print("Solar ridge ",far_field," ",samples," rays, central transmission ",middle," / 255")
		if far_field=="limb":
			if absi(middle-128)>2:_issues.append("Distant ridge should bisect the solar disc")
		elif far_field=="grazing":
			# The Sun centre is level over the opposite plain. From
			# 12.2 m, one of four rays reaches the ground at 3.8 km.
			# The other downward ray would need 19.1 km. The survey
			# ends at 7.9 km. All receivers should see three samples.
			if pixels.count(191)!=pixels.size():_issues.append("Grazing disc over the plain")
		elif pixels.count(255 if sun.x<0. else 0)!=pixels.size():_issues.append("Distant ridge hemisphere")
		return
	var incorrect := 0
	var partial := 0
	var total := 0.
	for j in SIZE.y:
		for i in SIZE.x:
			var light := int(pixels[j*SIZE.x+i])
			var u := absf((i+.5)/64.-1.-move)
			var v := absf((j+.5)/64.-1.+.3125)
			var off := sun.x<0.
			var expected := 255 if off or maxf(u,v)>.25 else 0
			if light!=expected and (samples==1 or off or absf(maxf(u,v)-.25)>.024):incorrect+=1
			if light>0 and light<255:partial+=1
			total += (255-light)/255.
	print("Solar plate ",samples," rays, offset ",move," sun ",sun.x," coverage ",total," partial ",partial," outside tolerance ",incorrect)
	if incorrect or absf(total-(0. if sun.x<0. else 1024.))>18.:_issues.append("Wrong shadow")
	if samples>1 and sun.x>0. and not partial:_issues.append("No area-light edge")


func _render() -> void:
	var rd := RenderingServer.get_rendering_device()
	if pipeline.prepare(rd):
		var format := RDTextureFormat.new()
		format.format = RenderingDevice.DATA_FORMAT_R32_SFLOAT
		format.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
		format.width = SIZE.x
		format.height = SIZE.y
		var plane := PackedFloat32Array()
		plane.resize(SIZE.x*SIZE.y)
		plane.fill(.5)
		var depth := rd.texture_create(format,RDTextureView.new(),[plane.to_byte_array()])
		var dst := pipeline.target(SIZE)
		for i in [1,4,12]:
			if pipeline.error.is_empty():_step(depth,dst,i,0.,SUN)
		if pipeline.error.is_empty():_step(depth,dst,1,.5,SUN)
		if pipeline.error.is_empty():_step(depth,dst,1,0.,Vector3(-SUN.x,0.,SUN.z))
		for count in [1,4,12]:
			if pipeline.error.is_empty():_step(depth,dst,count,8.,SUN,"summit")
		if pipeline.error.is_empty():_step(depth,dst,4,8.,Vector3(-SUN.x,0.,SUN.z),"grazing")
		if pipeline.error.is_empty():_step(depth,dst,4,8.,Vector3(-SUN.x,.008,SUN.z).normalized(),"reverse")
		if pipeline.error.is_empty():_step(depth,dst,12,8.,SUN,"limb")
		rd.free_rid(depth)
		rd.free_rid(dst)
	if pipeline.error!="":_issues.append(pipeline.error)
	if pipeline.builds!=1 or pipeline.submissions!=11:_issues.append("Mesh cache or dispatch count")
	pipeline.dispose()
	_finish.call_deferred()


func _finish() -> void:
	_done = true
	for issue in _issues:printerr("FAIL ",issue)
	if _issues.is_empty():print("Passed real offscreen blockers, instancing, moving sun and penumbra")
	quit(0 if _issues.is_empty() else 1)
