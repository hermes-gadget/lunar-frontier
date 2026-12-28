extends "res://tests/visual/finish_line.gd"
## Exercise the front end with real InputEvents. A separate process can
## repeat this test using --restart and the same private profile.
const Options:=preload("res://scripts/core/options.gd")
const Archive:=preload("res://scripts/storage/archive.gd")
class RefuseSave extends Archive:
	func save(_slot:String,_state:Dictionary,_sector:String,_order:String) -> bool:
		error="The test volume is full."
		return false

var panel
var home
var prefs:Options
var ctl
var before:String


func saved_text() -> String:
	return FileAccess.get_file_as_string(Options.STORE) if FileAccess.file_exists(Options.STORE) else ""


func choose_page(id:String) -> void:
	for i in home._tabs.size():
		if home._tabs[home.selected]==id:break
		pad(JOY_BUTTON_DPAD_DOWN)
	check(home.visible and home._tabs[home.selected]==id,"Reach "+id)
	pad(JOY_BUTTON_A)


func row(id:String) -> void:
	for i in panel.rows.size():
		if panel.rows[panel.selected]==id:break
		pad(JOY_BUTTON_DPAD_DOWN)
	check(panel.visible and panel.rows[panel.selected]==id,"Settings focus on "+id)


func layout_sample(label:String) -> void:
	await tick(4)
	capture(label)
	if not captures:return
	var view=panel if panel.visible else home
	check(not view.areas.is_empty(),"Visible controls for "+label)
	for a in view.areas:
		check(Rect2(Vector2.ZERO,view.span).encloses(a.rect),"On-screen "+label+" "+a.id)


func deliberate_confirm() -> void:
	pad(JOY_BUTTON_DPAD_LEFT)
	pad(JOY_BUTTON_DPAD_LEFT)
	check((panel.choice if panel.visible else home.selected)==0,"Held left keeps Cancel")
	pad(JOY_BUTTON_DPAD_RIGHT)
	pad(JOY_BUTTON_DPAD_RIGHT)
	check((panel.choice if panel.visible else home.selected)==1,"Held right keeps the requested action")


func target(id:String,i:=-1,fraction:=.5) -> Vector2:
	var view=panel if panel.visible else home
	for a in view.areas:
		if a.id==id and (i<0 or i==a.i):
			return root.get_final_transform()*((a.rect.position+a.rect.size*Vector2(fraction,.5))*view.units)
	fail("No pointer target "+id)
	return Vector2.ZERO


func mouse_press(at:Vector2,pressed:bool,which:=MOUSE_BUTTON_LEFT) -> void:
	var e:=InputEventMouseButton.new()
	e.position=at
	e.global_position=at
	e.button_index=which
	e.pressed=pressed
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func click_target(id:String,i:=-1) -> void:
	var at:=target(id,i)
	mouse_press(at,true)
	mouse_press(at,false)
	await tick(3)


func pointer_flow() -> void:
	await click_target("settings")
	check(panel.visible,"Mouse opens Settings")
	if not panel.visible:return
	await click_target("tab:2")
	check(panel.section==2,"Mouse selects Sound")
	if panel.section!=2:return
	var at:=target("range",0,.6)
	mouse_press(target("range",0,.2),true)
	check(prefs.data.Master==20,"Start slider drag")
	var motion:=InputEventMouseMotion.new()
	motion.position=at
	motion.global_position=at
	Input.parse_input_event(motion)
	Input.flush_buffered_events()
	check(prefs.data.Master==60,"Continue slider drag")
	tap(KEY_ESCAPE)
	mouse_press(at,false)
	check(panel.modal=="discard" and panel._drag.is_empty(),"Escape releases the mouse slider")
	await tick(3)
	await click_target("cancel")
	await click_target("tab:5")
	await click_target("key",7)
	check(panel.modal=="bind" and panel.bound_to=="use","Mouse selects the correct binding")
	mouse_press(at,true,MOUSE_BUTTON_MIDDLE)
	mouse_press(at,false,MOUSE_BUTTON_MIDDLE)
	check(ctl.keys.use==-MOUSE_BUTTON_MIDDLE,"Bind a mouse button")
	await tick(3)
	await click_target("back")
	await click_target("ok")
	check(not panel.visible and ctl.keys.use==KEY_E,"Discard restores previous mouse and keyboard maps")
	check_live()


func check_live() -> void:
	check(ctl.buttons.use==JOY_BUTTON_Y and ctl.buttons.build==JOY_BUTTON_X,"Interaction swaps with build")
	check(ctl.keys.survey==KEY_B and ctl.keys.build==KEY_G,"Survey swaps with build independently")
	check(ctl.buttons.pause==JOY_BUTTON_START and ctl.keys.pause==KEY_ESCAPE,"Pause always available")
	check(ctl.buttons.north==-1 and ctl.buttons.action==-1,"Analogue controls retained")
	check(is_equal_approx(ctl.deadzone,.17) and is_equal_approx(ctl.vibration,.55),"Controller sensitivity and feedback")
	check(is_equal_approx(root_app.audio.levels.Master,.81),"Mixer retained")
	check(prefs.data.ui_scale==125 and prefs.data.caption_size==145,"Accessible sizes retained")
	check(prefs.data.color_mode==2 and prefs.data.contrast,"Status palette and contrast")
	check(prefs.data.motion==0 and not prefs.data.flashes and not prefs.data.view_hands,"Reduced motion options")
	check(prefs.data.horizon==90 and home.reduction,"Full cabin stabilisation and static title")
	if not prefs.safe:check(prefs.data.preset==4 and prefs.data.scale==85,"Custom resolution scale")
	if prefs.safe:check(prefs.data.preset==0 and prefs.data.window==0,"Safe launch ignores custom graphics")


