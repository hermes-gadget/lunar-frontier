extends SceneTree
## Exercise the real port and all four cameras using the isolated service rig.
## No campaign save is opened. Optional LF_FRAMES captures use the same poses.
const FixtureTest:=preload("res://tests/frontier/port.gd")
const Views:=preload("res://scripts/frontier/port/flight_views.gd")
const Ledger:=preload("res://scripts/frontier/ui/ledger.gd")

class Rig extends FixtureTest.Fixture:
	const Region:=preload("res://scripts/frontier/geo/region.gd")
	var controls:=preload("res://scripts/input/bindings.gd").new()
	func goods(stock:Dictionary)->String:return str(stock)

	func set_location()->void:
		# The compact logic fixture puts all stations in one line. Spread
		# them out on the existing Landing Bench survey for the stills.
		geo=Region.new()
		geo.configure(115810,0)
		geo.set_quality(0)
		add_child(geo)
		lighting.surface=geo.material
		lighting.stone=geo.rock_material
		lighting.set_phase(0.)
		var offsets:=[Vector2.ZERO,Vector2(26,12),Vector2(0,-58),Vector2(-25,4),Vector2(-32,22),Vector2(-34,-20)]
		var base:=Vector2(geo.spawn.x,geo.spawn.z)
		for id in range(1,7):
			var pos:Vector3=geo.ground(base+offsets[id-1])
			net.machines[id].pos=pos
			if id not in port.stations:continue
			port.stations[id].pos=pos
			port.stations[id].yaw=0
			port.rigs[id].position=pos
			port.rigs[id].rotation.y=0.
		geo.follow(geo.spawn)

class Monitor extends FlightCanvas:
	var port:Node
	var subtitles:=true
	var caption_scale:=1.45
	func _draw()->void:
		layout(Vector2(1450,920))
		port.draw(self)

var w:=Rig.new()
var screen:=Monitor.new()
var checks:=0
var failed:=0
var frames:=""

func _initialize()->void:
	if not OS.get_environment("LF_PROFILE").begins_with("/tmp/lf-"):
		printerr("Use an isolated LF_PROFILE")
		quit(2)
		return
	RenderingServer.render_loop_enabled=false
	if DisplayServer.get_name()!="headless":frames=OS.get_environment("LF_FRAMES")
	if frames!="":DirAccess.make_dir_recursive_absolute(frames)
	exercise.call_deferred()


func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		push_error(label)
		failed+=1


func cut(view:int)->void:
	var film:Node=w.port._film
	var before:=[film._elapsed,film._call,film.mix.cue,w.channel.current,film.mix,film.orbit]
	w.port.cycle_view()
	w.port.step(0.)
	check(film.views.mode==view and w.port._voyage.view==view,"Select "+Views.NAMES[view])
	check([film._elapsed,film._call,film.mix.cue,w.channel.current,film.mix,film.orbit]==before,"Cut preserves clock, sounds and orbit")
	check(w.camera.global_transform.is_finite() and root.get_camera_3d()==w.camera,"Keep player camera")


func capture(key:String):
	if frames=="":return
	w.geo.follow(w.geo.spawn,w.camera.global_position)
	for step in 500:
		w.geo._surface._drain()
		if w.geo._surface._tasks.is_empty():break
		OS.delay_msec(12)
	screen.queue_redraw()
	RenderingServer.render_loop_enabled=true
	for i in 2:await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(frames.path_join(key+".png"))==OK,"Capture "+key)
	RenderingServer.render_loop_enabled=false


func resume(legacy:=false):
	var state:Dictionary=bytes_to_var(var_to_bytes(w.port.snapshot()))
	if legacy:state.voyage.erase("view")
	var radio:Dictionary=bytes_to_var(var_to_bytes(w.channel.snapshot()))
	w.port.restore(state)
	w.channel.restore(radio)
	await process_frame
	w.port.step(0.)
	w.channel.tick(0.,true)
	check(w.port._film.views.mode==state.voyage.get("view",Views.DIRECTOR),"Resume chosen camera")
	check(w.port._film._elapsed==state.voyage.seconds and w.port._voyage.number==state.voyage.number,"Resume flight identity and sample")
	var heard:Dictionary=w.channel.snapshot()
	check(heard.current==radio.current and heard.played==radio.played and heard.pending==radio.pending and heard.pause==radio.pause,"Resume the same radio queue")
	# A silent channel has no active stream position to restore.
	if radio.current!="":check(heard.seconds==radio.seconds,"Resume radio at saved offset")


func mars_transfer():
	# Use every 60 Hz sample. Switch stations every two seconds, including
	# immediately before contact, and verify one uninterrupted cue sheet.
	var pad:=w.port
	var film:Node=pad._film
	var voices:=[]
	var listen:=func(id:String):voices.append(id)
	w.channel.started.connect(listen)
	var cues:=0
	var continuous:=true
	for frame in range(1,6363):
		if frame%120==0 and frame<=82*60:pad.cycle_view()
		pad.step(1./60.)
		w.channel.tick(1./60.,true)
		if not pad.in_flight():break
		continuous=continuous and film.mix.cue>=cues and w.camera.global_transform.is_finite()
		if film._insert:continuous=continuous and film.orbit.eye.transform.is_finite()
		cues=film.mix.cue
		if frame==86*60:
			check(film.views.mode==Views.GROUND and film._star.is_visible_in_tree(),"Burn visible from the ground")
			await capture("burn")
			cut(Views.CONTROL)
			await capture("control")
			cut(Views.ORBITAL)
			await capture("departure")
		if frame==98*60:
			check(film._insert and film.orbit.drive>0.,"Keep tracking after the director cuts to the settlement")
			cut(Views.DIRECTOR)
			await capture("settlement")
		if frame%180==0:await process_frame
	w.channel.started.disconnect(listen)
	check(continuous and cues==19 and not pad.in_flight(),"Continuous flight through all 19 instrument cues")
	check(voices==["noor_start","noor_dock","sam_burn","noor_farewell"],"Four calls exactly once")


