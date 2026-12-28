class_name FlightOptions
extends RefCounted
## Player preferences are independent of colonies. A failed display change
## cannot alter the saved mode until it has been confirmed by the player.
const Audio := preload("res://scripts/audio/mix.gd")
const Inputs := preload("res://scripts/input/bindings.gd")
const STORE := "user://flight-options.json"
const NAMES := ["Low","Medium","High","Ultra","Custom"]
const SIZES := [Vector2i(960,540),Vector2i(1024,768),Vector2i(1280,720),Vector2i(1280,800),
	Vector2i(1366,768),Vector2i(1440,900),Vector2i(1600,900),Vector2i(1920,1080),Vector2i(1920,1200),
	Vector2i(2560,1080),Vector2i(2560,1440),Vector2i(2560,1600),Vector2i(3440,1440),Vector2i(3840,2160)]
const VIDEO := ["window","resolution","screen"]
const FPS := [0,30,45,60,75,90,120,144,165,240]
const MODES := [Window.MODE_WINDOWED,Window.MODE_FULLSCREEN,Window.MODE_EXCLUSIVE_FULLSCREEN]
const TIERS := ["Low","Medium","High","Ultra"]
const ACTIVITIES := ["Off","Low","Medium","High","Ultra"]
const PROFILE := {
	"scale":[75,90,100,100],
	"upscale":[0,1,0,0],
	"sharpen":[50,50,50,50],
	"antialias":[1,2,3,3],
	"aniso":[1,2,3,4],
	"shadow":[1,2,3,4],
	"contact":[false,false,true,true],
	"debris":[0,1,2,3],
	"relief":[0,1,2,3],
	"detail":[0,1,2,3],
	"particles":[1,2,3,4],
	"ao":[0,2,3,4],
	"indirect":[0,0,0,4],
	"reflection":[0,0,0,4],
	"bloom":[false,true,true,true],
	"deband":[false,true,true,true],
	"lights":[0,1,2,3]
}
const DEFAULTS := {
	"preset":2,"window":0,"resolution":7,"screen":0,"v_sync":1,"cap":0,"counter":false,
	"exposure":100,"fov":71,"motion":80,"horizon":45,"assist":true,
	"invert":false,"mouse":100,"stick":100,"deadzone":16,"toggle_sprint":false,
	"subtitles":true,"caption_size":100,"ui_scale":100,"contrast":false,
	"color_mode":0,"flashes":true,"objectives":2,"autosave":2,"rumble":60,
	"metric":0,"headphone":false,"view_hands":true
}
const SECTIONS := ["Display","Graphics","Sound","Play","Access","Bindings"]
const DISPLAY_KEYS := ["screen","window","resolution","v_sync","cap","counter","exposure","fov"]
const QUALITY_KEYS := ["preset","scale","upscale","sharpen","antialias","aniso","shadow","contact",
	"debris","relief","detail","particles","ao","indirect","reflection","bloom","deband","lights"]
