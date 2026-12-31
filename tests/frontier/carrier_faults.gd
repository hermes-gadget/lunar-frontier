extends "res://tests/frontier/spaceway.gd"
## Exercise both ends of a paid manifest under deliberately hostile
## transfers. The goods are inspected at their physical owner each time.
const Service=Archive.Service

func stop_after_empty()->bool:
	var r:=order()
	r.up.fill=false
	r.up.filter={"frame":4}
	r.up.wait=60
	var prices:=line.stocks(uid) as Dictionary
	var m:Dictionary=w.net.machines[uid]
	var misses:int=r.skipped
	if not verify(line.queue(r,"repeat")=="","Start an empty timetable"):return false
	window()
	run_clock(1.2)
	verify(line.quote(r).issue==Service.EMPTY and r.skipped>misses,"Miss an empty window once")
	run_clock(1.2)
	verify(r.skipped==misses+1 and line.stocks(uid)==prices and r.phase=="stand","Missed service costs no fuel")
	verify(w.net.deposit(uid,"frame",3)==3,"Partial stock")
	r.up.minimum=4
	verify(line.quote(r).issue.begins_with("Below minimum"),"Timeout never breaks a minimum")
	verify(w.net.dispatchable(uid,"frame")==0,"The staged stacks are committed")
	r.up.minimum=0
	r.spent=2.
	verify(line.quote(r).issue.begins_with("Loading"),"Partial pickup obeys wait")
	if not verify(w.net.deposit(uid,"frame",2)==2,"Top up"):return false
	verify(line.quote(r).ready and w.net.dispatchable(uid,"frame")==1,"Every requested part can leave early. Surplus is free")
	var bridge=w.book
	bridge.open("orbit",{"id":uid})
	if not choose("seat") or not choose("commit"):return false
	verify(r.request=="up" and r.mode=="repeat","Accept a passenger on the live route")
	if not choose("cancel_seat"):return false
	bridge.close()
	verify(not r.request and r.mode=="repeat","Release only the seat")
	verify(line.queue(r,"off")=="" and w.net.dispatchable(uid,"frame")==5,"Cancel releases the source")
	verify(line.stocks(uid)==prices and m.stock=={"frame":5},"No hidden charge")
	verify(w.net.deposit(container,"frame",3)==3,"Boxed articles must count toward the loose order")
	r.cradle=container
	verify(line.queue(r,"once")=="" and w.net.dispatchable(uid,"frame")==4,"Reserve only one more frame")
	verify(line.quote(r).load.loose=={"frame":1},"No excess loading")
	verify(line.queue(r,"off")=="" and w.net.withdraw(container,"frame",3)==3,"Unseal on cancel")
	r.cradle=0
	w.net.withdraw(uid,"frame",1)
	return account("waiting")

func saturate()->bool:
	var r:=order()
	var h:Dictionary=w.net.machines[uid].stock
	var shelf:Dictionary=carrier.dry()
	shelf["ore"]=900
	var prices:Dictionary=line.stocks(uid)
	if not verify(line.queue(r,"once")=="","Book an outbound trip"):return false
	verify(line.quote(r).issue.contains("full") and h.frame==4 and line.stocks(uid)==prices,"Refuse a full receiver before lift")
	shelf["ore"]=898
	verify(line.quote(r).load.loose=={"frame":2},"Only two frames fit into the free mass")
	shelf.clear()
	if not leg("climb"):return false
	var toll:int=r.ticket.fuel
	var paid:Dictionary=line.stocks(uid)
	verify(prices.oxygen_liquid==paid.oxygen_liquid+toll and h.is_empty(),"Exactly one debit")
	verify(line._admit(r)!="" and shelf.is_empty(),"No remote opening in flight")
	# A different producer occupies the physical racks after liftoff.
	shelf["ore"]=900
	if not leg("approach",29.):return false
	run_clock(3.)
	verify(r.phase=="approach" and r.load.loose=={"frame":4} and shelf=={"ore":900},"Retain every parcel at a blocked dock")
	if not account("approach"):return false
	var broken:Dictionary=w.snapshot()
	broken.orbit.fleet[uid].ticket.up.frame=7
	verify(not Archive.valid(broken,[]),"Reject a forged waybill")
	broken=w.snapshot()
	broken.orbit.fleet[uid].installed=false
	verify(not Archive.valid(broken,[]),"No unmounted flying ship")
	broken=w.snapshot()
	broken.orbit.fleet[uid].dock=16
	verify(not Archive.valid(broken,[]),"Invalid dock")
	broken=w.snapshot()
	broken.orbit.bulk={"ore":2}
	verify(not Archive.valid(broken,[]),"Dry goods cannot enter pipes")
	if not await reload_crossing("held at dock"):return false
	r=order()
	if not verify(line.recall(r)=="" and leg("fall",3.),"Recall before unload"):return false
	if not verify(r.load.loose=={"frame":4} and carrier.dry()=={"ore":900},"Still one copy after recall"):return false
	# A booked return has priority over normal manual/automated transfers.
	verify(w.net.manual_space(uid,"ore")==296,"Reserve all 32 kg when accepting another order")
	var site:Dictionary=w.net.machines[uid]
	site.enabled=false
	if not leg("apron",25.):return false
	run_clock(2.)
	verify(r.phase=="apron" and r.load.loose=={"frame":4} and not site.stock,"No unpowered cargo transfer")
	if not account("power cut at apron"):return false
	site.enabled=true
	if not leg("stand",6.):return false
	verify(site.stock=={"frame":4} and line.stocks(uid)==paid and line.logbook.front().recall,"Power restored, original load and one payment")
	verify(line._unload(r)!="" and site.stock.frame==4 and carrier.runs==0,"Recall cannot count as delivery or unload twice")
	carrier.dry().clear()
	return account("recovered")

