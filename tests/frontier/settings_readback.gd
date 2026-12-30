extends "res://tests/frontier/front_panel.gd"
## Exercise real settings and both input devices before landing. Use a
## disposable profile and --keep-window --quality=low on a graphical display.
const Options:=preload("res://scripts/core/options.gd")
var opt

func capture(label:String):
	RenderingServer.render_loop_enabled=images
	await super.capture(label)
	RenderingServer.render_loop_enabled=false

# Navigate with actual D-pad events. Section switches preserve scroll, and
# new commands can move bindings without changing the action being tested.
func reach(action:String)->bool:
	var index:int=opt.rows.find(action)
	if not verify(index>=0,"Setting exists · "+action):return false
	for step in opt.rows.size():
		if opt.selected==index:return true
		await pad(JOY_BUTTON_DPAD_DOWN if opt.selected<index else JOY_BUTTON_DPAD_UP)
	return verify(false,"Reach setting · "+action)

# Use the renderer detected at launch. The title can exercise a supported
# picker without enabling the effect on the real viewport before Apply.
func gpu_controls()->bool:
	var prefs=opt.prefs
	if not prefs.native:
		verify(not prefs.device.motion and not prefs.device.rays and prefs.device.dlss_mode<0,"No desktop GPU controls on fallback renderers")
	if not Engine.has_singleton(&"Streamline"):
		verify(not prefs.allows("dlss") and not prefs.device.frames,"Stock renderer has no NVIDIA provider")
	var enabled:={"dlss":prefs.device.dlss_mode>=0,"frame_gen":prefs.device.motion,"sun_trace":prefs.device.rays}
	for setting:String in ["dlss","frame_gen","sun_trace"]:
		if not await reach(setting):return false
		await inspect("20-"+setting)
		var targets:=[]
		for item in opt.areas:
			if item.i==opt.selected:targets.append(item.id)
		verify(opt.first<=opt.selected and opt.selected<opt.first+opt.capacity and "row" in targets,"Focused row is visible · "+setting)
		verify(prefs.allows(setting)==enabled[setting] and ("cycle" in targets)==enabled[setting],"Renderer and pointer availability agree · "+setting)
		var before:Dictionary=prefs.data.duplicate()
		if not enabled[setting]:
			verify(targets==["row"],"Locked row has no editable hit targets · "+setting)
			await click("row",opt.selected,false,.04)
			await tap(KEY_RIGHT)
			verify(prefs.data==before and opt.modal.is_empty(),"Locked keyboard edit · "+setting)
			await pad(JOY_BUTTON_A)
			verify(prefs.data==before and opt.modal.is_empty() and opt.rows[opt.selected]==setting,"Locked gamepad edit retains focus · "+setting)
			continue
		await tap(KEY_ENTER)
		if setting=="frame_gen":
			verify(opt.modal.is_empty() and prefs.generator()==1 and prefs.formatted(setting)=="Motion 2×","Select Vulkan motion interpolation")
			await pad(JOY_BUTTON_DPAD_LEFT)
			verify(prefs.generator()==0,"Turn off motion interpolation")
			continue
		if not verify(opt.modal=="picker","Open device quality choices · "+setting):return false
		await tap(KEY_RIGHT)
		verify(opt.choice==1 and prefs.data==before,"Highlight a quality without applying it · "+setting)
		await pad(JOY_BUTTON_A)
		verify(opt.modal.is_empty() and prefs.data[setting]==1 and prefs.data.preset==4,"Choose a hardware setting · "+setting)
		if setting=="dlss":
			verify(is_equal_approx(prefs.render_scale(),2./3.) and not prefs.allows("scale") and not prefs.allows("antialias"),"DLSS Quality owns scale and AA")
			if not await reach("frame_gen"):return false
			await pad(JOY_BUTTON_A)
			verify(prefs.generator()==(2 if prefs.device.frames else 0),"DLSS permits only provider frame generation")
			if prefs.device.frames:await pad(JOY_BUTTON_A)
		else:
			if not await reach("shadow"):return false
			await tap(KEY_LEFT)
			verify(not prefs.allows("sun_trace") and prefs.data.sun_trace==1,"Removing Sun shadows suspends tracing without losing ray count")
			await tap(KEY_RIGHT)
			verify(prefs.allows("sun_trace"),"Restore tracing with Sun shadows")
			for flag:String in ["trace_bounce","trace_reflection"]:
				if not await reach(flag):return false
				verify(prefs.allows(flag)==prefs.device.secondary,"Secondary device gate · "+flag)
				await tap(KEY_RIGHT)
				verify(bool(prefs.data[flag])==prefs.device.secondary,"Toggle · "+flag)
				await inspect("20-"+flag)
				await tap(KEY_LEFT)
				verify(not prefs.data[flag],"Remove · "+flag)
		if not await reach(setting):return false
		await tap(KEY_LEFT)
		verify(prefs.data[setting]==0 and prefs.allows("scale") and prefs.allows("antialias"),"Return to manual graphics · "+setting)
	if not await reach("preset"):return false
	await click("preset:0")
	return true

