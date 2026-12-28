extends "res://tests/frontier/front_panel.gd"
## Same-frame input races. Run headless with an isolated --preview profile.

func exercise():
	if images or "--preview" not in OS.get_cmdline_user_args() or not OS.get_environment("LF_PROFILE").begins_with("/tmp/lf-"):
		printerr("Use a disposable headless preview profile")
		quit(2)
		return
	root.content_scale_size=Vector2i(960,540)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	RenderingServer.render_loop_enabled=true
	await cold()
	await click("new")
	await click("sandbox")
	var stale:=target("unlimited")
	key(KEY_Q,true)
	press_at(stale)
	key(KEY_Q,false)
	var menu=shell.menu
	verify(menu._scheme==0 and not menu._unlimited and menu.selected==0,"Campaign ignores the former Sandbox switch")
	await tap(KEY_ESCAPE)
	await click("settings")
	await click("tab:4")
	var opt=shell.settings
	var prefs=opt.prefs
	var blank:=target("row",1,false,.55)
	press_at(blank)
	verify(opt.selected==1 and not prefs.data.contrast,"Blank space inspects contrast")
	await click("cycle",1)
	verify(prefs.data.contrast,"Rocker still toggles contrast")

	var down:=InputEventMouseButton.new()
	down.position=target("range",0,false,.998)
	down.button_index=MOUSE_BUTTON_LEFT
	down.pressed=true
	event(down)
	verify(opt._drag=="ui_scale" and prefs.data.ui_scale==125,"Begin scale drag")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await point_at(target("range",0,false,.01))
	down.pressed=false
	event(down)
	verify(opt.selected==1 and opt._drag=="" and prefs.data.ui_scale==125 and is_equal_approx(opt.interface_scale,1.25),"Controller ends drag before later motion")

	prefs.data.resolution=1 if prefs.previous.resolution!=1 else 2
	opt.secondary()
	if verify(opt.modal=="video","Start display trial"):
		opt._trial_end=Time.get_ticks_msec()-1
		key(KEY_ENTER,true)
		key(KEY_ENTER,false)
		verify(opt.visible and opt.modal=="" and not prefs.video_dirty() and prefs._old_video.is_empty(),"Late Enter rolls back before process")
		verify(prefs.data.contrast and prefs.changed(),"Unrelated edits remain pending")
	finish()
