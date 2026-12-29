extends "res://tests/frontier/interface.gd"
## Run with --fixed-fps 60, disposable LF_PROFILE and optional LF_FRAMES.
## Pass --chapter=0 through 4 for a short visual review or --large for 125%.
const Manual:=preload("res://scripts/frontier/ui/manual/field_manual.gd")
const T:=preload("res://scripts/frontier/ui/manual/topics.gd")
const A:=preload("res://scripts/frontier/ui/manual/figures.gd")

func click(key:String,double:=false)->bool:
	if images:return await super.click(key,double)
	# With no canvas, dispatch the same action without testing geometry.
	if key.begins_with("row/"):
		for i in w.book.rows.size():
			if w.book.rows[i].id==key.get_slice("/",1):
				w.book.choose(i)
				break
	w.book.accept(key)
	await wait(2)
	return true

func _state(id:String,at:int)->bool:
	var e:Dictionary=w.book.current()
	return verify(w.book.page=="reference" and e.get("id")==id and e.details.step==at,
		"Read %s step %d (page %s, row %s)"%[id,at,w.book.page,e.get("id")])

func _sheet(name:String)->void:
	await wait(4)
	await capture(name)
	if not images:return
	var b=w.book
	var frame:=Rect2(Vector2.ZERO,b.span)
	var fit:=true
	for area in b.areas:fit=fit and frame.encloses(area.rect)
	verify(fit,name+" all controls within sheet")
	if not b.current().is_empty():
		for i in 3:verify(find_box(A.choice(b.current().id,i)).has_area(),name+" step strip")
		for key in ["apply","aux","back"]:verify(find_box(key).has_area(),name+" "+key)
	verify(not b.note_count,name+" instructions without paging")

func _visit(id:String,step:int)->bool:
	var b=w.book
	var dest:Dictionary=b.current().details.destination
	await pad(JOY_BUTTON_X)
	if not verify(b.page==dest.page,"Open "+dest.page+" from "+id):return false
	if dest.tab and not verify(b.tabs[b.tab]==dest.tab,"Go to "+dest.tab):return false
	if dest.key and not verify(b.current().get("id")==dest.key,"Select "+dest.key+" from "+id):return false
	await pad(JOY_BUTTON_B)
	return _state(id,step)

func _chapter(tab:int)->bool:
	var b=w.book
	if tab!=b.tab and not await click("tab/"+str(tab)):return false
	var entries:=T.ARTICLES.values().filter(func(record):return record.chapter==tab).size()
	if not verify(b.rows.size()==entries+int(tab==0) and b.tab==tab,"Chapter "+str(tab)):return false
	var n:=0
	for id in T.ARTICLES:
		var t:Dictionary=T.ARTICLES[id]
		if t.chapter!=tab:continue
		if n:await pad(JOY_BUTTON_DPAD_DOWN)
		if not _state(id,0):return false
		var stem:="%d%d-%s-"%[tab+1,n,id]
		await _sheet(stem+"0")
		if not images and not await _visit(id,0):return false
		await pad(JOY_BUTTON_DPAD_RIGHT)
		if not _state(id,1):return false
		await _sheet(stem+"1")
		if not images and not await _visit(id,1):return false
		await tap(KEY_ENTER)
		if not _state(id,2):return false
		await _sheet(stem+"2")
		if id=="hotbars":
			await tap(KEY_PAGEDOWN)
			if not _example_is(2):return false
			if not await click(A.choice(id,2)+"/sector/2") or not _example_is(3):return false
			await _sheet(stem+"practice")
			if not verify(w.pilot.hotbar.is_empty() and w.pilot.bars.active==0,"Practice dial has no effect on saved slots"):return false
		if not await _visit(id,2):return false
		await pad(JOY_BUTTON_A)
		if not _state(id,0):return false
		n+=1
	return true

func _navigation()->bool:
	var b=w.book
	if not await click("tab/0"):return false
	if not await click("figure/breath/2"):return false
	if not _state("breath",2):return false
	await tap(KEY_LEFT)
	if not _state("breath",1):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not _state("seal",0):return false
	await tap(KEY_Q)
	if not _state("breath",1):return false
	for term in ["auto-land","autoland","flight reserve"]:
		await type_query(term)
		if not _state("flight",2):return false
		if term=="flight reserve":await _sheet("59-reserve")
		await tap(KEY_ESCAPE)
	for test in [["sprint",0],["jump",0],["lamp",0],["flashlight",0],["stick",0],["inventory",0],
			["turn left",1],["rotate right",1],["hide hud",1],["visor",1],["camera",1],
			["map",2],["adjust",2],["search",2],["change tab",2],["back",2]]:
		await type_query(test[0])
		if not _state("controls",test[1]):return false
		await tap(KEY_ESCAPE)
	await type_query("booster pump")
	if not _state("lines",2):return false
	await _sheet("60-search")
	await pad(JOY_BUTTON_X)
	if not verify(b.page=="orders" and b.current().id=="3","Locked pipe opens the right unlock"):return false
	await pad(JOY_BUTTON_B)
	if not _state("lines",2) or not verify(b.query=="booster pump","Back to search"):return false
	await pad(JOY_BUTTON_DPAD_LEFT)
	if not _state("lines",1):return false
	await tap(KEY_ESCAPE)
	if not verify(b.query.is_empty(),"Esc clears search"):return false
	await type_query("notinthemanual")
	if not verify(b.current().is_empty(),"No stale article on empty results"):return false
	await _sheet("61-empty")
	await tap(KEY_RIGHT)
	await tap(KEY_ESCAPE)
	await pad(JOY_BUTTON_Y)
	if not verify(b.lettering.active,"Controller text entry"):return false
	await pad(JOY_BUTTON_B)
	await type_query("thermal")
	if not _state("stalls",2):return false
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not verify(b.query.is_empty() and b.tab==4,"Tab clears global filter"):return false
	if not await click("tab/0"):return false
	for i in b.rows.size():
		if b.current().get("id")=="controls":break
		await tap(KEY_DOWN)
	if not _state("controls",0):return false
	w.controls.configure({"survey":KEY_J},{"survey":JOY_BUTTON_Y,"build":JOY_BUTTON_RIGHT_SHOULDER,
		"right":JOY_BUTTON_LEFT_STICK,"run":JOY_BUTTON_DPAD_RIGHT})
	if not verify(A.binding(b,"survey")==w.controls.key_name("survey"),"Remapped keyboard legend"):return false
	await _sheet("62-custom")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	if not verify(A.binding(b,"survey")=="Y" and A.binding(b,"inventory")=="LS click","Remapped controller legends"):return false
	await _sheet("63-pad")
	w.controls.configure()
	await tap(KEY_ESCAPE)
	if not verify(b.page=="desk","Return to the field desk"):return false
	if not await pick("reference"):return false
	return _state("controls",0)

