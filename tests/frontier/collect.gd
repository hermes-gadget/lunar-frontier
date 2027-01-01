extends "res://tests/frontier/transactions.gd"
## Exercise the inventory command with a real parked rover, depot, field
## cases and a working queue. Only this disposable fixture grants stock.
func exercise():
	await cold()
	seed(48211)
	if not await fresh(1):finish();return
	w=shell.world
	works=w.works
	if await holds():await workshop()
	finish()

func holds()->bool:
	at(42,15)
	w.pilot.cargo=works.cards.kestrel.cost.duplicate()
	if not verify(works.place([piece("kestrel")])=="","Place rover"):return false
	w.pilot.cargo=works.cards.depot.cost.duplicate()
	var store:int=w.next_id
	var problem:String=works.place([piece("depot",Vector3.RIGHT*10.)])
	if not verify(problem=="","Place depot "+problem):return false
	await wait(160)
	w.actor.position=foundation+Vector3(5.,0.,6.)
	await wait(12)
	var depot:Dictionary=w.net.machines[store]
	w.freight.cargo={"plate":2}
	depot.stock={"plate":3,"silica":5}
	var first:int=w.next_id
	w.make_cache({"plate":4},w.actor.position+Vector3.LEFT*2.)
	w.make_cache({"wire":1,"ore":3,"plate":2},w.actor.position+Vector3.RIGHT*2.,true)
	w.make_cache({"plate":20},w.actor.position+Vector3.BACK*13.)
	w.pilot.cargo={"plate":1}
	w.pilot.checklist={"item":"plate","n":10}
	await tap(KEY_I)
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not verify(w.book.current().get("id")=="collect","Accessible from inventory"):return false
	var preview:Dictionary=w.book.current().quote
	print("PICK LIST ",preview)
	if not verify(preview.lines.size()==3 and preview.parts=={"plate":9},"Avoid excess and order by source"):return false
	verify(preview.lines[0].id==w.freight.vehicle and preview.lines[1].id==store and preview.lines[2].id==first,"Rover, depot, then case")
	await capture("01-shared")
	depot.stock.plate-=1
	verify(w.ops.collect_tracked(preview).contains("changed") and w.pilot.cargo=={"plate":1} and w.freight.cargo.plate==2,"Changing belt rejects the whole quote")
	depot.stock.plate+=1
	await pad(JOY_BUTTON_A)
	verify(w.pilot.cargo=={"plate":10} and first not in w.caches and depot.stock=={"silica":5} and w.freight.cargo.is_empty(),"Collect once and retire the emptied case")
	await pad(JOY_BUTTON_A)
	verify(w.pilot.cargo=={"plate":10} and w.caches[first+1].stock.plate==2,"No repeated debits")
	await tap(KEY_SLASH)
	for letter in "plate":
		var e:=InputEventKey.new()
		e.keycode=OS.find_keycode_from_string(letter)
		e.physical_keycode=e.keycode
		e.unicode=letter.unicode_at(0)
		e.pressed=true
		event(e)
		await wait()
		key(e.keycode,false)
	await tap(KEY_ENTER)
	await wait(5)
	await capture("02-search")
	var found:=false
	for row in w.book.rows:
		if row.id=="near/"+str(first+1):
			print("RECOVERY SEARCH ",row.name,"  ",row.note)
			found=row.note.begins_with("2 × "+w.item("plate"))
			verify(row.name=="Lost pack   %03d"%(first+1),"Search shows the same lost pack number as the map")
			verify(row.note.contains(w.item("wire")) and row.note.contains(w.item("ore")),"Filter promotes the matching stack and retains the rest")
		verify(row.id!="near/"+str(first+2),"Distant stock stays out of reach")
	verify(found,"Search multi-stack recovery cases by their contents")
	w.book.close()
	w.pilot.checklist={"item":"plate","n":30}
	w.pilot.reserved_kg=w.pilot.load_limit-w.pilot.load_kg()-w.pilot.mass({"plate":1})
	var partial:Dictionary=w.ops.tracked_load()
	verify(partial.limited and partial.parts=={"plate":1} and partial.missing=={"plate":19},"Reserve room for the field tool")
	w.ops.collect_tracked(partial)
	verify(w.pilot.load_kg()==w.pilot.load_limit and w.caches[first+1].stock.plate==1 and w.caches[first+2].stock.plate==20,"Complete partial transfer without exceeding the limit")
	w.pilot.reserved_kg=0.
	for key in ["inclusion","oxygen"]:
		w.caches[first+1].stock[key]=1
		w.pilot.checklist={"item":key,"n":1}
		verify(w.ops.tracked_load().parts.is_empty(),"Exclude "+key)
		w.caches[first+1].stock.erase(key)
	return await stow(depot,first)

