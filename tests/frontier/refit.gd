extends "res://tests/frontier/transactions.gd"
## Controlled shell jobs. Work is paid from local inventory. The adjoining
## doors, industrial freight, compressed air and blueprint stock stay live.
const Refit:=preload("res://scripts/frontier/hab/retrofit.gd")
const Recovery:=preload("res://scripts/frontier/hab/reclamation.gd")

func shell_parts()->Array:
	return [piece("deck"),piece("wall",Vector3.BACK*4),piece("wall",Vector3.LEFT*4,1),
		piece("wall",Vector3.RIGHT*4,1),piece("window",Vector3.FORWARD*4),piece("roof",Vector3.UP*4)]

func build(parts:Array)->int:
	var start:int=w.next_id
	var offer:Dictionary=works.proposal(parts)
	if not verify(offer.error=="","Base construction   "+str(offer.error)):return 0
	w.pilot.cargo=offer.cost.duplicate()
	var err:String=works.place(parts)
	if not verify(err=="","Initial construction   "+err):return 0
	return start

func fit(id:int,mode:="room")->bool:
	var preview:=Refit.quote(w,id,mode)
	var failure:=Refit.fit(w,preview)
	return verify(failure=="","Fit %d   "%id+mode+"   "+failure)

func reject_fit(preview:Dictionary,text:String)->void:
	var old:=current()
	var failure:=Refit.fit(w,preview)
	verify(failure.to_lower().contains(text),"Refit blocked   "+text+"   "+failure)
	verify(current()==old,"No mutations after rejection   "+text)

func ledger_checks()->void:
	at(-26.,-30.)
	foundation.y+=1.
	var start:=build(shell_parts())
	if not start:return
	var anchor:=start+1
	works.rename("East compression",anchor)
	works.paint_site(anchor,2)
	var old:=current()
	var scan:=Refit.survey(w,anchor)
	print("SURVEY   ",scan)
	verify(scan.issue=="" and scan.dock==anchor and scan.targets.size()==6,"Inspect an opaque wall for the dock")
	verify(scan.volume==256. and scan.gap==320. and scan.seconds==10.24,"Empty shell, reserve, fill time")
	verify(scan.load==1.524 and is_equal_approx(scan.peak,2.542),"Load from the same physical terms")
	var q:=Refit.quote(w,anchor,"room",scan)
	verify(old==current(),"Preview cannot reserve or install")
	var charge:={"plate":3,"seal":18,"glass":2,"motor":1}
	verify(q.missing==charge and q.order.returning=={"frame":1},"Glass credit, reused door plate and exact net bill")
	reject_fit(q,"need")
	w.pilot.cargo=charge.duplicate()
	reject_fit(q,"changed")
	var funded:=Refit.quote(w,anchor,"room")
	var forged:=funded.duplicate(true)
	forged.order.new[anchor].processor=130
	reject_fit(forged,"changed")
	w.actor.position=foundation+Vector3.RIGHT*32.
	reject_fit(funded,"within")
	w.actor.position=foundation+Vector3.BACK*4.
	reject_fit(funded,"step away")
	w.actor.position=foundation+Vector3.BACK*10.
	var n:int=w.next_id
	if not fit(anchor):return
	verify(n==w.next_id and w.hab.inspect(start).volume==256.,"All permanent identifiers and sealed volume")
	verify(works.site_name(anchor)=="East compression" and w.hab.pieces[anchor].color==2,"Paint and local name survive")
	verify(works.sites[anchor].kind=="bulkhead" and works.sites[start+4].kind=="pressure_glass","Correct two wall treatments")
	verify(w.pilot.cargo=={"frame":1},"Only unused paid frame returned")
	for id in range(start,start+6):verify(works.bills[id]==works.cards[works.sites[id].kind].cost,"Correct salvage ledger "+str(id))
	reject_fit(funded,"already pressure")
	w.pilot.take("frame",1)
	var frozen:=current()
	verify(works.undo().contains("Return") and current()==frozen,"Credit must be present for undo")
	w.pilot.cargo.frame=1
	verify(works.undo()=="" and w.pilot.cargo==charge,"Reverse the conversion only")
	verify(works.sites.size()==6 and w.hab.inspect(start).volume==0.,"Restore original outer hull")
	verify(works.history.size()==1 and works.sites[anchor].kind=="wall","Prior build intact")
	if not fit(anchor):return
	w.unlimited=true
	w.pilot.take("frame",1)
	verify(works.undo().contains("Return"),"Sandbox toggle cannot duplicate a credit")
	w.pilot.cargo.frame=1
	verify(works.undo()=="","Undo after returning the spare")
	var earned:Dictionary=w.pilot.cargo.duplicate()
	if not fit(anchor):return
	verify(works.bills[start]=={"frame":4} and works.bills[start+4]=={"glass":2},"No free upgrade can be cashed out")
	verify(works.undo()=="" and w.pilot.cargo==earned,"Free conversion conserves paid stock")
	w.unlimited=false
	verify(works.undo()=="" and works.sites.is_empty(),"Original construction still removable")