const AUDIO_KEYS := ["Master","Music","Interface","Suit","Vehicles","Machinery","Radio"]
const PLAY_KEYS := ["mouse","stick","deadzone","invert","toggle_sprint","assist","rumble","autosave","objectives"]
const ACCESS_KEYS := ["ui_scale","contrast","color_mode","subtitles","caption_size","motion","horizon","flashes","view_hands"]
const RANGES := {
	"scale":[40,150,5,"%"], "exposure":[65,150,5,"%"], "sharpen":[0,100,5,"%"],
	"mouse":[10,350,5,"%"],"stick":[10,250,5,"%"],"deadzone":[4,45,1,"%"],
	"fov":[48,98,1,"°"],"motion":[0,100,5,"%"],"horizon":[0,90,5,"%"],
	"rumble":[0,100,5,"%"],"ui_scale":[80,125,5,"%"],"caption_size":[85,145,5,"%"]
}
const CHOICES := {
	"objectives":["Off","Order only","Step by step"],
	"window":["Windowed","Borderless","Exclusive"],
	"v_sync":["Off","On","Adaptive","Mailbox"],
	"preset":NAMES,
	"antialias":["Off","FXAA","SMAA","TAA","MSAA 2×","MSAA 4×","MSAA 8×"],
	"upscale":["Bilinear","FSR 1","FSR 2"],
	"aniso":["Off","2×","4×","8×","16×"],
	"shadow":ACTIVITIES,"ao":ACTIVITIES,"indirect":ACTIVITIES,"reflection":ACTIVITIES,
	"debris":TIERS,"relief":TIERS,"detail":TIERS,"particles":ACTIVITIES,"lights":TIERS,
	"autosave":["Off","2 minutes","5 minutes","10 minutes","15 minutes"],
	"color_mode":["Standard","Amber and blue","Violet and mint"]
}
const LABELS := {
	"screen":"Monitor","window":"Display mode","resolution":"Window size","v_sync":"VSync",
	"cap":"Frame limit","counter":"Performance readout","exposure":"Exposure","fov":"Vertical field of view",
	"preset":"Quality preset","scale":"3D resolution","upscale":"Upscaling","sharpen":"FSR sharpness",
	"antialias":"Antialiasing","aniso":"Anisotropic filtering","shadow":"Sun shadows","contact":"Contact shadows",
	"debris":"Rock and gravel detail","relief":"Terrain geometry","detail":"Model detail",
	"particles":"Track and particle density","ao":"Ambient occlusion","indirect":"Screen-space indirect light",
	"reflection":"Screen-space reflections","bloom":"Bright lens glow","deband":"Debanding","lights":"Local lighting",
	"mouse":"Mouse sensitivity","stick":"Look stick speed","deadzone":"Stick dead zone","invert":"Invert vertical look",
	"toggle_sprint":"Toggle keyboard sprint","assist":"Crest braking assist","rumble":"Controller vibration",
	"autosave":"Periodic saving","objectives":"Field guidance","ui_scale":"Interface size",
	"contrast":"High contrast panels","color_mode":"Status colours","subtitles":"Radio subtitles",
	"caption_size":"Caption size","motion":"Helmet movement","horizon":"Cabin stabilisation","flashes":"Light pulses",
	"view_hands":"First-person suit"
}
const DESCRIPTIONS := {
	"screen":"Select the display to use when the settings are applied.",
	"cap":"Limit the number of frames drawn per second. Use Unlimited to let the game use all available rendering capacity.",
	"counter":"Show the current frame rate, processing time and estimated video memory use in the top corner.",
	"exposure":"Adjust the visor for sunlight or deep shadow. The default balances bright ceramics and dark instrument panels.",
	"fov":"Higher angles show more of your surroundings. Lower angles bring the centre of the view closer.",
	"sharpen":"Control edge definition after FSR upscaling. Reduce it if fine edges look grainy.",
	"detail":"Control when distant equipment changes to a simpler mesh. High levels retain more small mechanical details.",
	"relief":"Set the number of triangles used to draw the ground. The underlying survey and terrain collisions stay the same.",
	"particles":"Control the density of soil thrown by wheels and boots, and the number of visible tracks.",
	"ao":"Shade narrow gaps and points of contact to help read equipment depth and ground clearance.",
	"bloom":"Let very bright highlights spill softly onto nearby pixels.",
	"deband":"Dither subtle changes in brightness to break up visible colour bands.",
	"mouse":"Increase to turn further for a given mouse movement. Fine aiming slows the view when you zoom.",
	"stick":"Set the maximum turning rate for the right stick. Small deflections give finer control.",
	"deadzone":"Raise this value if the view or your boots drift when you let go of the sticks.",
	"invert":"Reverse up and down on the mouse and right stick.",
	"rumble":"Choose the strength of feedback for supported controllers. Zero disables vibration.",
	"objectives":"Choose a clear visor, just the order and scanner, or step-by-step hints. Details remain at the field desk.",
	"ui_scale":"Adjust text and instrument size. Panels adapt to fit the available screen area.",
	"contrast":"Make the backgrounds behind visor readouts more opaque in bright sunlight.",
	"color_mode":"Change the colours used for operating and warning states. Labels remain visible in every mode.",
	"subtitles":"Show incoming crew dialogue as text, including the name of the speaker.",
	"caption_size":"Scale radio captions separately from the rest of the interface.",
	"flashes":"Allow short light effects when surveying the terrain or receiving an alert.",
	"window":"Windowed uses the selected size. Fullscreen modes use the monitor’s native resolution.",
	"resolution":"Applies in windowed mode. Use 3D resolution in Graphics to change the cost of fullscreen rendering.",
	"preset":"A preset resets all graphics options together. Fine adjustments are saved as Custom.",
	"scale":"Change the 3D pixel count while keeping the instruments at screen resolution. Above 100% renders extra samples.",
	"upscale":"FSR 2 provides its own temporal smoothing. Upscalers apply below 100% on Forward+.",
	"antialias":"TAA smooths fine features over time. MSAA adds geometry samples and uses extra video memory.",
	"aniso":"Higher levels keep distant markings and ground textures sharp at shallow angles.",
	"debris":"Controls draw distance and small gravel. Large rocks and collision geometry stay in place.",
	"shadow":"Changes directional shadow resolution, coverage and filtering. Ultra uses an 8192-pixel atlas.",
	"contact":"Adds fine screen-space shadows under wheels, equipment and boots on Forward+.",
	"indirect":"Estimates light bounced from visible surfaces. Has the greatest effect indoors.",
	"reflection":"Reflects visible objects on polished surfaces. Objects outside the view rely on environment reflections.",
	"lights":"Extend the range of room lights. High and Ultra add shadows to task lights, rover beams and the helmet torch.",
	"assist":"Looks for changes in the terrain ahead and uses the service brakes to reduce the risk of a rollover.",
	"motion":"Reduce head movement, side lean and landing compression. Set to zero for a fixed helmet.",
	"view_hands":"Show boots, suit, gloves and reader on foot and at the wheel. Hiding them leaves all controls available.",
	"horizon":"Compensates for some of the cab’s roll and pitch without changing the physics.",
	"autosave":"Keeps separate rotating checkpoints. You can always save manually from the pause menu.",
	"toggle_sprint":"Tap the sprint key once to change pace. On a controller, click the left stick.",
	"v_sync":"The graphics driver may substitute an available mode. The current result is shown on this page."
}
var data := {}
var previous := {}
var remaps := {}
var pad := {}
var previous_keys := {}
var previous_pad := {}
var preview := false
var safe := false
var native := true
var renderer := ""
var monitor_count := 1
var actual_sync := 1
var trial_remaining := 0.
var _old_video := {}
var _effective := {}
var _has_screen := false


