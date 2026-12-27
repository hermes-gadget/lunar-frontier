extends "res://tests/frontier/crew_lift.gd"
## Selected frames of real crew service from the rotated pressure-lift test.
## The camera observes from the passenger side and both actual landings.
var high := "--quality=high" in OS.get_cmdline_user_args()


func observe(label:String,eye:Vector3,focus:Vector3):
	if shots.has(label): return
	if high and label not in ["01-call","04-travel","06-upper"]:return
	w.hab_view.sync()
	camera.position=world(SHAFT+eye)
	camera.look_at(world(SHAFT+focus))
	RenderingServer.render_loop_enabled=true
	for i in 2:await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	check(image.save_png(frames.path_join(label+".png"))==OK,"Capture "+label)
	shots[label]=true
	RenderingServer.render_loop_enabled=false


func start():
	if not images:
		w.actor.free()
		w.crew.free()
		w.free()
		quit()
		return
	DirAccess.make_dir_recursive_absolute(frames)
	RenderingServer.render_loop_enabled=false
	tower()
	var ambient:=WorldEnvironment.new()
	var env:=Environment.new()
	ambient.environment=env
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("0b0f16")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("acbccf")
	env.ambient_light_energy=.19
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	w.add_child(ambient)
	w.hab_view=View.new()
	w.add_child(w.hab_view)
	w.hab_view.setup(h)
	camera=Camera3D.new()
	w.add_child(camera)
	camera.fov=69.
	camera.current=true
	camera.near=.045
	await observe("01-call",Vector3(0.,5.59,5.4),Vector3(0.,5.56,2.2))
	await observe("02-lower",Vector3(.14,1.59,-4.73),Vector3(0.,1.51,-2.))
	await observe("03-button",Vector3(0.,1.59,0.),Vector3(1.39,1.39,0.))
	for t in 1370:
		tick()
		for model in crew.models:model.player.advance(.1)
		var u:Dictionary=h.state[3]
		if u.driver<1:continue
		var person:Dictionary=crew.staff[u.driver-1]
		var at:=h.turn(person.pos-home,-quarter)-SHAFT
		if u.aboard and u.lift>1.4 and u.lift<2.7:
			var sample:=Vector3(.74,1.58+u.lift,-1.34)
			await observe("04-travel" if u.open else "07-down",sample,at+Vector3.UP*1.23)
			if not interrupted and not high:
				interrupted=true
				h.state[1].charge=0.
				h.tick(.2,{},[w.actor.position]+crew.positions())
				crew.step(.2)
				await observe("05-outage",sample,at+Vector3.UP*1.23)
		if u.lift==4. and at.z>.7 and h.accessible(3,6):
			await observe("06-upper",Vector3(0.,5.59,5.08),Vector3(0.,5.27,1.12))
		if shots.size()==(3 if high else 7):break
	check(shots.size()==(3 if high else 7),"Every expected stage "+str(shots.keys()))
	w.queue_free()
	await process_frame
	print("Lift review  ",shots.keys(),"  ",failed," failures")
	quit(int(failed>0))