func door_checks()->void:
	at(-26.,-30.)
	foundation.y+=1.
	var parts:=shell_parts()
	parts[1].kind="gate"
	var first:=build(parts)
	if not first:return
	var q:=Refit.survey(w,first)
	verify(q.leak is Vector3 and q.issue.contains("Open") and not q.targets.has(first+1),"Mark an open shutter as a leak")
	reject_fit(Refit.quote(w,first,"room"),"open")
	w.hab.interact(first+1,foundation)
	reject_fit(Refit.quote(w,first+1,"door"),"lower")
	w.hab.interact(first+1,foundation)
	w.pilot.cargo=Refit.quote(w,first+1,"door").missing.duplicate()
	if not fit(first+1,"door"):return
	q=Refit.survey(w,first)
	verify(q.leak==null and q.dock==first+1 and q.targets.size()==5,"An explicit dock makes this hall viable")
	w.pilot.cargo=Refit.quote(w,first,"room").missing.duplicate()
	if not fit(first):return
	var auxiliary:=piece("airlock",Vector3.BACK*6,2)
	var lock:=build([auxiliary])
	if not lock:return
	w.hab.tick(0.)
	verify(w.hab.owners.get(lock,0)==w.hab.owners[first],"Physical attachment by the rear collar")
	var centre:Vector3=auxiliary.pos
	w.hab.interact(lock,centre+Vector3.BACK*3)
	for i in 25:w.hab.tick(.1,{},[centre])
	verify(w.hab.state[lock].outer>=.999,"Manual outer hatch")
	verify(w.hab.lock_control(lock,centre).message.contains("EVA"),"Announce continued suit use")
	w.hab.interact(lock,centre)
	for i in 55:
		w.hab.tick(.1,{},[centre])
		verify(w.hab.state[lock].outer<.001 or w.hab.state[lock].inner<.001,"EVA interlock")
	verify(w.hab.accessible(first+1,2) and not w.hab.breathable(centre),"Enter an unfilled industrial hall")
	var air:=build([piece("air_plant")])
	if not air:return
	w.hab.tick(0.)
	verify(w.hab.supply(lock,"cartridge",1)==1,"Supply through external service coupling")
	w.hab.tick(.15,{air:true},[centre])
	verify(w.hab.inspect(first).air==0.,"No pumping with dry hatch open")
	for i in 160:w.hab.tick(.1,{air:true})
	var info:Dictionary=w.hab.inspect(air)
	verify(info.air==256. and info.reserve==44. and info.safe,"Real air, rest and pressure   "+str(info.status))
	verify(is_equal_approx(info.kw,1.524),"Circulation after fill")
	reject_fit(Refit.quote(w,first+2,"feed"),"live")
	verify(Refit.check_undo(w,works.history[-3]).contains("Live"),"Never undo through a live pressure boundary")
	var h=w.hab
	verify(Recovery.set_hold(h,lock,true,[centre]).contains("Clear"),"Interlock with EVA operator in chamber")
	verify(Recovery.set_hold(h,air,true,[foundation]).contains("Clear"),"Refuse to evacuate an occupied room")
	verify(h.supply(air,"cartridge",1)==1,"Store a second cartridge")
	verify(Recovery.set_hold(h,lock,true,[]).contains("reservoir"),"Never vent excess on an empty tank margin")
	var tank:=build([piece("air_reservoir",Vector3.RIGHT*2.)])
	if not tank:return
	h.tick(.01,{air:true})
	verify(Recovery.set_hold(h,first+1,true,[])=="","Select through external docking wall")
	verify(is_equal_approx(h.demand()[air],2.542),"Pay full pumping power during recovery")
	verify(h.supply(lock,"cartridge",1)==0,"Keep gas receipt isolated")
	h.tick(1.,{air:true},[centre])
	h.tick(1.,{air:true},[foundation])
	h.tick(1.,{})
	verify(h.inspect(air).air==256.,"Occupancy and a power cut suspend the pump")
	h.tick(2.,{air:true})
	verify(h.inspect(air).air==206. and h.inspect(air).reserve==394.,"Metered transfer without loss")
	var saved:Dictionary=h.save()
	h.restore(saved)
	verify(Recovery.report(h,lock).held and h.inspect(air).air==206.,"Restore recovery at exact pressure")
	for i in 89:
		h.tick(.1,{air:true})
		var state:Dictionary=h.inspect(lock)
		verify(is_equal_approx(state.air+state.reserve,600.) and h.vented==0.,"Closed mass ledger during recovery")
	verify(h.inspect(air).air==0. and is_equal_approx(h.demand()[air],.05),"Idle pump holds dry bay")
	h.interact(lock,centre)
	for i in 40:h.tick(.1,{air:true},[centre])
	verify(h.state[lock].inner>=.99 and h.state[lock].chamber==0. and h.inspect(lock).reserve==600.,"Dry EVA uses no stored atmosphere")
	verify(Recovery.set_hold(h,lock,false,[])=="","Reopen for operation")
	h.tick(1.,{air:true})
	verify(h.inspect(air).air==0.,"Dry entry has to close before refill")
	for i in 180:h.tick(.1,{air:true})
	verify(h.inspect(air).air==256. and h.inspect(lock).safe and h.inspect(lock).reserve==344.,"Reuse the exact recovered gas")

