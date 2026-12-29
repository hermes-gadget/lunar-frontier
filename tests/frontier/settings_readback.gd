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

func options():
	await click("settings")
	await click("tab:4")
	await click("range",0,false,.998)
	await click("apply")
	if not verify(not opt.visible and shell.menu.interface_scale>1.24,"Maximum scale applied"):return false
	await click("settings")
	await inspect("19-display")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	verify(opt.prefs.data.preset==0 and opt.section==1,"Start in Low graphics")
	await inspect("20-low")
	var graphics:Dictionary=opt.prefs.data.duplicate()
	if not await reach("contact"):return false
	await inspect("21-shadow")
	if not opt.prefs.native:
		await pad(JOY_BUTTON_DPAD_RIGHT)
		await pad(JOY_BUTTON_A)
		verify(opt.prefs.data==graphics and opt.modal.is_empty(),"Locked effect keeps preferences")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await inspect("22-scroll")
	await click("tab:1")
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
