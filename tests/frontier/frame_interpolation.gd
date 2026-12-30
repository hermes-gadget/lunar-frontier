extends SceneTree
## Optical test for Vulkan Forward+. A white plate moves by a known
## amount between renders. Check displayed pixels (not just counters),
## the independent alternating canvas light, camera cuts and teardown.
const Motion := preload("res://scripts/world/frame_interpolation.gd")
const Device := preload("res://scripts/core/graphics_device.gd")
var camera := Camera3D.new()
var plate := MeshInstance3D.new()
var hud := ColorRect.new()
var presentation := Motion.new()
var output := ""
var errors := 0
var reads := 0
var generated := 0
var prior := Vector2.INF
var stop := false


func _initialize() -> void:
	_run.call_deferred()


func expect(condition: bool, detail: String) -> void:
	if condition:return
	printerr("FAIL ",detail)
	errors+=1


func _setup() -> void:
	var sky:=Environment.new()
	sky.background_mode=Environment.BG_COLOR
	sky.background_color=Color.BLACK
	root.scaling_3d_scale=1.
	root.use_taa=false
	root.msaa_3d=Viewport.MSAA_DISABLED
	root.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED
	camera.environment=sky
	camera.fov=53.13
	root.add_child(camera)
	camera.current=true
	var drawing:=QuadMesh.new()
	drawing.size=Vector2(1.5,1.5)
	var paint:=StandardMaterial3D.new()
	paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color=Color.WHITE
	plate.position=Vector3(0.,0.,-5.4)
	plate.material_override=paint
	plate.mesh=drawing
	root.add_child(plate)
	var canvas:=CanvasLayer.new()
	canvas.layer=50
	root.add_child(canvas)
	canvas.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.anchor_right=.17
	hud.anchor_bottom=.17
	hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	RenderingServer.render_loop_enabled=true


func _centre(image: Image) -> Vector2:
	var size:=image.get_size()
	var mid:=size/2
	var sum:=Vector2.ZERO
	var weights:=Vector2.ZERO
	for i in size.x:
		var w:=image.get_pixel(i,mid.y).r
		sum.x+=w*(i+.5)
		weights.x+=w
	for i in size.y:
		var w:=image.get_pixel(mid.x,i).r
		sum.y+=w*(i+.5)
		weights.y+=w
	expect(absf(weights.x-1.5*size.y/5.4)<2. and absf(weights.y-1.5*size.y/5.4)<2.,"One intact plate "+str(weights))
	return sum/weights.max(Vector2.ONE)


func _area(image: Image) -> float:
	# The centre and both centre lines miss clipped corners.
	# Integrate the entire white plate, keeping the HUD out of the box.
	var mid:=image.get_size()/2
	var width:=ceili(image.get_height()*.32)
	var area:=0.
	for y in range(mid.y-width,mid.y+width):
		for x in range(maxi(0,mid.x-width),mini(mid.x+width,image.get_width())):
			area+=image.get_pixel(x,y).b
	return area


