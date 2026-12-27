extends "res://tests/frontier/harrier.gd"
## Run with a copy of an ordinary preflight save. By default, let the next
## paid launch finish. --flight=1 or --flight=2 also support replay footage.
## --at=28,46,56.6,74,86,99,104 chooses the exposures. Append /1, /2 or
## /3 to an instant for ground, control room or continuous orbital coverage.
## --pad uses controller inputs for cuts and --skip. --mouse remaps
## those actions to M4 and M5. --large checks the largest interface
## and caption settings. Use 60 Hz fixed physics.
var _params:=OS.get_cmdline_user_args()
var _start:=0.

func capture(label:String):
	if not images or frames.is_empty() or label=="00-title":return
	DirAccess.make_dir_recursive_absolute(frames)
	for i in 240:
		w.geo._surface._drain()
		if w.geo._surface._tasks.is_empty():break
		OS.delay_msec(5)
	RenderingServer.render_loop_enabled=true
	w._refresh_yard()
	w.visor.queue_redraw()
	for frame in 2:await RenderingServer.frame_post_draw
	var picture:=root.get_texture().get_image()
	verify(picture.save_png(frames.path_join(label+".png"))==OK,"Save "+label)
	RenderingServer.render_loop_enabled=false

func option(name:String,fallback:String)->String:
	for arg in _params:
		if arg.begins_with(name+"="):return arg.get_slice("=",1)
	return fallback

func operate(op:String)->void:
	if "--pad" in _params:
		await pad(w.controls.buttons[op] as JoyButton)
		return
	var code:int=w.controls.keys[op]
	if code>0:
		await tap(code as Key)
		return
	for state in [true,false]:
		var click:=InputEventMouseButton.new()
		click.button_index=-code as MouseButton
		click.pressed=state
		event(click)
		await wait()

func run_flight()->void:
	var port:Node=w.port
	var id:int=w.works.nearest("pad",w.actor.position)
	var number:=int(option("--flight",str(port.flights+1)))
	var replay:bool=number<=port.flights
	var before:Dictionary=port.snapshot().duplicate(true)
	var previous:Environment=w.camera.environment
	var player_mask:int=w.camera.cull_mask
	_start=w.elapsed
	if not verify(id>0 and not port.in_flight(),"Use a ground save at a commissioned port"):return
	if replay:
		var reason:String=port.launch(id,true,number)
		if not verify(reason.is_empty(),"Start replay "+reason):return
	else:
		if not verify(number==port.flights+1 and port.loaded(id),"Ready for the next flight"):return
		await tap(KEY_TAB)
		if not await pick("port") or not await pick("launch"):return
	if not verify(port.in_flight() and port._voyage.number==number,"Expected flight"):return
	if "--large" in _params:
		w.visor.interface_scale=1.25
		w.visor.caption_scale=1.45
	if "--mouse" in _params:
		var keys:Dictionary=w.controls.keys.duplicate()
		w.controls.swap_binding(keys,"camera",-MOUSE_BUTTON_XBUTTON1)
		w.controls.swap_binding(keys,"use",-MOUSE_BUTTON_XBUTTON2)
		w.controls.configure(keys,w.controls.buttons)
		verify(w.controls.hint("camera")=="M4" and w.controls.hint("use")=="M5","Show remapped mouse controls")
	var film:Node=port._film
	var duration:=106. if number==3 else 78.
	var timeline:="3,11.2,21.7,24.5,28,31,35,39.3,42,46.5,49,52,53.8,55,59,62.7,68.9,73,76"
	if number==3:timeline+=",79,82.7,85.5,89,93.5,95,99,101,105"
	print("MISSION ",number," replay ",replay,"  quality ",w.quality,"  yard ",film.views.settlement.yard,"  range ",film.views.settlement.distance,"  shelter ",film.views.settlement.shelter,"  sun ",w.lighting.direction)
	for shot in option("--at",timeline).split(",",false):
		var at:=float(shot.get_slice("/",0))
		var angle:=int(shot.get_slice("/",1)) if "/" in shot else 0
		if at>=duration:continue
		var ticks:=roundi((at-film._elapsed)*60.)
		if ticks>0:await wait(ticks)
		if not verify(port.in_flight() and port._film==film,"Continuous film at "+shot):return
		for i in 4:
			if angle==film.views.mode:break
			await operate("camera")
		verify(film.views.mode==angle,"Camera "+shot)
		var label:="flight-%d-%04d-%d"%[number,roundi(at*10.),angle]
		if film._insert:verify(film.orbit.eye.transform.is_finite(),"Finite orbital camera")
		verify(w.camera.transform.is_finite(),"Finite surface camera")
		var covered:bool=film._insert and angle in [film.Views.DIRECTOR,film.Views.ORBITAL] and film._elapsed<film.Space.HOME-4.
		verify(w.camera.cull_mask==(0 if covered else player_mask),"Visible layers match the selected camera")
		verify(w.camera.environment.tonemap_exposure==w.lighting.env.tonemap_exposure,"Preserve the surface exposure")
		if angle==film.Views.DIRECTOR and film.views._key=="hearth":
			var lens:Camera3D=w.camera
			var star:Vector3=film._star.global_position
			var size:Vector2=root.get_visible_rect().size
			var visible:=Rect2(size*Vector2(.025,.083),size*Vector2(.95,.825))
			verify(not lens.is_position_behind(star) and visible.has_point(lens.unproject_position(star)),"Departure burn clears the telemetry over Hearth")
			verify(lens.global_position.distance_to(film.views.home)<40.,"Return to the actual home address")
		await capture(label)
		print("FRAME ",label,"   ",film._elapsed,"   ",film._leg,"   ",w.elapsed,"   ",(Time.get_ticks_msec()-start_time)/1000.)
	if "--skip" in _params:await operate("use")
	else:await wait(ceili((duration-film._elapsed)*60.)+6)
	if not verify(not port.in_flight(),"Back on the surface"):return
	verify(w.camera.environment==previous,"Player environment restored")
	verify(w.camera.cull_mask==player_mask,"Player render layers restored")
	if replay:
		verify(port.history==before.history and port.flights==before.flights,"Replay preserves history")
		verify(w.elapsed-_start<.4,"Replay leaves the clock alone")
	else:
		verify(port.flights==number and port.history.size()==number,"One receipt")
		verify(port.history.back().spent==port.PARTS,"Correct paid manifest")
		if "--skip" not in _params:verify(w.elapsed-_start>=duration-.1,"Operating shift continues")
		if number==3:verify(w.career.era==9 and w.visor.order=="Free play","Free play")

func exercise()->void:
	if not OS.get_environment("LF_PROFILE").begins_with("/tmp/lf-"):
		printerr("Use a disposable profile with a copy of a preflight colony")
		quit(2)
		return
	RenderingServer.render_loop_enabled=false
	await cold()
	if not verify(shell.menu.latest!="","Use a copy of a preflight colony"):finish();return
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	await run_flight()
	finish()