func options():
	await click("settings")
	await click("tab:4")
	await click("range",0,false,.998)
	await click("apply")
	if not verify(not opt.visible and shell.menu.interface_scale>1.24,"Maximum scale applied"):return false
	await click("settings")
	await inspect("19-display")
	for setting:String in ["vrr","hdr","paper"]:
		if not await reach(setting):return false
		var enabled:bool=opt.prefs.allows(setting)
		var before:Dictionary=opt.prefs.data.duplicate()
		await tap(KEY_RIGHT)
		verify((opt.prefs.data!=before)==enabled,"Device display control · "+setting)
		await inspect("19-"+setting)
		await tap(KEY_LEFT)
		verify(opt.prefs.data==before,"Undo display request · "+setting)
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	verify(opt.prefs.data.preset==0 and opt.section==1,"Start in Low graphics")
	await inspect("20-low")
	var graphics:Dictionary=opt.prefs.data.duplicate()
	if not await gpu_controls():return false
	verify(opt.prefs.data==graphics,"Low clears all pending device settings")
	await click("preset:5")
	verify(opt.prefs.data.preset==5 and opt.prefs.quality()==3 and opt.prefs.data.scale==125
		and opt.prefs.generator()==0 and opt.prefs.data.sun_trace==0,"Select Cinematic without forcing ray tracing or synthesis")
	await inspect("20-cinematic")
	for id:int in Options.PRESETS:
		var text:String=Options.NAMES[id]
		var width:=0.
		for hit:Dictionary in opt.areas:
			if hit.id=="preset:"+str(id):width=hit.rect.size.x-14.
		verify(width>=opt.measure(text,19,opt.strong),"Full preset name fits · "+text)
	await click("preset:0")
	for effect:String in ["dynamic","focus","flare","exterior_reflections","shutter"]:
		if not await reach(effect):return false
		var available:bool=opt.prefs.allows(effect)
		await pad(JOY_BUTTON_DPAD_RIGHT)
		verify((opt.prefs.data[effect]!=graphics[effect])==available,"Photographic switch · "+effect)
		await inspect("20-"+effect)
		await pad(JOY_BUTTON_DPAD_LEFT)
		verify(opt.prefs.data[effect]==graphics[effect],"Restore · "+effect)
	if not await reach("preset"):return false
	await click("preset:0")
	if not await reach("contact"):return false
	await inspect("21-shadow")
	if not opt.prefs.native:
		await pad(JOY_BUTTON_DPAD_RIGHT)
		await pad(JOY_BUTTON_A)
		verify(opt.prefs.data==graphics and opt.modal.is_empty(),"Locked effect keeps preferences")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await inspect("22-scroll")
	if not await reach("ridge_light"):return false
	var reflected:bool=opt.prefs.data.ridge_light
	await pad(JOY_BUTTON_DPAD_LEFT if reflected else JOY_BUTTON_DPAD_RIGHT)
	verify(opt.prefs.data.ridge_light!=reflected,"Separate control for reflected terrain light")
	await pad(JOY_BUTTON_DPAD_RIGHT if reflected else JOY_BUTTON_DPAD_LEFT)
	verify(opt.prefs.data.ridge_light==reflected,"Restore terrain light from the controller")
	if not await reach("afterlight"):return false
	await pad(JOY_BUTTON_DPAD_LEFT)
	verify(not opt.prefs.data.afterlight,"Independent cave illumination")
	await inspect("22-afterlight")
	if not await reach("cabin_reflections"):return false
	await pad(JOY_BUTTON_DPAD_RIGHT)
	verify(opt.prefs.data.cabin_reflections and opt.prefs.data.preset==4,"Enable cabin reflections independently on Low")
	await inspect("22-cabin")
	if not await reach("adaptation"):return false
	await pad(JOY_BUTTON_DPAD_LEFT)
	verify(not opt.prefs.data.adaptation,"Lock exposure at the selected brightness")
	await inspect("22-adaptation")
	# The panel remembers its scroll position, even across tabs.
	var first:int=opt.first
	await tap(KEY_PAGEDOWN)
	verify(opt.section==2,"Keyboard reaches Sound from graphics")
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	verify(opt.section==1 and opt.first==first and opt.rows[opt.selected]=="adaptation","Gamepad restores graphics focus and scroll")
	if not await reach("preset"):return false
	if opt.prefs.native:
		await click("preset:2")
		if not await reach("upscale"):return false
		await pad(JOY_BUTTON_DPAD_RIGHT)
		verify(opt.prefs.upscaler()==2 and not opt.prefs.allows("antialias"),"Native FSR 2 owns temporal sampling")
		await inspect("22-temporal")
		await pad(JOY_BUTTON_DPAD_LEFT)
		verify(opt.prefs.upscaler()==0 and opt.prefs.allows("antialias"),"Restore native antialiasing")
		if not await reach("preset"):return false
	await click("preset:0")
	await click("range",opt.rows.find("scale"),false,.003)
	verify(opt.prefs.data.scale==40,"Select the lowest 3D resolution")
	await inspect("22-minimum")
	await click("range",opt.rows.find("scale"),false,.997)
	verify(opt.prefs.data.scale==150 and opt.prefs.data.preset==4,"Supersampling is custom")
	await inspect("22-sample")
	if not await reach("preset"):return false
	await click("preset:0")
	verify(opt.prefs.data==graphics,"Selecting Low recovers all graphics values")
	await click("tab:4")
	await inspect("25-access")
	await click("cycle",2)
	verify(opt.modal=="picker","Open palette samples")
	await inspect("26-color")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_DPAD_DOWN)
	verify(opt.prefs.data.color_mode==0 and opt.choice==2,"Navigation previews without changing the palette")
	await inspect("26-focus")
	await pad(JOY_BUTTON_A)
	await click("cycle",1)
	await click("cycle",3)
	verify(not opt.prefs.allows("caption_size"),"Disabled subtitles lock size")
	await inspect("26-off")
	await click("cycle",3)
	await click("range",4,false,.997)
	await inspect("26-captions")
	return verify(opt.prefs.data.caption_size==145 and opt.prefs.data.contrast and opt.prefs.data.color_mode==2,"Preview controls updated")

