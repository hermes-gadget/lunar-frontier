extends SceneTree
## This test writes a file. Always supply --scratch-options and an isolated
## LF_CACHE to keep the player's profile out of the test.
const Options := preload("res://scripts/core/options.gd")
const Inputs := preload("res://scripts/input/bindings.gd")
const Sound := preload("res://scripts/audio/mix.gd")
var failed := 0
var checked := 0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, why: String) -> void:
	checked += 1
	if not ok:
		push_error(why)
		failed += 1


func _store(record:Dictionary) -> void:
	var file:=FileAccess.open(Options.STORE,FileAccess.WRITE)
	file.store_string(JSON.stringify(record))
	file.close()


func _conflicts() -> void:
	var damaged:={
		"keys":{"pause":KEY_B,"north":KEY_F5,"south":KEY_ESCAPE,"west":-4,"use":KEY_SPACE},
		"pad":{"pause":JOY_BUTTON_B,"north":JOY_BUTTON_A,"slow":JOY_BUTTON_X,"use":-1,
			"jump":JOY_BUTTON_START,"build":JOY_BUTTON_GUIDE,"survey":JOY_BUTTON_DPAD_UP,
			"camera":JOY_BUTTON_DPAD_UP,"left":2.5,"action":JOY_BUTTON_BACK},
		"window":-9,"screen":100,"resolution":200,"deadzone":-1,"rumble":120,
		"caption_size":900,"horizon":180,"contrast":"no"}
	_store(damaged)
	var loaded:=Options.new()
	loaded.load_player()
	var controls:=Inputs.new()
	loaded.apply_input(controls)
	expect(controls.buttons.pause==JOY_BUTTON_START and controls.keys.pause==KEY_ESCAPE,"Always preserve Pause")
	expect(controls.buttons.use==JOY_BUTTON_X and controls.buttons.jump==JOY_BUTTON_A,"Reject missing and reserved controller buttons")
	expect(controls.keys.jump==KEY_E and controls.keys.use==KEY_SPACE,"Repair a sparse keyboard swap")
	expect(controls.keys.north==KEY_W and controls.keys.south==KEY_S and controls.keys.west==KEY_A,"Reject save controls and scroll directions")
	expect(controls.buttons.survey==JOY_BUTTON_DPAD_UP and controls.buttons.map==JOY_BUTTON_RIGHT_SHOULDER,"Repair a sparse gamepad swap")
	for code in [KEY_UNKNOWN,KEY_F12,KEY_MASK_CTRL,1,0x110000]:
		expect(not Inputs.assignable("use",code,false),"Refuse unsupported key "+str(code))
	for code in [KEY_SHIFT,KEY_KP_0,KEY_KP_ENTER,KEY_BACKSLASH,KEY_COMMA,KEY_SECTION]:
		expect(Inputs.assignable("use",code,false),"Permit physical key "+str(code))
	for op:String in Inputs.ACTIONS:
		if Inputs.ACTIONS[op][2]<0:
			expect(controls.buttons[op]==-1,"Retain analogue "+op)
		else:
			expect(controls.buttons.values().count(controls.buttons[op])==1,"No duplicated button "+op)
		expect(controls.keys.values().count(controls.keys[op])==1,"No duplicated key "+op)
	expect(loaded.data.window==0 and loaded.data.screen<loaded.monitor_count,"Bound monitor and window mode")
	expect(loaded.data.deadzone==4 and loaded.data.rumble==100,"Bound controller settings")
	expect(loaded.data.caption_size==145 and loaded.data.horizon==90 and not loaded.data.contrast,"Bound accessibility preferences")
	expect(loaded.write(),"Persist repaired controls")
	var roundtrip:=Options.new()
	roundtrip.load_player()
	var actual:=Inputs.new()
	roundtrip.apply_input(actual)
	expect(actual.buttons==controls.buttons and actual.keys==controls.keys,"Repair is stable across restart")