func partitions()->void:
	at(44.,-30.)
	foundation.y+=1.5
	var panels:=[piece("half_wall",Vector3.ZERO,1)]
	for signum:float in [-1.,1.]:
		var offset:=Vector3.RIGHT*2.*signum
		panels.append_array([piece("quarter_deck",offset),piece("quarter_roof",offset+Vector3.UP*4),
			piece("half_wall",offset+Vector3.BACK*2),piece("half_wall",offset+Vector3.FORWARD*2),
			piece("half_wall",offset*2,1)])
	var seam:=build(panels)
	if not seam:return
	reject_fit(Refit.quote(w,seam,"room"),"partition")
	var left:=Refit.quote(w,seam+1,"room")
	verify(not left.error and left.targets.size()==6 and left.targets[seam]=="pressure_half_wall","Choose one room with a common partition")
	w.pilot.cargo=left.missing.duplicate()
	if not fit(seam+1):return
	verify(w.hab.inspect(seam+1).volume==64. and w.hab.inspect(seam+6).volume==0.,"EVA workshop beside a sealed control space")
	var right:=Refit.survey(w,seam+6)
	verify(right.volume==64. and right.targets.size()==5 and not right.targets.has(seam),"Bill shared material once")
	w.pilot.cargo=Refit.quote(w,seam+6,"room").missing.duplicate()
	if not fit(seam+6):return
	verify(w.hab.hull.shared.has(seam) and w.hab.zones.size()==2,"Both sides of the partition are active")
	var z:int=w.hab.owners[seam+1]
	w.hab.zones[z].air=54.
	verify(works.undo()=="","Undo adjacent dry room without opening first bay")
	verify(w.hab.inspect(seam+1).air==54. and w.hab.vented==0.,"Adjacent gas retained")
	verify(works.undo().contains("Live"),"Protect the first bay")
	w.hab.zones[w.hab.owners[seam+1]].air=0.
	verify(works.undo()=="" and works.undo()=="","Return both small rooms to inventory")

func cable()->void:
	at(52.,28.)
	foundation.y+=1.5
	var first:=build(shell_parts())
	if not first:return
	var path:=PackedVector3Array([foundation+Vector3.UP,foundation+Vector3.UP+Vector3.RIGHT*8])
	# A straight segment with no sample points in the wall. The field
	# exercise separately connects a real air plant and a powered bank.
	w.net.links[491]={"id":491,"kind":"power","path":path}
	var scan:=Refit.survey(w,first)
	verify(scan.ports==1 and scan.targets.get(first+3)=="pressure_port","Automatically sleeve a line")
	verify(scan.dock!=first+3,"Do not run electricity through the lock")
	reject_fit(Refit.quote(w,first+3,"piece"),"crosses")
	reject_fit(Refit.quote(w,first+3,"door"),"crosses")
	w.pilot.cargo=Refit.quote(w,first,"room").missing.duplicate()
	var ready:=Refit.quote(w,first,"room")
	w.net.links[491].path=PackedVector3Array([foundation+Vector3.UP,foundation+Vector3.UP*6])
	reject_fit(ready,"reroute")
	w.net.links[491].path=path
	if fit(first):
		verify(w.net.links[491].path==path and works.sites[first+3].kind=="pressure_port","Do not reroute or remove line")
		verify(works.undo()=="","Restore beneath a live crossing")
	w.net.links.erase(491)
	verify(works.undo()=="","Release original job")

func exercise():
	await cold()
	seed(48211)
	if not await fresh(1):
		finish()
		return
	w=shell.world
	works=w.works
	w.pilot.load_limit=990.
	ledger_checks()
	partitions()
	cable()
	door_checks()
	finish()
