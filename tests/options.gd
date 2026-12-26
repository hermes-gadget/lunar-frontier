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


func _run() -> void:
	if "--scratch-options" not in OS.get_cmdline_user_args() or "lf-option-test-" not in OS.get_user_data_dir():
		printerr("Use a scratch LF_CACHE in a directory beginning with lf-option-test-")
		quit(2)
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
	print(checked," preference and binding checks, ",failed," failed")
	audio.mute_field()
	quit(int(failed>0))
