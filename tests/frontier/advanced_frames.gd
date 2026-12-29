extends "res://tests/frontier/render_survey.gd"
## Actual expedition with opt-in device passes. Capture both the presented
## image and, separately, the native 3D source for motion analysis.
## Example on Vulkan Forward+
## --quality=high --route=drive --shots=turn,gravel --warm=10 --motion-frames
## --quality=high --route=surface --shots=ore --warm=20 --sun-rays=4
## Add --fallback to verify the inactive paths on Compatibility.
var _motion:=false
var _rays:=0
var _fallback:=false
var _initialized:=false
var _original:Dictionary
var _displays:=0
var _generated:=0
var _changed:=0
var _prior:=PackedByteArray()
var _last_mid:=false
var _step:=1
var _advanced:FileAccess

func _initialize_passes() -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg=="--motion-frames":_motion=true
		if arg=="--fallback":_fallback=true
		if arg.begins_with("--sun-rays="):_rays=int(arg.get_slice("=",1))
	if not verify(images and _rays in [0,1,4,12] and (_rays>0 or _motion),
			"Use a rendered survey with --motion-frames or --sun-rays=1|4|12"):return false
	var prefs=shell.options
	_original=prefs.data.duplicate()
	if not verify(prefs.data.has("sun_trace") and prefs.data.has("frame_gen"),"Advanced graphics installed"):return false
	if _motion:
		prefs.data.frame_gen=1
		verify(prefs.allows("frame_gen")!=_fallback,"Motion generation support")
	if _rays:
		prefs.data.sun_trace=[0,1,4,12].find(_rays)
		verify(prefs.allows("sun_trace")!=_fallback,"Ray tracing support")
	# A copied profile carrying NVIDIA preferences must remain usable on GL.
	if _fallback:prefs.data.dlss=1
	prefs.render(root)
	prefs.world_effects(w)
	_initialized=true
	DirAccess.make_dir_recursive_absolute(frames.path_join("buffers"))
	_advanced=FileAccess.open(frames.path_join("device.jsonl"),FileAccess.WRITE)
	return verify(_advanced!=null,"Device evidence file")

func _take(label:String, length:=1, stride:=1) -> void:
	if not _initialized and not _initialize_passes():return
	_prior.clear()
	_step=stride
	await super._take(label,length,stride)

func _sample_motion(view:Node,label:String,row:Dictionary) -> void:
	_displays+=1
	if not verify(root.disable_3d and view.visible and not view.failed,"Active motion presentation"):return
	var source:Image=view._current.get_texture().get_image()
	if not verify(source.get_size()==root.size,"Full scene viewport"):return
	var data:=source.get_data()
	if not _prior.is_empty():
		verify((_last_mid!=view.midpoint)==(_step%2==1),"Alternate generated and rendered presentations")
		if not view.midpoint and _step==1:verify(data==_prior,"Hold 3D source for second presentation")
		elif data!=_prior:_changed+=1
	_prior=data
	_last_mid=view.midpoint
	if view.midpoint:_generated+=1
	row.merge({"midpoint":view.midpoint,"elapsed":w.elapsed,"presented":view.presented,
		"source_frames":view.scene_draws,"interpolated":view.generated,"flow_passes":view._flow.state().draws})
	verify(source.save_png(frames.path_join("buffers/"+label+"-scene.png"))==OK,"Save native source")

func _readback(label:String) -> void:
	super._readback(label)
	var row:={"shot":label,"fallback":_fallback}
	var optics=w._optics
	if _fallback:
		verify(not root.disable_3d and not is_instance_valid(optics._presentation),"Unsupported generator restores the viewport")
		verify(not is_instance_valid(optics._solar) and w.lighting.sun.shadow_enabled,"Shadow maps on unsupported renderer")
		verify(not shell.options.dlss_active() and not shell.options.generator(),"Fallback without vendor features")
	else:
		if _motion and verify(is_instance_valid(optics._presentation),"Motion node"):
			_sample_motion(optics._presentation,label,row)
		if _rays and verify(is_instance_valid(optics._solar),"Solar node"):
			var sun=optics._solar
			verify(sun.rays==_rays and sun.dispatches>0 and not sun.failed,"Rays submitted")
			row.merge({"rays":sun.rays,"dispatches":sun.dispatches,"geometry":sun.stats})
			if verify(sun._texture!=null,"Visibility applied"):
				var mask:Image=sun._texture.get_image()
				if verify(mask!=null and not mask.is_empty(),"Read back visibility"):
					verify(mask.save_png(frames.path_join("buffers/"+label+"-sun.png"))==OK,"Save visibility")
	print("PRESENTATION ",JSON.stringify(row))
	_advanced.store_line(JSON.stringify(row))
	_advanced.flush()

func _restore() -> void:
	if not _initialized:return
	if _motion and not _fallback:
		verify(_generated>=3 and _changed>=2 and _displays>=7,"Moving game frames sampled")
	var prefs=shell.options
	prefs.data=_original
	prefs.render(root)
	prefs.world_effects(w)
	RenderingServer.render_loop_enabled=true
	for i in 5:await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled=false
	verify(not root.disable_3d and root.get_camera_3d()==w.camera,"Live native camera after Apply")
	verify(not is_instance_valid(w._optics._presentation) and not is_instance_valid(w._optics._solar),
		"Release advanced passes after Apply")
	verify(root.get_texture().get_image().save_png(frames.path_join("buffers/restored.png"))==OK,
		"Capture restored native scene")
	_advanced.close()

func _surface() -> void:
	await super._surface()
	await _restore()

func _drive() -> void:
	await super._drive()
	await _restore()

func _works() -> void:
	await super._works()
	await _restore()

func _horizon() -> void:
	await super._horizon()
	await _restore()
