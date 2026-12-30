extends "res://tests/frontier/render_survey.gd"
## Opt-in only, through tools/replay.sh with fresh LF_PROFILE, LF_CACHE and
## LF_FRAMES. --route=surface compares one frozen inspection pose then visits
## the edge. --route=launch follows a paid tanker with the actual film camera.

func exercise() -> void:
	var args := OS.get_cmdline_user_args()
	if not verify(OS.get_environment("LF_PROFILE").begins_with("/tmp/lf-") and
			OS.get_environment("LF_CACHE").begins_with("/tmp/lf-") and
			("--route=surface" in args or "--route=launch" in args),"Isolated survey and explicit route"):
		quit(2)
		return
	for arg in args:
		if arg.begins_with("--measure=") or arg.begins_with("--profile-route=") or (
				arg.begins_with("--route=") and arg not in ["--route=surface","--route=launch"]):
			printerr("Range survey accepts surface or launch only, without profiling")
			quit(2)
			return
	await super.exercise()


func cold():
	await super.cold()
	shell.options.data.autosave=0
	warm=mini(warm,4)


func finish():
	if is_instance_valid(shell):
		verify(shell.archive.list_slots().is_empty(),"No campaign archive written")
		if is_instance_valid(shell.world):
			var suit=shell.world.survival
			verify(not suit.converted or suit.protected_home,"No migration checkpoint on shutdown")
	super.finish()


func _aim_range(eye:Vector3, azimuth:float, pitch:float) -> void:
	var a:=deg_to_rad(azimuth)
	var camera:Camera3D=w.camera
	camera.global_position=eye
	camera.look_at(eye+Vector3(sin(a),tan(deg_to_rad(pitch)),-cos(a))*100.)
	camera.fov=24.
	camera.reset_physics_interpolation()
	w.geo.follow(w.actor.position,eye)
	_settle_tiles()


func _surface() -> void:
	var ranges:=w.geo.get_node_or_null("PolarRanges") as Node3D
	if not verify(ranges!=null and ranges.get_child_count()==4,"Loaded all four polar strips"):return
	w.set_physics_process(false)
	w.visor.hide()
	w.hands.hide()
	w.lower.hide()
	w.lamp.hide()
	var instant:float=w.elapsed
	var origin:Vector3=w.actor.position
	if _selected("bench") or _selected("range"):
		_aim_range(Vector3(0,700,0),60.,-2.5)
		var pose:Transform3D=w.camera.global_transform
		var sun:Vector3=w.lighting.direction
		ranges.hide()
		await _take("bench")
		ranges.show()
		await _take("range")
		verify(w.camera.global_transform==pose and w.lighting.direction==sun,"Same high pose and sun")
	if _selected("edge"):
		# Inspect the solar limb without advancing the production clock.
		w.lighting.set_phase(.645833)
		w.geo.illuminate(w.lighting.direction)
		_aim_range(Vector3(6840,117.822,7600),235.,4.)
		await _take("edge")
	verify(w.elapsed==instant and w.actor.position==origin and root.get_camera_3d()==w.camera,
			"Fixed expedition clock and player, active inspection camera")


func _launch(stage:RefCounted) -> void:
	if not verify(stage.prepare(w),"Paid tanker ignition"):return
	# Flight switches to the orbital viewport at 34 s. Soft contact at 54 s
	# remains on the approach lens until the latch cut at 54.32 s.
	for cue in [[36.,"limb"],[54.,"dock"]]:
		if not _selected(cue[1]):continue
		await wait(maxi(1,roundi((float(cue[0])-w.port._film._elapsed)*60.)))
		var film=w.port._film
		if not verify(w.port.live_voyage() and film._insert and film.views.mode==0 and
				absf(film._elapsed-float(cue[0]))<.1,"Live orbital insert"):break
		await _take(cue[1])
		if cue[1]=="dock":verify(film.orbit.link.contact,"Soft capture")
	stage.release()
