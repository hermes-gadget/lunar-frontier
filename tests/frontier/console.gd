extends SceneTree
## A screen-only playtest on machines without a usable hardware renderer.
## No state queries, teleports, inventory grants or time skips. Each command
## is translated into ordinary events. Capture a rendered frame after each
## input sequence. Physical time is fixed at 60 steps per simulation second.
const BUTTONS:={"LMB":MOUSE_BUTTON_LEFT,"RMB":MOUSE_BUTTON_RIGHT,"MMB":MOUSE_BUTTON_MIDDLE,
	"MWUP":MOUSE_BUTTON_WHEEL_UP,"MWDOWN":MOUSE_BUTTON_WHEEL_DOWN}
const PAD:={"PA":JOY_BUTTON_A,"PB":JOY_BUTTON_B,"PX":JOY_BUTTON_X,"PY":JOY_BUTTON_Y,
	"PLB":JOY_BUTTON_LEFT_SHOULDER,"PRB":JOY_BUTTON_RIGHT_SHOULDER,"PVIEW":JOY_BUTTON_BACK,
	"PMENU":JOY_BUTTON_START,"PUP":JOY_BUTTON_DPAD_UP,"PDOWN":JOY_BUTTON_DPAD_DOWN,
	"PLEFT":JOY_BUTTON_DPAD_LEFT,"PRIGHT":JOY_BUTTON_DPAD_RIGHT}
var out_dir:=""
var serial:=0
var cursor:=Vector2.ZERO
var history:=PackedStringArray()

func _initialize()->void:
	out_dir=OS.get_environment("LF_FRAMES")
	if out_dir.is_empty() or not OS.get_environment("LF_PROFILE").begins_with("/tmp/lf-"):
		printerr("Use a fresh LF_PROFILE in /tmp/lf-* and an empty LF_FRAMES directory.")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	set_auto_accept_quit(false)
	start.call_deferred()

func send(e:InputEvent)->void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func button(label:String,down:bool)->void:
	if label in BUTTONS:
		var mouse:=InputEventMouseButton.new()
		mouse.button_index=BUTTONS[label]
		mouse.position=cursor
		mouse.global_position=cursor
		mouse.pressed=down
		send(mouse)
	elif label in PAD:
		var pad:=InputEventJoypadButton.new()
		pad.button_index=PAD[label]
		pad.pressed=down
		pad.pressure=1. if down else 0.
		send(pad)
	else:
		var code:=OS.find_keycode_from_string(label)
		if code==KEY_NONE:
			printerr("Unknown control ",label)
			return
		var key:=InputEventKey.new()
		key.physical_keycode=code
		key.keycode=code
		key.pressed=down
		if label.length()==1:key.unicode=label.to_lower().unicode_at(0)
		send(key)

func motion(arg:String,absolute:bool)->void:
	var v:=arg.split(",")
	if v.size()!=2:return
	var point:=Vector2(v[0].to_float(),v[1].to_float())
	var e:=InputEventMouseMotion.new()
	e.relative=point-cursor if absolute else point
	e.screen_relative=e.relative
	if absolute:cursor=point
	e.position=cursor
	e.global_position=cursor
	send(e)

func frame(label:String)->void:
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	var surface:=root.get_texture().get_image()
	var path:=out_dir.path_join(label+".png")
	if surface.save_png(path)!=OK:printerr("Can't save ",path)
	RenderingServer.render_loop_enabled=false
	print("FRAME  ",label,"  ",surface.get_size())

func start()->void:
	var game:Node=load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	for i in 3:await process_frame
	while true:
		await frame("%04d"%serial)
		var cmd:=OS.read_string_from_stdin().strip_edges()
		if cmd=="" or cmd=="quit":
			root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
			return
		history.append(cmd)
		var record:=FileAccess.open(out_dir.path_join("inputs.txt"),FileAccess.WRITE)
		record.store_string("\n".join(history)+"\n")
		record.close()
		serial+=1
		for arg in cmd.to_upper().split(" ",false):
			if arg.begins_with("@"):motion(arg.substr(1),true)
			elif arg.begins_with("~"):motion(arg.substr(1),false)
			elif arg.begins_with("+"):button(arg.substr(1),true)
			elif arg.begins_with("-"):button(arg.substr(1),false)
			elif arg.begins_with("#"):
				for i in clampi(arg.substr(1).to_int(),0,72000):await physics_frame
			elif arg.begins_with("="):
				# Resource imports and loading transitions require drawn frames.
				RenderingServer.render_loop_enabled=true
				for i in clampi(arg.substr(1).to_int(),0,180):await process_frame
				RenderingServer.render_loop_enabled=false
			else:
				button(arg,true)
				await physics_frame
				button(arg,false)
				await physics_frame
		await physics_frame