func stow(depot:Dictionary,first:int)->bool:
	# An unpinned trip can still be loaded. Protect the unrelated order.
	w.pilot.checklist={"item":"cell","n":1}
	w.pilot.packing={"item/plate":15,"item/silica":3}
	w.freight.cargo={"plate":1}
	depot.stock.plate=2
	var plan:Dictionary=w.ops.tracked_load(true,true)
	if not verify(plan.parts=={"plate":14,"silica":3} and plan.lines.size()==3,"Stage from pack, local depot and the last case"):return false
	w.freight.cargo.plate=2
	verify(w.ops.collect_tracked(plan).contains("changed") and w.pilot.cargo.plate==11,"The deck gained stock before loading")
	w.freight.cargo.plate=1
	await tap(KEY_TAB)
	for i in w.book.rows.size():
		if w.book.current().id=="packing":break
		await tap(KEY_DOWN)
	await tap(KEY_ENTER)
	if not verify(w.book.page=="packing","Open packing from the field desk"):return false
	await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(w.book.current().id=="trip","One-trip tracking is separate from the reusable bill"):return false
	await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(w.book.current().id=="collect","First load destination is the pack"):return false
	await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(w.book.current().id=="stow","Load the deck separately from the pack"):return false
	await capture("05-load-deck")
	await pad(JOY_BUTTON_A)
	verify(w.freight.cargo=={"plate":15,"silica":3} and w.pilot.cargo.is_empty(),"Load the exact requested quantity")
	verify(depot.stock=={"silica":2} and w.caches[first+1].stock=={"wire":1,"ore":3},"Keep unrelated supplies on site")
	verify(w.pilot.checklist=={"item":"cell","n":1},"Preserve unrelated tracked job")
	var before:=current()
	await pad(JOY_BUTTON_A)
	verify(before==current() and w.freight.cargo.plate==15,"Repeated load credits cargo on deck")
	w.book.close()
	w.pilot.packing={"item/ore":999}
	w.pilot.cargo.ore=5
	w.freight.cargo={"ice":99}
	var partial:Dictionary=w.ops.tracked_load(true,true)
	verify(partial.parts=={"ore":1} and partial.limited,"Allow only a single 8 kg parcel in the last 11 kg")
	w.ops.collect_tracked(partial)
	verify(w.freight.cargo.ore==1 and w.pilot.cargo.ore==4 and w.pilot.mass(w.freight.cargo)==1097.,"Preserve suspension limit")
	w.freight.cargo={}
	w.pilot.packing={}
	verify(w.ops.tracked_load(true,true).parts.is_empty(),"Unlisted supplies stay put")
	return true

func workshop()->void:
	at(76,14)
	w.pilot.cargo=works.cards.assembler.cost.duplicate()
	var id:int=w.next_id
	var error:String=works.place([piece("assembler")])
	if not verify(error=="","Place assembler "+error):return
	w.actor.position=foundation+Vector3.BACK*6.
	var m:Dictionary=w.net.machines[id]
	if not verify(w.net.enqueue(id,"coil",3,8)=="","Order coils"):return
	w.pilot.cargo={"wire":8}
	m.stock={"coil":m.capacity}
	w.pilot.checklist={"item":"coil","n":5}
	verify(w.ops.tracked_load().parts.is_empty(),"Never empty machine buffers")
	w.book.open("transfer",{"id":id})
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await capture("03-buffer")
	var row:Dictionary=w.book.current()
	verify(row.id=="supply" and row.readout=="0 free" and row.note.contains("Buffer full"),"Show the actual obstruction")
	verify(w.ops.load_queue(id).contains("Buffer full") and w.pilot.cargo.wire==8,"No debit into a full buffer")
	m.stock.coil-=3
	w.book.rebuild()
	await capture("04-buffer")
	verify(w.ops.queue_load(id).ready=={"wire":3},"Only three units can fit")
	await pad(JOY_BUTTON_A)
	verify(w.pilot.cargo.wire==5 and m.stock.get("wire",0)==3,"One submit to fill free slots")
	m.stock.clear()
	w.pilot.cargo.clear()
	verify(w.ops.load_queue(id).contains("No matching"),"Differentiate missing parts")
	m.stock.wire=1
	var first:int=w.next_id
	w.make_cache({"wire":3,"frame":2},w.actor.position+Vector3.LEFT*2.)
	w.make_cache({"wire":1,"frame":4},w.actor.position+Vector3.RIGHT*13.)
	w.book.rebuild()
	if not verify(w.book.current().verb=="Check sources","Input shortage links to the stock list"):return
	await pad(JOY_BUTTON_A)
	var choice:Dictionary=w.book.current()
	if not verify(w.book.page=="inputs" and choice.id=="wire" and choice.note=="5 needed   ·   0 carried   ·   5 free" and choice.details=={"required":5,"carried":0,"stored":5,"short":0},"Exclude credited machine stock, count all external wire once"):return
	await capture("06-needed")
	await pad(JOY_BUTTON_X)
	if not verify(w.book.page=="catalog" and not w.book.rows.is_empty(),"Find relevant production methods"):return
	for recipe in w.book.rows:verify(w.net.recipes[recipe.id].outputs.has("wire"),"Only show wire producers")
	await pad(JOY_BUTTON_B)
	await pad(JOY_BUTTON_A)
	if not verify(w.book.page=="sources" and w.book.current().id==str(first),"Nearest case is first"):return
	await capture("07-nearest")
	await pad(JOY_BUTTON_A)
	verify(w.book.page=="transfer" and w.book.current().id=="stack/wire","Transfer focuses requested input")
	for i in 3:await pad(JOY_BUTTON_B)
	verify(w.book.page=="transfer" and w.book.subject()==id and w.book.current().id=="supply","Back to the original store command")
	w.book.close()
	w.pilot.cargo={"frame":3}
	w.pilot.checklist={"item":"frame","n":5}
	var nearby:Dictionary=works.workshop_stock(w.actor.position)
	verify(nearby.stores.frame==3 and nearby.cases.frame==2 and nearby.total.frame==5,"Only reachable cases count towards production planning")
	w.book.open("configure",{"id":id})
	for i in 2:await pad(JOY_BUTTON_RIGHT_SHOULDER)
	verify(w.book.context.get("runs",{"missing":1}).is_empty() and w.book.current().id=="empty","Five local frames require no new production")
	verify(works.available(w.actor.position).frame==3 and w.caches[first].stock.frame==2,"No loose cases spent on construction")
	w.book.close()
	await pipe_supply()

