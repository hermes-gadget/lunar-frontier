extends "res://tests/frontier/collect.gd"
## Reproduce a real service stop in the expansion campaign. A 48-slot
## press holds later inputs and is missing the entire first fibre order.
## --pilot uses a disposable COPY of the pilot's 307387 Manual 05 instead.
const LOAD:={"alloy":12,"plate":3,"ore":2,"wire":11,"mesh":20}
const JOBS:={"seal":17,"ceramic":2,"filter":1,"fasteners":4,"foil":11,
	"cloth":8,"jacket":16,"rope":6,"fin":1}

func capture(label:String):
	RenderingServer.render_loop_enabled=images
	await super.capture(label)
	RenderingServer.render_loop_enabled=false

func focus_row(id:String)->bool:
	for i in w.book.rows.size():
		if w.book.current().id==id:return true
		await pad(JOY_BUTTON_DPAD_DOWN)
	return verify(false,"Find "+id+" in "+w.book.page)

func aisle()->bool:
	at(42,15)
	await wait(90)
	w.pilot.cargo={"wire":4,"plate":1}
	var start:Vector3=w.actor.position
	var original:Array=w.caches.keys()
	var id:int=w.next_id
	w.ops.drop("plate",1)
	await wait(3)
	w.ops.drop("wire",4)
	await wait(5)
	if not verify(w.caches.size()==original.size()+1 and w.caches[id].stock=={"plate":1,"wire":4},"Reopen one field case for both stacks"):return false
	var p:Vector3=w.caches[id].pos
	if not verify(w.hit_id(w.cast_ray(p+Vector3.UP,p-Vector3.UP))==id,"Loose cargo remains selectable"):return false
	key(KEY_W,true)
	await wait(116)
	key(KEY_W,false)
	await wait(42)
	if not verify(w.actor.position.distance_to(start)>3.2,"Walk straight over a case in the work aisle"):return false
	w.ops.transfer(id,1,"plate",1)
	w.ops.transfer(id,1,"wire",4)
	return verify(w.caches.keys()==original and w.pilot.cargo=={"wire":4,"plate":1},"Unload the whole case after crossing")

func fixture()->int:
	at(76,14)
	w.pilot.cargo=works.cards.press.cost.duplicate()
	var id:int=w.next_id
	if not verify(works.place([piece("press")])=="","Place the test press"):return 0
	w.actor.position=foundation+Vector3.BACK*6.
	await wait(15)
	if not verify(w.net.enqueue_list(id,JOBS,8)=="","Schedule nine processes"):return 0
	var m:Dictionary=w.net.machines[id]
	m.stock=LOAD.duplicate()
	m.dispatch={"mesh":20}
	w.pilot.cargo={"wire":5,"plate":5}
	return id

func blockers(id:int)->bool:
	var m:Dictionary=w.net.machines[id]
	var plan:Dictionary=w.ops.relief_quote(id)
	var stock:Dictionary=m.stock.duplicate()
	var pack:Dictionary=w.pilot.cargo.duplicate()
	var before:Dictionary=m.dispatch.duplicate()
	if not verify(not plan.is_empty(),"Room available in pack"):return false
	w.pilot.reserved_kg=w.pilot.load_limit-w.pilot.load_kg()
	verify(w.ops.relief_quote(id).is_empty(),"Fabricator reserve counts as held cargo")
	verify(w.ops.relieve(plan).contains("changed") and w.pilot.cargo==pack and m.stock==stock,"No partial transfer after losing pack space")
	w.pilot.reserved_kg=0.
	var temp:int=m.jobs[1].id
	if not verify(w.net.move_order(id,temp)=="","Schedule ceramic first"):return false
	verify(w.ops.relieve(plan).contains("changed") and m.dispatch==before,"Stale plan cannot consume dispatch stock")
	verify(w.ops.load_queue(id,plan.order).contains("changed") and w.pilot.cargo==pack,"New order cannot take previous order's materials")
	if not verify(w.net.move_order(id,plan.order)=="","Restore seal priority"):return false
	var correct:Dictionary=w.ops.relief_quote(id)
	correct.parts.alloy=120
	verify(w.ops.relieve(correct).contains("changed") and m.stock==stock,"Never trust modified manifests")
	return true