func _safe() -> void:
	_store({"window":2,"screen":4,"resolution":13,"preset":3,"cap":9,"scale":150,
		"shadow":4,"ui_scale":120,"deadzone":31,"pad":{"use":JOY_BUTTON_Y,"build":JOY_BUTTON_X}})
	var prior:=FileAccess.get_file_as_bytes(Options.STORE)
	var loaded:=Options.new()
	loaded.load_player()
	expect(loaded.safe and loaded.data.window==0 and loaded.data.resolution<=2,"Safe window and size")
	expect(loaded.data.preset==0 and loaded.data.shadow==1 and loaded.data.scale==75,"Safe video takes priority over quality overrides")
	expect(loaded.data.deadzone==31 and loaded.data.ui_scale==120,"Keep personal input and legibility preferences")
	loaded.adjust("exposure",1)
	expect(loaded.write() and FileAccess.get_file_as_bytes(Options.STORE)==prior,"Temporary session cannot rewrite the normal profile")


func _run() -> void:
	if "--scratch-options" not in OS.get_cmdline_user_args() or "lf-option-test-" not in OS.get_user_data_dir():
		printerr("Use a scratch LF_CACHE in a directory beginning with lf-option-test-")
		quit(2)
		return
	if "--safe-video" in OS.get_cmdline_user_args():
		_safe()
		print(checked," safe launch checks, ",failed," failed")
		quit(int(failed>0))
		return
	var options := Options.new()
	var input := Inputs.new()
	var audio := Sound.new()
	root.add_child(audio)
	options.load_player()
	options.apply_input(input)
	for i in 4:
		options.set_preset(i)
		options.render(root)
		expect(options.data.antialias==[1,2,3,3][i],"temporal mode")
		expect(options.data.debris==i,"stone density")
		for k in options.QUALITY_KEYS+options.DISPLAY_KEYS+options.AUDIO_KEYS+options.PLAY_KEYS+options.ACCESS_KEYS:
			expect(not options.formatted(k).is_empty(),"Format "+k)
	var renderer:=options.renderer
	options.native=false
	options.renderer="gl_compatibility"
	for i in 4:
		options.set_preset(i)
		expect(options.antialias()==[0,4,4,4][i],"GL preset has an effective mode")
		expect(options.data.antialias==[1,2,3,3][i],"Preserve Forward+ preference")
		expect(not options.allows("deband"),"Unsupported controls disabled")
	for step in [5,6,0,4]:
		options.adjust("antialias",1)
		expect(options.antialias()==step,"Step between usable GL modes")
	options.renderer="mobile"
	options.set_preset(3)
	expect(options.antialias()==2,"SMAA in place of unavailable temporal sampling")
	options.renderer=renderer
	options.set_preset(1)
	options.native=true
	options.adjust("sharpen",1)
	expect(options.data.preset==4 and options.data.sharpen==55,"Sharpening counts as custom graphics")
	options.set_preset(3)
	expect(options.data.sharpen==50,"Preset resets custom sharpening")
	options.adjust("relief",-1)
	expect(options.data.preset==4 and options.data.relief==2,"custom graphics")
	options.adjust("motion",3)
	options.adjust("Master",-2)
	options.apply_mix(audio)
	expect(is_equal_approx(audio.levels.Master,.76),"volume")
	options.adjust("resolution",-1)
	options.test_display(root)
	expect(options.trial_remaining==15.,"trial duration")
	options.revert_display(root)
	expect(options.data.resolution==options.previous.resolution,"display rollback")
	input.rebind("survey",KEY_B,false)
	input.rebind("use",JOY_BUTTON_A,true)
	options.remaps = input.keys
	options.pad = input.buttons
	expect(input.keys.build==KEY_G and input.buttons.jump==JOY_BUTTON_X,"swap duplicate binds")
	expect(options.write(),"write")
	expect(not options.changed(),"mark")
	var loaded := Options.new()
	loaded.load_player()
	loaded.apply_input(input)
	expect(loaded.data.preset==4 and loaded.data.motion==95,"restore custom preset")
	expect(input.keys.build==KEY_G and input.buttons.jump==JOY_BUTTON_X,"bindings")
	input.reset()
	var press := InputEventJoypadButton.new()
	press.pressed = true
	press.button_index = JOY_BUTTON_X
	press.device = 0
	Input.parse_input_event(press)
	Input.flush_buffered_events()
	input.observe(press,true)
	expect(input.hint("use")=="X" and input.held("use"),"gamepad interaction")
	_conflicts()
	print(checked," preference and binding checks, ",failed," failed")
	audio.mute_field()
	quit(int(failed>0))