func _trigger(axis:JoyAxis)->void:
	for value in [1.,0.]:
		var motion:=InputEventJoypadMotion.new()
		motion.axis=axis
		motion.axis_value=value
		event(motion)
		await wait(3)

func _example_is(value:Variant)->bool:
	var e:Dictionary=w.book.current()
	return verify(e.details.example.value==value,"Adjust "+e.id+" to "+str(value))

func _examples()->bool:
	var b=w.book
	var full:=Manual.Examples.hall(w,64)
	verify(full.volume==49152 and full.reserve==12288 and is_equal_approx(full.peak,344.814),"Handbook and full-scale refit agree")
	for entry in [["scan",0,"ore","basalt"],["rooms",2,1,2],["refit",1,8,16],["passage",1,-10,-5],
			["orders",1,3,4],["automatic",0,50,75],["hopper",2,"ore","chassis"]]:
		var id:String=entry[0]
		var step:int=entry[1]
		var tab:int=T.ARTICLES[id].chapter
		if not await click("tab/"+str(tab)) or not await click("row/"+id):return false
		var key:=A.choice(id,step)
		if not await click(key) or not _state(id,step):return false
		if not _example_is(entry[2]):return false
		await tap(KEY_PAGEDOWN)
		if not _example_is(entry[3]):return false
		await _trigger(JOY_AXIS_TRIGGER_LEFT)
		if not _example_is(entry[2]):return false
		if not await click(key+"/more") or not _example_is(entry[3]):return false
		await _sheet("70-"+id)
		if not await click(key+"/less") or not _example_is(entry[2]):return false
		await _trigger(JOY_AXIS_TRIGGER_RIGHT)
		if not _example_is(entry[3]):return false
		if id=="scan":
			if not await click(key+"/sector/2") or not _example_is("silica"):return false
		if id=="automatic":
			await _trigger(JOY_AXIS_TRIGGER_RIGHT)
			if not _example_is(25):return false
		if id=="passage":
			for i in 4:await _trigger(JOY_AXIS_TRIGGER_RIGHT)
			if not _example_is(15):return false
		await _sheet("71-"+id)
		await pad(JOY_BUTTON_X)
		await pad(JOY_BUTTON_B)
		if not _state(id,step):return false
		if id=="hopper":
			if not _example_is("chassis"):return false
			if not verify(w.freight.transit.capacity("hopper","chassis")==6,"Payload limited by mass"):return false
		if id=="rooms":
			var bill:=Manual.Examples.pressure_bill(w,2)
			if not verify(bill.volume==512. and bill.cartridges==3,"Empty two-deck hall with reserve"):return false
	return true

func exercise():
	await cold()
	seed(48211)
	if not await fresh():
		finish()
		return
	w=shell.world
	var chapter:=-1
	var examples_only:="--examples" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg=="--large":w.book.interface_scale=1.25
		elif arg.begins_with("--chapter="):chapter=int(arg.get_slice("=",1))
	await wait(65)
	await tap(KEY_TAB)
	if not verify(await pick("reference"),"Open Field manual"):finish();return
	var cargo:Dictionary=w.pilot.cargo.duplicate()
	var quote:=Manual.Field.bill(w)
	verify(quote.raw=={"ore":10,"basalt":4,"silica":2} and quote.runs=={"frame":4,"plate":2,"tiles":2,"seal":2},"Shell budget per landing")
	for i in T.CHAPTERS.size():
		if examples_only or (chapter>=0 and i!=chapter):continue
		if not await _chapter(i):finish();return
	if not examples_only and chapter in [-1,0] and not await _navigation():finish();return
	if chapter<0 and not await _examples():finish();return
	verify(w.works.sites.is_empty() and w.work.tool=="" and w.pilot.cargo==cargo,"Consulting a drawing leaves the site and pack untouched")
	finish()
