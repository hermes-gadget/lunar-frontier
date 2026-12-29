extends "res://tests/frontier/drain.gd"
## A tank, its refund and a new receiver in an otherwise empty paid sandbox.
func trial()->void:
	at(42,15)
	var id:int=w.next_id
	w.pilot.cargo=works.cards.tank.cost.duplicate()
	if not verify(works.place([piece("tank")])=="","Build the source"):return
	w.actor.position=foundation+Vector3.BACK*6.
	await wait(12)
	if not verify(w.net.deposit(id,"water",9)==9,"Put water in the reservoir"):return
	var salvage:int=w.next_id
	if not verify(works.dismantle(id)=="" and id not in w.net.machines,"Remove the loaded tank"):return
	if not verify(w.ops.stock(salvage)=={"water":9} and w.ops.within_reach(salvage),"Recover nine units on the ground"):return
	verify(not w.pilot.cargo.has("water"),"The suit cannot carry loose water")
	w.book.open("transfer",{"id":salvage})
	var row:Dictionary=w.book.current()
	print("Field case ",salvage,"   ",row.id,"   primary [",row.verb,"]   secondary [",row.aux,"]   drain ",w.ops.drain_quote(salvage,"water",1))
	if not verify(row.id=="stack/water" and row.verb=="Recover fluid" and row.aux=="Review drain","Offer fluid recovery and reviewed disposal"):return
	await pad(JOY_BUTTON_A)
	if not verify(w.book.page=="decant" and w.book.current().id=="keep","No receiver leaves the case intact"):return
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_X)
	if not verify(w.book.page=="drain" and w.book.current().id=="keep","Drain defaults to keep"):return
	await pad(JOY_BUTTON_A)
	verify(w.ops.stock(salvage).water==9,"Cancel does not lose fluid")
	w.book.close()
	# This is also the state an older, stranded case stores on disk.
	var old:=w.get_instance_id()
	await tap(KEY_F5)
	await tap(KEY_F9)
	await tap(KEY_F9)
	if not await settle():return
	w=shell.world
	works=w.works
	if not verify(w.get_instance_id()!=old and w.ops.stock(salvage)=={"water":9},"Reopen an existing sealed case"):return
	var dest:int=w.next_id
	if not verify(works.place([piece("tank",Vector3.RIGHT*8.)])=="","Rebuild using returned materials"):return
	w.actor.position=foundation+Vector3(3.,0.,5.)
	await wait(10)
	var m:Dictionary=w.net.machines[dest]
	var ops=w.ops
	verify(w.net.deposit(dest,"hydrogen",1)==1 and ops.recovery_options(salvage,"water",9).is_empty(),"Reject incompatible tank")
	w.net.withdraw(dest,"hydrogen",1)
	verify(ops.recovery_options(salvage,"ore",2).is_empty() and ops.recovery_options(salvage,"water",-3).is_empty(),"Reject solids and invalid amounts")
	var claim:Array=ops.recovery_options(salvage,"water",3)
	if not verify(claim.size()==1 and claim[0].tank==dest,"Offer matching reservoir"):return
	var p:Vector3=w.actor.position
	w.actor.position+=Vector3.RIGHT*60.
	verify(ops.recover_fluid(claim[0]).contains("changed") and m.stock.is_empty() and ops.stock(salvage).water==9,"Reject remote transfer")
	w.actor.position=p
	var n:int=m.capacity-2
	w.net.deposit(dest,"water",n)
	verify(ops.recover_fluid(claim[0]).contains("changed") and m.stock.water==n,"Room changed before confirmation")
	var feeder:int=w.allocate()
	var pipe:int=w.allocate()
	if not verify(w.net.add(feeder,"tank",m.pos+Vector3.RIGHT*30.,0.) and w.net.wire(pipe,"pipe",feeder,dest)=="","Install supply line"):return
	var packet:Dictionary={"item":"water","age":0.}
	w.net.links[pipe].packets.append(packet)
	var headroom:Array=ops.recovery_options(salvage,"water",9)
	if not verify(headroom.size()==1 and headroom[0].units==1,"A committed pipe parcel reserves its place"):return
	w.net.withdraw(dest,"water",n)
	packet.item="hydrogen"
	verify(ops.recovery_options(salvage,"water",9).is_empty(),"Inbound gas protects a currently empty tank")
	var packet_case:int=w.next_id
	var recovered:Dictionary=w.net.remove(feeder)
	w.refund(recovered,w.actor.position)
	verify(ops.stock(packet_case)=={"hydrogen":1},"Pipe salvage keeps the exact parcel")
	ops.drain(ops.drain_quote(packet_case,"hydrogen",1))
	w.net.deposit(dest,"water",n)
	w.book.open("locator")
	for i in w.book.rows.size():
		if w.book.current().get("id")=="water":break
		await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(w.book.current().id=="water","Stock finder sees sealed fluid"):return
	await pad(JOY_BUTTON_A)
	if not verify(w.book.page=="sources" and w.book.current().verb=="Open cargo","Fluid in a case has no pipe outlet"):return
	await pad(JOY_BUTTON_A)
	if not verify(w.book.page=="transfer" and w.book.current().id=="stack/water","Open case from search"):return
	w.book.accept("all")
	await capture("03-salvage")
	await pad(JOY_BUTTON_A)
	if not verify(w.book.page=="decant" and w.book.current().id=="tank/"+str(dest),"Choose reservoir"):return
	var partial:Dictionary=w.book.current().details.quote
	verify(partial.units==2 and partial.source.units==9,"Quote partial transfer against free volume")
	await capture("04-tank")
	await pad(JOY_BUTTON_A)
	if not verify(m.stock.water==m.capacity and ops.stock(salvage)=={"water":7},"Only accepted units leave the case"):return
	verify(ops.recover_fluid(partial).contains("changed"),"Cannot replay a receipt")
	w.net.withdraw(dest,"water",9)
	w.book.close()
	w.book.open("transfer",{"id":salvage})
	await pad(JOY_BUTTON_X)
	if not verify(w.book.page=="drain" and w.book.context.quote.units==1,"Review exact amount"):return
	await pad(JOY_BUTTON_DPAD_DOWN)
	await capture("05-loss")
	await pad(JOY_BUTTON_A)
	if not verify(ops.stock(salvage)=={"water":6},"Partial loss keeps remaining units"):return
	w.pilot.pin={"id":salvage}
	w.book.accept("all")
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_A)
	verify(salvage not in w.caches and not w.book.visible and w.pilot.pin.is_empty(),"Last units clear the physical case, page and pin")
	verify(m.stock.water==m.capacity-3 and not w.pilot.cargo.has("water"),"One drained, eight transferred, nothing in pack")
	var mixed:int=w.next_id
	w.make_cache({"oxygen_liquid":1,"water":2,"plate":1},p+Vector3.BACK*2.)
	var loss:Dictionary=ops.drain_quote(mixed,"water",999)
	ops.drain(loss)
	verify(ops.stock(mixed)=={"oxygen_liquid":1,"plate":1} and ops.drain(loss).contains("changed"),"Other stacks stay in place")
	ops.transfer(mixed,1,"plate",1)
	w.book.open("transfer",{"id":mixed})
	await pad(JOY_BUTTON_X)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	verify(mixed not in w.caches and not w.book.visible,"Final reviewed drain retires the empty case")