func wait_return()->bool:
	var r:=order()
	r.up=M.rules(true)
	r.back.filter={"wire":6}
	r.back.minimum=6
	var before:int=line.deliveries
	if not verify(line.queue(r,"repeat")=="" and leg("berth"),"Start the next service"):return false
	run_clock(18.)
	verify(r.phase=="berth" and carrier.dry()=={"frame":4} and not r.load.loose,"Wait for a real backhaul minimum")
	verify(line._admit(r)!="" and line.deliveries==before+1,"A busy receiver never replays its credit")
	carrier.dry()["wire"]=5
	run_clock(2.)
	verify(r.phase=="berth" and carrier.dry()["wire"]==5,"Five out of six cannot dispatch")
	carrier.dry()["wire"]=7
	if not leg("fall",2.):return false
	verify(line.queue(r,"off")=="","Stop after delivery")
	verify(carrier.dry()["wire"]==1 and r.load.loose=={"wire":6},"Pick up no more than requested")
	if not leg("stand",25.):return false
	var back:Dictionary=w.net.machines[uid]
	verify(back.stock=={"wire":6} and carrier.runs==1,"One backhaul receipt retains credit for the scheduled departure")
	w.net.withdraw(uid,"wire",6)
	r.back=M.rules(false)
	r.empty=true
	var charge:Dictionary=line.stocks(uid)
	if not verify(line.queue(r,"repeat")=="" and leg("climb"),"Explicitly reposition empty"):return false
	verify(M.count(r.load)==0 and line.stocks(uid).oxygen_liquid==charge.oxygen_liquid-Service.M.BASE_FUEL,"Empty ship still burns cryogens")
	verify(leg("stand",64.) and line.queue(r,"off")=="" and carrier.runs==1,"Empty leg cannot advance a production order")
	return account("after backhaul")

func priorities()->bool:
	var secondary:=_machine("pad",Vector3(-36.,0.,-39.))
	# A single 40 kW core cannot power two 20 kW pads plus the hall.
	var reactor:=_machine("fission",Vector3(-60.,0.,-32.))
	var radiator:=_machine("radiator",Vector3(-60.,0.,-15.))
	for equipment in [secondary,radiator]:
		var cable:int=w.allocate()
		if not verify(w.net.wire(cable,"power",reactor,equipment)=="","Second complex power"):return false
		works.bills[cable]={}
	works._log_build([reactor,radiator,secondary])
	w.on_constructed([reactor,radiator,secondary])
	run_clock(3.)
	var r:=order()
	var other:Dictionary=line.order(secondary)
	if not verify(w.net.deposit(secondary,M.SHIP,1)==1 and line.attach(other,true)=="","Fit another Oriole"):return false
	r.empty=false
	other.stand=uid
	verify(line.queue(other,"once")!="","Reject a different pad’s inbuilt hold")
	other.stand=secondary
	r.priority=0
	other.priority=3
	w.net.deposit(uid,"tiles",3)
	w.net.deposit(secondary,"tiles",4)
	if not verify(line.queue(r,"once")=="" and line.queue(other,"once")=="","Two simultaneous requests"):return false
	verify(line.quote(other).ready and line.quote(r).ready,"Both sites ready   "+line.quote(other).issue+"  "+line.quote(r).issue)
	window()
	run_clock(1.8)
	verify(other.phase=="climb" and r.phase=="stand","Give the highest priority ready ship the corridor   "+str(line.alerts))
	verify(line.depart(r)!="" and w.net.machines[uid].stock.get("tiles")==3,"No second departure during that window")
	verify(line.queue(r,"off")=="","Cancel lower priority service")
	return account("traffic")

func exercise()->void:
	await cold()
	configure_quality()
	seed(48211)
	if await fresh(1):
		attach_world()
		if await build_site() and await deploy_core() and stop_after_empty() and await saturate() and wait_return():priorities()
	finish()
