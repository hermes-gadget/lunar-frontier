extends "res://tests/frontier/first_light.gd"
## Front-end pointer and gamepad audit. Use an empty, disposable LF_PROFILE
## with --rendering-method gl_compatibility -- --quality=low --keep-window.
## Set LF_FRAMES for graphical captures. Headless also exercises live targets.
## Add --archive for a new campaign or --archive --sandbox for field recovery.
const Draft:=preload("res://scripts/frontier/ui/draft.gd")

func capture(label:String):
	var active:=RenderingServer.render_loop_enabled
	if images:RenderingServer.render_loop_enabled=true
	await super.capture(label)
	RenderingServer.render_loop_enabled=active

func panel():
	return shell.settings if shell.settings.visible else shell.menu

func target(id:String,index:=-1,last:=false,fraction:=.5)->Vector2:
	var view=panel()
	var point:=Vector2(-1.,-1.)
	for a in view.areas:
		if a.id!=id or (index>=0 and index!=a.i):continue
		point=root.get_final_transform()*((a.rect.position+a.rect.size*Vector2(fraction,.5))*view.units)
		if not last:break
	verify(point.x>0.,"Pointer target "+id)
	return point

func point_at(p:Vector2):
	var motion:=InputEventMouseMotion.new()
	motion.position=p
	motion.global_position=p
	motion.relative=Vector2(2.,4.)
	event(motion)
	await wait(2)

func click(id:String,index:=-1,last:=false,fraction:=.5):
	var pos:=target(id,index,last,fraction)
	if pos.x<=0.:return
	await point_at(pos)
	press_at(pos)
	await wait(3)

func press_at(pos:Vector2)->void:
	for down:bool in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=pos
		e.global_position=pos
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		event(e)

func inspect(label:String):
	await wait(3)
	await capture(label)
	check_targets(label)

func check_district_key(m,key:String,action:String)->void:
	# Read the actual draw commands. The key font grows on small screens,
	# so measuring Enter at a fixed nominal size can erase the whole gap.
	m.cap_texts.clear()
	m.capturing=true
	var active:=RenderingServer.render_loop_enabled
	RenderingServer.render_loop_enabled=true
	m.queue_redraw()
	await process_frame
	await process_frame
	RenderingServer.render_loop_enabled=active
	m.capturing=false
	for caption in m.cap_texts:
		if caption.s!=action:continue
		for glyph in m.cap_texts:
			if glyph.s!=key or absf(glyph.y-caption.y)>6.:continue
			var edge:float=glyph.x+glyph.w*.5+Draft.key_width(m,key)*.5
			verify(caption.x-edge>=11.-1./m.units,"Separate "+key+" from "+action)
			return
	verify(false,"District row lacks "+key+" and "+action)

func check_targets(label:String)->void:
	var view=panel()
	verify(not view.areas.is_empty(),"Visible controls "+label)
	var bounds:=Rect2(Vector2.ZERO,view.span)
	for a in view.areas:
		verify(bounds.encloses(a.rect),label+" visible "+a.id)
		verify(a.rect.size.x*view.units>=18. and a.rect.size.y*view.units>=18.,label+" usable "+a.id)
		# The thumb overlays the track. A setting row owns separate switches
		# and sliders. All other active regions should be live to the edge.
		for point:Vector2 in [a.rect.position+Vector2.ONE,a.rect.get_center(),a.rect.end-Vector2.ONE]:
			var hit:Dictionary=view.hit(point)
			var same:bool=hit.get("id","")==a.id
			if a.id=="scroll-track" and hit.get("id")=="scroll-thumb":same=true
			if a.id=="row":same=hit.get("i",-1)==a.i
			verify(same,label+" full target "+a.id)

