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


func lens()->Dictionary:
	return {"pose":w.camera.global_transform,"fov":w.camera.fov,"near":w.camera.near,"far":w.camera.far,
			"environment":w.camera.environment,"mask":w.camera.cull_mask}


func supply_mark(mesh:MeshInstance3D)->bool:
	for i in mesh.mesh.get_surface_count():
		var letters:=mesh.get_surface_override_material(i) as ShaderMaterial
		if letters and letters.get_shader_parameter("freight")!=null:return true
	return false


func formation_visible(orbit:SubViewport)->bool:
	# Check real mounts at both extremities. Reserve the top and bottom
	# ninth of the screen for telemetry and enlarged radio captions.
	var anchors:Array[Vector3]=[]
	for key in ["FootLF","FootLR","FootRF","FootRR","CaptureRing"]:
		anchors.append(orbit.harrier.socket(key))
	for key in ["EngineLeft","EngineRight","SightGallery","DockRing"]:
		anchors.append(orbit.halcyon.socket(key))
	for key in ["WingLeft","WingRight"]:
		var wing:MeshInstance3D=orbit.halcyon.parts[key]
		var bounds:=wing.get_aabb()
		var tip:=bounds.get_center()
		tip.x=bounds.position.x if key=="WingLeft" else bounds.end.x
		anchors.append(wing.to_global(tip))
	var world_to_eye:Transform3D=orbit.eye.global_transform.affine_inverse()
	for point:Vector3 in anchors:
		var p:=world_to_eye*point
		var half:float=-p.z*tan(deg_to_rad(orbit.eye.fov)*.5)
		if half<=0. or absf(p.x)>half*orbit._aspect*.98 or absf(p.y)>half*.78:return false
	return true


func cut(view:int)->void:
	var film:Node=w.port._film
	var before:=[film._elapsed,film._call,film.mix.cue,w.channel.current,film.mix,film.orbit]
	w.port.cycle_view()
	w.port.step(0.)
	check(film.views.mode==view and w.port._voyage.view==view,"Select "+Views.NAMES[view])
	check([film._elapsed,film._call,film.mix.cue,w.channel.current,film.mix,film.orbit]==before,"Cut preserves clock, sounds and orbit")
	check(w.camera.global_transform.is_finite() and root.get_camera_3d()==w.camera,"Keep player camera")
	var covered:bool=film._insert and view in [Views.DIRECTOR,Views.ORBITAL] and film._elapsed<Views.Space.HOME-4.
	check(w.camera.cull_mask==(0 if covered else film.saved.mask),"Restore surface layers for each visible angle")
	check(w.camera.environment.background_mode==(Environment.BG_COLOR if covered else w.lighting.env.background_mode),"Skip only the hidden sky")
	check(w.camera.environment.tonemap_exposure==w.lighting.env.tonemap_exposure,"Stable exposure on every cut")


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
	var mask:int=w.port._film.saved.mask
	if legacy:state.voyage.erase("view")
	var radio:Dictionary=bytes_to_var(var_to_bytes(w.channel.snapshot()))
	w.port.restore(state)
	check(w.camera.cull_mask==mask,"Releasing a film restores the player mask before resuming")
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


