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


func _graphics() -> void:
	for tier in 4:
		# Partial presets from versions without cabin optics must never
		# silently turn expensive features on for a saved Low profile.
		_store({"preset":tier,"exposure":90,"mouse":120})
		var legacy:=Options.new()
		legacy.load_player()
		expect(legacy.data.cabin_reflections==(tier>=2) and legacy.data.adaptation,"Migrate cabin optics")
		expect(legacy.data.afterlight,"Expose luminous cave minerals across the presets")
		expect(not legacy.data.frame_gen and legacy.data.dlss==0 and legacy.data.sun_trace==0,"Opt in to advanced hardware")
		expect(legacy.data.detail==tier and legacy.data.mouse==120 and legacy.data.exposure==90,"Keep saved overrides")
	_store({"preset":4,"detail":1,"adaptation":false,"afterlight":false,"shadow":0,"contact":true})
	var custom:=Options.new()
	custom.load_player()
	custom.native=true
	custom.renderer="forward_plus"
	expect(custom.data.preset==4 and not custom.data.adaptation and not custom.data.cabin_reflections,"Inherit absent Custom keys from detail")
	expect(not custom.data.afterlight,"Retain torchlight-only exploration")
	expect(not custom.allows("contact") and custom.data.contact,"Disabling the Sun preserves the contact preference")
	custom.adjust("shadow",1)
	expect(custom.allows("contact"),"Restore contact adjustment with sunlight")
	custom.set_preset(1)
	expect(custom.upscaler()==1 and custom.allows("sharpen"),"Spatial FSR below native")
	custom.data.scale=100
	expect(custom.upscaler()==0 and custom.formatted("upscale")=="Native","No FSR 1 at native")
	custom.adjust("upscale",1)
	expect(custom.upscaler()==2 and not custom.allows("antialias") and custom.allows("sharpen"),"Native FSR 2 owns AA")
	custom.data.scale=110
	expect(not custom.allows("upscale") and custom.upscaler()==0 and custom.allows("antialias"),"Supersampling")
	custom.data.scale=100
	custom.adjust("upscale",-1)
	expect(custom.upscaler()==0,"Return to native AA")
	custom.data.upscale=2
	custom.native=false
	custom.renderer="gl_compatibility"
	expect(custom.allows("ao") and not custom.allows("reflection") and custom.allows("cabin_reflections"),"Compatibility lighting")
	expect(custom.upscaler()==0 and custom.allows("antialias") and not custom.allows("sharpen") and custom.data.upscale==2,"OpenGL keeps the saved filter")
	custom.renderer="mobile"
	expect(custom.allows("deband") and not custom.allows("ao") and not custom.allows("contact"),"Mobile fallback")
	_store({"preset":4,"dlss":1,"frame_gen":2,"sun_trace":2,"scale":90,"upscale":1})
	custom.load_player()
	custom.native=true
	custom.renderer="forward_plus"
	# No fake driver calls. Exercise only the settings resolver. A
	# provider's internal enum is deliberately different from the
	# persisted quality choice and from every stock upscaler index.
	custom.device.dlss_mode=-1
	custom.device.frames=false
	custom.device.motion=false
	custom.device.rays=false
	expect(custom.data.dlss==1 and custom.data.frame_gen and custom.data.sun_trace==2,"Keep unavailable settings")
	expect(custom.upscaler()==1 and is_equal_approx(custom.render_scale(),.9),"Resume saved FSR filter")
	expect(not custom.allows("frame_gen") and not custom.allows("dlss") and not custom.allows("sun_trace"),"No unsupported controls")
	expect(not custom.device.DRIVER_FRAMES_VALIDATED and not custom.device.MOTION_VALIDATED,"No automatic interpolation in this release")
	# Simulate the provider after detection for coexistence and fallback tests.
	custom.device.dlss_mode=17
	custom.device.rays=true
	expect(custom.upscaler()==17 and not custom.allows("frame_gen"),"DLSS alone cannot interpolate")
	expect(custom.allows("sun_trace") and not custom.allows("scale") and not custom.allows("sharpen"),"Manual scaling yields to DLSS")
	custom.device.frames=true
	for percent in [67,58,50,100]:
		expect(roundi(custom.render_scale()*100.)==percent and custom.allows("frame_gen"),"DLSS presets and Reflex dependency")
		expect(not custom.allows("upscale") and not custom.allows("antialias"),"One temporal pass")
		custom.adjust("dlss",1)
	expect(custom.upscaler()==1 and not custom.allows("frame_gen") and custom.data.frame_gen==2,"Restore saved choices after DLAA")
	custom.device.motion=true
	expect(custom.generator()==0,"A saved DLSS selection cannot activate another generator")
	custom.adjust("frame_gen",1)
	expect(custom.generator()==1 and custom.formatted("frame_gen")=="Motion 2×","Independent Forward+ interpolation")
	custom.adjust("dlss",1)
	expect(custom.generator()==0 and custom.data.frame_gen==1,"Leave presentation to the NVIDIA provider")
	custom.adjust("frame_gen",1)
	expect(custom.generator()==2 and custom.formatted("frame_gen")=="DLSS 2×","Independent NVIDIA interpolation")
	custom.adjust("shadow",-custom.data.shadow)
	expect(not custom.allows("sun_trace") and custom.data.sun_trace==2,"Trace settings persist without sun maps")
	custom.cancel()
	expect(custom.upscaler()==17 and custom.data.shadow>0,"Cancel returns pending optics")


