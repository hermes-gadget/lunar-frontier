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

func check_pad(era:int)->void:
	var b=w.book
	if not await open_goal(era,"flight/trial" if era==7 else "flight/mars"):return
	b.change_tab(1-b.tab)
	await wait(6)
	verify(b.tabs[b.tab]=="Flight","Flight tab reflects the required delivery")
	var words:=await read_goal("09-flight-"+str(era))
	verify("No cargo due" not in words and b.current().verb!="","Flight tab offers an action")
	verify(words.contains(w.port.flight_status().hold),"Missing facility visible in flight order")
	await tap(KEY_ENTER)
	await wait(4)
	if verify(b.page=="port" and b.context.get("checklist",false),"Enter reaches flight checks without a pad"):
		verify(b.current().id=="plan_pad" and not w.port.in_flight(),"First hold, never a launch")
		await tap(KEY_ESCAPE)
		verify(b.page=="orders" and b.tab==1,"Back restores the flight tab")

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
	for era in [7,8]:await check_pad(era)
	verify(w.pilot.cargo==stock and not w.port.in_flight(),"Review spends nothing and leaves the ship grounded")
	b.close()
	finish()
