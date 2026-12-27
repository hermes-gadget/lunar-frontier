extends SceneTree
## Archived campaign fixtures use the fixed-region test scene. At fixed 60 Hz
## force a render only at designated samples when running on software Vulkan.
var game: Node
var root_app: Node
var out := "user://checks"
var captures := false
var index := 0
var failed := 0
var steps := 0
var selection := PackedStringArray()
var _review_slot:=OS.get_environment("LF_DISPLAY_QUEUE")


func between_frames() -> void:
	if _review_slot!="" and FileAccess.file_exists(_review_slot):
		# The batch replay is idle while one independent player request
		# has the display. Both players keep separate profiles and X servers.
		OS.execute("python3",[ProjectSettings.globalize_path("res://tools/observer.py"),"--between-frames"])


func _initialize() -> void:
	call_deferred("_run")


func tick(n: int) -> void:
	for i in n:
		await process_frame
		steps += 1
		if steps%60==0:between_frames()


func key(code: Key, down: bool) -> void:
	var k := InputEventKey.new()
	k.physical_keycode = code
	k.keycode = code
	k.pressed = down
	Input.parse_input_event(k)
	Input.flush_buffered_events()


func tap(code: Key) -> void:
	key(code,true)
	key(code,false)


func mouse(dx: float, dy: float) -> void:
	var m := InputEventMouseMotion.new()
	m.relative = Vector2(dx,dy)
	m.screen_relative = m.relative
	Input.parse_input_event(m)
	Input.flush_buffered_events()


func face(point: Vector3) -> void:
	var delta: Vector3 = point-game.camera.position
	var yaw := atan2(-delta.x,-delta.z)
	var pitch := atan2(delta.y,Vector2(delta.x,delta.z).length())
	mouse(wrapf(game.actor.yaw-yaw,-PI,PI)/root_app.controls.mouse_gain,
			(game.actor.pitch-pitch)/root_app.controls.mouse_gain)
	await tick(3)


func walk_to(point: Vector3, run := false) -> void:
	await face(point+Vector3.UP*1.62)
	if run: key(KEY_SHIFT,true)
	key(KEY_W,true)
	var start := steps
	while steps-start<650:
		await tick(2)
		var at: Vector3 = game.actor.position
		var distance := Vector2(at.x-point.x,at.z-point.z).length()
		var speed: float = game.actor.velocity.length()
		if distance < .09+speed*speed/12.8: break
	key(KEY_W,false)
	key(KEY_SHIFT,false)
	await tick(53)


func capture(label: String) -> void:
	between_frames()
	index += 1
	if game:
		print("%03d %05d | %s  %v  %s" % [index,steps,label,game.actor.position,game.visor.offer])
	else: print("%03d %05d | %s" % [index,steps,label])
	if not captures or (not selection.is_empty() and label not in selection): return
	RenderingServer.viewport_set_update_mode(root.get_viewport_rid(),RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	var count := 5 if root.use_taa else 1
	for f in count:
		RenderingServer.force_draw(true,1./60.)
	var frame := root.get_texture().get_image()
	RenderingServer.viewport_set_update_mode(root.get_viewport_rid(),RenderingServer.VIEWPORT_UPDATE_DISABLED)
	var path := out.path_join("%03d_%s.png" % [index,label])
	if frame.save_png(path)!=OK:
		fail("Could not write capture")


func fail(reason: String) -> void:
	push_error(reason)
	failed += 1


func boot() -> void:
	var args := OS.get_cmdline_user_args()
	for option in args:
		if option.begins_with("--select="):
			selection = option.trim_prefix("--select=").split(",",false)
		if option.begins_with("--frames="):
			out = option.trim_prefix("--frames=")
			captures = DisplayServer.get_name()!="headless"
			DirAccess.make_dir_recursive_absolute(out)
	if captures:
		RenderingServer.viewport_set_update_mode(root.get_viewport_rid(),RenderingServer.VIEWPORT_UPDATE_DISABLED)
	if change_scene_to_file("res://tests/visual/fixed_region.tscn")!=OK:
		quit(1)
		return
	await tick(3)
	root_app = current_scene
	await tick(25)


func _run() -> void:
	await land_and_unload()
	print("Flight sequence finished. Errors ",failed)
	await root_app.shutdown(int(failed>0))


func land_and_unload() -> void:
	await boot()
	capture("title")
	if root_app.menu.latest!="":
		tap(KEY_DOWN)
	tap(KEY_ENTER)
	await tick(5)
	capture("mode")
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	await tick(3)
	var timeout := Time.get_ticks_msec()+120000
	while root_app.loading and Time.get_ticks_msec()<timeout:
		await tick(2)
	game = root_app.world
	if game==null:
		fail("Flight session did not start")
		quit(1)
		return
	await tick(63)
	capture("cabin")
	tap(KEY_E)
	await tick(74)
	capture("seal")
	await tick(39)
	capture("opening")
	await tick(88)
	capture("earth")
	if game.arrival.hatch < 3.2: fail("Hatch did not open")
	key(KEY_W,true)
	await tick(108)
	capture("threshold")
	await tick(84)
	capture("slope")
	await tick(91)
	capture("ground")
	await tick(78)
	key(KEY_W,false)
	await tick(26)
	capture("arrival")
	if not game.arrival.visited: fail("EVA did not reach lunar surface")
	await walk_to(Vector3(12,0,-10),true)
	await face(Vector3(5.5,2.9,0))
	capture("crane")
	tap(KEY_E)
	await tick(82)
	capture("lift")
	await tick(100)
	capture("turn")
	await during_transfer()
	await tick(111)
	capture("lower")
	await tick(163)
	capture("first")
	if game.arrival.hoist<7.: fail("Crane did not park the first load")
	await walk_to(Vector3(5.875,0,-2.42))
	await face(Vector3(5.63,1.,0))
	capture("hold_a")
	tap(KEY_E)
	await tick(12)
	if game.frames!=10: fail("First hold missed")
	await tick(456)
	await face(Vector3(7.94,1.,0))
	capture("second")
	await walk_to(Vector3(7.92,0,-2.47))
	await face(Vector3(7.94,1.,0))
	await tick(15)
	capture("hold_b")
	tap(KEY_E)
	await tick(19)
	tap(KEY_E)
	await tick(62)
	if game.frames!=18 or not game.arrival.deployed(): fail("Manifest incomplete or awarded twice")
	capture("pack")


func during_transfer() -> void:
	pass
