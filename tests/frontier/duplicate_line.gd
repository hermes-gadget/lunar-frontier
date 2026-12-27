extends "res://tests/frontier/foundations.gd"
## A second production cell, with local stock and two loose ends.
## Start from an ordinary checkpoint at the end of foundations.gd.
var drawing:Dictionary
const BILL:={"frame":3,"tiles":2,"wire":4,"glass":1}

func choose_copy(point:Vector3)->bool:
	await face(point)
	await tap(KEY_TAB)
	if not await pick("blueprints") or not await pick("0"):return false
	for i in 4:
		if w.work.yaw==0:break
		await tap(KEY_R)
	await wait(12)
	print("STAMP ",w.work.title,"  ",w.work.subtitle)
	return verify(w.work.tool=="stamp","Place design tool")

func select_line()->bool:
	await tap(KEY_TAB)
	if not await pick("blueprints") or not await pick("new"):return false
	for id in [press_id,east]:
		if not await target(id):return false
		await tap(KEY_E)
		await wait(12)
	if not verify(w.work.selection==[press_id,east],"Two pieces in selection order"):return false
	await capture("01-selection")
	await tap(KEY_G)
	if not await pick("save"):return false
	if not verify(w.works.templates.size()==1,"Design recorded"):return false
	drawing=w.works.templates.front().duplicate(true)
	if not verify(drawing.parts.size()==2 and drawing.links.size()==1 and drawing.outside.size()==2,"Internal power, external power and ore"):return false
	await tap(KEY_TAB)
	if not await pick("blueprints"):return false
	await tap(KEY_DOWN)
	await capture("02-design")
	await tap(KEY_P)
	print("PLAN  ",w.book.context,"  ",w.works.target_items(w.book.context))
	if not verify(w.book.page=="plan" and w.works.target_items(w.book.context)==BILL,"All parts and the internal cable"):return false
	await tap(KEY_ENTER)
	await capture("03-bill")
	await close_pages()
	return verify(w.pilot.checklist.get("template",-1)==0,"Design plan pinned")

func make_copy()->bool:
	miner=w.works.nearest("digger",w.actor.position)
	press_id=w.works.nearest("press",w.actor.position)
	east=w.works.nearest("solar",w.works.sites[press_id].pos)
	if not verify(miner>0 and press_id>0 and east>0,"Running line"):return false
	if not await select_line():return false
	var p:Vector3=w.works.sites[press_id].pos
	var anchor:=surface(p+Vector3.RIGHT*10.)
	var approach:=surface(p+Vector3(5,0,6))
	if not await walk(approach,.75,false) or not await choose_copy(anchor):return false
	var carried:Dictionary=w.pilot.cargo.duplicate()
	if not verify(w.work.problem.begins_with("Need ") and w.work.terminals.size()>=2,"Missing stock and loose ends"):return false
	if not verify(w.work._ghost_kind=="assembly" and w.work._ghost.get_child_count()==2,"Full-size projection shows both installations"):return false
	await tap(KEY_R)
	await wait(8)
	var mock:Node3D=w.work._ghost.get_child(1)
	if not verify(mock.global_position.distance_to(w.work._active[1].pos)<.01,"Turn around first piece"):return false
	await tap(KEY_Z)
	await wait(8)
	await tap(KEY_E)
	await capture("04-shortage")
	if not verify(w.pilot.cargo==carried and w.pilot.checklist.n==1 and w.works.count("press")==1,"Failed stamp changes nothing"):return false
	await tap(KEY_ESCAPE)
	if not await cargo(press_id,"frame",3):return false
	if not await harvest("ore",1) or not await craft("wire",1):return false
	if not await harvest("silica",2) or not await craft("glass",1):return false
	if not await harvest("basalt",1) or not await craft("tiles",1):return false
	if not await walk(approach,.75,false) or not await choose_copy(anchor):return false
	if not verify(w.work.problem=="" and w.work._proposal.cost==BILL,"Supply matches the planner"):return false
	await capture("05-build")
	carried=w.pilot.cargo.duplicate()
	for item in BILL:
		carried[item]-=BILL[item]
		if not carried[item]:carried.erase(item)
	var before:int=w.net.links.size()
	await tap(KEY_E)
	await wait(16)
	await tap(KEY_ESCAPE)
	if not verify(w.works.count("press")==2 and w.works.count("solar")==3 and w.net.links.size()==before+1,"New press, solar panel and power lead"):return false
	if not verify(w.pilot.checklist.is_empty() and w.pilot.cargo==carried,"Consume once and unpin"):return false
	var press:int=w.works.nearest("press",anchor)
	var panel:int=w.works.nearest("solar",anchor+Vector3.BACK*12.)
	var link:Dictionary=w.net.links.values().back()
	if not verify(press!=press_id and panel!=east and link.a==panel and link.b==press,"Only the duplicate is wired"):return false
	if not verify(w.net.machines[press].recipe==w.net.machines[press_id].recipe and w.net.machines[press].stock.is_empty() and not w.net.machines[press_id].stock.is_empty(),"Recipe copied, stock left at source"):return false
	await capture("06-copy")
	if not await reload():return false
	if not verify(w.works.templates==[drawing] and w.works.template_bill(0)==BILL and w.net.machines[press].stock.is_empty(),"Library and empty press survive reload"):return false
	return await feed_copy(press,panel)

func feed_copy(press:int,panel:int)->bool:
	var p:Vector3=w.works.sites[press_id].pos
	if not await wire("power",east,panel):return false
	await tap(KEY_ESCAPE)
	if not await walk(surface(p+Vector3(-3,0,7)),.75,false):return false
	await tap(KEY_T)
	if not await pick("belt") or not await target(miner):return false
	await tap(KEY_E)
	for dx in [-5.,5.]:
		await face(surface(p+Vector3(dx,0,4)))
		await wait(8)
		var before:int=w.work.via.size()
		await tap(KEY_G)
		if not verify(w.work.via.size()==before+1,"Route around the existing machine"):return false
	if not await target(press):return false
	if not verify(w.work.via.size()==2 and w.work.problem=="","Belt around first press"):return false
	await capture("07-reconnect")
	await tap(KEY_E)
	await wait(8)
	await tap(KEY_ESCAPE)
	await tap(KEY_TAB)
	if not await pick("shift") or not await pick("5"):return false
	for i in 130:
		await wait(10)
		if w.fast==0:break
	await wait(16)
	await capture("08-online")
	print("DELIVERED  ",w.net.machines[press].stock,"  ",w.net.machines[press].status)
	return verify(w.net.machines[press].stock.get("frame",0)>0 and not w.net.machines[press_id].stock.is_empty(),"Both presses contain their own production")

func exercise():
	if not await join_campaign():
		finish()
		return
	if "--feed" in OS.get_cmdline_user_args():
		miner=w.works.nearest("digger",w.actor.position)
		var site:Vector3=w.works.sites[miner].pos
		press_id=w.works.nearest("press",site)
		east=w.works.nearest("solar",site+Vector3(10,0,12))
		await close_leg(await feed_copy(w.works.nearest("press",site+Vector3.RIGHT*20.),w.works.nearest("solar",site+Vector3(20,0,12))))
	else:await close_leg(await make_copy())