func exercise():
	if not OS.get_environment("LF_PROFILE").begins_with("/tmp/lf-"):
		printerr("Use an empty LF_PROFILE under /tmp/lf-")
		quit(2)
		return
	if not images:
		# Give the dummy 64 px window a physical 960 × 540 layout and keep
		# draw notifications running so pointer tests hit actual controls.
		root.content_scale_size=Vector2i(960,540)
		root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		RenderingServer.render_loop_enabled=true
	await cold()
	var m=shell.menu
	if not verify(m.archive.list_slots().is_empty(),"Empty profile required"):
		finish()
		return
	verify(m.art and m.art.resource_path==m.HEARTH,"New arrival sees the first home")
	check_targets("00-title")
	await click("new")
	await inspect("01-campaign")
	await point_at(target("sandbox"))
	verify(m.page=="new" and m._scheme==0,"Inspecting the sandbox control leaves Campaign intact")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	verify(m._scheme==1,"Stick or D-pad changes mode")
	await inspect("02-sandbox")
	await click("unlimited")
	verify(m._unlimited,"Unlimited switch")
	await inspect("03-unlimited")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await point_at(target("campaign"))
	verify(m._tabs[m.selected]=="start" and m._scheme==1,"Hover keeps the next action and the chosen mode")
	await pad(JOY_BUTTON_A)
	await inspect("04-landing")
	await check_district_key(m,"A","Confirm")
	var seed_before:int=m.world_seed
	await click("site1")
	verify(m.district==1 and m._tabs[m.selected]=="launch","Map pin selects district without launching")
	await inspect("05-committed")
	await click("site4",-1,true)
	verify(m.district==4,"Text row selects district")
	await click("reroll")
	verify(m.world_seed!=seed_before and m.district==4,"Reroll keeps district")
	await inspect("06-seed")
	var new_seed:int=m.world_seed
	await pad(JOY_BUTTON_B)
	verify(m._scheme==1 and m._unlimited,"Back preserves setup")
	await click("campaign")
	verify(m.page=="new" and m._scheme==0 and m._tabs[m.selected]=="start","Click selects Campaign without opening the survey")
	await click("start")
	verify(m.district==4 and m.selected==4 and m.world_seed==new_seed,"Changing mode preserves the surveyed site and seed")
	await tap(KEY_UP)
	await tap(KEY_UP)
	await inspect("07-north")
	await check_district_key(m,"Enter","Select")
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)
	verify(m._tabs[m.selected]=="new","Leaving setup returns to the new expedition command")
	await click("credits")
	await inspect("08-credits")
	await click("back")
	await click("quit")
	await point_at(target("yes"))
	verify(m.selected==0,"Hover alone cannot authorise quitting")
	await inspect("09-confirm")
	await pad(JOY_BUTTON_A)
	verify(m.visible and m._confirm_type=="","Cancel remains the default")
	await click("settings")
	await inspect("10-display")
	var opt=shell.settings
	var panel:=preload("res://scripts/ui/settings_view.gd")
	var prefs=opt.prefs
	var resized:bool=prefs.data.window==0 and opt.get_window().size!=opt.Options.SIZES[prefs.data.resolution]
	verify(panel._target_label(opt,"resolution")==("Target" if resized else ""),"Identify a preferred size different from the live window")
	verify(panel._target_label(opt,"v_sync")==("Target" if prefs.data.v_sync!=prefs.actual_sync else ""),"Identify a VSync preference the renderer did not apply")
	await click("cycle",4)
	verify(opt.modal=="picker","Frame limit picker")
	await inspect("11-limits")
	await click("pick:3")
	verify(opt.prefs.data.cap==3 and opt.modal=="","Choose a limit directly")
	verify(panel._target_label(opt,"cap")=="Pending","Identify an unapplied change on its own row")
	await click("tab:1")
	await click("preset:3")
	verify(opt.prefs.data.preset==3,"Direct Ultra choice")
	await inspect("12-graphics")
	await click("preset:0")
	var initial:int=opt.prefs.data.scale
	await click("more",1)
	verify(opt.prefs.data.preset==4 and opt.prefs.data.scale==initial+5,"Increment scale")
	await click("less",1)
	verify(opt.prefs.data.scale==initial,"Decrement scale")
	await click("cycle",4)
	await inspect("13-aa")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	# Down stays in the current column. Low highlights FXAA on Forward+
	# and Mobile (two columns), or Off on Compatibility (one column).
	var expected_aa:="TAA" if opt.prefs.native else "MSAA 2×"
	verify(opt.modal=="" and opt.prefs.formatted("antialias")==expected_aa,"Choose "+expected_aa+" on "+opt.prefs.renderer)
	await click("tab:2")
	await click("range",0,false,.6)
	verify(opt.prefs.data.Master==60,"Volume scale")
	await inspect("14-sound")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await inspect("15-play")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await click("range",0,false,1.-.002)
	await inspect("16-access")
	verify(opt.prefs.data.ui_scale==125,"Maximum interface size")
	await click("tab:5")
	await inspect("17-bindings")
	await point_at(target("pad",opt.rows.find("use")))
	verify(not opt.bind_pad and opt.selected==0,"Passing over a gamepad binding cannot redirect the next edit")
	await click("key",opt.rows.find("use"))
	verify(opt.modal=="bind" and opt.bound_to=="use","Select a specific binding")
	await inspect("18-assign")
	await tap(KEY_ESCAPE)
	await click("defaults")
	await inspect("19-reset")
	await click("cancel")
	await tap(KEY_ESCAPE)
	await inspect("20-discard")
	await click("ok")
	verify(m.visible and not opt.visible,"Discard returns to title")
	if "--archive" in OS.get_cmdline_user_args():await archive()
	finish()

