extends "res://tests/frontier/panel_metrics.gd"
## Diagnostic only. Switch programme eras to exercise the actual menus,
## but never grant a building, withdraw resources or authorise departure.
const View:=preload("res://scripts/frontier/ui/programme_view.gd")
const Compact:=preload("res://scripts/frontier/ui/orders_compact.gd")

func capture(label:String):
	if label in ["00-title","01-site","02-descent"]:return
	await super.capture(label)

func open_goal(era:int,key:String)->bool:
	var b=w.book
	b.close()
	w.career.era=era
	w.career.refresh(w)
	b.open("orders",{"pick":key})
	await wait(6)
	return verify(b.page=="orders" and b.current().get("id")==key,"Open "+key+" got "+str(b.current().get("id")))

func read_goal(label:String)->String:
	var panel:Dictionary=await sample_panel(label)
	var words:=PackedStringArray()
	for t in panel.texts:words.append(t.s)
	verify(not panel.texts_past_right and not panel.targets_offscreen,"On screen "+label)
	await capture(label)
	return " ".join(words)

func check_controls()->void:
	if not await open_goal(2,"goal/drive"):return
	var b=w.book
	var text:=await read_goal("01-drive")
	verify("{" not in text and "}" not in text,"Replace control names in the driving order")
	if b.compact_instrument():
		verify(text.contains(b.inputs.hint("use")),"Show the current use key")
		await pad(JOY_BUTTON_DPAD_RIGHT)
		text=await read_goal("02-driver")
		verify(text.contains("RT and LT") and "{" not in text,"Use pad controls on the same open goal")
		await tap(KEY_LEFT)

func check_build(era:int,key:String,maker:String,serial:int)->void:
	var b=w.book
	if not await open_goal(era,key):return
	verify(View.build_target(b,b.current())==maker,"Build opens the maker "+maker+" for "+key)
	# Leave the previous design on the least helpful tab.
	b.close()
	b.open("build")
	b.change_tab(b.tabs.find("Utilities")-b.tab)
	verify(b.tabs[b.tab]=="Utilities","Start from Utilities")
	b.close()
	if not await open_goal(era,key):return
	var target:="next/build"
	if not find_box(target).has_area():
		verify(false,"Build control visible for "+key)
		return
	if not await click(target):return
	await wait(7)
	verify(b.page=="build" and b.current().get("id")==maker,"Show "+maker+" after Utilities, got "+str(b.current().get("id")))
	await read_goal("%02d-maker"%serial)
	await tap(KEY_ESCAPE)
	verify(b.visible and b.page=="orders" and b.current().get("id")==key,"Back to "+key)

func check_freight()->void:
	var b=w.book
	if not await open_goal(4,"freight"):return
	var words:=await read_goal("08-freight")
	var primary:="next/primary"
	if b.compact_instrument():
		verify(words.contains(b.current().verb) and words.contains(b.current().aux),"Freight shows both actions")
		verify(Compact.confirm_target(b,b.current())==primary,"Freight displays the actual Enter action")
	if verify(find_box(primary).has_area(),"Mouse reaches freight setup") and await click(primary):
		await wait(6)
		verify(b.page=="dispatch","Freight opens the dispatch console")
		b.back()
		await wait(5)
	var guide:="aux"
	if verify(find_box(guide).has_area(),"Mouse reaches the freight guide") and await click(guide):
		await wait(6)
		verify(b.page=="reference","Freight guide opens the field manual")

func _at(page:String,key:String,tab:=0,mode:="")->bool:
	var b=w.book
	var actual:Array=[b.page,b.current().get("id",""),b.tab,b.context.get("mode","")]
	return verify(b.visible and actual==[page,key,tab,mode],"Expected %s / %s / %d / %s, got %s"%[page,key,tab,mode,actual])

func _back(page:String,key:String,tab:=0,mode:="")->bool:
	await tap(KEY_ESCAPE)
	return _at(page,key,tab,mode)

