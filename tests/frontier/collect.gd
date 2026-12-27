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
		if row.id=="near/"+str(first+1):found=row.note.begins_with("2 × "+w.item("plate")) and row.name.contains("Recovery")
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
	w.book.close()
