extends "res://tests/frontier/handbook.gd"
## Use the normal Orders and manual bindings in a disposable campaign.

func _find_panel(term:String,id:String,step:int)->bool:
	if not w.book.query.is_empty():await tap(KEY_ESCAPE)
	await type_query(term)
	return _state(id,step)

func _open_and_return(page:String,tab:String,key:String)->bool:
	var b=w.book
	var entry:Dictionary=b.current()
	var query:String=b.query
	await pad(JOY_BUTTON_X)
	if not verify(b.page==page,"Open "+page+" from "+entry.id):return false
	if tab!="" and not verify(b.tabs[b.tab]==tab,"Open "+tab):return false
	if key!="" and not verify(b.current().get("id")==key,"Select "+key):return false
	await pad(JOY_BUTTON_B)
	return _state(entry.id,entry.details.step) and verify(b.query==query,"Back restores the search")

func _references()->bool:
	var b=w.book
	if not await click("row/work") or not _state("work",0):return false
	if not await _open_and_return("desk","","part/frame"):return false
	if not await _find_panel("scan while busy","scan",0):return false
	w.controls.configure({"survey":KEY_J})
	b.rebuild()
	var scanner:String=b.current().description
	if not verify("Survey (J)" in scanner and "keeps running" in scanner,"The scanner guide uses the active binding and allows a running batch"):return false
	w.controls.configure()
	if not await _find_panel("stock basalt","part_basalt",2):return false
	if not await _open_and_return("sources","",""):return false
	if not await _find_panel("move equipment","relocate",0):return false
	if not await _open_and_return("build","Utilities","relocate"):return false
	if not await _find_panel("dismantle","relocate",2):return false
	if not await _open_and_return("build","Utilities","dismantle"):return false
	if not await _find_panel("advance time","forecast",1):return false
	if not await _open_and_return("shift","","1"):return false
	if not await _find_panel("2.0","continuity",0):return false
	if not await _open_and_return("orders","History",""):return false
	await tap(KEY_RIGHT)
	if not _state("continuity",1) or not await _open_and_return("build","Available","oxy_station"):return false
	await tap(KEY_ESCAPE)
	await type_query("launch harrier")
	if not await click("figure/launch/0") or not _state("launch",0):return false
	if not await _open_and_return("orders","Unlocks","7"):return false
	w.career.era=7
	b.rebuild()
	if not await _open_and_return("port","","plan_pad"):return false
	return true

func exercise()->void:
	await cold()
	seed(48211)
	if not await fresh():finish();return
	w=shell.world
	w.book.interface_scale=1.25
	var cargo:Dictionary=w.pilot.cargo.duplicate()
	await wait(65)
	await tap(KEY_TAB)
	if not await pick("instruments") or not await pick("reference"):finish();return
	if not await _references():finish();return
	verify(w.pilot.cargo==cargo and w.work.tool=="" and w.works.sites.is_empty() and w.port.flights==0,
		"Handbook links inspect the game without spending cargo, opening a tool or launching")
	finish()
