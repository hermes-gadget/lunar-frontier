extends SceneTree
## Run with -s tests/frontier/streamline.gd on a graphical Forward+ device.
## Add -- --require-dlss or -- --require-dlss-g to reject fallback-only runs.
## No player files. Headless checks only the resolver and numeric contracts.
## Viewport readback cannot count generated presents or measure Reflex latency.
## Validate those with external driver telemetry on the physical swapchain.
const Options := preload("res://scripts/core/options.gd")
const LABELS := ["Off","Quality","Balanced","Performance","Native DLAA"]
const SCALE := [1.,2./3.,.58,.5,1.]
var prefs := Options.new()
var errors := 0
var mode := -1
var frames := false
var side: SubViewport
var plate: MeshInstance3D
var probe: Probe


# Record what Forward+ actually allocated, independently of viewport settings.
class Probe extends CompositorEffect:
	var guard := Mutex.new()
	var last := {}

	func _render_callback(stage:int,data:RenderData) -> void:
		if stage!=effect_callback_type:return
		var buffers:=data.get_render_scene_buffers() as RenderSceneBuffersRD
		if not buffers:return
		guard.lock()
		last={"mode":buffers.get_scaling_3d_mode(),"taa":buffers.get_use_taa(),
			"source":buffers.get_internal_size(),"output":buffers.get_target_size()}
		guard.unlock()

	func take() -> Dictionary:
		guard.lock()
		var sample:=last
		last={}
		guard.unlock()
		return sample


func _initialize() -> void:
	_run.call_deferred()


func check(ok:bool,label:String) -> void:
	if ok:return
	errors+=1
	printerr("FAIL ",label)


func _cap(sl:Object,key:StringName) -> bool:
	return sl.has_method(&"get_capability") and ClassDB.class_has_integer_constant(&"Streamline",key) \
		and sl.call(&"get_capability",ClassDB.class_get_integer_constant(&"Streamline",key))==true


func _detect(display:bool) -> void:
	if display and prefs.native and RenderingServer.get_rendering_device() and Engine.has_singleton(&"Streamline"):
		var sl:=Engine.get_singleton(&"Streamline")
		if sl and _cap(sl,&"STREAMLINE_CAPABILITY_DLSS") and ClassDB.class_has_integer_constant(&"Viewport",&"SCALING_3D_MODE_DLSS"):
			mode=ClassDB.class_get_integer_constant(&"Viewport",&"SCALING_3D_MODE_DLSS")
			frames=root.has_method(&"set_frame_generation") and root.has_method(&"get_frame_generation") \
				and _cap(sl,&"STREAMLINE_CAPABILITY_DLSS_G") and _cap(sl,&"STREAMLINE_CAPABILITY_REFLEX")
	print("Renderer ",prefs.renderer," DLSS mode ",mode," DLSS-G with Reflex capability ",frames)
	check(prefs.device.dlss_mode==mode and prefs.device.frames==frames,"Provider discovery agrees with renderer capabilities")
	var args:=OS.get_cmdline_user_args()
	if "--require-dlss" in args:check(mode>=0,"DLSS required")
	if "--require-dlss-g" in args:check(frames,"DLSS-G and Reflex required")


func _scene() -> void:
	RenderingServer.render_loop_enabled=true
	side=SubViewport.new()
	side.size=Vector2i(384,216)
	side.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(side)
	var background:=Environment.new()
	background.background_mode=Environment.BG_COLOR
	background.background_color=Color.BLACK
	for view in [root,side]:
		var camera:=Camera3D.new()
		camera.environment=background
		camera.fov=90.
		if view==side:camera.position.x=.5
		elif prefs.native:
			probe=Probe.new()
			probe.effect_callback_type=CompositorEffect.EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
			camera.compositor=Compositor.new()
			camera.compositor.compositor_effects=[probe]
		view.add_child(camera)
		camera.current=true
	var paint:=StandardMaterial3D.new()
	paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	plate=MeshInstance3D.new()
	plate.mesh=QuadMesh.new()
	plate.material_override=paint
	plate.position.z=-2.
	root.add_child(plate)


