extends "res://tests/frontier/interface.gd"
## Run with --fixed-fps 60 --rendering-method gl_compatibility, a disposable
## LF_PROFILE and optional LF_FRAMES. Add --large after -- to check 125%.

const ServiceSheet:=preload("res://scripts/frontier/ui/route_sheet.gd")

func click(key:String,double:=false)->bool:
	if images:return await super.click(key,double)
	# Headless runs have no canvas or hit regions. Exercise the same dispatch
	# while retaining real keyboard and controller events throughout the test.
	var b=w.book
	if key.begins_with("tool/"):b.projects.option(b,key)
	else:
		if key.begins_with("row/") and not await _row(key.get_slice("/",1)):return false
		b.accept(key)
	await wait(3)
	return true

func _sheet(name:String)->void:
	await wait(5)
	await capture(name)
	var b=w.book
	if not images:
		verify(b.visible and b.current().verb!="",name+" active")
		return
	var frame:=Rect2(Vector2.ZERO,b.span)
	var fit:bool=b.visible
	var pixels:float=b.units*root.get_final_transform().y.length()
	for area in b.areas:
		fit=fit and frame.encloses(area.rect)
		if area.id in ["scroll-thumb","scroll-prev","scroll-next","prev","next"] or area.id.begins_with("tool/browse/") or area.id.ends_with("/less") or area.id.ends_with("/more"):
			var short_side:float=minf(area.rect.size.x,area.rect.size.y)
			verify(short_side*pixels>=24.,name+" usable at window scale "+area.id)
	verify(fit and find_box("apply").has_area(),name+" actions on the page")
	verify(not b.note_count,name+" instructions fit without paging")

func _row(key:String)->bool:
	for i in w.book.rows.size():
		if w.book.current().id==key:return true
		await pad(JOY_BUTTON_DPAD_DOWN)
	var b=w.book
	return verify(false,"Reach %s in %s / %s tab %d, at %s in %s"%[key,w.work.tool,b.page,b.tab,b.current().get("id",""),b.rows.map(func(e):return e.id)])

func _routes()->bool:
	var b=w.book
	var kit=w.work
	await tap(KEY_T)
	if not await click("tool/browse/1"):return false
	verify(b.visible and b.current().id=="belt" and kit.tool=="","Inspect without equipping")
	if not await click("tool/browse/-1"):return false
	for kind in ["power","belt","lift","pipe"]:
		if not await _row(kind):return false
		await _sheet("10-"+kind)
	if not await click("row/lift"):return false
	if not verify(kit.kind=="lift" and not b.visible,"Equip a lift in one click"):return false
	await tap(KEY_Q)
	if not await click("tool/tier/5"):return false
	if not verify(kit.tier==5 and b.current().id=="tier","Choose the fastest tier"):return false
	await _sheet("11-fast")
	if not await click("tool/filter"):return false
	await tap(KEY_RIGHT)
	if not verify(b.current().id=="filter" and kit.filter!="","Choose a product with the keyboard"):return false
	await _sheet("12-filter")
	if not await click("tool/tier/3"):return false
	await pad(JOY_BUTTON_DPAD_LEFT)
	if not verify(kit.tier==2 and kit.filter!="","Change tier and keep the product"):return false
	await close_pages()
	await pad(JOY_BUTTON_B)
	await tap(KEY_T)
	if not await _row("lift"):return false
	verify(b.current().details.rate==w.net.material_cost("lift",24,kit.tier),"Quote the retained tier")
	await _sheet("13-quote")
	if not await click("row/power"):return false
	await tap(KEY_Q)
	if not verify(b.current().id=="elevation","Power tools start at the support height"):return false
	for row in b.rows:verify(row.id not in ["east","north"],"Link controls correspond to a route setting")
	if not await click("tool/elevation/more"):return false
	verify(is_equal_approx(kit.waypoint_height(),4.70),"Raise the next support")
	await _sheet("14-mast")
	await pad(JOY_BUTTON_X)
	verify(is_equal_approx(kit.waypoint_height(),4.45),"Reset restores the default power height")
	for i in 18:await tap(KEY_LEFT)
	verify(is_equal_approx(kit.waypoint_height(),.6),"Reach the support stop")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	verify(is_equal_approx(kit.waypoint_height(),.7),"First step above power minimum")
	await _sheet("15-stop")
	await pad(JOY_BUTTON_DPAD_DOWN)
	if not await click("next"):return false
	await _sheet("16-section")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await _sheet("17-section-up")
	await pad(JOY_BUTTON_X)
	await _sheet("18-open")
	await close_pages()
	await pad(JOY_BUTTON_B)
	return true

