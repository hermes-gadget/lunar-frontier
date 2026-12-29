extends SceneTree
## External interactive rendering harness. It can send ordinary inputs and
## see the display. It cannot query the player's state or issue game actions.
const CLICKS:={"lmb":MOUSE_BUTTON_LEFT,"rmb":MOUSE_BUTTON_RIGHT,"mmb":MOUSE_BUTTON_MIDDLE,
	"wu":MOUSE_BUTTON_WHEEL_UP,"wd":MOUSE_BUTTON_WHEEL_DOWN}
const PAD:={"pa":JOY_BUTTON_A,"pb":JOY_BUTTON_B,"px":JOY_BUTTON_X,"py":JOY_BUTTON_Y,
	"pup":JOY_BUTTON_DPAD_UP,"pdown":JOY_BUTTON_DPAD_DOWN,"pleft":JOY_BUTTON_DPAD_LEFT,
	"pright":JOY_BUTTON_DPAD_RIGHT,"pmenu":JOY_BUTTON_START,"pview":JOY_BUTTON_BACK,
	"plb":JOY_BUTTON_LEFT_SHOULDER,"prb":JOY_BUTTON_RIGHT_SHOULDER,"pls":JOY_BUTTON_LEFT_STICK,"prs":JOY_BUTTON_RIGHT_STICK}
const AXES:={"lx":JOY_AXIS_LEFT_X,"ly":JOY_AXIS_LEFT_Y,"rx":JOY_AXIS_RIGHT_X,
	"ry":JOY_AXIS_RIGHT_Y,"lt":JOY_AXIS_TRIGGER_LEFT,"rt":JOY_AXIS_TRIGGER_RIGHT}
var folder:=OS.get_environment("LF_PROFILE")
var pointing:=Vector2.ZERO
var controls:={}
var serial:=0
var shots:=0
var steps:=0
var messages:=PackedStringArray()


func _initialize() -> void:
	call_deferred("run")


func pointer_state(event:InputEventMouse) -> void:
	event.global_position=pointing
	event.position=pointing
	event.shift_pressed=controls.has("shift")
	event.ctrl_pressed=controls.has("ctrl")
	event.alt_pressed=controls.has("alt")
	if controls.has("lmb"):event.button_mask|=MOUSE_BUTTON_MASK_LEFT
	if controls.has("rmb"):event.button_mask|=MOUSE_BUTTON_MASK_RIGHT
	if controls.has("mmb"):event.button_mask|=MOUSE_BUTTON_MASK_MIDDLE


func send(input:InputEvent) -> void:
	Input.parse_input_event(input)
	Input.flush_buffered_events()


func press(token:String,value:bool) -> void:
	if token in CLICKS:
		var click:=InputEventMouseButton.new()
		pointer_state(click)
		click.button_index=CLICKS[token]
		if click.button_index<=MOUSE_BUTTON_MIDDLE:
			var mask:=1<<(click.button_index-1)
			if value:click.button_mask|=mask
			else:click.button_mask&=~mask
		click.pressed=value
		send(click)
	elif token in PAD:
		var joy:=InputEventJoypadButton.new()
		joy.device=0
		joy.button_index=PAD[token]
		joy.pressed=value
		send(joy)
	else:
		var code:=OS.find_keycode_from_string(token)
		if code==KEY_NONE:
			messages.append("Unknown key "+token)
			return
		var k:=InputEventKey.new()
		k.physical_keycode=code
		k.keycode=code
		k.pressed=value
		k.shift_pressed=controls.has("shift")
		k.ctrl_pressed=controls.has("ctrl")
		send(k)
	if value:controls[token]=true
	else:controls.erase(token)


func advance(n:int) -> void:
	for i in n:
		await process_frame
		steps+=1


func render_frame() -> void:
	var rid:=root.get_viewport_rid()
	RenderingServer.viewport_set_update_mode(rid,RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	for i in (4 if root.use_taa else 1):
		RenderingServer.force_draw(true,1./60.)
	var frame:=root.get_texture().get_image()
	RenderingServer.viewport_set_update_mode(rid,RenderingServer.VIEWPORT_UPDATE_DISABLED)
	var name:="%05d-%02d.png"%[serial,shots]
	if frame.save_png(folder.path_join(name))==OK:messages.append(name)
	else:messages.append("Capture failed")
	shots+=1


func dispatch(batch:String) -> void:
	messages.clear()
	shots=0
	for atom in batch.split(" ",false):
		var token:=atom.to_lower()
		var id:=token.get_slice(":",0)
		if token.is_valid_int():
			await advance(clampi(int(token),0,36000))
		elif token=="silent":continue
		elif token=="see":
			render_frame()
		elif id in AXES:
			var axis:=InputEventJoypadMotion.new()
			axis.device=0
			axis.axis=AXES[id]
			axis.axis_value=clampf(float(token.get_slice(":",1)),-1.,1.)
			send(axis)
		elif token.begins_with("m:") or token.begins_with("at:"):
			var point:=token.get_slice(":",1).split(",")
			if point.size()!=2:
				messages.append("Use m:dx,dy or at:x,y")
				continue
			var vector:=Vector2(float(point[0]),float(point[1]))
			var motion:=InputEventMouseMotion.new()
			motion.relative=vector-pointing if id=="at" else vector
			pointing+=motion.relative
			pointer_state(motion)
			motion.screen_relative=motion.relative
			send(motion)
		elif token.begins_with("+") or token.begins_with("-"):
			press(token.substr(1),token.begins_with("+"))
		else:
			var count:=1
			if token.contains("*"):
				count=clampi(int(token.get_slice("*",0)),1,200)
				token=token.get_slice("*",1)
			for i in count:
				press(token,true)
				await advance(1)
				press(token,false)
				await advance(2)
	if not batch.ends_with("see") and not batch.ends_with("silent"):
		await advance(2)
		render_frame()
	messages.append("Frame %d   held %s"%[steps,str(controls.keys())])


func respond() -> void:
	var temp:=folder.path_join("reply.tmp")
	var file:=FileAccess.open(temp,FileAccess.WRITE)
	file.store_string("\n".join(messages))
	file.close()
	DirAccess.rename_absolute(temp,folder.path_join("reply"))


func run() -> void:
	if not folder.is_absolute_path():
		quit(2)
		return
	RenderingServer.viewport_set_update_mode(root.get_viewport_rid(),RenderingServer.VIEWPORT_UPDATE_DISABLED)
	if change_scene_to_file("res://scenes/main.tscn")!=OK:
		quit(1)
		return
	await advance(60)
	if not current_scene or not current_scene.has_method("shutdown"):
		messages.append("Main scene failed. See observer.log")
		respond()
		quit(1)
		return
	await dispatch("25")
	respond()
	var path:=folder.path_join("input")
	while is_inside():
		while not FileAccess.file_exists(path):OS.delay_msec(28)
		var command:=FileAccess.get_file_as_string(path).strip_edges()
		# Keep the request visible until the reply is published. A client
		# reconnecting during a long advance must not send it a second time.
		serial+=1
		if command=="exit":
			messages=PackedStringArray(["Closing"])
		else:
			await dispatch(command)
		respond()
		if DirAccess.remove_absolute(path)!=OK:
			push_error("Failed to acknowledge observer input")
			quit(2)
			return
		if command=="exit":
			await current_scene.shutdown()
			return


func is_inside() -> bool:
	return current_scene!=null and current_scene.is_inside_tree()