func defaults() -> void:
	data = DEFAULTS.duplicate()
	if _has_screen:
		data.screen=DisplayServer.get_primary_screen()
		data.resolution=_fit_window(data.resolution,data.screen,true)
	for k: String in AUDIO_KEYS:
		data[k] = roundi(Audio.FACTORY[k]*100)
	set_preset(2)
	remaps = {}
	pad = {}


func set_preset(p: int) -> void:
	data.preset = clampi(p,0,3)
	for k: String in PROFILE:
		data[k] = PROFILE[k][data.preset]


func _fit_window(index:int,screen:int,startup:=false) -> int:
	if not _has_screen:return index
	var available:=DisplayServer.screen_get_usable_rect(screen).size
	if startup:available.y-=52
	var best:=0
	for i in SIZES.size():
		var size:Vector2i=SIZES[i]
		if size.x>available.x or size.y>available.y:continue
		if i==index:return i
		if size.x*size.y>SIZES[best].x*SIZES[best].y:best=i
	return best


func load_player(clean_session:=false) -> void:
	renderer = RenderingServer.get_current_rendering_method()
	native = renderer == "forward_plus"
	_has_screen = DisplayServer.get_name()!="headless"
	monitor_count = maxi(1,DisplayServer.get_screen_count()) if _has_screen else 1
	defaults()
	if clean_session:return
	var args := OS.get_cmdline_user_args()
	preview = "--preview" in args
	safe = "--safe-video" in args
	if FileAccess.file_exists(STORE):
		var saved = JSON.parse_string(FileAccess.get_file_as_string(STORE))
		if saved is Dictionary:
			if not saved.has("objectives") and saved.get("tips",true)==false:data.objectives=0
			for k: String in data:
				if saved.has(k):
					_assign_saved(k,saved[k])
			remaps = _read_bindings(saved.get("keys"),false)
			pad = _read_bindings(saved.get("pad"),true)
	# A saved laptop or desktop can now have a different usable area.
	if data.window==0:data.resolution=_fit_window(data.resolution,data.screen)
	mark()
	if preview or safe:
		set_preset(0)
		data.window = 0
		if safe and _has_screen:data.screen=DisplayServer.get_primary_screen()
		data.resolution = _fit_window(2,data.screen)
	if preview:
		data.scale = 55
		data.v_sync = 0
		data.cap = 0
	for arg in args:
		if not safe and arg.begins_with("--quality="):
			var value := TIERS.find(arg.trim_prefix("--quality=").capitalize())
			if value!=-1: set_preset(value)


