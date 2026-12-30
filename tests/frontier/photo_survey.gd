extends "res://tests/frontier/render_survey.gd"
## Opt-in replay on an isolated profile, 960×540 or 1260×540. The latter
## exercises the matte while keeping both preview and output at 960×540.
const STILL:=Vector2i(960,540)

func _readback(label:String)->void:
	# The root no longer owns a camera while the finder is open.
	var p=shell.photo
	if not p.active:
		super._readback(label)
		return
	var frame:=root.get_texture().get_image()
	verify(frame.get_size()==root.size,"Native finder")
	verify(frame.save_png(frames.path_join(label+".png"))==OK,"Save "+label)
	var stats:={"shot":label,"time":w.elapsed,"seed":w.world_seed,"preset":shell.options.data.preset,
		"viewport":str(root.size),"film":str(p._film.size),"pose":var_to_str(p._camera.global_transform),
		"mm":p._lens,"ev":p._ev,"hud":p._finder.mode,"fov":p._camera.fov,
		"exposure":p._camera.environment.tonemap_exposure,"method":RenderingServer.get_current_rendering_method()}
	samples.store_line(JSON.stringify(stats))
	samples.flush()
	count+=1

func _surface()->void:
	if not verify(images and root.size in [STILL,Vector2i(1260,540)],"Use a 540p replay"):return
	await _take("field")
	var p=shell.photo
	var time:float=w.elapsed
	var autosave:float=shell._since_save
	var pose:Transform3D=w.camera.global_transform
	var player:Vector3=w.actor.position
	var exposure:float=w.lighting.env.tonemap_exposure
	await tap(KEY_F12)
	if not verify(p.active and paused and not p._study,"F12 enters live photo mode"):return
	verify(not w.visor.get_parent().visible and p._film.size==STILL,"Hide visor and fit 16:9")
	p._size=STILL
	p._refresh()
	key(KEY_E,true)
	await wait(24)
	key(KEY_E,false)
	verify(p._camera.global_position.y>pose.origin.y+1.,"Rise above the landing site")
	# Place Earth near the upper-left third over the northern ridge.
	var home:Vector3=w.lighting.HOME.normalized()
	p._camera.look_at(p._camera.global_position+home.rotated(Vector3.UP,-.13)-Vector3.UP*.075)
	for i in 48:
		if p._lens>=44.:break
		await tap(KEY_UP)
	verify(p._lens==44. and p._camera.fov<w.camera.fov,"Zoom via lens dial")
	await tap(KEY_RIGHT)
	await tap(KEY_UP)
	verify(p._ev==.25 and is_equal_approx(p._camera.environment.tonemap_exposure,
		p._base_exposure*pow(2.,.25)),"One quarter stop")
	await _take("finder")
	await tap(KEY_H)
	verify(p._finder.mode==1,"Thirds")
	await _take("thirds")
	await tap(KEY_H)
	verify(p._finder.mode==2,"Clean preview")
	await _take("clean")
	await tap(KEY_H)
	verify(p._finder.mode==0,"Restore instruments before capture")
	await _shutter(p)
	verify(w.elapsed==time and shell._since_save==autosave,"Field and autosave clocks frozen")
	verify(w.actor.position==player and w.camera.global_transform==pose,"Rig unchanged")
	verify(w.lighting.env.tonemap_exposure==exposure,"Field exposure isolated")
	await tap(KEY_ESCAPE)
	verify(not paused and not p.active and w.camera.current and w.visor.get_parent().visible,"Restore HUD and camera")
	# Colony production runs in 0.1 s steps. Allow a full step from any
	# phase, then require it to advance without replaying the frozen time.
	var before:float=w.elapsed
	await wait(7)
	verify(w.elapsed>before and w.elapsed-time<.201,"Expedition resumed at normal speed")
	await _take("resumed")
	await _pause_capture()
	await _trigger_edges()

func _pause_capture()->void:
	var p=shell.photo
	await pad(JOY_BUTTON_START)
	var time:float=w.elapsed
	await _take("pause")
	await pad(JOY_BUTTON_Y)
	if not verify(paused and p.active and p._finder.pad,"Photograph from the pause menu"):return
	var last:String=p._last_file
	p._size=STILL
	p._refresh()
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_DPAD_DOWN)
	verify(p._ev==-.25,"Controller compensates exposure")
	await _take("controller")
	await _shutter(p,true)
	verify(p._last_file!=last,"Controller shutter creates a separate file")
	await pad(JOY_BUTTON_B)
	verify(paused and shell.menu.visible and not p.active and w.elapsed==time,"Return to the same frozen colony")
	await pad(JOY_BUTTON_A)
	verify(not paused and not shell.menu.visible and w.camera.current,"Resume using the same controller")

func _trigger(value:float)->bool:
	var e:=InputEventJoypadMotion.new()
	e.axis=JOY_AXIS_TRIGGER_RIGHT
	e.axis_value=value
	shell._input(e)
	return shell.controls.tool_pressed(e)

func _trigger_edges()->void:
	_trigger(0.)
	verify(_trigger(1.) and not _trigger(.91),"One press before opening photo mode")
	await tap(KEY_F12)
	if not verify(shell.photo.active,"Release while the camera is open"):return
	_trigger(0.)
	await tap(KEY_ESCAPE)
	verify(_trigger(1.) and not _trigger(.91),"First new press works on returning to the field")
	_trigger(0.)
	await tap(KEY_F12)
	if not verify(shell.photo.active,"Press while the camera is open"):return
	_trigger(1.)
	verify(shell.controls.drive_demand()==0.,"Shutter input cannot accelerate the rover")
	await tap(KEY_ESCAPE)
	verify(not _trigger(.91),"Holding across camera exit cannot start a build")
	_trigger(0.)
	verify(_trigger(1.),"A new edge can operate the tool")
	_trigger(0.)

func _shutter(p:Node,controller:=false)->void:
	if not verify(p._size==STILL and p._film.size==STILL,"Bounded native capture"):return
	var button:=InputEventJoypadButton.new()
	button.button_index=JOY_BUTTON_A
	button.pressed=true
	RenderingServer.render_loop_enabled=true
	if controller:event(button)
	else:key(KEY_ENTER,true)
	await RenderingServer.frame_post_draw
	if controller:
		var up:=button.duplicate() as InputEventJoypadButton
		up.pressed=false
		event(up)
	else:key(KEY_ENTER,false)
	RenderingServer.render_loop_enabled=false
	if not verify(not p._pending and FileAccess.file_exists(p._last_file),"Shutter wrote PNG"):return
	var image:=Image.load_from_file(p._last_file)
	if not verify(image!=null and image.get_size()==STILL,"Native PNG dimensions"):return
	var film:Image=p._film.get_texture().get_image()
	film.convert(Image.FORMAT_RGB8)
	image.convert(Image.FORMAT_RGB8)
	verify(image.get_data()==film.get_data(),"PNG matches lens pixels without instruments")
	var name:="arrival.png" if controller else "earth.png"
	verify(DirAccess.copy_absolute(p._last_file,frames.path_join(name))==OK,"Archive original still")
