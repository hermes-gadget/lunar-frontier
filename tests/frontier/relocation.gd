extends "res://tests/frontier/transactions.gd"
## Paid fixtures exercise the relocation model without freezing production,
## dismantling the machine or accepting a different bill on confirmation.
const Manifest:=preload("res://scripts/frontier/sim/manifest.gd")
const Network:=preload("res://scripts/frontier/industry/network.gd")

func _build(parts:Array,runs:Array=[])->int:
	var q:Dictionary=works.proposal(parts,0,runs)
	if not verify(q.error=="","Fixture layout · "+q.error):return 0
	w.pilot.cargo=q.cost.duplicate()
	for k in w.ops.fragments.values():w.pilot.retain(k,1)
	var id:int=w.next_id
	var err:String=works.place(parts,0,runs)
	if not verify(err=="","Paid construction · "+err):return 0
	return id

func _absent(q:Dictionary,msg:String)->void:
	var before:=current()
	var err:String=works.relocate(q)
	verify(err!="" and current()==before,"No mutation or debit · "+msg+" · "+err)

func _offer(id:int,delta:Vector3,turn:=0)->Dictionary:
	var before:=current()
	var q:Dictionary=works.move_quote(id,piece(works.sites[id].kind,delta,turn))
	verify(before==current(),"Discarding preview leaves work, stock, history and power alone")
	return q

func _paid_move()->void:
	at(42,15)
	var run:={"kind":"belt","a":0,"b":1,"filter":"frame","tier":1,"via":[],"priority":3}
	var power:={"kind":"power","a":1,"b":0,"filter":"","tier":1,"via":[]}
	var id:=_build([piece("press"),piece("depot",Vector3.RIGHT*12.)],[run,power])
	if not id:return
	var m:Dictionary=w.net.machines[id]
	var link:Dictionary=w.net.links[id+2]
	verify(w.net.enqueue(id,"press",3,8,true)=="","Configure three production cycles")
	m.stock={"ore":4,"frame":1}
	m.progress=.38
	m.reserved=1
	m.batch={"ore":2}
	m.heat=65.
	w.actor.position=foundation+Vector3.BACK*3.
	verify(w.geo.take("crystal_002")==1 and w.pilot.retain("crystal",1)==1,"Collect signed sample")
	w.ops.fragments["crystal_002"]="crystal"
	verify(w.ops.calibrate(id,"crystal").begins_with("Calibrated"),"Install serialised crystal")
	w.actor.position=foundation+Vector3.BACK*13.
	var jobs:Array=m.jobs.duplicate(true)
	link.packets=[{"item":"frame","sent":w.net.clock-link.transit*.35,"duration":link.transit}]
	link.priority=3
	link.delivered=29
	link.history=[w.net.clock-2.]
	link.enabled=false
	var delta:=Vector3.LEFT*20.
	_absent(_offer(id,Vector3.RIGHT*12.),"Overlapping depot")
	_absent(_offer(id,Vector3.BACK*13.),"Footprint over operator")
	_absent(_offer(id,Vector3.LEFT*60.),"Long-range cargo teleport")
	_absent(_offer(id,Vector3.UP*5.),"Missing support")
	_absent(_offer(id,Vector3.ZERO),"Identical pose")
	var wall:=piece("pressure_wall",Vector3.LEFT*10.,1)
	wall.id=w.allocate()
	w.hab.place(wall)
	var crossing:=_offer(id,delta)
	verify(crossing.error.contains("pressure"),"Cannot move through a pressure wall · "+crossing.error)
	_absent(crossing,"Pressure boundary")
	w.hab.remove(wall.id)
	var q:=_offer(id,delta)
	print("MOVE ",q.error," · ",q.cost," · reroute ",q.rerouted," · disconnect ",q.reasons)
	if not verify(q.missing=={"plate":1} and q.cargo==1 and q.rerouted.size()==2,"Exact cost for longer run"):return
	_absent(q,"Not enough plates")
	w.pilot.cargo={"plate":1}
	q=_offer(id,delta)
	if not verify(q.error=="" and not q.disconnected,"Both routes available"):return
	m.stock.frame+=1
	_absent(q,"Machine inventory changed")
	m.stock.frame-=1
	m.jobs[0].remaining-=1
	_absent(q,"Queue changed")
	m.jobs[0].remaining+=1
	link.enabled=true
	_absent(q,"Link edited")
	link.enabled=false
	var invalid:=q.duplicate(true)
	invalid.cost.clear()
	_absent(invalid,"Forged receipt")
	w.pilot.cargo={}
	_absent(q,"Payment stock no longer in reach")
	w.pilot.cargo={"plate":1}
	var previous:int=w.next_id
	w.pilot.pin={"id":id,"name":"Fabrication","pos":m.pos}
	# Normal ticking must not freeze or rewind a cycle during a review.
	m.progress=.42
	var err:String=works.relocate(q)
	if not verify(err=="","Accept placement · "+err):return
	verify(works.sites[id].pos==foundation+delta and m.pos==works.sites[id].pos and w.pilot.pin.pos==m.pos,"Same station and marker")
	verify(is_same(m,w.net.machines[id]) and w.next_id==previous,"Stable identity")
	verify(m.recipe=="press" and m.progress==.42 and m.jobs==jobs and m.boost==1 and m.heat==65.,"Preserve job and calibration")
	verify(m.stock=={"ore":4,"frame":1} and m.batch=={"ore":2} and m.reserved==1,"Stock and escrow remain separate")
	verify(w.pilot.cargo.is_empty() and works.bills[id+2]=={"plate":2},"Charge once")
	verify(link.priority==3 and link.delivered==29 and link.history.size()==1 and not link.enabled,"Line settings preserved")
	verify(link.path==q.paths[0] and link.packets.size()==1 and is_equal_approx((w.net.clock-link.packets[0].sent)/link.transit,.35),"Keep all in-flight progress")
	_absent(q,"Double-submit")
	w.net_view.refresh(w.camera.position)
	verify(w.net_view.stations[id].rig.position==m.pos,"Rig follows the machine")
	var live:=Network.new()
	verify(live.restore(w.net.snapshot(),works.sites) and live.machines[id].jobs==jobs and live.links[id+2].path==link.path,"Reload moved line and queue")
	var checkpoint:Dictionary=w.snapshot()
	verify(Manifest.valid(checkpoint),"Moved machine has a valid save")
	var back:=_offer(id,Vector3.ZERO,1)
	print("ROTATE ",back.error," · ",back.refund," · ",back.reasons)
	if not verify(back.error=="" and back.refund=={"plate":1} and back.disconnected.is_empty(),"Rotate and shorten the same line"):return
	var keep:int=back.changes[id+2].line.slots
	if not verify(keep<link.slots,"Shorter belt has fewer slots"):return
	while link.packets.size()<=keep:
		link.packets.append({"item":"frame","sent":w.net.clock,"duration":link.transit})
	_absent(back,"Belt traffic changed")
	back=_offer(id,Vector3.ZERO,1)
	verify(back.returned=={"frame":1},"Recover surplus in-flight frame")
	verify(works.relocate(back)=="" and w.pilot.cargo=={"plate":1,"frame":1} and works.bills[id+2]=={"plate":1},"Recover one paid length and the extra frame")
	verify(link.packets.size()==keep,"All other frames stay on the belt")
	verify(m.yaw==PI*.5 and works.sites[id].yaw==1 and w.net_view.stations[id].rig.rotation.y>1.56,"Rotate equipment and ports together")
	w.actor.position=foundation+Vector3.BACK*3.
	verify(w.ops.calibrate(id,"crystal",true).begins_with("Recovered") and w.ops.fragments.has("crystal_002"),"Exact sample recovered after move")
	verify(works.undo()=="" and works.sites.is_empty(),"Original grouped construction can still be undone")

