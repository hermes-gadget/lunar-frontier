extends "res://tests/frontier/front_panel.gd"
## Exercise preview and selection independently of the slower world startup.
## Use an empty /tmp/lf- profile with --keep-window and optional --large.

func exercise()->void:
	if not images or not OS.get_environment("LF_PROFILE").begins_with("/tmp/lf-"):
		printerr("A graphical display and empty /tmp/lf- profile are required.")
		quit(2)
		return
	await cold()
	var m=shell.menu
	if not verify(m.archive.list_slots().is_empty(),"Fresh profile"):finish();return
	if "--large" in OS.get_cmdline_user_args():m.interface_scale=1.25
	if not verify(m.sections.size()==m.Regions.DISTRICTS.size(),"Section for every district"):finish();return
	var stale:Array=m.landings.duplicate(true)
	stale[1][0]+=1.
	verify(m.Profile.Section.read(stale).is_empty(),"Do not show a stale profile after a survey change")
	for section:Dictionary in m.sections:
		var trace:PackedVector2Array=section.trace
		verify(trace.size()==201 and trace[100].x==.5,"Sample at the exact landing centre")
		var valid:=true
		for p in trace:
			if not p.is_finite() or p.y<0. or p.y>1.:valid=false
		verify(valid,"Entire 4 km trace fits the shared vertical range")
	await wait(14)
	await inspect("01-title")
	await tap(KEY_ENTER)
	await inspect("02-campaign")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	verify(m._scheme==1 and m._unlimited,"Enable unrestricted building")
	await inspect("03-unlimited")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	if not verify(m.page=="district","Open the survey"):finish();return
	await inspect("04-bench")
	await pad(JOY_BUTTON_DPAD_DOWN)
	verify(m.district==0 and m.selected==1,"Preview before accepting")
	await inspect("05-ridge")
	await pad(JOY_BUTTON_A)
	verify(m.district==1 and m._tabs[m.selected]=="launch","Select without launching")
	await inspect("06-selected")
	await tap(KEY_UP)
	var before:int=m.world_seed
	await tap(KEY_ENTER)
	verify(m.world_seed!=before and m.district==1,"Reroll changes only the seed")
	await inspect("07-reroll")
	for i in range(2,5):
		await point_at(target("site%d"%i))
		verify(m.district==1 and m.selected==i,"Inspect pin without selecting "+str(i))
		await inspect("08-preview-%d"%i)
	await click("site4",-1,true)
	verify(m.district==4 and m._tabs[m.selected]=="launch","Accept from the text list")
	await inspect("09-highlands")
	# Use the menu's public entry point to keep each stage visible for a
	# frame without starting a second game in a partial save fixture.
	m.begin_loading("Synchronising suit and vehicle systems","unlimited")
	m.progress=.64
	await capture("10-landing")
	verify(m.areas.is_empty() and m.landing.district==4 and m.landing.seed==m.world_seed,"Scans follow the committed site")
	verify(not m.landing.restore and m.landing.unlimited and m.landing.sandbox,"Sandbox metadata")
	await pad(JOY_BUTTON_B)
	await tap(KEY_ENTER)
	verify(m.page=="loading" and not shell.loading,"Loading intercepts stale launch and cancel input")
	var record:={"district":2,"seed":123456,"sandbox":false,"unlimited":false,"pilot":{}}
	m.begin_loading("Restoring settlement","restore",record)
	record.clear()
	verify(m.landing.district==2 and m.landing.seed==123456 and m.landing.restore,"Archived origin replaces the last selection")
	verify(not m.landing.sandbox and not m.landing.has("pilot"),"No archived actor data retained")
	await capture("11-restore")
	m.begin_loading("Restoring settlement","restore",{"district":-1})
	verify(m.landing.is_empty(),"Unknown origin never borrows a district")
	m.begin_loading("Reading the polar survey")
	verify(m.landing.is_empty(),"Fixed-region loader")
	await capture("12-fixed")
	m.begin_loading("Reading the polar survey","campaign")
	m.show_home()
	verify(m.landing.is_empty(),"Back at the title releases the previous destination")
	await inspect("13-return")
	finish()