func archive():
	var m=shell.menu
	var sandbox:="--sandbox" in OS.get_cmdline_user_args()
	await click("new")
	if sandbox:
		await click("sandbox")
		if m._unlimited:await click("unlimited")
	await click("start")
	await click("site4")
	var seed_at_launch:int=m.world_seed
	await click("launch")
	verify(m.landing.get("district")==4 and m.landing.get("seed")==seed_at_launch and not m.landing.restore,"Selected survey accompanies launch")
	if m.page=="loading":await capture("21-loading")
	if not await settle():return
	await tap(KEY_E)
	await wait(6)
	verify(shell.world.sandbox==sandbox and not shell.world.unlimited,"Paid expedition mode")
	verify(shell.world.district==4,"Landing pin reaches its district")
	var visor=shell.world.visor
	verify(visor.is_visible_in_tree(),"Visor active before pause")
	await pad(JOY_BUTTON_START)
	await inspect("22-pause")
	verify(paused and not visor.is_visible_in_tree(),"Controller pause hides the visor")
	var p=shell.photo
	var frozen:float=shell.world.elapsed
	var resume:int=m.selected
	verify(m.allow_photo,"Pause offers the camera in the field")
	await pad(JOY_BUTTON_Y)
	if not verify(p.active and not m.visible and paused,"Pause opens a single finder"):return
	verify(p._finder.pad and not visor.is_visible_in_tree(),"Controller labels and no second HUD")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_DPAD_UP)
	verify(p._dial==p.Dial.EV and p._ev==.25,"D-pad selects and adjusts a stop")
	await pad(JOY_BUTTON_Y)
	verify(p._finder.mode==1,"Y cycles to the thirds grid")
	await pad(JOY_BUTTON_BACK)
	verify(p._study and p._study.body==1,"View opens the Earth study")
	await pad(JOY_BUTTON_B)
	verify(paused and not p.active and m.visible and m.selected==resume and m.page=="pause",
		"Return to the same pause control")
	verify(shell.world.elapsed==frozen and not visor.is_visible_in_tree(),"No live ticks or visor on leaving the finder")
	await click("photo")
	verify(p.active and not p._finder.pad and not p._study,"Pointer opens a live view with mouse labels")
	await tap(KEY_ESCAPE)
	verify(paused and m.visible and m.selected==resume,"Escape returns to pause after a pointer launch")
	await tap(KEY_F12)
	verify(paused and p.active and not m.visible,"Pause accepts its F12 shortcut")
	await pad(JOY_BUTTON_START)
	verify(paused and m.visible and not p.active,"Start closes the finder once")
	await pad(JOY_BUTTON_A)
	verify(not paused and visor.is_visible_in_tree(),"Controller resume restores the visor")
	await tap(KEY_ESCAPE)
	verify(paused and not visor.is_visible_in_tree(),"Keyboard pause hides the visor")
	await tap(KEY_ESCAPE)
	verify(not paused and visor.is_visible_in_tree(),"Keyboard resume restores the visor")
	await tap(KEY_B)
	await pad(JOY_BUTTON_DPAD_DOWN)
	var book=shell.world.book
	var focused:String=book.current().get("id","")
	verify(book.is_visible_in_tree() and not focused.is_empty(),"Catalogue is open")
	await pad(JOY_BUTTON_START)
	await inspect("22-pause-tool")
	verify(paused and not book.is_visible_in_tree(),"Pause does not overlay two menus")
	await tap(KEY_F12)
	verify(not m.allow_photo and not p.active and m.visible,"No viewfinder over an open field tool")
	await pad(JOY_BUTTON_START)
	verify(not paused and book.is_visible_in_tree() and book.current().get("id")==focused,"Return to the focused design")
	await tap(KEY_ESCAPE)
	await pad(JOY_BUTTON_START)
	await click("save")
	await inspect("23-empty")
	await click("slot6")
	verify(not paused and FileAccess.file_exists(m.archive.path_for("slot6")),"Save to manual 06")
	verify(visor.is_visible_in_tree(),"Saving restores the visor")
	await pad(JOY_BUTTON_START)
	await click("save")
	await pad(JOY_BUTTON_DPAD_UP)
	await point_at(target("slot1"))
	await wait(23)
	verify(m._tabs[m.selected]=="slot6","Settled hover cannot redirect a controller save")
	await inspect("24-populated")
	await pad(JOY_BUTTON_A)
	verify(m._confirm_type=="save" and m._arg=="slot6" and m.selected==0,"Safe overwrite prompt")
	await inspect("25-overwrite")
	await pad(JOY_BUTTON_B)
	verify(m._tabs[m.selected]=="slot6","Cancel retains the save row")
	await click("back")
	if sandbox:
		await click("rescue")
		verify(m._confirm_type=="rescue" and m.selected==0,"Recovery defaults to cancel")
		await inspect("26-recovery")
		await pad(JOY_BUTTON_B)
	else:
		verify(not shell.world.survival.can_return() and "rescue" not in m._tabs,"No field recovery before campaign proof")
		await inspect("26-before-proof")
	await click("load")
	await inspect("27-load")
	await click("slot6")
	verify(m._confirm_type=="load" and m.selected==0,"Loading from pause requires confirmation")
	await click("cancel")
	await click("back")
	await click("title")
	await click("yes")
	await inspect("28-continue")
	verify(m.latest=="slot6" and m.recent.sector=="Hollow Highlands","Continue shows actual save metadata")
	# Warm restore can finish in the usual three-frame click delay.
	var button:=target("continue")
	await point_at(button)
	press_at(button)
	verify(shell.loading and m.landing.get("district")==4 and m.landing.get("seed")==seed_at_launch and m.landing.restore,"Continue restores the original survey")
	await capture("29-restoring")
	if not await settle():return
	verify(shell.world.district==4,"Restore same district from title")