func _read_bindings(source: Variant, controller: bool) -> Dictionary:
	var bindings := {}
	if not source is Dictionary or source.is_empty(): return bindings
	# Restore through the same swaps as the live screen. A sparse or
	# damaged file cannot unbind Pause or steal a stick or trigger.
	for action:String in Inputs.ACTIONS:
		bindings[action]=Inputs.ACTIONS[action][2 if controller else 1]
	var used:={}
	for action: String in Inputs.ACTIONS:
		var code = source.get(action)
		if typeof(code) not in [TYPE_INT,TYPE_FLOAT]: continue
		if not is_finite(code) or code!=int(code):continue
		if used.has(int(code)) or not Inputs.assignable(action,int(code),controller):continue
		used[int(code)]=true
		Inputs.swap_binding(bindings,action,int(code))
	return bindings


func _assign_saved(key: String, value: Variant) -> void:
	if data[key] is bool:
		if value is bool: data[key]=value
		return
	if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(value): return
	var limit := limits(key)
	data[key] = clampi(int(value),limit[0],limit[1])


func mark() -> void:
	previous = data.duplicate()
	previous_keys = remaps.duplicate()
	previous_pad = pad.duplicate()


func cancel() -> void:
	data = previous.duplicate()
	remaps = previous_keys.duplicate()
	pad = previous_pad.duplicate()


func changed() -> bool:
	return data!=previous or previous_keys!=remaps or previous_pad!=pad


func write() -> bool:
	if preview or safe:
		mark()
		return true
	var store := FileAccess.open(STORE+".part",FileAccess.WRITE)
	if not store: return false
	var record := data.duplicate()
	record.keys = remaps
	record.pad = pad
	store.store_string(JSON.stringify(record,"  "))
	store.flush()
	var valid := store.get_error()==OK
	store.close()
	if not valid: return false
	if DirAccess.rename_absolute(STORE+".part",STORE)!=OK: return false
	mark()
	return true


func choices(k: String) -> Array:
	if k=="screen":
		var names := []
		for i in monitor_count:
			names.append("Display %d" % (i+1))
		return names
	if k=="resolution":
		return SIZES.map(func(res: Vector2i) -> String: return "%d × %d" % [res.x,res.y])
	if k=="cap":
		return FPS.map(func(fps: int) -> String: return "Unlimited" if fps==0 else "%d fps" % fps)
	if data[k] is bool: return ["Off","On"]
	return CHOICES.get(k,[])


func limits(k: String) -> Array:
	if k in AUDIO_KEYS: return [0,100,5,"%"]
	if RANGES.has(k): return RANGES[k]
	return [0,maxi(0,choices(k).size()-1),1,""]


func antialias() -> int:
	var aa:int=data.antialias
	if renderer=="gl_compatibility" and aa in [1,2,3]:
		return 0 if aa==1 else 4
	if not native and aa==3:return 2
	return aa


func formatted(k: String) -> String:
	if k=="antialias":return choices(k)[antialias()]
	var opts := choices(k)
	if not opts.is_empty():
		return opts[clampi(int(data[k]),0,opts.size()-1)]
	return str(data[k])+limits(k)[3]


func allows(k: String) -> bool:
	if k=="screen": return monitor_count>1
	if k=="resolution": return data.window==0
	if not native and k in ["contact","indirect","reflection","ao","upscale","sharpen","deband"]: return false
	if k=="sharpen": return data.upscale>0 and data.scale<100
	if k=="antialias": return not (data.upscale==2 and data.scale<100 and native)
	if k=="caption_size": return data.subtitles
	return true


func adjust(k: String, by: int) -> void:
	if not allows(k): return
	var r := limits(k)
	var value := int(data[k])+int(r[2])*by
	if data[k] is bool: data[k]=not data[k]
	elif k=="antialias" and not native:
		var modes:=[0,4,5,6] if renderer=="gl_compatibility" else [0,1,2,4,5,6]
		data[k]=modes[wrapi(modes.find(antialias())+by,0,modes.size())]
	elif k=="preset":
		set_preset(wrapi(value,0,4))
	elif choices(k).is_empty(): data[k]=clampi(value,r[0],r[1])
	else: data[k]=wrapi(value,r[0],r[1]+1)
	if k in PROFILE: data.preset=4


func video_dirty() -> bool:
	for k: String in VIDEO:
		if data[k]!=previous[k]: return true
	return false


