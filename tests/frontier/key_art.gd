extends "res://tests/frontier/settler.gd"
## Photograph an ordinary player-built campaign. The named camera positions
## are in metres relative to sites in that save. No changes are written back.

func capture(_label:String):
	pass

func park(p:Vector3,heading:float)->void:
	# Stage Kestrel in the service lane for the cover only. Let all six
	# wheel contacts settle on the actual terrain before locking the frame.
	p.y=w.geo.floor_at(p+Vector3.UP*6.)+.25
	w.process_mode=Node.PROCESS_MODE_INHERIT
	# The live player controls where high resolution ground collision is
	# streamed. Keep the photographer nearby before setting the brake.
	var witness:=p+Vector3(2.,0,7.)
	w.actor.position=surface(witness)+Vector3.UP*.3
	w.actor.velocity=Vector3.ZERO
	w.geo.follow(w.actor.position,p)
	await wait(100)
	w.freight.rover.recover(Transform3D(Basis(Vector3.UP,deg_to_rad(heading)),p))
	await wait(285)
	w.process_mode=Node.PROCESS_MODE_DISABLED
	for part in [w.hands,w.lower,w.visor,w.lamp]:part.hide()
	print("PARKED ",w.freight.rover.position,"   ",w.freight.rover.grounded_wheels)
	verify(w.freight.rover.grounded_wheels==6,"All tyres on the surface")

func plate(name:String,centre:Vector3,angle:Vector3,aim:Vector3,lens:float,phase:float)->void:
	var eye:=centre+angle
	var target:=centre+aim
	w.elapsed=phase*w.SunCycle
	w._update_sun()
	w.camera.position=eye
	w.camera.look_at(target)
	w.camera.fov=lens
	w.geo.follow(centre,eye)
	w.net_view.refresh(eye)
	for frame in 520:
		w.geo._surface._drain()
		if w.geo._surface._tasks.is_empty():break
		await process_frame
	RenderingServer.render_loop_enabled=true
	for frame in (4 if w.quality>=2 else 2):await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var file:=frames.path_join(name+".png")
	verify(image.save_png(file)==OK,"Save "+name)
	print("PLATE ",name,"   ",image.get_size(),"   ",eye,"   ",target,"   ",phase,"   ",w.lighting.direction)
	RenderingServer.render_loop_enabled=false

func exercise()->void:
	if not images or not frames.is_absolute_path():
		printerr("Provide a graphical session and an absolute LF_FRAMES path")
		quit(2)
		return
	RenderingServer.render_loop_enabled=false
	DirAccess.make_dir_recursive_absolute(frames)
	if not await join_campaign():finish();return
	await wait(45)
	for part in [w.hands,w.lower,w.visor,w.lamp]:part.hide()
	w.process_mode=Node.PROCESS_MODE_DISABLED
	var pad_id:int=w.works.nearest("pad",w.actor.position)
	if not verify(pad_id>0 and w.port.loaded(pad_id),"Use the filled ground_crew checkpoint"):finish();return
	var pad:Vector3=w.works.sites[pad_id].pos
	var shelter:Vector3=w.works.sites[home].pos
	await park(pad+Vector3(13,0,17),156.)
	await plate("flight",pad,Vector3(19,2.7,33),Vector3(-7,6.7,0),42.,.93)
	await park(shelter+Vector3(8,0,12),142.)
	await plate("arrival",shelter,Vector3(10,1.25,27),Vector3(-2.,3,0),38.,.85)
	finish()
