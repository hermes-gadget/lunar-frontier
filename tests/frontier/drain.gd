extends "res://tests/frontier/transactions.gd"
## Local stock changes during a confirmation must not discard a later delivery.
func capture(label:String):
	RenderingServer.render_loop_enabled=images
	await super.capture(label)
	RenderingServer.render_loop_enabled=false

func trial()->void:
	at(42,15)
	var id:int=w.next_id
	w.pilot.cargo=works.cards.tank.cost.duplicate()
	if not verify(works.place([piece("tank")])=="","Place a cryogenic tank"):return
	w.actor.position=foundation+Vector3.BACK*6.
	await wait(15)
	var m:Dictionary=w.net.machines[id]
	var fluid:="oxygen_liquid"
	var hold:={"boil":30.,"powered":false}
	verify(is_equal_approx(w.net.boil_time(hold),60.),"One minute of unpowered hold")
	hold.powered=true
	verify(is_equal_approx(w.net.boil_time(hold),3000.),"Insulation changes the remaining time")
	if not verify(w.net.deposit(id,fluid,6)==6,"Fill tank"):return
	verify(w.net.deposit(id,"hydrogen",1)==0,"No mixing")
	verify(w.ops.drain_quote(id,"ore",1).is_empty(),"Exclude solids")
	verify(w.ops.drain_quote(id,fluid,-1).is_empty(),"Reject bad quantity")
	verify(w.ops.drain_quote(id+999,fluid,1).is_empty(),"Reject missing machine")
	w.book.open("transfer",{"id":id})
	var row:Dictionary=w.book.current()
	verify(row.verb=="Plan parts" and row.aux=="Review drain" and row.description.contains("boil-off"),"Boil-off forecast and a separate drain control")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await capture("01-tank")
	await pad(JOY_BUTTON_X)
	if not verify(w.book.page=="drain" and w.book.current().id=="keep","Safe default"):return
	verify(w.book.context.quote.units==2 and w.book.current().description.contains("8.00 kg"),"Preview at actual mass")
	await pad(JOY_BUTTON_A)
	verify(w.book.page=="transfer" and m.stock[fluid]==6,"Keep all on cancel")
	await pad(JOY_BUTTON_X)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await capture("02-loss")
	w.net.deposit(id,fluid,1)
	await pad(JOY_BUTTON_A)
	verify(m.stock[fluid]==7 and w.book.message.contains("changed"),"Changed stock invalidates the preview")
	await pad(JOY_BUTTON_X)
	if not verify(w.book.current().id=="keep","Fresh review defaults to cancel"):return
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	verify(m.stock[fluid]==5 and w.pilot.cargo.is_empty(),"Partial drain without transfer")
	var quote:Dictionary=w.ops.drain_quote(id,fluid,99999)
	var origin:Vector3=w.actor.position
	w.actor.position+=Vector3.RIGHT*34.
	verify(w.ops.drain(quote).contains("changed") and m.stock[fluid]==5,"Moving out of range invalidates the preview")
	w.actor.position=origin
	w.book.accept("all")
	await pad(JOY_BUTTON_X)
	if not verify(w.book.context.quote.units==5,"All uses current quantity"):return
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	verify(m.stock.is_empty() and w.net.deposit(id,"hydrogen",1)==1,"Empty tank accepts a different fluid")
	verify(w.ops.drain(quote).contains("changed") and m.stock=={"hydrogen":1},"Old receipt cannot discard new gas")
	w.book.close()
	var press_id:int=w.next_id
	w.pilot.cargo=works.cards.press.cost.duplicate()
	if not verify(works.place([piece("press",Vector3.RIGHT*8.)])=="","Add a second machine"):return
	var press:Dictionary=w.net.machines[press_id]
	press.stock={"ore":2}
	verify(w.ops.drain_quote(press_id,"ore",1).is_empty(),"Never discard stocked ore")
	press.stock.coolant=3
	press.dispatch.coolant=3
	press.batch={"ore":2}
	quote=w.ops.drain_quote(press_id,"coolant",2)
	w.ops.drain(quote)
	verify(press.dispatch.coolant==1 and press.stock=={"ore":2,"coolant":1} and press.batch=={"ore":2},"Only loose fluid and its matching dispatch credit leave")
	var water:int=w.next_id
	w.pilot.cargo=works.cards.purifier.cost.duplicate()
	if not verify(works.place([piece("purifier",Vector3.LEFT*9.)])=="","Add a purifier"):return
	w.net.machines[water].stock={"water":4}
	if not verify(w.net.enqueue(water,"purifier",1,8)=="","Active purifier queue"):return
	w.book.open("transfer",{"id":water})
	var tank_row:Dictionary=w.book.current()
	verify(tank_row.id=="stack/water" and tank_row.room.free==4 and tank_row.description.contains("No units reserved") and not tank_row.description.contains("take this stack") and tank_row.description.contains("Use a pipe"),"Never offer a fluid hand transfer")
	await capture("03-water")

func exercise()->void:
	await cold()
	seed(48211)
	if await fresh(1):
		w=shell.world
		works=w.works
		await trial()
	finish()
