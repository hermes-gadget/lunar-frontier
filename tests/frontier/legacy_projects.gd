extends SceneTree
## Controlled late-game fixture. Real cargo, recipes, claims, capacity and
## time accounting. Room access, geology, passenger and port events are
## isolated inputs, not a claim of a new campaign or a physical journey.
const Programme:=preload("res://scripts/frontier/legacy/projects.gd")
const Record:=Programme.Record
const Charter:=Programme.C
const Stand:=Programme.Standing
const Supply:=Programme.Supply
const Holds:=Programme.Exchange.H

class Terrain:
	var deposits:=[]
	func height(_x:float,_z:float)->float:return 0.

class Platforms:
	var riding:=false
	var transit:={"lines":{},"fleet":{}}
	func parked(_p:Vector3,_r:float)->Array:return []

class Cabin:
	var pieces:={}
	var live:=true
	func working(_id:int)->bool:return live
	func pressure_piece(id:int)->bool:return id in pieces

class Neighbourhood:
	var map:={"rooms":{},"beds":3,"seats":3,"sites":{}}
	func floorplan(_id:int)->Dictionary:return map

class Watch:
	var town:=Neighbourhood.new()
	var complement:=3
	var halted:=false
	func members(_id:int)->Array:return range(complement)
	func paused(_id:int)->bool:return halted

class Flights:
	var moving:=false
	func live_voyage()->bool:return moving

class Traffic:
	var pending:={}
	func inbound()->Dictionary:return {"stock":pending}

class Station:
	var rack:={}
	var orbiting:=false
	var open:=false
	var slots:=32
	var ceiling:=2400.
	var routes:=Traffic.new()
	func dry()->Dictionary:return rack
	func away()->bool:return orbiting
	func online()->bool:return open
	func cells()->int:return slots
	func limit()->float:return ceiling

class Yard extends Node:
	var net:=preload("res://scripts/frontier/industry/network.gd").new()
	var works:=preload("res://scripts/frontier/sim/works.gd").new()
	var pilot:=preload("res://scripts/frontier/sim/pilot_record.gd").new(net.items)
	var freight:=Platforms.new()
	var geo:=Terrain.new()
	var districts:=Watch.new()
	var hab:=Cabin.new()
	var port:=Flights.new()
	var orbit:=Station.new()
	var actor:={"position":Vector3.ZERO}
	var career:={"era":8}
	var work:={"mast":0}
	var sandbox:=false
	var unlimited:=false
	var expeditions
	func goods(parts:Dictionary)->String:return str(parts)
	func item(key:String)->String:return net.items[key].name
	func site(id:int,kind:String,pos:Vector3)->void:
		works.sites[id]={"id":id,"kind":kind,"pos":pos}
		net.consumer(id,pos,1.,0,Vector3.ONE,{"kind":kind})
		net.machines[id].powered=true
	func line(id:int,a:int,b:int,length:float)->Dictionary:
		var row:={"id":id,"a":a,"b":b,"length":length,"enabled":true,"kind":"station","passengers":12,
			"delivered":200,"returned":{"panel":3},"calls":[]}
		freight.transit.lines[id]=row
		freight.transit.fleet[id+100]={"line":id,"recall":false}
		return row

var checks:=0
var fails:=0
var w:=Yard.new()
var x:=Programme.new()

func check(ok:bool,label:String)->bool:
	checks+=1
	if not ok:
		fails+=1
		printerr("FAIL   ",label)
	return ok

func _pack()->Dictionary:
	return {"sandbox":w.sandbox,"career":w.career.duplicate(),"next_id":256,
		"construction":{"sites":w.works.sites.duplicate(true)},"legacy":x.snapshot()}

func _reload()->void:
	var state:=_pack()
	check(Record.valid(state),"Completed work and all open receipts survive validation")
	var saved:Dictionary=bytes_to_var(var_to_bytes(state.legacy))
	x.free()
	x=Programme.new()
	x.setup(w)
	x.restore(saved)
	check(x.state==state.legacy,"Cold ledger load restores every spent unit, line counter and timer")
	saved.jobs.clear()
	check(x.state==state.legacy,"Load holds no aliases to the serialized dictionary")

func _initialize()->void:
	w.works.w=w
	x.setup(w)
	_catalogue()
	_open()
	_town()
	_rail()
	_sky()
	_observe()
	_exchange()
	_archive()
	x.free()
	w.free()
	print("Continuing works   ",checks," checks   ",fails," failures")
	quit(1 if fails else 0)