func bindings():
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(opt.section==5 and opt.bind_pad,"Controller on bindings"):return false
	await inspect("27-bind")
	await pad(JOY_BUTTON_A)
	verify(opt.binding_fixed("north",true) and opt.modal.is_empty(),"No reassignment for stick axis")
	await inspect("28-fixed")
	if not await reach("use"):return false
	verify(opt.rows[opt.selected]=="use" and not opt.binding_fixed("use",true) and opt.message.is_empty(),"Interact has no stale fixed-axis warning")
	await inspect("29-interact")
	await pad(JOY_BUTTON_A)
	await inspect("30-remap")
	await pad(JOY_BUTTON_START)
	await click("key",opt.rows.find("use"))
	verify(opt.modal=="bind" and not opt.bind_pad,"Pointer opens key assignment")
	await inspect("31-key")
	await tap(KEY_F5)
	verify(opt.modal=="bind" and not opt.message.is_empty(),"Reserved quicksave stays unavailable")
	await tap(KEY_ESCAPE)
	verify(opt.modal.is_empty() and opt.message.is_empty(),"Cancel clears assignment warnings")
	await click("key",opt.rows.find("use"))
	await tap(KEY_B)
	verify(opt.inputs.keys.use==KEY_B and opt.inputs.keys.build==KEY_E and "Construction moved" in opt.message,"Keyboard conflict explains both actions")
	await inspect("32-swap")
	await click("pad",opt.rows.find("use"))
	await pad(JOY_BUTTON_Y)
	verify(opt.inputs.buttons.use==JOY_BUTTON_Y and opt.inputs.buttons.build==JOY_BUTTON_X,"Controller swap is independent")
	await inspect("33-swap")
	if not await reach("inventory"):return false
	verify(opt.rows[opt.selected]=="inventory" and not opt.binding_fixed("inventory",true),"Shared inventory button is assignable")
	verify(opt.message.is_empty(),"Swap confirmation stays with the edited binding")
	await inspect("34-pack")
	await pad(JOY_BUTTON_A)
	verify(opt.bound_to=="right","Inventory updates the shared owner")
	await inspect("35-shared")
	await pad(JOY_BUTTON_RIGHT_STICK)
	verify(opt.inputs.pad_name("right")==opt.inputs.pad_name("inventory") and opt.inputs.buttons.light==JOY_BUTTON_DPAD_RIGHT,"Both gamepad contexts follow the new button")
	await inspect("36-rotated")
	if not await reach("action"):return false
	await tap(KEY_LEFT)
	if not verify(opt.rows[opt.selected]=="action" and not opt.bind_pad,"Reach mouse binding after switching device"):return false
	verify(opt.message.is_empty(),"Mouse controls do not inherit gamepad warnings")
	await inspect("37-mouse")
	await tap(KEY_ENTER)
	await inspect("38-lmb")
	await tap(KEY_ESCAPE)
	await click("apply")
	return verify(not opt.visible and shell.menu.visible,"Apply from pointer")

