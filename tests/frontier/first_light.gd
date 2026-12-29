extends SceneTree
## Cold start through the same key/controller path as the player. No fixture
## buildings, saves, grants or teleportation. Use a fresh disposable profile.
var shell:Node
var images:=false
var frames:=""
var checks:=0
var failures:=0
var recording:=false
var start_time:=0

func _initialize():
	images=DisplayServer.get_name()!="headless"
	frames=OS.get_environment("LF_FRAMES")
	start_time=Time.get_ticks_msec()
	exercise.call_deferred()

func verify(value:bool,what:String)->bool:
	checks+=1
	if not value:
		failures+=1
		printerr("FAIL ",what)
	return value

func wait(n:int=1):
	for i in n:await physics_frame

func event(e:InputEvent):
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func key(code:Key,pressed:bool)->void:
	var ev:=InputEventKey.new()
	ev.physical_keycode=code
	ev.keycode=code
	ev.pressed=pressed
	event(ev)

func tap(code:Key):
	key(code,true)
	await wait()
	key(code,false)
	await wait()

func pad(code:JoyButton):
	var ev:=InputEventJoypadButton.new()
	ev.button_index=code
	ev.pressed=true
	event(ev)
	await wait()
	var up:=InputEventJoypadButton.new()
	up.button_index=code
	up.pressed=false
	event(up)
	await wait()

func capture(label:String):
	print("CHECKPOINT ",label,"   ",(Time.get_ticks_msec()-start_time)/1000.0)
	if not images or frames=="":return
	DirAccess.make_dir_recursive_absolute(frames)
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	verify(image.save_png(frames.path_join(label+".png"))==OK,"Save review image")
	if has_method("_measure_dump"):call("_measure_dump",label)

func cold():
	var profile:=OS.get_environment("LF_PROFILE")
	if not profile.begins_with("/tmp/lf-"):
		printerr("Use an isolated LF_PROFILE under /tmp/lf-")
		quit(2)
		return
	shell=load("res://scenes/main.tscn").instantiate()
	root.add_child(shell)
	current_scene=shell
	await wait(3)
	verify(shell.menu.page=="title","Title")
	await capture("00-title")

func settle():
	# Asset staging runs on worker threads. With the render loop disabled
	# an arbitrary number of fixed frames can pass before a single upload.
	var deadline:=Time.get_ticks_msec()+180000
	while shell.loading and Time.get_ticks_msec()<deadline:
		if not images or not RenderingServer.render_loop_enabled:OS.delay_msec(4)
		await process_frame
	await wait(3)
	if shell.loading:printerr("Still loading ",shell.menu.load_label,"   ",shell.menu.progress)
	return verify(shell.world!=null and not shell.loading and shell.world.live,"Live session")

func fresh(mode:=0,district:=0):
	await tap(KEY_ENTER)
	verify(shell.menu.page=="new","New expedition")
	if mode>0:await tap(KEY_RIGHT)
	await tap(KEY_ENTER)
	if mode==2:
		await tap(KEY_UP)
		await tap(KEY_ENTER)
		await tap(KEY_DOWN)
	await tap(KEY_ENTER)
	verify(shell.menu.page=="district","Landing districts")
	for i in district:await tap(KEY_DOWN)
	await tap(KEY_ENTER)
	await capture("01-site")
	await tap(KEY_ENTER)
	if not await settle():return false
	await capture("02-descent")
	await tap(KEY_E)
	await wait(20 if not images else 5)
	verify(shell.world.district==district,"Chosen district")
	verify(shell.world.sandbox==(mode>0) and shell.world.unlimited==(mode==2),"Chosen mode")
	return true

func finish():
	print("Frontier integration   ",checks," checks   ",failures," failures")
	if is_instance_valid(shell):shell.shutdown(1 if failures else 0)
	else:quit(2)

func exercise():
	await cold()
	if not await fresh():
		finish()
		return
	var w:Node=shell.world
	await capture("03-first-breath")
	verify(w.works.sites.is_empty() and w.net.machines.is_empty(),"No inherited equipment")
	verify(not w.actor.comfortable and w.pilot.reserve<900.,"Unassisted EVA")
	await tap(KEY_G)
	verify(w.returns.size()==3,"Three scanner results")
	await capture("04-scan")
	await tap(KEY_M)
	verify(w.map.visible,"Map")
	await capture("05-chart")
	await tap(KEY_ESCAPE)
	await tap(KEY_C)
	verify(w.book.visible and w.book.page=="craft","Fabricator")
	await capture("06-fabricator")
	await tap(KEY_ESCAPE)
	await tap(KEY_B)
	await wait(9)
	if not verify(w.book.current().id=="oxy_station","Oxygen station is the suggested project"):finish();return
	await tap(KEY_DOWN)
	await capture("07-architecture")
	verify(w.book.current().id=="hearth","First home selected")
	await tap(KEY_ENTER)
	verify(w.work.kind=="hearth","Selection projects into world")
	await capture("08-hologram")
	await tap(KEY_ESCAPE)
	await pad(JOY_BUTTON_BACK)
	verify(w.book.page=="desk","Gamepad desk")
	await capture("09-desk")
	await pad(JOY_BUTTON_B)
	await tap(KEY_I)
	await capture("10-pack")
	await tap(KEY_ESCAPE)
	await tap(KEY_F5)
	verify(shell.archive.read("quick").get("state",{}).get("seed")==w.world_seed,"Quick save")
	var original:int=w.world_seed
	await tap(KEY_F9)
	await tap(KEY_F9)
	if await settle():
		verify(shell.world.world_seed==original,"World seed roundtrip")
		verify(shell.world!=w,"Replaced session")
		await capture("11-restored")
	finish()