func _catalogue()->void:
	for key:String in Charter.KEYS:
		for phase:Array in Charter.INSTALL[key]:
			check(Holds.fits(w.net.items,phase[1],48,5000.),key+" uses real, storable parts")
			for item:String in phase[1]:
				check(w.net.recipes.values().any(func(r):return r.outputs.has(item)),item+" has a production method")
	for i in Charter.TENDERS.size()*3:
		var offer:=Charter.contract(i)
		check(Holds.fits(w.net.items,offer.bill,32,2400.),"Order %d fits orbital cargo"%i)
		var bonus:Dictionary=offer.fees.duplicate()
		for goods:Dictionary in Charter.PREMIUM.values():Supply.add(bonus,goods)
		check(Holds.fits(w.net.items,bonus,32,2400.),"Return %d supports all service bonuses"%i)

func _open()->void:
	check(Record.valid({}) and Record.valid({"legacy":{}}),"Old colonies require no new field")
	check(not x.unlocked() and not x.snapshot() and not x.tender(),"Final Mars era is still gated")
	check(not x.inspect("rail",7),"An unopened board cannot mint a receipt")
	w.sandbox=true
	check(x.unlocked(),"Creative planning may inspect the works")
	w.sandbox=false
	w.career.era=9
	check(x.unlocked() and not x.suggest("vault"),"Free play opens the empty programme")
	w.site(2,"hearth",Vector3.ZERO)
	w.pilot.cargo={"panel":8,"filter":1}
	check(not x.inspect("vault",2).ticket,"A surface home cannot pass for a subterranean town")
	var p:=Vector3(0.,-16.,0.)
	w.works.sites[2].pos=p
	w.actor.position=p
	var offer:Dictionary=x.inspect("vault",2).ticket
	if not check(offer and offer.offer=={"panel":8},"Only matching partial consignments are quoted"):return
	w.actor.position+=Vector3.RIGHT*22.01
	x.confirm(offer)
	check(w.pilot.cargo.panel==8 and not x.state.jobs.vault.paid,"Remote approval takes nothing")
	w.actor.position=p
	w.work.mast=5
	check(not x.inspect("vault",2).ticket,"Mast camera cannot send a remote backpack")
	w.work.mast=0
	w.orbit.orbiting=true
	check(not x.inspect("vault",2).ticket,"Aboard the station, the stored surface position conveys no reach")
	w.orbit.orbiting=false
	w.pilot.cargo.panel=7
	x.confirm(offer)
	check(w.pilot.cargo.panel==7 and not x.state.jobs.vault.site,"Stale quantities require a new review")
	w.pilot.cargo.panel=8
	x.confirm(offer)
	check(x.state.jobs.vault.paid=={"panel":8} and w.pilot.cargo=={"filter":1},"Charge eight panels once, leave the filter")
	x.confirm(offer)
	check(x.state.jobs.vault.paid=={"panel":8},"A second click cannot duplicate delivered panels")
	_reload()
	check(w.net.add(17,"depot",p+Vector3.RIGHT*10.,0.),"Real supply depot")
	w.works.sites[17]={"id":17,"kind":"depot","pos":w.net.machines[17].pos}
	check(w.net.add(18,"assembler",p+Vector3.RIGHT*16.,0.),"Real queued assembler")
	check(w.net.wire(21,"belt",17,18,"seal")=="","Physical outgoing line")
	check(w.net.enqueue(18,"life_kit",1,8,true)=="","Real support order")
	check(w.net.deposit(17,"seal",1)==1,"One seal for the support order")
	var risk:=x.inspect("vault",2)
	check(not risk.ticket and risk.issue.contains("Order"),"Reject bulk diversion of a live order")
	w.net.links[21].enabled=false
	var released:=x.inspect("vault",2)
	if check(not released.ticket.is_empty(),"Retired allocation can now be contributed"):
		x.confirm(released.ticket)
		check(not w.net.machines[17].stock and x.state.jobs.vault.paid.seal==1,"Debit from the real depot")