func _earth()->bool:
	var b=w.book
	await tap(KEY_B)
	var goal:int=b.tabs.size()-1
	var group:="tab/"+str(goal)
	if images:
		await _sheet("18a-build-groups")
		for hop in b.tabs.size():
			if find_box(group).has_area():break
			var next:int=-1
			for area in b.areas:
				if str(area.id).begins_with("tab/"):
					next=maxi(next,int(str(area.id).get_slice("/",1)))
			if not verify(next>b.tab and next<goal,"Next page is an on-screen Build control"):return false
			if not await click("tab/"+str(next)):return false
			if not verify(b.tab==next,"Build moves to the first group on the next page"):return false
			await wait(5)
			await capture("18b-build-page-%02d"%hop)
			var canvas:=Rect2(Vector2.ZERO,b.span)
			for hit in b.areas:verify(canvas.encloses(hit.rect),"Build page control on screen "+str(hit.id))
			verify(find_box("tab/"+str(next)).has_area(),"Selected Build group is visible")
			verify(find_box("apply").has_area()==(not b.rows.is_empty()),"Offer Place only for a nonempty group")
			verify(not b.note_count,"Build page instructions fit")
	if not await click("tab/"+str(b.tabs.size()-1)):return false
	for key in ["links","earth","dismantle","sample","settings"]:
		if not await _row(key):return false
		await _sheet("19-"+key)
	if not await pick("earth"):return false
	for key in ["dig","fill","grade","tunnel","roadheader"]:
		if not await _row(key):return false
		await _sheet("20-"+key)
	if not await click("row/tunnel"):return false
	await tap(KEY_Q)
	if not verify(b.current().id=="width","Tunnel width selected"):return false
	await _sheet("21-width")
	if not await click("tool/width/more"):return false
	if not await click("tool/grade"):return false
	for j in 4:await tap(KEY_LEFT)
	verify(w.work.size_m.x==7. and is_equal_approx(w.work.slope,-.2),"Independent width and grade")
	await _sheet("22-down")
	if not await click("aux"):return false
	await tap(KEY_RIGHT)
	await _sheet("23-up")
	if not await click("tool/length"):return false
	for i in 7:await tap(KEY_LEFT)
	await _sheet("24-short")
	await pad(JOY_BUTTON_X)
	if not await _row("east"):return false
	for i in 3:await tap(KEY_RIGHT)
	if not await click("tool/north"):return false
	await pad(JOY_BUTTON_DPAD_LEFT)
	await _sheet("25-footprint")
	if not await click("tool/elevation"):return false
	await pad(JOY_BUTTON_DPAD_RIGHT)
	verify(w.work.nudge==Vector3(.75,0.,.25) and w.work._offset==-.25,"Adjust all three tunnel offsets")
	await _sheet("26-elevation")
	if not await _row("reset"):return false
	await _sheet("27-presets")
	await pad(JOY_BUTTON_A)
	verify(w.work.size_m==Vector3(6.,5.,8.) and w.work.slope==0. and w.work.nudge==Vector3.ZERO and w.work._offset==-.5,"Default profile restored")
	await close_pages()
	await pad(JOY_BUTTON_B)
	return true