func exercise():
	root.add_child(w)
	if frames!="":w.set_location()
	w.controls.configure()
	w.camera.current=true
	w.camera.position=Vector3(1.,5.,8.)
	w.camera.fov=74.
	screen.port=w.port
	root.add_child(screen)
	var pad:=w.port
	var initial:=[w.camera.global_transform,w.camera.fov,w.camera.near,w.camera.far]
	pad.manifests[1].loading=true
	pad.step(24.)
	check(pad.launch(1)=="" and pad.live_voyage(),"Launch qualification")
	pad.step(8.)
	check(pad._film.views.mode==Views.DIRECTOR and not pad._film.views._relay,"Director starts without a second surface render")
	var lift:Transform3D=w.camera.global_transform
	await capture("load")
	cut(Views.GROUND)
	check(w.camera.global_transform!=lift,"Separate tripod on the apron")
	cut(Views.CONTROL)
	check(pad.rigs[3].zone(w.camera.global_position)=="gallery","Inside the installed tracking gallery")
	check(pad._film.views._relay.find_world_3d()==w.camera.get_world_3d(),"Monitor shares the active settlement")
	await capture("gallery")
	cut(Views.ORBITAL)
	check(pad._film.views._relay.render_target_update_mode==SubViewport.UPDATE_DISABLED,"Suspend unused relay")
	cut(Views.DIRECTOR)
	check(w.camera.global_transform.is_equal_approx(lift),"Return to the same cargo lift shot")
	pad.step(8.2)
	w.channel.tick(.2,true)
	check(w.channel.current=="noor_start","Hear countdown")
	cut(Views.GROUND)
	await capture("apron")
	cut(Views.CONTROL)
	await resume()
	pad.step(8.)
	w.channel.tick(8.,true)
	await resume()
	var engine:AudioStreamPlayer=pad._film.mix.pickup[0]
	check(engine.playing and engine.stream==pad._film.mix.SIGNALS.engine,"Reconnect the active thrust pickup")
	check(absf(engine.get_playback_position()-2.55)<.45,"Resume engine 2.55 seconds into the burn")
	check(absf(pad._film.mix.music.get_playback_position()-24.2)<.45,"Resume score on the same frame")
	await capture("ignition")
	pad.step(35.)
	w.channel.tick(.2,true)
	check(pad._film.orbit.link.engaged and w.channel.current=="noor_dock","Dock in control-room view")
	await resume()
	var ports:Transform3D=pad._film.orbit.eye.transform
	cut(Views.ORBITAL)
	check(not pad._film.orbit.eye.transform.is_equal_approx(ports),"Track both ships externally")
	await capture("capture")
	cut(Views.DIRECTOR)
	check(pad._film.orbit.eye.transform.is_equal_approx(ports),"Return to coupler camera")
	pad.skip()
	pad.skip()
	check(w.events==["tanker_1"] and not pad.live_voyage(),"One credit on skip")
	check(initial==[w.camera.global_transform,w.camera.fov,w.camera.near,w.camera.far],"Restore player lens and pose")
	w.career.era=8
	w.career.stable=300.
	pad.manifests[1].automatic=true
	for n in [2,3,4]:
		await process_frame
		pad.step(24.)
		check(pad.launch(1)=="","Launch %d"%n)
		if n==3:await mars_transfer()
		else:pad.skip()
	check(w.events==["tanker_1","tanker_2","departure","tanker_4"],"Mission credits once each")
	await process_frame
	var panel:=Ledger.new()
	panel.tab=1
	panel.hide()
	pad.populate(panel)
	check(panel.rows.size()==4 and panel.rows[1].id=="replay_3" and panel.rows[1].verb=="Replay","Mars replay remains accessible after contract 04")
	w.channel.offer("sam_tea")
	var before:Dictionary=pad.snapshot()
	var voice:Dictionary=w.channel.snapshot()
	pad.invoke(panel,panel.rows[1].id,false)
	panel.free()
	check(pad.in_flight() and not pad.live_voyage() and pad._voyage.number==3,"Replay selected log entry")
	pad.step(64.)
	cut(Views.GROUND)
	await resume()
	pad.skip()
	check(pad.snapshot()==before and w.channel.snapshot()==voice and w.events.size()==4,"Replay preserves port, radio and achievements")
	await process_frame
	pad.remove(3)
	check(pad.launch(1,true,3)=="","Replay after tracking station removal")
	pad.step(1.)
	await resume(true)
	cut(Views.GROUND)
	cut(Views.ORBITAL)
	pad.skip()
	check(w.events.size()==4 and not pad.in_flight(),"Unavailable desk skipped without blocking replay")
	OS.delay_msec(150)
	w.queue_free()
	screen.queue_free()
	await process_frame
	print("Flight views: %d checks, %d failures"%[checks,failed])
	quit(int(failed>0))