func bind_controls() -> void:
	choose_page("settings")
	pad(JOY_BUTTON_LEFT_SHOULDER)
	check(panel.section==5 and panel.bind_pad,"Left shoulder wraps to pad bindings")
	row("north")
	pad(JOY_BUTTON_A)
	check(panel.modal.is_empty(),"Analog stick remains reserved")
	row("pause")
	pad(JOY_BUTTON_A)
	check(panel.modal.is_empty(),"Pause remains reserved")
	row("use")
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_START)
	check(panel.modal.is_empty() and not prefs.changed(),"Menu cancels a remap")
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_X)
	check(panel.modal.is_empty() and not prefs.changed(),"Same button causes no pending change")
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_Y)
	check(ctl.buttons.use==JOY_BUTTON_Y and ctl.buttons.build==JOY_BUTTON_X,"Bind beats reset and resolves conflict")
	check("Construction moved" in panel.message,"Show the other action affected by the swap")
	pad(JOY_BUTTON_DPAD_LEFT)
	pad(JOY_BUTTON_DPAD_LEFT)
	check(not panel.bind_pad,"Repeated left selects the keyboard column")
	row("survey")
	pad(JOY_BUTTON_A)
	tap(KEY_F5)
	check(panel.modal=="bind" and ctl.keys.survey==KEY_G,"Quicksave reserved")
	tap(KEY_B)
	check(ctl.keys.survey==KEY_B and ctl.keys.build==KEY_G,"Keyboard collision resolved")
	check("Construction moved" in panel.message,"Successful remap clears the previous error")
	await layout_sample("swaps")
	row("pause")
	var offset:int=panel.first
	pad(JOY_BUTTON_LEFT_SHOULDER)
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	check(panel.rows[panel.selected]=="pause" and panel.first==offset,"Returning to Controls restores the scrolled action")
	check(not panel.bind_pad,"Returning by shoulder preserves the edited keyboard column")
	pad(JOY_BUTTON_X)
	check(home.visible and home._tabs[home.selected]=="settings","Apply returns to Settings entry")


func customise() -> void:
	choose_page("settings")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	row("preset")
	pad(JOY_BUTTON_DPAD_RIGHT if prefs.data.preset==0 else JOY_BUTTON_DPAD_LEFT)
	check(prefs.data.preset==1,"Apply Medium")
	row("scale")
	pad(JOY_BUTTON_DPAD_LEFT)
	check(prefs.data.preset==4,"Fine adjustment marks Custom")
	tap(KEY_TAB)
	row("Master")
	tap(KEY_LEFT)
	check(is_equal_approx(root_app.audio.levels.Master,.81),"Immediate volume preview")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	row("deadzone")
	pad(JOY_BUTTON_DPAD_RIGHT)
	row("rumble")
	pad(JOY_BUTTON_DPAD_LEFT)
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	row("ui_scale")
	for i in 5:pad(JOY_BUTTON_DPAD_RIGHT)
	row("contrast")
	pad(JOY_BUTTON_A)
	pad(JOY_BUTTON_DPAD_RIGHT)
	check(prefs.data.contrast,"Holding right cannot toggle an enabled switch off")
	row("color_mode")
	for i in 2:pad(JOY_BUTTON_DPAD_RIGHT)
	row("subtitles")
	pad(JOY_BUTTON_A)
	row("caption_size")
	pad(JOY_BUTTON_DPAD_RIGHT)
	check(prefs.data.caption_size==100,"Disabled captions ignore size input")
	pad(JOY_BUTTON_DPAD_UP)
	pad(JOY_BUTTON_A)
	row("caption_size")
	for i in 9:pad(JOY_BUTTON_DPAD_RIGHT)
	await layout_sample("captions")
	row("motion")
	for i in 16:pad(JOY_BUTTON_DPAD_LEFT)
	row("horizon")
	for i in 9:pad(JOY_BUTTON_DPAD_RIGHT)
	row("flashes")
	pad(JOY_BUTTON_A)
	row("view_hands")
	pad(JOY_BUTTON_A)
	await layout_sample("comfort")
	pad(JOY_BUTTON_X)
	check(not panel.visible and home.visible,"Apply from controller")
	check_live()
	if prefs.preview or prefs.safe:
		check(saved_text()==before,"Temporary settings leave disk untouched")
	else:
		var fresh:=Options.new()
		fresh.load_player()
		check(saved_text()!="" and fresh.data==prefs.data,"Disk cycle retains all preferences")
		check(fresh.pad==prefs.pad and fresh.remaps==prefs.remaps,"Disk cycle retains both control maps")