func unjam(id:int,pilot:bool)->bool:
	var m:Dictionary=w.net.machines[id]
	if not verify(m.stock==LOAD and m.capacity==48 and m.jobs.size()==9,"Found full press"):return false
	var plan:Dictionary=w.net.queue_window(id)
	print("RESERVATIONS  ",plan)
	if not verify(plan.gap=={"fibre":1} and plan.due=={"fibre":17} and plan.blocked==1,"Separate one-run deficit from the whole order"):return false
	verify(plan.room.mesh=={"next":1,"later":16,"order":17,"free":3} and plan.room.wire.later==11,"Future requirements visible on each stack")
	if pilot:
		await tap(KEY_I)
		await pad(JOY_BUTTON_LEFT_SHOULDER)
		if not await focus_row("near/"+str(id)):return false
		await pad(JOY_BUTTON_A)
	else:w.book.open("transfer",{"id":id})
	if not await focus_row("stack/mesh"):return false
	verify(w.book.current().room==plan.room.mesh and w.book.section.contains(w.item("fibre")),"Show reservations and the missing part in Take")
	await capture("01-held")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(w.book.current().id=="supply","Queue remains the first store action"):return false
	if not await focus_row("supply_next"):return false
	await pad(JOY_BUTTON_A)
	if not verify(w.book.page=="inputs" and w.book.rows.size()==1 and w.book.current().id=="fibre","Restrict source search to this order"):return false
	await capture("02-sources")
	await pad(JOY_BUTTON_B)
	if not await focus_row("make_room"):return false
	var q:Dictionary=w.book.current().get("quote",{})
	print("TAKE  ",q,"   load ",w.pilot.load_kg())
	if not verify(q.get("runs",0)==17 and w.net.total(q.parts)==17 and q.parts.mesh==3,"All 17 runs can fit without removing useful mesh"):return false
	var carry:Dictionary=w.pilot.cargo.duplicate()
	Supply.add(carry,q.parts)
	await capture("03-release")
	await pad(JOY_BUTTON_A)
	if not verify(w.pilot.cargo==carry and m.dispatch.mesh==17 and w.net.total(m.stock)==31,"Preserve all parts and the dispatch ledger"):return false
	if pilot:
		await pad(JOY_BUTTON_B)
		if not await focus_row("near/17"):return false
		await pad(JOY_BUTTON_A)
		if not await focus_row("stack/fibre"):return false
		for i in 16:await tap(KEY_RIGHT)
		await pad(JOY_BUTTON_A)
		await pad(JOY_BUTTON_B)
		if not await focus_row("near/9"):return false
		await pad(JOY_BUTTON_A)
		await pad(JOY_BUTTON_RIGHT_SHOULDER)
	else:
		w.pilot.cargo.fibre=17
		w.book.rebuild()
	if not verify(w.pilot.cargo.get("fibre")==17,"Seventeen fibres in pack at %.2f kg"%w.pilot.load_kg()):return false
	if not await focus_row("supply_next"):return false
	await capture("04-next")
	await pad(JOY_BUTTON_A)
	if not verify(w.pilot.cargo==carry and m.stock.get("fibre",0)+m.batch.get("fibre",0)==17,"Load only this order. Other parts stay in pack."):return false
	if not verify(w.net.queue_window(id).due.is_empty() and not w.net.queue_missing(id).is_empty(),"No more parts needed for the active seals"):return false
	w.book.close()
	if pilot:
		await wait(80)
		print("PILOT  ",m.status,"  ",m.batch,"  ",m.stock)
		if not verify(m.running and m.progress>0.,"The real press restarts on grid power"):return false
	return true

func projection(id:int)->void:
	var m:Dictionary=w.net.machines[id]
	m.progress=.33
	m.batch={"mesh":1,"fibre":1}
	m.reserved=2
	m.stock={"mesh":16,"fibre":16}
	var frame:Dictionary=w.net.queue_window(id)
	verify(frame.runs==16 and frame.due.is_empty(),"Paid cycle is not charged twice")
	var next:int=m.jobs[1].id
	w.net.move_order(id,next)
	frame=w.net.queue_window(id)
	verify(frame.order==next and frame.runs==2 and frame.recipe=="ceramic","Next order follows a pending promotion")
	verify(frame.room.mesh.next==0 and frame.room.mesh.later==16,"Protected remainder follows promoted order")
	m.jobs=[{"recipe":"seal","id":1,"remaining":1}]
	m.run_next=0
	verify(w.net.queue_window(id).order==0 and w.ops.relief_quote(id).is_empty(),"Final paid run has nothing left to load")
	m.progress=0.
	m.reserved=0
	m.batch={}
	m.stock={"fibre":48}
	m.jobs=[{"recipe":"seal","id":2,"remaining":9999}]
	var quote:Dictionary=w.ops.relief_quote(id)
	verify(quote.get("parts",{})=={"fibre":24} and quote.runs==24,"Balance both inputs for a very large order")

func exercise():
	await cold()
	var pilot:=OS.get_cmdline_user_args().has("--pilot")
	if pilot:
		await tap(KEY_ENTER)
		if not await settle():finish();return
	else:
		seed(48211)
		if not await fresh(1):finish();return
	w=shell.world
	works=w.works
	var id:=9
	if not pilot:
		if not await aisle():finish();return
		id=await fixture()
		if not id or not blockers(id):finish();return
	if await unjam(id,pilot) and not pilot:projection(id)
	finish()