func check_world(expected:Dictionary,label:String)->void:
	var optics=shell.world._optics
	verify(paused and is_equal_approx(root.scaling_3d_scale,expected.scale*.01),label+" · applied 3D scale")
	verify(optics._ridge.enabled==expected.ridge_light and optics._local==expected.cabin_reflections and optics._adapt==expected.adaptation,label+" · field lighting")
	verify(optics._afterlight.enabled==expected.afterlight,label+" · cave illumination")
	verify(optics._interpolate==(expected.frame_gen==1) and optics._trace==expected.sun_trace,label+" · active GPU settings")
	verify(is_equal_approx(shell.world.visor.interface_scale,1.25) and shell.world.visor.warn==Color("dcacff"),label+" · native visor and palette")

func field_graphics():
	var prefs=opt.prefs
	var low:Dictionary=prefs.data.duplicate()
	var elapsed:float=shell.world.elapsed
	await click("settings")
	await tap(KEY_PAGEDOWN)
	if not await reach("scale"):return
	await tap(KEY_RIGHT)
	verify(prefs.data.scale==80 and prefs.data.preset==4,"One keyboard step from Low to custom resolution")
	# Keep the game paused. This tests the handoff to the field, without
	# requiring a live ray dispatch or a motion history on the menu screen.
	if prefs.allows("frame_gen"):
		if not await reach("frame_gen"):return
		await pad(JOY_BUTTON_A)
		verify(prefs.data.frame_gen==1,"Opt into motion interpolation from pause")
	if prefs.allows("sun_trace"):
		if not await reach("sun_trace"):return
		await tap(KEY_RIGHT)
		verify(prefs.data.sun_trace==1,"Opt into one ray from pause")
	if not await reach("ridge_light"):return
	await tap(KEY_LEFT)
	if not await reach("afterlight"):return
	await tap(KEY_LEFT)
	if not await reach("cabin_reflections"):return
	await pad(JOY_BUTTON_A)
	if not await reach("adaptation"):return
	await tap(KEY_LEFT)
	var custom:Dictionary=prefs.data.duplicate()
	verify(not custom.ridge_light and not custom.afterlight and custom.cabin_reflections and not custom.adaptation,"Pending custom field lighting")
	await inspect("42-pending")
	check_world(low,"Editing keeps Low active")
	await tap(KEY_X)
	if not verify(not opt.visible and shell.menu.visible and not prefs.changed(),"Apply to the paused game from keyboard"):return
	check_world(custom,"Apply custom")
	# load_player() honours the test launcher's --quality=low override.
	# Read the actual saved choices to distinguish persistence from startup.
	var saved:=FileAccess.get_file_as_string(Options.STORE)
	var record=JSON.parse_string(saved)
	if not verify(record is Dictionary,"Readable graphics preferences"):return
	for setting:String in Options.QUALITY_KEYS:
		verify(record.get(setting)==custom[setting],"Saved custom graphics · "+setting)
	await click("settings")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await click("preset:0")
	verify(prefs.data==low,"Preview Low in the paused game")
	await pad(JOY_BUTTON_B)
	if not verify(opt.modal=="discard" and opt.choice==0,"Discard asks before losing pending graphics"):return
	await tap(KEY_ESCAPE)
	verify(opt.visible and opt.modal.is_empty() and prefs.data==low,"Cancel discard retains pending Low")
	await tap(KEY_ESCAPE)
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_A)
	verify(not opt.visible and shell.menu.visible and prefs.data==custom and FileAccess.get_file_as_string(Options.STORE)==saved,"Discard restores custom settings without a write")
	check_world(custom,"Discard Low")
	await click("settings")
	await click("tab:1")
	await click("preset:0")
	await pad(JOY_BUTTON_X)
	verify(not opt.visible and shell.menu.visible and prefs.data==low and not prefs.changed(),"Controller applies Low again")
	check_world(low,"Restore Low")
	verify(shell.world.elapsed==elapsed and prefs.pad.use==JOY_BUTTON_Y and prefs.remaps.use==KEY_B,"Paused graphics changes preserve the simulation clock and remaps")
	await pad(JOY_BUTTON_START)
	await wait(15)
	verify(not paused and shell.world.elapsed>elapsed and shell.world.visor.is_visible_in_tree(),"Resume the same expedition with a live visor")
	verify(not root.disable_3d and not is_instance_valid(shell.world._optics._presentation) and not is_instance_valid(shell.world._optics._solar),"Low resumes without a stale motion or ray pass")
	await capture("43-resumed")

