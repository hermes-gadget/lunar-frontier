extends "res://tests/frontier/handbook.gd"
## No fixtures in the normal campaign. --industry stages separate machine,
## local, distant and fluid stocks in a disposable sandbox. --shipment
## stages a partly paid programme order on a disposable Foundation site.
const Materials:=preload("res://scripts/frontier/ui/manual/materials.gd")

func _catalogue()->bool:
	var index:=Materials.catalogue(w.book)
	if not verify(("wire" in index and "ore" in index and ("chassis" in index)==w.sandbox),"Only unlocked materials"):return false
	for design in w.works.cards:
		var card:Dictionary=w.works.cards[design]
		if card.era>w.era():continue
		if not verify(design in Manual.D.Prints.ORDER,"Design has a plate "+design):return false
		for part in card.cost:
			if not index.has(part):continue
			if not verify(["design",design] in index[part].uses,"Find %s in %s uses"%[design,part]):return false
	for key in index:
		if not verify(key in w.net.items and not w.ops.is_rare(key),"Known material "+key):return false
		for row in index[key].methods+index[key].uses:
			if row[0]!="recipe":continue
			var recipe:Dictionary=w.net.recipes[row[1]]
			if not verify(recipe.maker=="field" or recipe.maker in w.works.cards,"Illustrated maker "+recipe.maker):return false
			if not verify(w.sandbox or recipe.era<=w.era(),"No future method for "+key):return false
			if not verify(w.sandbox or not recipe.alternate or w.net.learned.has(recipe.id),"No undiscovered method for "+key):return false
	print("LOOKUP   ",index.size()," entries")
	return true

func _query(text:String,key:String,step:=0)->bool:
	if w.book.query:await tap(KEY_ESCAPE)
	await type_query(text)
	if not verify(w.book.query==text,"Search for "+text):return false
	return _state(Materials.PREFIX+key,step)

func _campaign()->bool:
	var b=w.book
	if not await click("row/part_wire") or not _state("part_wire",0):return false
	await _sheet("80-index")
	if not await _query("wire","wire"):return false
	if not verify(b.current().details.entry==["recipe","field_wire"],"Hand route comes first"):return false
	await _sheet("81-wire")
	await pad(JOY_BUTTON_X)
	if not verify(b.page=="craft" and b.current().id=="field_wire","Open the hand recipe without starting it"):return false
	await pad(JOY_BUTTON_B)
	if not _state("part_wire",0) or not verify(b.query=="wire","Keep query after opening recipe"):return false
	await tap(KEY_RIGHT)
	if not _state("part_wire",1):return false
	await _sheet("82-uses")
	if not verify(b.current().details.entry[0]=="design","Unlocked build uses wire"):return false
	var target:String=b.current().details.entry[1]
	await tap(KEY_X)
	if not verify(b.page=="build" and b.current().id==target,"Inspect the chosen design"):return false
	await tap(KEY_ESCAPE)
	if not _state("part_wire",1):return false
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await _sheet("83-stock")
	if not await _query("stock gas cartridge","cartridge",2):return false
	if not verify(Materials.quantities(w,"cartridge")=={"pack":1,"nearby":0,"other":0,"storage":0},"Pack is separate from all storage"):return false
	await pad(JOY_BUTTON_X)
	if not verify(b.page=="sources" and b.current().id=="carried","Find carried cartridge"):return false
	await pad(JOY_BUTTON_B)
	if not await _query("uses cell","cell",1):return false
	await _sheet("84-cell")
	await pad(JOY_BUTTON_X)
	if not verify(b.page=="inventory" and b.current().id=="cell","Inspect equipment without fitting"):return false
	await pad(JOY_BUTTON_B)
	if not await _query("silica","silica"):return false
	await _sheet("85-silica")
	await pad(JOY_BUTTON_X)
	if not _state("scan",0) or not _example_is("silica"):return false
	var depth:int=b.history.size()
	await tap(KEY_RIGHT)
	if not await _query("basalt","basalt"):return false
	await tap(KEY_X)
	if not _state("scan",0) or not _example_is("basalt"):return false
	if not verify(b.history.size()==depth,"Repeated scanner searches keep one return address"):return false
	await pad(JOY_BUTTON_B)
	if not _state("part_silica",0):return false
	if not await _query("liner","liner"):return false
	await _sheet("86-liner")
	await tap(KEY_X)
	if not verify(b.page=="craft" and b.tab==2 and b.current().id=="field_liner","Emergency recipe"):return false
	await tap(KEY_ESCAPE)
	return verify(w.ops.forge.is_empty() and w.pilot.preferred=="ore" and w.work.tool=="","No order, survey or tool change")