func _disconnect()->void:
	# Remote endpoints here intentionally sit just within each span limit.
	at(42,15)
	var id:=_build([piece("tank")])
	if not id:return
	var target:=Vector3.LEFT*20.
	var stale:=_offer(id,target)
	var remote:int=w.allocate()
	var pipe:int=w.allocate()
	var home:int=w.allocate()
	var cable:int=w.allocate()
	w.net.add(remote,"tank",foundation+Vector3.RIGHT*232.,0.)
	_absent(stale,"Network changed")
	w.net.consumer(home,foundation+Vector3.RIGHT*174.,1.75,0,Vector3(8,4,18),{"kind":"hearth","yaw":0})
	if not verify(w.net.wire(pipe,"pipe",id,remote,"water")=="","Long water main"):return
	if not verify(w.net.wire(cable,"power",id,home)=="","Long power feed"):return
	var paid:={}
	for uid in [pipe,cable]:
		works.bills[uid]=w.net.links[uid].cost.duplicate()
		Supply.add(paid,works.bills[uid])
	w.net.machines[id].stock={"water":2}
	var line:Dictionary=w.net.links[pipe]
	line.packets=[{"item":"water","sent":w.net.clock-1.,"duration":line.transit}]
	var q:=_offer(id,target)
	print("DISCONNECT ",q.error," · ",q.reasons," · ",q.returned," · ",q.refund)
	if not verify(q.error=="" and q.disconnected==[pipe,cable] and q.refund==paid,"Recover disconnected line lengths"):return
	verify(q.power==[cable] and q.pressure==[cable],"Warn about pressure and power before accepting")
	verify(q.returned=={"water":1} and q.cargo==1,"Show enclosed fluid recovery")
	var case_id:int=w.next_id
	verify(works.relocate(q)=="" and w.net.links.is_empty() and not works.bills.has(pipe) and not works.bills.has(cable),"Detach exactly those lines")
	verify(w.pilot.cargo==paid.merged({"crystal":1}) and w.net.machines[id].stock=={"water":2},"Return paid wire and tube without draining the tank")
	verify(w.caches.has(case_id) and w.caches[case_id].stock=={"water":1},"Water in flight goes into a sealed case")
	_absent(q,"Cannot duplicate recovered cargo")

func exercise():
	await cold()
	seed(48211)
	if not await fresh(1):finish();return
	w=shell.world
	works=w.works
	w.pilot.load_limit=600.
	_paid_move()
	_disconnect()
	finish()