func active():
	var saved:=Options.new()
	saved.load_player()
	verify(saved.data.ui_scale==125 and saved.data.color_mode==2 and saved.data.caption_size==145,"Saved accessibility settings")
	verify(saved.pad.use==JOY_BUTTON_Y and saved.pad.right==JOY_BUTTON_RIGHT_STICK and saved.remaps.use==KEY_B,"Saved controller aliases and keyboard controls")
	await click("new")
	await click("start")
	await click("site1")
	await pad(JOY_BUTTON_A)
	if not await settle():return
	await pad(JOY_BUTTON_Y)
	await wait(5)
	var visor=shell.world.visor
	verify(shell.world.descent<=0. and visor.ok==Color("a8f6c1") and visor.warn==Color("dcacff"),"Remapped skip and selected visor palette")
	verify(visor.contrast and is_equal_approx(visor.caption_scale,1.45),"Applied contrast and caption size")
	await capture("39-field")
	await pad(JOY_BUTTON_START)
	await click("settings")
	await click("tab:4")
	await click("cycle",2)
	await click("pick:1")
	await inspect("40-amber")
	await click("back")
	await inspect("41-discard")
	await click("ok")
	verify(paused and shell.menu.visible and opt.prefs.data.color_mode==2 and visor.warn==Color("dcacff"),"Discard preserves the active visor")
	await field_graphics()

func exercise():
	if not images or not OS.get_environment("LF_PROFILE").begins_with("/tmp/lf-") or FileAccess.file_exists(Options.STORE):
		printerr("Use a graphical display and a fresh LF_PROFILE under /tmp/lf-")
		quit(2)
		return
	await cold()
	opt=shell.settings
	if verify(shell.archive.list_slots().is_empty(),"Empty profile") and await options() and await bindings():
		if "--preview" not in OS.get_cmdline_user_args() and "--safe-video" not in OS.get_cmdline_user_args():await active()
	finish()