func _pixels(view:Viewport,size:Vector2i,offset:float,label:String) -> void:
	var image:=view.get_texture().get_image()
	if not image or image.get_size()!=size:
		check(false,label+" output dimensions")
		return
	# Unit square at depth 2 with 90° vertical FOV spans 1/4 of screen height.
	var x:=roundi(size.x*.5+offset*size.y*.25)
	var y:=roundi(size.y*.5)
	for sign_x:int in [-1,1]:
		check(image.get_pixel(x+sign_x*roundi(size.y*.08),y).r>.55 and
			image.get_pixel(x+sign_x*roundi(size.y*.18),y).r<.2,label+" projected edges")


func _draw_case(label:String,scale:float,upscale:int,taa:bool,generate:bool) -> void:
	await process_frame
	plate.position.x=.5 if plate.position.x<=0. else -.5
	if probe:probe.take()
	prefs.render(root)
	prefs.device.set_generation(side,generate)
	for i in 6:await RenderingServer.frame_post_draw
	check(is_equal_approx(root.scaling_3d_scale,scale) and root.scaling_3d_mode==upscale and root.use_taa==taa,label+" viewport")
	if root.has_method(&"get_frame_generation") and side.has_method(&"get_frame_generation"):
		check(root.call(&"get_frame_generation")==generate and side.call(&"get_frame_generation")==false,label+" root-only FG request")
	if probe:
		var sample:=probe.take()
		print(label," requested FG ",generate," renderer ",sample)
		check(sample.get("mode")==upscale and sample.get("taa")==taa and sample.get("output")==root.size,label+" renderer mode")
		var actual:Vector2i=sample.get("source",Vector2i.ZERO)
		check(Vector2(actual).distance_to(Vector2(root.size)*scale)<2.,label+" internal dimensions")
	_pixels(root,root.size,plate.position.x,label+" root")
	_pixels(side,side.size,plate.position.x-.5,label+" secondary")


func _run() -> void:
	prefs.load_player(true)
	var display:=DisplayServer.get_name()!="headless"
	_detect(display)
	check(Options.Device.SCALES==SCALE and prefs.choices("dlss")==LABELS,"DLSS ratios and names")
	for tier in 4:
		prefs.set_preset(tier)
		check(prefs.data.dlss==0 and prefs.data.frame_gen==0,"All presets opt out of NVIDIA features")
	if display:_scene()
	prefs.set_preset(0)
	prefs.data.antialias=3 if prefs.native else 0
	prefs.data.scale=80
	for original:int in [0,2]:
		prefs.data.upscale=original
		# Copy the stored selections even on stock engines. No fake provider.
		for step in 7:
			var index:int=[0,1,1,2,3,4,0][step]
			prefs.data.dlss=index
			prefs.data.frame_gen=0 if step==1 else 2
			var saved:=prefs.data.duplicate()
			var active:=mode>=0 and index>0
			var generate:=active and frames and step!=1
			var scale:float=SCALE[index] if active else .8
			var upscale:=mode if active else (original if prefs.native else 0)
			var label:="%s from mode %d"%[LABELS[index],original]
			if mode<0:prefs.adjust("dlss",1)
			check(prefs.dlss_active()==active and prefs.allows("scale")!=active,label+" manual scaling")
			check(prefs.upscaler()==upscale and is_equal_approx(prefs.render_scale(),scale),label+" resolved scale and mode")
			check(prefs.formatted("scale")==str(roundi(scale*100.))+"%" and prefs.formatted("dlss")==LABELS[index],label+" labels")
			check(prefs.generator()==(2 if generate else 0) and prefs.formatted("frame_gen")==("DLSS 2×" if generate else "Off"),label+" no provider substitution")
			if display:await _draw_case(label,scale,upscale,prefs.native and upscale==0,generate)
			check(prefs.data==saved,label+" preserve copied preferences")
	print("Streamline ",errors," failures. Generated presents and latency require external driver telemetry.")
	quit(int(errors>0))