func display_issue(win:Window=null) -> String:
	if _has_screen:monitor_count=maxi(1,DisplayServer.get_screen_count())
	if data.screen<0 or data.screen>=monitor_count:return "Display unavailable. Select a connected monitor."
	if data.window<0 or data.window>=MODES.size():return "Choose an available display mode."
	if data.resolution<0 or data.resolution>=SIZES.size():return "Choose an available window size."
	if not _has_screen:return ""
	if data.window==0:
		var area:=DisplayServer.screen_get_usable_rect(data.screen)
		var size:Vector2i=SIZES[data.resolution]
		if size.x>area.size.x or size.y>area.size.y:
			return "This window exceeds the usable display. Choose a smaller size."
		if win and win.size!=size:return "The display could not use that size. Choose a smaller window."
	if win and (win.mode!=MODES[data.window] or win.current_screen!=data.screen):
		return "Display mode unavailable. The previous mode was restored."
	return ""


func _reset_video() -> void:
	for k:String in VIDEO:data[k]=previous[k]
	if data.screen>=monitor_count:
		data.screen=DisplayServer.get_primary_screen() if _has_screen else 0
		data.resolution=_fit_window(data.resolution,data.screen)


func test_display(win: Window) -> String:
	if not video_dirty(): return ""
	var issue:=display_issue()
	if issue!="":
		_reset_video()
		return issue
	_old_video = {"mode":win.mode,"size":win.size,"monitor":win.current_screen,"pos":win.position,
		"fps":Engine.max_fps,"sync":actual_sync}
	trial_remaining = 15.
	display(win,true)
	return ""


func confirm_display() -> void:
	trial_remaining = 0.
	_old_video.clear()


func revert_display(win: Window) -> void:
	if _old_video.is_empty(): return
	Engine.max_fps=_old_video.fps
	if _has_screen:
		monitor_count=maxi(1,DisplayServer.get_screen_count())
		win.mode = Window.MODE_WINDOWED
		if _old_video.monitor>=0 and _old_video.monitor<monitor_count:
			win.current_screen = _old_video.monitor
			win.size = _old_video.size
			win.position = _old_video.pos
			win.mode = _old_video.mode
		else:
			win.current_screen=DisplayServer.get_primary_screen()
			var area:=DisplayServer.screen_get_usable_rect(win.current_screen)
			win.size=SIZES[2].min(area.size)
			win.position=area.position+(area.size-win.size)/2
		if DisplayServer.window_get_vsync_mode()!=_old_video.sync:
			DisplayServer.window_set_vsync_mode(_old_video.sync as DisplayServer.VSyncMode)
		actual_sync=DisplayServer.window_get_vsync_mode()
	_reset_video()
	confirm_display()


func display(win: Window, force := false) -> void:
	if not _has_screen: return
	var args:=OS.get_cmdline_args()
	var manual := "--keep-window" in OS.get_cmdline_user_args() or "--resolution" in args or "--fullscreen" in args or "--windowed" in args
	if force or not (manual or preview):
		win.mode = Window.MODE_WINDOWED
		win.current_screen = clampi(data.screen,0,monitor_count-1)
		if data.window==0:
			var res: Vector2i = SIZES[data.resolution]
			var area := DisplayServer.screen_get_usable_rect(win.current_screen)
			win.size = res.min(area.size)
			win.position = area.position + (area.size-win.size)/2
		else:
			win.mode = MODES[data.window]
	# A mode trial should not change the frame cap or VSync until Apply.
	if _old_video.is_empty():refresh_sync()


func refresh_sync() -> void:
	Engine.max_fps = FPS[data.cap]
	if not _has_screen: return
	if int(DisplayServer.window_get_vsync_mode())!=data.v_sync:
		DisplayServer.window_set_vsync_mode(data.v_sync as DisplayServer.VSyncMode)
	actual_sync = DisplayServer.window_get_vsync_mode()


func apply_input(control: Inputs) -> void:
	control.deadzone = data.deadzone*.01
	control.invert = data.invert
	control.mouse_gain = data.mouse*.0000235
	control.pad_gain = data.stick*.026
	control.vibration = data.rumble*.01
	control.run_toggle = data.toggle_sprint
	control.configure(remaps,pad)


func apply_mix(mixer: Audio) -> void:
	var gains := {}
	for k: String in AUDIO_KEYS:
		gains[k] = data[k]*.01
	mixer.apply_volumes(gains)