func _roadheader()->bool:
	await look(-.85,-.17)
	await tap(KEY_B)
	if not await pick("earth") or not await pick("roadheader"):return false
	await wait(16)
	if not verify(w.work.problem=="","Roadheader placement: "+w.work.problem):return false
	await tap(KEY_E)
	await wait(9)
	if not verify(w.works.count("roadheader")==1,"Install the roadheader"):return false
	var skid:int=w.works.sites.keys().back()
	w.book.open("station",{"id":skid})
	if not await pick("mole/survey"):return false
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not verify(w.book.visible and w.book.current().id=="mode","Review the projected pass"):return false
	await _sheet("30-drive")
	if not await click("tool/count"):return false
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await _sheet("31-extended")
	if not await click("tool/mode"):return false
	await pad(JOY_BUTTON_A)
	if not verify(w.work.course.mode=="grade" and w.work.course.count==7,"Grade without losing length"):return false
	await _sheet("32-pad")
	if not await click("tool/grade"):return false
	await pad(JOY_BUTTON_DPAD_LEFT)
	await _sheet("33-pad-grade")
	if not await click("tool/lift"):return false
	for i in 5:await tap(KEY_LEFT)
	await _sheet("34-floor")
	verify(w.work.course.lift==-6,"Lower the launch bed")
	verify(not w.net.machines[skid].has("drive"),"No pass committed by the drawing")
	await close_pages()
	await pad(JOY_BUTTON_B)
	return true

func _actions()->bool:
	var b=w.book
	var skid:int=w.works.sites.keys().back()
	b.open("tools")
	await wait(4)
	if not await click("tab/2") or not await _row("undo"):return false
	verify(b.current().details.ids==[skid],"Preview the actual last build")
	await _sheet("40-undo")
	await close_pages()
	for tool in ["sample","selection","dismantle"]:
		w.work.select(tool)
		await tap(KEY_Q)
		if not await click("tab/0") or not await _row("isolate"):return false
		for row in b.rows:verify(row.id not in ["east","north","elevation","paint","style"],"No unused construction settings for "+tool)
		if tool=="selection":
			await pad(JOY_BUTTON_A)
			verify(not is_inf(w.hab_view._cut) and b.visible and w.work.tool=="selection","Cut through a storey without losing the box tool")
			await pad(JOY_BUTTON_X)
			verify(is_inf(w.hab_view._cut),"Restore the whole building without abandoning selection")
		await close_pages()
		await pad(JOY_BUTTON_B)
	if not verify(w.works.record([skid])=="","Record the installed machine"):return false
	w.work.select("stamp","",0)
	await tap(KEY_Q)
	if not await _row("east"):return false
	await pad(JOY_BUTTON_DPAD_RIGHT)
	if not await click("tool/elevation"):return false
	await pad(JOY_BUTTON_DPAD_LEFT)
	verify(w.work.nudge.x==.25 and w.work._offset==-.25,"Positioning remains available for saved designs")
	await _sheet("41-stamp")
	await close_pages()
	await pad(JOY_BUTTON_B)
	b.open("links",{"source":skid})
	if not await _row("power"):return false
	await _sheet("42-source")
	if not await _row("belt"):return false
	await _sheet("43-incompatible")
	await close_pages()
	# Make a working line in this disposable site. The inspection must
	# reference the live endpoints and leave the connection untouched.
	var xz:Vector3=w.works.sites[skid].pos+Vector3.RIGHT*16.
	var part:Dictionary=w.works.snap("solar",w.geo.ground(Vector2(xz.x,xz.z)),0,false,0)
	var panel:int=w.next_id
	if not verify(w.works.place([part])=="","Install a nearby power source"):return false
	var line:int=w.next_id
	var issue:String=w.works.connect_line({"kind":"power","a":panel,"b":skid,"via":[],"tier":1,"filter":""})
	if not verify(issue=="","Connect the roadheader: "+issue):return false
	b.open("tools")
	await wait(4)
	if not await click("tab/2") or not await _row("undo"):return false
	verify(b.current().details.ids==[line],"Preview the most recent line")
	await _sheet("44-line")
	verify(line in w.net.links,"Reading a recovery quote leaves the cable intact")
	await pad(JOY_BUTTON_A)
	if not verify(b.page=="change" and line in w.net.links,"Check the connection before unwiring"):return false
	verify(b.current().id=="cancel","Undo defaults to keeping the connection")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_A)
	verify(line not in w.net.links and b.current().details.ids==[panel],"Undo only the cable and reveal the previous build")
	return true