func _place(kind:String,radius:float)->int:
	for i in 12:
		var pos:Vector3=w.actor.position+Vector3.RIGHT.rotated(Vector3.UP,TAU*i/12.)*radius
		var piece:Dictionary=w.works.snap(kind,w.geo.ground(Vector2(pos.x,pos.z)),0,false,0)
		var id:int=w.next_id
		if w.works.place([piece])=="":return id
	return 0

func _shipment()->bool:
	var b=w.book
	w.career.era=1
	if not await _query("uses frame","frame",1):return false
	if not verify(not b.current().details.quote.id,"No desk on fresh ground"):return false
	await _sheet("71-no-desk")
	w.pilot.cargo=w.works.cards.depot.cost.duplicate()
	var depot:=_place("depot",11.)
	if not verify(depot>0 and w.pilot.cargo.is_empty(),"Build and pay for a depot"):return false
	w.pilot.cargo={"frame":2}
	w.career.deliver(w,depot)
	if not verify(w.career.deliveries=={"frame":2},"Partial delivery"):return false
	w.net.machines[depot].stock={"frame":4}
	w.pilot.cargo={"frame":3,"wire":2}
	if not await _query("uses frame","frame",1):return false
	if not verify(b.current().details.entry==["shipment","frame"],"Shipment entry"):return false
	var quote:Dictionary=b.current().details.quote
	if not verify(quote.due.frame==10 and quote.giving.frame==7 and quote.missing.frame==3,"Unpaid, available and short quantities"):return false
	await _sheet("72-handover")
	await pad(JOY_BUTTON_X)
	if not verify(b.page=="orders" and b.tab==1 and b.current().id=="plan/frame","Inspect shipment without submitting it"):return false
	await capture("73-order")
	await pad(JOY_BUTTON_B)
	if not await _query("wire uses","wire",1):return false
	for i in b.current().details.example.values:
		if b.current().details.entry.slice(0,2)==["link","power"]:break
		await tap(KEY_PAGEDOWN)
	if not verify(b.current().details.entry==["link","power",1,60],"First 60 m of paid power line"):return false
	await _sheet("74-lead")
	await tap(KEY_X)
	if not verify(b.page=="links" and b.current().id=="power","Inspect paid lead"):return false
	await capture("75-link")
	await tap(KEY_ESCAPE)
	await _trigger(JOY_AXIS_TRIGGER_LEFT)
	if not verify(b.current().details.entry==["link","lift",1,24],"Vertical conveyor wiring"):return false
	await _sheet("76-lift")
	if not verify(w.career.deliveries=={"frame":2} and w.pilot.cargo=={"frame":3,"wire":2} and w.net.machines[depot].stock=={"frame":4},
		"Browsing did not deliver cargo, lay a link, or draw from storage"):return false
	w.pilot.cargo.frame=6
	w.career.deliver(w,depot)
	if not await _query("uses frame","frame",1):return false
	await _sheet("77-paid")
	return verify(not b.current().details.quote.due.has("frame") and w.career.deliveries.frame==12,"Satisfied line")