func quality() -> int:
	return data.preset if data.preset<4 else data.detail


func render(view: Viewport) -> void:
	var aa:=antialias()
	var upscale: int = int(data.upscale) if native and data.scale<100 else 0
	var temporal := upscale==2
	if native:view.use_taa = aa==3 and not temporal
	view.msaa_3d = clampi(aa-3,0,3) as Viewport.MSAA if not temporal else Viewport.MSAA_DISABLED
	var spatial := aa if aa in [1,2] else 0
	if renderer!="gl_compatibility":
		view.screen_space_aa = spatial as Viewport.ScreenSpaceAA if not temporal else Viewport.SCREEN_SPACE_AA_DISABLED
	view.scaling_3d_mode = upscale as Viewport.Scaling3DMode
	view.scaling_3d_scale = data.scale*.01
	view.fsr_sharpness = 2.-data.sharpen*.02
	view.use_debanding = data.deband and native
	view.mesh_lod_threshold = 5. if preview else [3.8,2.1,1.1,.62][data.detail]
	view.anisotropic_filtering_level = data.aniso
	var shadows: int = data.shadow
	if shadows!=_effective.get("shadow",-1):
		RenderingServer.directional_shadow_atlas_set_size([512,1024,2048,4096,8192][shadows],shadows<2)
		if native:
			RenderingServer.directional_soft_shadow_filter_set_quality([0,1,2,3,5][shadows])
			RenderingServer.positional_soft_shadow_filter_set_quality([0,1,2,3,4][shadows])
	if native and data.ao>0:
		RenderingServer.environment_set_ssao_quality(data.ao,data.ao<3,.54,2,65.,280.)
	if native and data.indirect>0:
		RenderingServer.environment_set_ssil_quality(data.indirect,data.indirect<3,.54,2,50.,175.)


func world_effects(world: Node, force := false) -> void:
	if world.has_method("apply_preferences"):
		world.apply_preferences(data,native,quality())
		return
	var weather = world.valley.lighting
	var env: Environment = weather.env
	var sun: DirectionalLight3D = weather.sun
	if not force and _effective.get("relief")!=data.relief or force and world.quality!=data.relief:
		world.valley.terrain.change_quality(data.relief)
	if not force and _effective.get("debris")!=data.debris or force and world.quality!=data.debris:
		world.valley.geology.set_quality(data.debris)
	weather.set_quality(maxi(0,data.shadow-1),data.shadow>0)
	weather.contacts.enabled = data.contact and native and sun.shadow_enabled
	env.glow_enabled = data.bloom
	env.ssao_enabled = data.ao>0 and native
	env.ssil_enabled = data.indirect>0 and native
	env.ssr_enabled = data.reflection>0 and native
	env.ssr_max_steps = [12,18,32,48,72][data.reflection]
	env.tonemap_exposure = 1.19*data.exposure*.01
	world.lamp.shadow_enabled = data.lights>=2
	for light: SpotLight3D in world.pilot.rover.art.lights:
		light.shadow_enabled = data.lights>=2
	world.fov = float(data.fov)
	world.actor.view_motion = data.motion*.01
	world.show_hands = data.view_hands
	world.stabilise = data.horizon*.01
	world.pilot.rover.assist_enabled = data.assist
	world.visor.contrast = data.contrast
	world.visor.captions = data.subtitles
	world.visor.caption_scale = data.caption_size*.01
	world.visor.guidance_enabled = data.objectives==2
	world.visor.order_enabled = data.objectives>0
	world.visor.pulses = data.flashes
	world.visor.interface_scale = data.ui_scale*.01
	world.visor.color_ok = [Color("8fe6da"),Color("6cc5ff"),Color("a8f6c1")][data.color_mode]
	world.visor.color_warn = [Color("ff8b49"),Color("ffc45c"),Color("dcacff")][data.color_mode]
	world.particles=data.particles
	world.tracks.set_detail(data.particles)
	world.quality = quality()
	world.hands.setup(world.camera,world.quality)
	world.lower.set_detail(world.quality)
	world.camp.resolution(world.quality)
	world.camp.set_light_quality(data.lights)
	world.relics.set_detail(world.quality)
	if world.flight:world.flight.quality()
	world.instruments.set_detail(world.quality)
	world.seat.set_detail(world.quality)
	world.valley.update_view(world.camera.position,world.actor.position)
	_effective = data.duplicate()
