extends "res://tests/frontier/roadheader.gd"
## Compare the cutting face at two distances using a real, powered job.
## Capture on Low or use -- --quality=high for forward+.

func shot(label:String,eye:Vector3,target:Vector3,angle:float)->void:
	w.camera.position=eye
	w.camera.look_at(target)
	w.camera.fov=angle
	w.geo.follow(face,eye)
	w.net_view.refresh(eye)
	for frame in 500:
		w.geo._surface._drain()
		if w.geo._surface._tasks.is_empty():break
		await process_frame
	RenderingServer.render_loop_enabled=true
	for frame in 3:await RenderingServer.frame_post_draw
	var file:=OS.get_environment("LF_FRAMES").path_join(label+".png")
	var image:=root.get_texture().get_image()
	check(image.save_png(file)==OK,"save "+label)
	print(label,"   ",image.get_size(),"   ",file)
	RenderingServer.render_loop_enabled=false

func _run()->void:
	if DisplayServer.get_name()=="headless" or not OS.get_environment("LF_FRAMES").is_absolute_path():
		printerr("Mole view needs a display and an absolute LF_FRAMES directory")
		quit(2)
		return
	RenderingServer.render_loop_enabled=false
	controls.configure()
	root.add_child(mix)
	mix.library.clear()
	_world()
	if _operator() and _interrupt():
		w.net.machines[power].enabled=true
		w.net.step(.5)
		# A separate lighting comparison can be made at any solar longitude.
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--phase="):
				w.elapsed=float(arg.get_slice("=",1))*w.SunCycle
				w._update_sun()
		var m:Dictionary=w.net.machines[skid]
		check(m.running,"live cutter")
		var rig=w.net_view.stations[skid].rig
		for frame in 90:rig.sample(m,1./60.)
		for part in [w.hands,w.lower,w.visor]:part.hide()
		var p:Vector3=m.pos
		await shot("tether",p+Vector3(12.5,5.3,-13.5),p+Vector3(0.,.7,-7.2),46.)
		await shot("drum",p+Vector3(6.5,1.25,-15.),p+Vector3(0.,.42,-11.1),44.)
	w.free()
	mix.stand_down()
	mix.queue_free()
	await process_frame
	print("Mole   ",checks," checks   ",failures," failures")
	quit(int(failures>0))