func _read(label: String, expected_cut:=false, replaced:=false) -> void:
	reads+=1
	var is_red:=reads%2==0
	hud.color=Color.RED if is_red else Color.GREEN
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var colour:=image.get_pixel(9,9)
	expect(colour.r>.95 and colour.g<.05 if is_red else colour.g>.95 and colour.r<.05,"HUD changes every display")
	var centre:=_centre(image)
	var native:=presentation._current.get_texture().get_image()
	var current:=_centre(native)
	var rendered:=presentation.midpoint
	if label in ["wall02","wall06","tool02","tool06","close00","travel06"]:
		var visible:=_area(image)
		var full:=_area(native)
		print("SILHOUETTE ",label," observed ",visible," source ",full)
		# Allow one pixel of edge quantisation on small or fractional steps.
		expect(absf(visible-full)<sqrt(full),"Preserve moving corners · "+label)
	var goal:=current
	if replaced:
		# The old plate and old wall are both more than five times
		# farther away. Keep the full new silhouette on first appearance.
		expect(rendered and absf(current.x-prior.x-8.)<.5,"Replace the fixture during a pending step")
		expect(centre.distance_to(current)<.6,"No stale pixels from an unrelated surface")
	elif rendered and prior.is_finite():
		goal=(current+prior)*.5
		if current.distance_to(prior)>2.:
			generated+=1
			expect(centre.distance_to(current)>1. and centre.distance_to(prior)>1.,"The intermediate image differs from both endpoints")
	if expected_cut:expect(not rendered,"Invalidate motion history on camera cut")
	var displayed:=presentation.presentation_camera()
	expect(displayed!=camera and not displayed.current and root.get_camera_3d()==camera,"Projection camera never receives input")
	if label.begins_with("pan"):
		var pixel:=displayed.unproject_position(plate.global_position)*Vector2(root.size)/root.get_visible_rect().size
		expect(pixel.distance_to(centre)<1.25,"Static marker follows the displayed plate")
	print("MOTION ",label," midpoint=",rendered," actual=",centre," expected=",goal," native=",current)
	expect(centre.distance_to(goal)<1.1,"Moving plate at expected position "+label)
	if output!="" and label in ["pan02","pan03","pan04","pan05","travel05","travel06","travel07","wall02","wall06",
			"wall07","close00","close01","tool02","tool06","cut"]:
		image.save_png(output.path_join(label+".png"))
		native.save_png(output.path_join(label+"-scene.png"))
	prior=current


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):output=arg.trim_prefix("--frames=")
	var caps:=Device.new()
	caps.detect(RenderingServer.get_current_rendering_method()=="forward_plus")
	if not caps.motion:
		printerr("SKIP Forward+ Vulkan motion field unavailable")
		quit(77)
		return
	_setup()
	for i in 3:await RenderingServer.frame_post_draw
	presentation.start(camera,func() -> bool:return stop)
	for i in 6:
		await process_frame
		await _read("warm%02d"%i)
	for i in 10:
		await process_frame
		camera.position=Vector3(.108*(i-4),.065*(i-4),0.)
		await _read("pan%02d"%i)
	for i in 10:
		await process_frame
		plate.position.x=.1*i
		await _read("travel%02d"%i)
	var submissions:int=presentation._flow.state().draws if presentation._flow else -1
	print("MOTION ",reads," displays, ",submissions," render callbacks, ",generated," tested midpoints")
	expect(not presentation.failed and generated>=7,"Generate moving frames")
	expect(submissions>=12 and submissions<=15,"Render the 3D scene only on alternate displays")
	# Only 10 cm separate the plate and the wall. Both edges should
	# advance by half a render step, regardless of the travel direction.
	var wall:=MeshInstance3D.new()
	var backdrop:=QuadMesh.new()
	backdrop.size=Vector2(16.,9.)
	wall.mesh=backdrop
	wall.position.z=-5.5
	var dark:=StandardMaterial3D.new()
	dark.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color=Color.BLACK
	wall.material_override=dark
	root.add_child(wall)
	for i in 4:
		await process_frame
		await _read("backdrop%02d"%i)
	for i in 8:
		await process_frame
		plate.position.x+=(-.24 if i<4 else .24)
		await _read("wall%02d"%i)
	# Repeat the projection at arm's reach. A stationary close surface
	# behind a moving tool must not be mistaken for a moving glove.
	for part:MeshInstance3D in [wall,plate]:
		part.position=camera.position+(part.position-camera.position)/5.4
		part.scale=Vector3.ONE/5.4
	for i in 4:
		await process_frame
		await _read("close%02d"%i,false,i==0)
	for i in 8:
		await process_frame
		plate.position.x+=(-.24 if i<4 else .24)/5.4
		await _read("tool%02d"%i)
	await process_frame
	camera.fov=64.
	await RenderingServer.frame_post_draw
	expect(not presentation.midpoint,"Reset on abrupt change in field of view")
	await process_frame
	camera.fov=53.13
	await _read("cut",true)
	await process_frame
	stop=true
	await RenderingServer.frame_post_draw
	expect(not root.disable_3d and not presentation.visible,"Suspend for a full-rate camera")
	await process_frame
	stop=false
	await _read("return",true)
	await process_frame
	root.size=Vector2i(480,270) if root.size!=Vector2i(480,270) else Vector2i(640,360)
	for i in 6:
		await process_frame
		await _read("resize%02d"%i)
	expect(root.size==presentation._current.size and root.disable_3d,"Rebuild at physical resolution")
	camera.remove_child(presentation)
	presentation.queue_free()
	for i in 3:await RenderingServer.frame_post_draw
	expect(not root.disable_3d and root.get_camera_3d()==camera,"Restore original window and camera")
	print("Frame generation checks ",errors," failures")
	quit(1 if errors else 0)