func change_quality()->void:
	var film:Node=w.port._film
	var orbit:SubViewport=film.orbit
	check(orbit.size==root.size.max(Vector2i(8,8)),"Orbit matches physical window pixels")
	var light:Vector3=Basis.from_euler(orbit._env.sky_rotation)*orbit._sky.get_shader_parameter("sun_vector")
	check(light.is_equal_approx(orbit._sun.global_basis.z),"Sky disc and the spacecraft key light follow the same inertial frame")
	var original:=[film._elapsed,film._call,film.mix.cue,film.orbit,film.orbit.eye.global_transform,lens()]
	var first:=[w.quality,w.particles,w.lighting.env.glow_enabled,root.scaling_3d_scale]
	for tier in [2,0]:
		w.quality=tier
		w.particles=tier+1
		w.lighting.env.glow_enabled=tier>=1
		root.scaling_3d_scale=1. if tier else .75
		w.port.set_quality(tier)
		check(film.quality==tier and film.plume.detail==tier,"Active plume follows graphics")
		var port:Node3D=orbit.halcyon.parts.SightGallery
		var retainer:=port.get_node_or_null("RetainingShoes") as MeshInstance3D
		check(retainer and retainer.visible==(tier>=2),"Observation port fittings follow detail")
		if retainer:
			check(retainer.global_transform.is_equal_approx(orbit.halcyon.view("window")),"Hood remains aligned to the camera mount")
			check(retainer.mesh.get_surface_count()==1 and retainer.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"Batch decorative retaining shoes")
		check(w.camera.environment.glow_enabled==(tier>0 and w.camera.cull_mask!=0) and orbit._env.glow_enabled==(tier>0),"Both flight optics update")
		check(is_equal_approx(orbit.scaling_3d_scale,root.scaling_3d_scale),"Refresh orbital render scale")
		check([film._elapsed,film._call,film.mix.cue,film.orbit,film.orbit.eye.global_transform,lens()]==original,"Apply preserves the shot, clock and cue")
	w.quality=first[0]
	w.particles=first[1]
	w.lighting.env.glow_enabled=first[2]
	root.scaling_3d_scale=first[3]
	w.port.set_quality(w.quality)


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
		if frame in [42*60,44*60,74*60,86*60]:
			check(formation_visible(film.orbit),"Both spacecraft clear of the frame rails at %d s"%(frame/60))
		if frame==86*60:
			check(film.views.mode==Views.GROUND and film._star.is_visible_in_tree(),"Burn visible from the ground")
			await capture("burn")
			cut(Views.CONTROL)
			await capture("control")
			cut(Views.ORBITAL)
			await capture("departure")
		if frame==91*60:
			check(film._insert and w.camera.cull_mask==film.saved.mask,"Prewarm the live settlement before exposure")
		if frame==98*60:
			check(film._insert and film.orbit.drive>0.,"Keep tracking after the director cuts to the settlement")
			cut(Views.DIRECTOR)
			await capture("settlement")
		if frame==104*60:
			check(film.views._key=="colony" and not film.views.settlement.shelter,"A pad without an accessible Hearth keeps its port view")
			check(not film._insert and film.orbit.render_target_update_mode==SubViewport.UPDATE_DISABLED,"Suspend the orbital viewport over the settlement")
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
	w.camera.environment=w.lighting.env.duplicate()
	w.camera.set_cull_mask_value(11,false)
	screen.port=w.port
	root.add_child(screen)
	var pad:=w.port
	var initial:=lens()
	var ambient:float=w.lighting.env.ambient_light_energy
	pad.manifests[1].loading=true
	pad.step(24.)
	check(pad.launch(1)=="" and pad.live_voyage(),"Launch qualification")
	pad.step(8.)
	check(w.camera.environment!=initial.environment and w.camera.environment!=w.lighting.env,"Separate flight exposure")
	check(w.camera.environment.sky==w.lighting.env.sky and w.lighting.env.ambient_light_energy==ambient,"Share the live sky without changing settlement lighting")
	check(pad._film.views.mode==Views.DIRECTOR and not pad._film.views._relay,"Director starts without a second surface render")
	var lift:Transform3D=w.camera.global_transform
	await capture("load")
	cut(Views.GROUND)
	check(w.camera.global_transform!=lift,"Separate tripod on the apron")
	cut(Views.CONTROL)
	check(pad.rigs[3].zone(w.camera.global_position)=="gallery","Inside the installed tracking gallery")
	check(pad._film.views._relay.find_world_3d()==w.camera.get_world_3d(),"Monitor shares the active settlement")
	check(pad._film.views._relay_eye.environment==w.camera.environment,"Relay uses the same surface exposure")
	check(pad._film.views._relay_eye.cull_mask==initial.mask,"Relay respects the player layer mask")
	check(pad._film.views._scope.visible and pad._film.views._scope._channel.text=="IGNITION","Live countdown on the gallery desk")
	await capture("gallery")
	cut(Views.ORBITAL)
	check(pad._film.views._relay.render_target_update_mode==SubViewport.UPDATE_DISABLED,"Suspend unused relay")
	check(not pad._film.views._scope.visible,"Suspend the cabin instrument outside the gallery")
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
	check(pad._film.views._scope._channel.text.contains("OXYGEN"),"Restore the two propellant readings on contact")
	var ports:Transform3D=pad._film.orbit.eye.transform
	cut(Views.ORBITAL)
	check(not pad._film.orbit.eye.transform.is_equal_approx(ports),"Track both ships externally")
	change_quality()
	await capture("capture")
	cut(Views.DIRECTOR)
	check(pad._film.orbit.eye.transform.is_equal_approx(ports),"Return to coupler camera")
	pad.skip()
	pad.skip()
	check(w.events==["tanker_1"] and not pad.live_voyage(),"One credit on skip")
	check(initial==lens(),"Restore player environment, lens and pose")
	w.career.era=8
	w.career.stable=300.
	pad.manifests[1].automatic=true
	for n in [2,3,4]:
		await process_frame
		pad.step(24.)
		check(pad.launch(1)=="","Launch %d"%n)
		if n==3:await mars_transfer()
		else:
			pad.step(42.)
			w.channel.tick(7.,true)
			check(w.camera.cull_mask==0,"Full-screen orbit skips the hidden surface render")
			if n==2:
				if RenderingServer.get_current_rendering_method()!="gl_compatibility":
					var lens_meter:=CameraAttributesPractical.new()
					lens_meter.auto_exposure_enabled=true
					w.camera.attributes=lens_meter
					pad.step(0.)
					check(w.camera.cull_mask==initial.mask,"Keep the live image for an adapting lens")
					w.camera.attributes=null
					w.camera.get_world_3d().camera_attributes=lens_meter
					pad.step(0.)
					check(w.camera.cull_mask==initial.mask,"Respect exposure inherited from the world")
					w.camera.get_world_3d().camera_attributes=null
					pad.step(0.)
				await resume()
				check(w.camera.cull_mask==0 and pad._film.saved.mask==initial.mask,"A mid-orbit restore keeps the original surface layers")
			else:
				await capture("contract")
				var interrupted:SubViewport=pad._film.orbit
				pad._abort()
				check(interrupted.render_target_update_mode==SubViewport.UPDATE_DISABLED,"Retire the aborted stream immediately")
				check(initial==lens() and pad.loaded(1),"Abort restores the camera and leaves the paid cargo")
				check(pad.launch(1)=="","Retry the interrupted flight")
				pad.step(42.)
				w.channel.tick(7.,true)
				await capture("retry")
			var orbit:SubViewport=pad._film.orbit
			check(formation_visible(orbit),"Service flight %d shows both vehicles on approach"%n)
			check(supply_mark(orbit.halcyon.parts.Spine)==(n>3) and supply_mark(orbit.link.parts.FlightPlate)==(n>3),"Only the contract uses the supply markings")
			pad.step(4.)
			if n==2:check(orbit._shot=="alignment","Second flight uses the installed Harrier alignment sight")
			pad.step(31.6)
			check(pad._film._leg=="RELEASE" and pad._film.orbit.drive==0.,"Service flight %d ends with the transfer port clear"%n)
			pad.skip()
		check(initial==lens(),"Return to the player after flight %d"%n)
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
	if not pad.in_flight():
		quit(1)
		return
	pad.step(64.)
	check(not supply_mark(pad._film.orbit.halcyon.parts.Spine),"Contract paint cannot appear on a Mars replay")
	cut(Views.GROUND)
	await resume()
	pad.skip()
	check(pad.snapshot()==before and w.channel.snapshot()==voice and w.events.size()==4,"Replay preserves port, radio and achievements")
	check(initial==lens(),"Restore the original environment after a resumed replay")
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