func pipe_supply()->void:
	at(110,14)
	var source:int=w.next_id
	w.pilot.cargo=works.cards.purifier.cost.duplicate()
	if not verify(works.place([piece("purifier")])=="","Place purifier"):return
	var sink:int=w.next_id
	w.pilot.cargo=works.cards.electrolyser.cost.duplicate()
	if not verify(works.place([piece("electrolyser",Vector3.RIGHT*10.)])=="","Place electrolyser"):return
	w.actor.position=foundation+Vector3(5.,0.,5.)
	w.net.machines[source].stock={"water":3}
	if not verify(w.net.enqueue(sink,"hydrogen_only",2,8)=="","Order H₂"):return
	w.book.open("inputs",{"id":sink})
	verify(w.book.current().readout=="PIPE","Indicate the need for a pipe")
	await pad(JOY_BUTTON_A)
	if not verify(w.book.page=="sources" and w.book.current().verb=="Mark on visor","No hand transfer of fluids at any distance"):return
	await pad(JOY_BUTTON_A)
	verify(not w.book.visible and w.pilot.pin.get("site")==source and not w.pilot.cargo.has("water"),"Mark upstream machine")
	if not verify(w.net.enqueue(source,"purifier",5,8)=="","Order water"):return
	w.book.open("inputs",{"id":source})
	verify(w.book.current().readout=="MINE ×5","An empty ore supply suggests extraction")
	await pad(JOY_BUTTON_A)
	verify(not w.book.visible and w.pilot.preferred=="ice" and w.wheel.seam and not w.returns.is_empty(),"Scan for an ice seam")
	await producer(source,sink)

func producer(source:int,sink:int)->void:
	var panel:int=w.next_id
	w.pilot.cargo=works.cards.tracking.cost.duplicate()
	if not verify(works.place([piece("tracking",Vector3.FORWARD*10.)])=="","Place source power"):return
	w.pilot.cargo={"wire":1}
	var problem:String=works.connect_line({"kind":"power","a":panel,"b":source,"filter":"","tier":1,"via":[]})
	if not verify(problem=="","Connect purifier   "+problem):return
	var m:Dictionary=w.net.machines[source]
	m.stock={"ice":5}
	w.net.step(2.,1.)
	w.book.open("inputs",{"id":sink})
	var row:Dictionary=w.book.current()
	if not verify(row.readout=="RUNNING" and row.note.ends_with("0 free") and row.details.stored==0 and row.description.contains("Producing"),"Running purifier is visible without crediting its water"):return
	await capture("08-producing")
	await pad(JOY_BUTTON_A)
	if not verify(w.book.current().id=="making/"+str(source),"Find a producer with an empty outlet"):return
	await pad(JOY_BUTTON_A)
	verify(w.pilot.pin.get("site")==source and w.net.queue_missing(sink).get("water")==2,"Producer marker makes no delivery")
	m.enabled=false
	w.net.step(.5)
	w.book.open("inputs",{"id":sink})
	verify(w.book.current().readout=="CHECK" and w.book.current().description.contains("Isolated"),"Stopped supply gives the fault")
	w.book.close()
	m.enabled=true
	if not verify(w.net.configure(source,"carbon")=="" and w.net.enqueue_list(source,{"carbon":1,"purifier":2},8)=="","Schedule a later water order"):return
	w.net.step(.5,1.)
	w.book.open("inputs",{"id":sink})
	verify(w.book.current().readout=="QUEUED" and w.book.current().description.contains("order 02"),"Distinguish a future job from one running now")
	verify(w.net.queue_missing(sink).get("water")==2,"Future products are never counted as inventory")
	w.book.close()