func _fund(key:String,id:int)->bool:
	w.actor.position=w.works.sites[id].pos
	for _batch in 40:
		var q:=x.inspect(key,id)
		if q.funded:return true
		if not q.due:return check(false,"Missing bill "+key)
		w.pilot.cargo.clear()
		for item:String in q.due:
			var n:=mini(q.due[item],w.pilot.room(item))
			if n:w.pilot.cargo[item]=n
		if not check(w.pilot.mass(w.pilot.cargo)<=w.pilot.load_limit+.001,key+" every batch fits a physical pack"):return false
		var offer:=x.inspect(key,id)
		if not check(offer.ticket and offer.offer==w.pilot.cargo,key+" exact reviewable parcel "+str(offer.issue)):return false
		x.confirm(offer.ticket)
		if not check(w.pilot.cargo.is_empty(),key+" staged batch debited exactly"):return false
	return check(false,"Too many deliveries "+key)

func _town()->void:
	var plan:Dictionary=w.districts.town.map
	for id in range(2,10):
		plan.rooms[id]=true
		w.hab.pieces[id]={"pos":Vector3((id-2)*7.,-16.,0.)}
	if not _fund("vault",2):return
	x.step(18.5)
	check(x.state.jobs.vault.watch==18. and x.state.fraction==.5,"Watch accumulates in simulation seconds")
	_reload()
	w.districts.halted=true
	x.step(110.)
	check(x.state.jobs.vault.watch==18.,"A refuge order pauses the watch")
	w.districts.halted=false
	x.step(26.5)
	check(x.state.jobs.vault.level==1 and not x.state.jobs.vault.paid,"Only one paid installation commissioned")
	x.step(10000.)
	check(x.state.jobs.vault.level==1,"Time alone cannot commission the next tier")
	if not _fund("vault",2):return
	w.districts.complement=6
	plan.beds=6
	plan.seats=6
	x.step(122.)
	check(x.state.jobs.vault.watch==0.,"A clinic and crops must actually be reachable")
	plan.sites={"clinic":[9],"greenhouse":[8]}
	x.step(120.)
	check(x.state.jobs.vault.level==2,"Second living district opens")
	if not _fund("vault",2):return
	w.districts.complement=12
	plan.beds=12
	plan.seats=12
	plan.sites.lab=[7]
	w.hab.pieces[9].pos.y=0.
	x.step(241.)
	check(x.state.jobs.vault.level==2,"A surface room cannot replace the eighth sheltered room")
	w.hab.pieces[9].pos.y=-16.
	x.step(240.)
	check(x.state.jobs.vault.level==3,"Twelve residents and eight covered rooms complete the district")
	_reload()

func _rail()->void:
	for id in range(32,38):w.site(id,"station",Vector3((id-32)*1100.,0.,300.))
	var a:=w.line(50,32,33,1000.)
	var remote:=w.line(53,36,37,5100.)
	if not _fund("rail",32):return
	remote.delivered+=2400
	remote.passengers+=20
	x.step(50.)
	check(not x.state.jobs.rail.loads and not x.state.jobs.rail.rides,"No old or disconnected traffic")
	a.passengers+=1
	a.returned.panel+=4
	a.delivered+=8
	x.step(12.)
	_reload()
	x.step(8.)
	check(x.state.jobs.rail.level==1 and x.state.jobs.rail.loads==12,"Directional receipts and passenger rides survive reload")
	if not _fund("rail",32):return
	var b:=w.line(51,33,34,1300.)
	x.step(1.)
	b.enabled=false
	x.step(1.)
	b.delivered+=800
	b.enabled=true
	x.step(1.)
	check(x.state.jobs.rail.loads==12,"A closed line cannot bank receipts")
	b.passengers+=1
	b.delivered+=48
	x.step(45.)
	check(x.state.jobs.rail.level==2,"Two linked services, two rides and sixty parcels")
	if not _fund("rail",32):return
	var c:=w.line(52,34,35,1800.)
	x.step(1.)
	c.passengers+=2
	c.delivered+=120
	x.step(3.)
	w.net.machines[33].powered=false
	x.step(100.)
	check(x.state.jobs.rail.watch==3.,"Loss of a junction breaks the scheduled network")
	w.net.machines[33].powered=true
	x.step(87.)
	check(x.state.jobs.rail.level==3 and not x.state.jobs.rail.meters,"Only the commissioned component receives a permanent plaque")
	_reload()