func check_programme(era:int)->void:
	var b=w.book
	var gateway:=era==7
	var key:="cairn/spine" if gateway else "voyage/0"
	if not await open_goal(era,key):return
	b.change_tab(1-b.tab)
	await wait(6)
	if not _at("orders","orbit_work",1):return
	verify(b.tabs[b.tab]=="Flight","Orbital work replaces surface shipments")
	var words:=await read_goal("09-flight-"+str(era))
	verify("No cargo due" not in words and "Infrastructure qualification" not in words and b.current().verb!="","Flight tab offers the current programme")
	verify(b.current().note in words,"Show "+b.current().note)
	await tap(KEY_ENTER)
	if gateway:
		if not _at("orbit","cairn/spine",0,"programme"):return
		await tap(KEY_ENTER)
		if not _at("orbit","plan/spine",0,"construction"):return
		await tap(KEY_ENTER)
		if not _at("orbit","supply",0,"resupply"):return
		verify(b.context.design=="spine" and not b.current().details.offer,"Spine bill blocked until deployment")
		if not await _back("orbit","plan/spine",0,"construction"):return
		if not await _back("orbit","cairn/spine",0,"programme"):return
	else:
		if not _at("orbit","overview",0,"voyage"):return
		await tap(KEY_DOWN)
		if not _at("orbit","section/0",0,"voyage"):return
		await tap(KEY_ENTER)
		if not _at("orbit","supply",0,"resupply"):return
		verify(b.context.section==0 and not b.current().details.offer,"Keel supply quote makes no commitment")
		if not await _back("orbit","section/0",0,"voyage"):return
	if not await _back("orders","orbit_work",1):return
	b.change_tab(-1)
	_at("orders",key)

func check_residents()->void:
	if not await open_goal(7,"cairn/watch"):return
	if not await click("next/primary"):return
	if not _at("orbit","projects",0,"utilities"):return
	verify(w.book.current().name=="Deploy Cairn","Explain why a watch cannot be invited yet")
	await tap(KEY_ENTER)
	if not _at("orbit","plan/spine",0,"construction"):return
	if not await _back("orbit","projects",0,"utilities"):return
	await _back("orders","cairn/watch")

func check_mars()->void:
	var b=w.book
	for n:int in [1,3,4]:
		var goal:="voyage/"+str(n)
		var row:="check/"+str(n)
		if not await open_goal(8,goal):return
		await tap(KEY_ENTER)
		if not _at("orbit",row,1,"voyage"):return
		await tap(KEY_ENTER)
		if n==1:
			if not _at("port","plan_pad"):return
			verify(b.context.get("checklist",false) and not w.port.in_flight(),"Missing pad opens the actual launch check")
			await tap(KEY_ENTER)
			verify(b.page=="plan" and b.context.get("design")=="pad","Inspect the missing pad bill")
			if not await _back("port","plan_pad"):return
			if not await _back("orbit",row,1,"voyage"):return
		elif n==3:
			if not _at("orbit","projects",0,"utilities"):return
			if not await _back("orbit",row,1,"voyage"):return
		else:
			if not _at("orbit","launch/station",2,"voyage"):return
			verify(b.current().verb=="Checks" and b.current().readout=="Hold","Premature departure only offers checks")
			await tap(KEY_ENTER)
			if not _at("orbit","ready",1,"voyage"):return
		if not await _back("orders",goal):return

func check_promotion()->void:
	var b=w.book
	b.close()
	w.career.era=2
	w.career.refresh(w)
	b.open("orders")
	for i in b.rows.size():
		if b.rows[i].id=="goal/delivery":b.choose(i);break
	if not verify(b.current().id=="goal/delivery","Inspect the Heavy Industry shipment"):return
	b.accept("apply")
	verify(b.tab==1,"Shipment button leads to the shipment tab")
	b.change_tab(-1)
	verify(b.current().id=="goal/delivery","A return within the era restores the same row")
	b.accept("apply")
	w.career.era=3
	w.career.refresh(w)
	b.change_tab(-b.tab)
	verify(b.current().id=="mine/ice","A new era starts on its first open order, not the reused shipment ID")
	b.close()

func exercise():
	RenderingServer.render_loop_enabled=false
	await cold()
	seed(48211)
	if not await fresh():finish();return
	w=shell.world
	w.set_physics_process(false)
	var b=w.book
	b.interface_scale=1. if "--standard" in OS.get_cmdline_user_args() else 1.25
	var stock:Dictionary=w.pilot.cargo.duplicate()
	await check_controls()
	check_promotion()
	await check_build(1,"make/press","press",7)
	await check_build(2,"make/smelter","smelter",3)
	await check_build(6,"make/hydrogen_liquid","cold",4)
	await check_build(6,"make/oxygen_liquid","cold",5)
	await check_build(7,"flight/field","pad",6)
	await check_freight()
	var station:Dictionary=w.orbit.snapshot()
	var port:Dictionary=w.port.snapshot()
	for era in [7,8]:await check_programme(era)
	await check_residents()
	await check_mars()
	verify(w.orbit.snapshot()==station and w.port.snapshot()==port,"No assembly, invitation, booking, cargo or launch from review")
	verify(w.pilot.cargo==stock and not w.port.in_flight(),"Review spends nothing and leaves the ship grounded")
	b.close()
	finish()
