extends "res://tests/visual/finish_line.gd"
## Exercise the same title settings controls on a real window or under
## headless. The error fixture refuses writes without touching the disk.
const Options:=preload("res://scripts/core/options.gd")
class RefuseWrite extends Options:
	func write() -> bool:
		return false

var prefs:Options
var panel
var size_before:Vector2i
var pos_before:Vector2i
var mode_before:Window.Mode
var cap_before:int
var sync_before:int


func open_trial() -> void:
	prefs.data.window=0
	prefs.data.resolution=1 if prefs.previous.resolution!=1 else 2
	prefs.data.cap=1
	prefs.data.v_sync=0 if prefs.previous.v_sync!=0 else 1
	pad(JOY_BUTTON_X)
	await tick(4)
	check(panel.modal=="video" and prefs.trial_remaining>0.,"Open a timed display trial")
	if prefs._has_screen:
		check(root.size==Options.SIZES[prefs.data.resolution],"Apply an actual window size before committing")
	check(not prefs._old_video.is_empty(),"Capture previous window")


func restored() -> void:
	check(panel.visible and panel.modal.is_empty(),"Return to Settings")
	check(root.size==size_before and root.position==pos_before and root.mode==mode_before,"Restore previous window bounds and mode")
	check(not prefs.video_dirty() and prefs._old_video.is_empty(),"Roll back display fields and clear trial")
	check(Engine.max_fps==cap_before,"Restore frame cap")
	check(prefs.actual_sync==sync_before,"Restore VSync")


func exercise() -> void:
	prefs=RefuseWrite.new()
	prefs.load_player()
	root_app.menu.hide()
	panel=root_app.settings
	panel.open(prefs,root_app.controls,root_app.audio)
	await tick(4)
	size_before=root.size
	pos_before=root.position
	mode_before=root.mode
	cap_before=Engine.max_fps
	sync_before=prefs.actual_sync
	await open_trial()
	capture("display_trial")
	pad(JOY_BUTTON_B)
	await tick(5)
	restored()
	await open_trial()
	panel._trial_end=Time.get_ticks_msec()-1
	await tick(5)
	restored()
	await open_trial()
	pad(JOY_BUTTON_A)
	await tick(5)
	restored()
	check("Unable to write" in panel.message,"Failed persistence is visible")
	capture("write_failed")
	prefs.cancel()
	prefs.data.screen=prefs.monitor_count+4
	pad(JOY_BUTTON_X)
	await tick(4)
	check(panel.modal.is_empty() and not prefs.video_dirty(),"Reject an absent monitor without a trial")
	if panel.modal=="video":pad(JOY_BUTTON_B)
	if prefs._has_screen:
		var bounds:=DisplayServer.screen_get_usable_rect(root.current_screen)
		if bounds.size.x<3840 or bounds.size.y<2160:
			prefs.data.resolution=Options.SIZES.size()-1
			pad(JOY_BUTTON_X)
			await tick(4)
			check(panel.modal.is_empty() and not prefs.video_dirty(),"Do not silently clamp an unsupported request")
			check(root.size==size_before,"Leave the previous window intact")
			capture("unavailable")
			if panel.modal=="video":pad(JOY_BUTTON_B)
		await open_trial()
		root.size=Options.SIZES[0]
		await tick(3)
		pad(JOY_BUTTON_A)
		await tick(4)
		restored()
		check("could not use" in panel.message,"Refuse a mode changed outside the trial")
	if prefs.preview or prefs.safe or "lf-replay-" in OS.get_user_data_dir():
		prefs=root_app.options
		panel.open(prefs,root_app.controls,root_app.audio)
		await open_trial()
		pad(JOY_BUTTON_A)
		await tick(3)
		check(not panel.visible and root_app.menu.visible,"Accepted display returns to the menu")
		check(not prefs.video_dirty() and prefs._old_video.is_empty(),"Keep the accepted mode")
		check(Engine.max_fps==Options.FPS[prefs.data.cap],"Cap takes effect after confirmation")
		if not prefs.preview and not prefs.safe:
			var loaded:=Options.new()
			loaded.load_player()
			check(loaded.data.resolution==prefs.data.resolution and loaded.data.cap==prefs.data.cap,
				"Confirmed video settings survive disk reload")


func _run() -> void:
	await boot()
	await exercise()
	print("Display recovery. Checks ",checks," Errors ",failed)
	await root_app.shutdown(int(failed>0))