func _sky()->void:
	w.site(70,"mast",Vector3(0.,0.,1000.))
	w.site(71,"mast",Vector3(800.,0.,1000.))
	w.site(72,"mast",Vector3(1750.,0.,1000.))
	if not _fund("array",70):return
	x.step(40.)
	if not _fund("array",70):return
	x.step(90.)
	if not _fund("array",70):return
	x.step(280.)
	check(x.state.jobs.array.level==2,"Three collinear stations do not form a baseline triangle")
	w.works.sites[71].pos.z+=300.
	x.step(180.)
	check(x.state.jobs.array.level==3,"Third relay measures a 300 m off-axis separation")
	w.geo.deposits=[{"id":"weak","item":"ore","grade":80,"amount":-1,"kind":"seam","pos":Vector3.ZERO},
		{"id":"prime","item":"ore","grade":131,"amount":-1,"kind":"seam","pos":Vector3.RIGHT*155.},
		{"id":"tied","item":"ore","grade":131,"amount":-1,"kind":"seam","pos":Vector3.RIGHT*250.},
		{"id":"empty","item":"ore","grade":145,"amount":0,"kind":"seam","pos":Vector3.BACK},
		{"id":"loose","item":"ore","grade":155,"amount":6,"kind":"clast","pos":Vector3.FORWARD}]
	var ore:=x.chart().get("ore",{}) as Dictionary
	check(ore.get("id")=="prime","Operate the telescope using physical seams, with distance as a tie-break")
	w.works.sites[77]={"seam":"prime","kind":"digger","pos":Vector3.ZERO}
	check(x.chart().get("ore",{}).get("id")=="tied","Exclude occupied deposits from the chart")
	w.net.machines[71].powered=false
	check(x.chart().is_empty(),"Loss of the off-axis relay stops the survey service")
	w.net.machines[71].powered=true
	_reload()

func _observe()->void:
	if x.state.jobs.array.level!=3:return
	check(not x.chart(true) and not x.state.jobs.array.has("sky"),"Legacy installation keeps the original chart")
	x.observe(71,0)
	x.observe(70,-1)
	check(not x.state.jobs.array.has("sky"),"Reject stale dish and invalid field")
	x.observe(70,0)
	x.step(33.)
	_reload()
	var sky:Dictionary=x.state.jobs.array.sky
	check(sky.field==0 and sky.exposure==[5,0,0],"Drive settles before exposing")
	w.net.machines[71].powered=false
	x.step(200.)
	x.observe(70,1)
	check(sky.field==0 and sky.exposure==[5,0,0],"Loss of baseline prevents acquisition")
	w.net.machines[71].powered=true
	x.step(28.)
	check(sky.exposure[0]==5,"Reacquire before continuing")
	x.observe(70,1)
	x.step(1000.)
	check(sky.field==-1 and sky.exposure==[5,36,0],"One selected field per watch")
	x.observe(70,2)
	x.step(56.)
	check(not x.chart(true),"All bearings required for the short route")
	x.observe(70,0)
	x.step(43.)
	_reload()
	check(x.chart(true).get("ore",{}).get("id")=="weak" and x.chart().ore.id=="tied","Nearest open seam differs from richest")
	var reading:=Stand.read(w,"array",x.state.jobs.array,70)
	check(reading.baseline==Vector3.RIGHT*1750.,"Current powered baseline from actual locations")
	for i in 3:
		var axis:=Programme.Fields.aim(i)
		var ray:=Basis(Vector3.UP,axis.x)*Basis(Vector3.RIGHT,axis.y)*Vector3.UP
		var field:Array=Programme.Fields.FIELDS[i]
		check(roundi(rad_to_deg(asin(ray.y)))==field[2] and posmod(roundi(rad_to_deg(atan2(ray.x,-ray.z))),360)==field[1],"Mount follows recorded bearing")
	w.net.machines[70].powered=false
	check(not x.chart(true),"Nearest chart also needs live power")
	w.net.machines[70].powered=true
	for field in [["field",3],["field",0],["settle",1],["exposure",[20,36,29]],["exposure",[20,36,NAN]]]:
		var bad:=_pack()
		bad.legacy.jobs.array.sky[field[0]]=field[1]
		check(not Record.valid(bad),"Reject malformed sky progress")