func _service_sheets()->bool:
	# Inspect the same station before and after industrial pipes unlock.
	await close_pages()
	var b=w.book
	var kit=w.work
	var ice:Dictionary=w.geo.nearest("frost",w.actor.position,1,"frost")[0]
	var station:int=w.next_id
	var issue:String=w.works.place([w.works.snap("oxy_station",ice.pos,0,false,0)])
	if not verify(issue=="","Install an oxygen station · "+issue):return false
	w.sandbox=false
	w.career.era=0
	kit.tier=1
	b.capturing=true
	verify(ServiceSheet.examples(w,"power",0,"")==["hearth","oxy_station"],"Show available power terminals")
	verify(ServiceSheet.examples(w,"pipe",0,"")==["oxy_station","hearth"],"Show the station to Hearth hose direction")
	b.open("links",{"source":station})
	if not await _row("power"):return false
	var entry:Dictionary=b.current()
	verify(b.rows.size()==2 and "either end" in entry.description and "substation" not in entry.description,"Start a lead from either end before substations unlock")
	verify(entry.details.rate=={"wire":1} and entry.details.intervals=={"wire":"1 / 60 m"},"Wire price and repeat distance")
	await _sheet("45-station-power")
	if images:
		verify(b.cap_texts.any(func(t):return "185 m" in t.s) and b.cap_texts.any(func(t):return "Hearth" in t.s),"Show the normal lead limit and Hearth")
		verify(not b.cap_texts.any(func(t):return "press" in t.s.to_lower()),"No press on the opening power sheet")
	if not await _row("pipe"):return false
	entry=b.current()
	verify(entry.name=="Water hose" and entry.details.rate=={"cable":1} and entry.details.intervals=={"cable":"1 / 24 m"},"Station hose quotes a harness every 24 m")
	await _sheet("46-station-hose")
	if images:
		verify(b.cap_texts.any(func(t):return t.s=="1 / 24 m") and b.cap_texts.any(func(t):return "240 m" in t.s),"Render the hose rate and route limit")
		verify(not b.cap_texts.any(func(t):return "tier and filter" in t.s or "reservoir" in t.s),"No unavailable equipment or options on the hose sheet")
	w.career.era=2
	kit.tier=2
	b.open("links")
	if not await _row("pipe"):return false
	verify(b.current().details.rate=={"cable":1},"A retained belt tier cannot add wire to a fixed hose")
	await pad(JOY_BUTTON_A)
	if not verify(kit.kind=="pipe" and kit.tier==1 and kit.filter=="water","Equip the quoted fixed hose"):return false
	kit.cancel()
	w.career.era=3
	kit.tier=2
	b.open("links")
	if not await _row("pipe"):return false
	verify(b.current().details.rate=={"tube":1,"wire":1},"Ordinary industrial pipes use tube and tier wire")
	b.open("links",{"source":station})
	if not await _row("pipe"):return false
	verify(b.current().details.intervals=={"cable":"1 / 24 m","wire":"1 / 48 m"},"A station keeps its harness and tier wire")
	await pad(JOY_BUTTON_A)
	if not verify(kit.start==station and kit.tier==2,"Keep the industrial tier and station endpoint"):return false
	await tap(KEY_Q)
	if not await _row("tier"):return false
	verify(b.Projects.line_quote(w,kit.kind,kit.start).rate=={"cable":1,"wire":1},"Editing the station line keeps harnesses")
	await _sheet("47-station-tier")
	if images:verify(b.cap_texts.any(func(t):return t.s==w.item("cable")),"Station tool options still quote harnesses")
	return true

func exercise():
	await cold()
	seed(48211)
	if not await fresh(2):finish();return
	w=shell.world
	if "--large" in OS.get_cmdline_user_args():w.book.interface_scale=1.25
	print("BOOK   ",root.size,"    UI scale ",w.book.interface_scale)
	await wait(86)
	if not await _routes() or not await _earth() or not await _roadheader() or not await _actions() or not await _service_sheets():
		verify(false,"Complete the inspection sequence")
	finish()