func paused_flow() -> void:
	pad(JOY_BUTTON_DPAD_DOWN)
	pad(JOY_BUTTON_A)
	await wait_game()
	if not game:
		fail("Start sandbox from controller")
		return
	check(game.unlimited,"Unlimited supplies")
	check(game.visor.contrast and game.visor.captions and is_equal_approx(game.visor.caption_scale,1.45),"Caption and contrast settings reach visor")
	check(game.visor.color_ok==Color("a8f6c1") and not game.visor.pulses,"Palette and reduced alerts reach visor")
	check(is_zero_approx(game.actor.view_motion) and not game.show_hands and is_equal_approx(game.stabilise,.9),"Motion controls reach player")
	pad(JOY_BUTTON_START)
	var time:float=game.elapsed
	check(paused and home.visible,"Pause on remapped pad")
	choose_page("settings")
	pad(JOY_BUTTON_Y)
	deliberate_confirm()
	pad(JOY_BUTTON_A)
	check(ctl.buttons.use==JOY_BUTTON_X and prefs.data.ui_scale==100,"Defaults preview")
	pad(JOY_BUTTON_B)
	check(panel.modal=="discard","Confirm discard after reset")
	await layout_sample("discard")
	deliberate_confirm()
	pad(JOY_BUTTON_A)
	check(home.visible and home._tabs[home.selected]=="settings","Pause menu focus restored")
	await tick(64)
	check(paused and time==game.elapsed,"No simulation time in settings")
	check_live()
	pad(JOY_BUTTON_START)
	check(not paused,"Menu resumes the session")
	await tick(5)
	pad(JOY_BUTTON_START)
	choose_page("save")
	pad(JOY_BUTTON_DPAD_UP)
	check(home._tabs[home.selected]=="slot6","Manual slot list wraps")
	pad(JOY_BUTTON_A)
	check(not paused and FileAccess.file_exists(root_app.archive.path_for("slot6")),"Save to the intended slot")
	pad(JOY_BUTTON_START)
	choose_page("save")
	pad(JOY_BUTTON_DPAD_UP)
	pad(JOY_BUTTON_A)
	check(home._confirm_type=="save" and home._arg=="slot6","Overwrite requires confirmation")
	deliberate_confirm()
	await layout_sample("overwrite")
	var previous=root_app.archive
	root_app.archive=RefuseSave.new()
	pad(JOY_BUTTON_A)
	root_app.archive=previous
	check("test volume" in home.message and home._tabs[home.selected]=="slot6","A failed overwrite keeps focus on the original slot")
	pad(JOY_BUTTON_B)
	for action:String in ["load","rescue","title","quit"]:
		choose_page(action)
		if action=="load":pad(JOY_BUTTON_A)
		check(home._confirm_type==action and home.selected==0,"Safe default for "+action)
		deliberate_confirm()
		pad(JOY_BUTTON_B)
		if action=="load":pad(JOY_BUTTON_B)
		check(paused and home.page=="pause" and home._tabs[home.selected]==action,"Cancel returns to "+action)
	await layout_sample("pause")
	tap(KEY_ESCAPE)
	check(not paused,"Esc still resumes")


func _run() -> void:
	if "lf-replay-" not in OS.get_user_data_dir():
		fail("Use an isolated lf-replay- test profile")
		quit(1)
		return
	await boot()
	panel=root_app.settings
	home=root_app.menu
	prefs=root_app.options
	ctl=root_app.controls
	before=saved_text()
	var args:=OS.get_cmdline_user_args()
	if "--restart" in args:
		check_live()
		check(before!="" and saved_text()==before,"Restart preserves the original settings")
	else:
		if home.latest!="" or before!="":
			fail("Use a fresh settings profile")
			await root_app.shutdown(1)
			return
		pad(JOY_BUTTON_B)
		check(home._confirm_type=="quit" and home.selected==0,"Back opens quit safely")
		deliberate_confirm()
		pad(JOY_BUTTON_B)
		choose_page("credits")
		check(home.page=="credits","Controller reaches credits")
		tap(KEY_ESCAPE)
		check(home.page=="title" and home._tabs[home.selected]=="credits","Esc returns focus")
		await bind_controls()
		await customise()
		await layout_sample("title")
		await pointer_flow()
		choose_page("new")
		pad(JOY_BUTTON_RIGHT_SHOULDER)
		pad(JOY_BUTTON_DPAD_RIGHT)
		check(home._scheme==1,"Repeated right leaves Sandbox selected")
		pad(JOY_BUTTON_DPAD_DOWN)
		pad(JOY_BUTTON_A)
		pad(JOY_BUTTON_DPAD_RIGHT)
		check(home._scheme==1 and home._unlimited,"Controller reaches optional sandbox mode")
		await layout_sample("mode")
		if "--title-only" not in args:await paused_flow()
	print("Settings and controller access. Checks ",checks," Errors ",failed)
	await root_app.shutdown(int(failed>0))