func _presentation() -> void:
	var prefs:=Options.new()
	_store({"preset":5})
	prefs.load_player()
	expect(prefs.data.preset==5 and prefs.quality()==3,"Cinematic uses the highest available model tier")
	expect(prefs.data.scale==125 and prefs.data.shadow==4 and prefs.data.flare,"Cinematic supersampling and glint")
	expect(not prefs.data.sun_trace and not prefs.data.frame_gen and not prefs.data.dlss,"Cinematic requires no optional device extension")
	prefs.adjust("preset",1)
	expect(prefs.data.preset==0 and not prefs.data.flare,"Quality cycles from Cinematic to Low")
	prefs.adjust("preset",-1)
	expect(prefs.data.preset==5,"Quality cycles from Low to Cinematic")
	prefs.adjust("scale",-1)
	expect(prefs.data.preset==4 and prefs.quality()==3,"Cinematic adjustments remain Custom")
	prefs.mark()
	prefs.data.hdr=true
	prefs.data.paper=3
	expect(prefs.video_dirty() and not prefs.actual_hdr(),"Pending HDR output differs from actual display")
	var size_before:=root.size
	var position_before:=root.position
	expect(prefs.test_display(root)=="" and not prefs._old_video.placement,"HDR trial leaves live geometry alone")
	expect(prefs.display_issue(root)=="" and size_before==root.size and position_before==root.position,"Accept existing window during colour trial")
	prefs.revert_display(root)
	expect(size_before==root.size and position_before==root.position,"Reverting HDR preserves the window")
	expect(not prefs.data.hdr and prefs.data.paper==0,"Revert HDR trial")
	prefs.native=true
	prefs.data.scale=100
	prefs.device.dlss_mode=-1
	prefs.device.motion=false
	prefs.device.shutter=true
	expect(prefs.allows("shutter") and not prefs.allows("frame_gen"),"Shutter works without the frame generator")
	prefs.device.shutter=false
	expect(not prefs.allows("shutter"),"No optical shutter on unsupported formats")
	prefs.device.shutter=true
	prefs.device.motion=true
	prefs.device.rays=true
	prefs.device.secondary=true
	expect(prefs.allows("dynamic"),"Native scale can adapt")
	expect(not prefs.allows("trace_bounce") and not prefs.allows("trace_reflection"),"Secondary rays require a scene")
	prefs.data.sun_trace=1
	expect(prefs.allows("trace_bounce") and prefs.allows("trace_reflection"),"Independent secondary controls")
	prefs.device.secondary=false
	expect(prefs.allows("sun_trace") and not prefs.allows("trace_bounce"),"Missing return format retains primary rays")
	prefs.device.secondary=true
	prefs.data.shadow=0
	expect(not prefs.allows("trace_reflection") and not prefs.allows("trace_bounce"),"Switching off the Sun also disables secondaries")
	prefs.data.frame_gen=1
	expect(not prefs.allows("dynamic") and not prefs.allows("shutter"),"Frame interpolation owns its target and velocity")
	prefs.data.frame_gen=0
	prefs.device.dlss_mode=17
	prefs.data.dlss=2
	expect(not prefs.allows("dynamic"),"Do not interfere with provider-selected scale")
	prefs.data.dlss=0
	prefs.native=false
	expect(not prefs.allows("dynamic") and not prefs.allows("shutter") and not prefs.allows("focus"),"Renderer fallback for optical effects")
	expect(Options.Budget.vrr_limit(144.,0)==138 and Options.Budget.vrr_limit(60.,0)==59,"VRR margin")
	expect(Options.Budget.vrr_limit(240.,60)==60 and Options.Budget.vrr_limit(-1.,0)==0 and Options.Budget.vrr_limit(NAN,75)==75,"VRR respects manual cap and unknown screen")
	var control:=Options.Budget.new()
	control.reset(100,60)
	for i in 181:control.sample(1./60.,40. if i%30==0 else 14.)
	expect(control.scale==100,"Transient shader and streaming costs are ignored")
	for i in 80:control.sample(1./30.,22.)
	expect(control.scale==95,"Sustained pressure lowers the pixel budget once")
	for i in 1200:control.sample(1./30.,44.)
	expect(control.scale==65,"Bounded adaptive scale")
	for i in 660:control.sample(1./60.,0.)
	expect(control.scale==65,"Missing timer leaves scale stable")
	for i in 2000:control.sample(1./90.,8.)
	expect(control.scale==100,"Recover to the saved ceiling")
	control.reset(75,90)
	for i in 1200:control.sample(1./60.,26.)
	expect(control.scale==50,"Low manual scale has a resolution floor")
	control.reset(125,60)
	expect(not control.active,"Supersampling remains fixed")


func _safe() -> void:
	_store({"window":2,"screen":4,"resolution":13,"preset":3,"cap":9,"scale":150,
		"shadow":4,"ui_scale":120,"deadzone":31,"pad":{"use":JOY_BUTTON_Y,"build":JOY_BUTTON_X},
		"dlss":2,"sun_trace":3,"frame_gen":2,"hdr":true,"vrr":true,"paper":4,"dynamic":3,"shutter":4,"focus":1})
	var prior:=FileAccess.get_file_as_bytes(Options.STORE)
	var loaded:=Options.new()
	loaded.load_player()
	expect(loaded.safe and loaded.data.window==0 and loaded.data.resolution<=2,"Safe window and size")
	expect(loaded.data.preset==0 and loaded.data.shadow==1 and loaded.data.scale==75,"Safe video takes priority over quality overrides")
	expect(loaded.data.sun_trace==0 and loaded.data.dlss==0 and not loaded.data.frame_gen,"Safe startup disables device options")
	expect(not loaded.data.hdr and not loaded.data.vrr and not loaded.data.paper and not loaded.data.dynamic and not loaded.data.shutter and not loaded.data.focus,"Safe display and exposure reset")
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
	_graphics()
	_presentation()
	_conflicts()
	print(checked," preference and binding checks, ",failed," failed")
	audio.mute_field()
	quit(int(failed>0))