func _sandbox()->bool:
	var b=w.book
	var near:=_place("depot",13.)
	var far:=_place("depot",45.)
	var maker:=_place("press",12.)
	var tank:=_place("tank",14.)
	if not verify(near>0 and far>0 and maker>0 and tank>0,"Stage separated stores"):return false
	w.net.machines[near].stock={"wire":5}
	w.net.machines[far].stock={"wire":11}
	w.net.machines[maker].stock={"wire":4}
	w.net.machines[tank].stock={"hydrogen":9}
	w.pilot.cargo={"wire":2}
	w.make_cache({"wire":3},w.actor.position+Vector3.RIGHT*4.)
	await wait(5)
	if not await _query("wire stock","wire",2):return false
	var amounts:=Materials.quantities(w,"wire")
	if not verify(amounts=={"pack":2,"nearby":5,"other":18,"storage":23},"No double-counting "+str(amounts)):return false
	await _sheet("90-local")
	await pad(JOY_BUTTON_X)
	if not verify(b.page=="sources" and b.rows.size()==5,"Four stores and field pack"):return false
	await pad(JOY_BUTTON_B)
	if not await _query("hydrogen stock","hydrogen",2):return false
	await _sheet("91-gas")
	await pad(JOY_BUTTON_X)
	if not verify(b.page=="sources" and b.current().id==str(tank),"Locate actual fluid reservoir"):return false
	await pad(JOY_BUTTON_B)
	if not await _query("transfer","transfer"):return false
	await _sheet("92-chain")
	var recipe:String=b.current().details.entry[1]
	await tap(KEY_X)
	if not verify(b.page=="catalog" and b.current().id==recipe,"Correct factory process"):return false
	await tap(KEY_ESCAPE)
	if not await _query("ore","ore"):return false
	for row in b.rows:
		if not verify(row.id not in ["reserve","work","seal"],"Match ore without matching before"):return false
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await _trigger(JOY_AXIS_TRIGGER_RIGHT)
	await _sheet("93-uses")
	if not verify(b.current().details.example.index==1,"Choose another use"):return false
	await tap(KEY_LEFT)
	await tap(KEY_PAGEDOWN)
	await _sheet("94-extract")
	if not verify(b.current().details.entry[0]=="recipe","Industrial extraction source"):return false
	await tap(KEY_RIGHT)
	if not verify(b.current().details.example.index==1,"Independent source and use selections"):return false
	if not await _query("nickel","nickel"):return false
	if not verify("no hand samples" in b.current().description,"No hand mining of deep ore"):return false
	await tap(KEY_X)
	if not _state("scan",0) or not _example_is("nickel"):return false
	await _sheet("95-wheel")
	await tap(KEY_RIGHT)
	if not _state("scan",1) or not verify("gallery borer" in b.current().description,"Require industrial extraction"):return false
	await _sheet("96-seam")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	if not _state("scan",2) or not verify("tunnel" in b.current().description,"Deep site access"):return false
	await _sheet("97-deep")
	await pad(JOY_BUTTON_B)
	if not _state("part_nickel",0):return false
	if not await _query("hauler uses","hauler",1):return false
	await _sheet("98-hauler")
	await pad(JOY_BUTTON_X)
	if not verify(b.page=="dispatch","Drive kit opens freight"):return false
	await pad(JOY_BUTTON_B)
	if not await _query("uses tanker","tanker",1):return false
	await _sheet("99-pad")
	await tap(KEY_X)
	if not verify(b.page=="port","Tanker opens spaceport"):return false
	await tap(KEY_ESCAPE)
	return verify(Materials.quantities(w,"wire")==amounts,"Browsing cannot move stock")

func exercise():
	await cold()
	seed(48211)
	var industry:="--industry" in OS.get_cmdline_user_args()
	if not await fresh(2 if industry else 0):finish();return
	w=shell.world
	if "--large" in OS.get_cmdline_user_args():w.book.interface_scale=1.25
	await wait(65)
	await tap(KEY_TAB)
	if not verify(await pick("reference"),"Open Field manual"):finish();return
	if not _catalogue():finish();return
	if industry:await _sandbox()
	elif "--shipment" in OS.get_cmdline_user_args():await _shipment()
	else:await _campaign()
	finish()