func _exchange()->void:
	check(not x.tender().ticket,"No online berth")
	w.orbit.open=true
	var first:=x.tender()
	var bill:Dictionary=first.job.bill
	x.delivered(bill)
	x.confirm(first.ticket)
	check(x.state.order.active and not x.state.order.landed,"Only arrivals after acceptance count")
	x.delivered({"panel":-1,"liner":3.5,"ore":5})
	check(not x.state.order.landed,"Reject invalid quantities and unrelated cargo")
	Supply.add(w.orbit.rack,{"panel":3})
	x.delivered({"panel":3})
	_reload()
	check(x.tender().awaiting.panel==9,"Retain partial admission evidence across a cold start")
	Supply.add(w.orbit.rack,x.tender().awaiting)
	x.delivered(bill)
	check(x.state.order.landed==bill,"Stamp no more than the requested quantity")
	w.port.moving=true
	check(not x.tender().ticket,"Harrier retains exclusive access during a live voyage")
	w.port.moving=false
	w.orbit.rack.erase("liner")
	check(not x.tender().ticket and x.tender().missing=={"liner":6},"Cargo consumed elsewhere cannot be spent twice")
	w.orbit.rack.liner=6
	w.orbit.slots=Holds.used(w.net.items,x.tender().fees)
	check(not x.tender().ticket.is_empty(),"An exact fit is accepted before any new launch")
	w.orbit.routes.pending={"gear":1}
	check(not x.tender().ticket and x.tender().issue.contains("room"),"Leave space for another inbound service")
	w.orbit.slots=32
	w.orbit.ceiling=2.
	check(not x.tender().ticket,"Respect payload mass independently of slots")
	w.orbit.ceiling=2400.
	var q:=x.tender()
	if not check(q.ticket and q.services.size()==3,"Each operating project contributes its service premium"):return
	w.net.machines[2].powered=false
	x.confirm(q.ticket)
	check(w.orbit.rack==bill and x.state.order.active,"If a premium expires, the player must review the new rate")
	w.net.machines[2].powered=true
	x.confirm(q.ticket)
	check(w.orbit.rack==q.fees and x.state.order.number==1 and not x.state.order.active,"Handover physically exchanges solids and advances exactly once")
	x.confirm(q.ticket)
	check(w.orbit.rack==q.fees and x.state.order.number==1,"Reject a previous contract receipt")
	_reload()
	w.orbit.rack.clear()
	for offer in range(1,8):
		var next:=x.tender()
		check(next.job.title!=q.job.title and next.job.number==offer,"Rotate construction contracts")
		x.confirm(next.ticket)
		Supply.add(w.orbit.rack,next.job.bill)
		x.delivered(next.job.bill)
		q=x.tender()
		if not check(q.ticket.has("fees"),"Fund rotating contract %d"%offer):return
		x.confirm(q.ticket)
		check(w.orbit.rack==q.fees,"Exact industrial return on contract %d"%offer)
		w.orbit.rack.clear()
	check(x.tender().job.lots==2,"Repeat contracts grow to a second shipment lot")
	_reload()

func _archive()->void:
	var clean:=_pack()
	var bad:=clean.duplicate(true)
	bad.legacy.jobs.vault.watch=NAN
	check(not Record.valid(bad),"Reject non-finite time")
	bad=clean.duplicate(true)
	bad.legacy.jobs.array.level=4
	check(not Record.valid(bad),"Reject impossible stage")
	bad=clean.duplicate(true)
	bad.legacy.order.landed={"panel":1}
	check(not Record.valid(bad),"No arrival credits on a closed tender")
	bad=clean.duplicate(true)
	bad.legacy.jobs.vault.paid={"seal":-2}
	check(not Record.valid(bad),"Reject corrupt paid loads")
	bad=clean.duplicate(true)
	bad.legacy.jobs.rail.rides=-1
	check(not Record.valid(bad),"Reject negative ridership")
	bad=clean.duplicate(true)
	bad.legacy.jobs.rail.meters={51:[2,INF]}
	check(not Record.valid(bad),"Reject a forged route meter")
	bad=clean.duplicate(true)
	bad.career.era=8
	check(not Record.valid(bad),"No early campaign installations")
	bad=clean.duplicate(true)
	bad.legacy.jobs.vault.site=32
	check(not Record.valid(bad),"A train station cannot be a Hearth")
	w.works.sites.erase(2)
	check(Record.valid(_pack()),"Demolition leaves a valid paid ledger")
	w.site(6,"hearth",Vector3.DOWN*12.)
	w.actor.position=w.works.sites[6].pos
	var move:=x.inspect("vault",6)
	if check(move.ticket.get("op")=="relocate","Bind paid works to a replacement after demolition"):
		x.confirm(move.ticket)
		check(x.state.jobs.vault.site==6 and x.state.jobs.vault.level==3,"Reconnect the prior paid work")
