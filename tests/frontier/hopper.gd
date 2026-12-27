extends "res://tests/frontier/transit.gd"
## Two real half-second electric grids and physical reservoirs. The only
## mocked services are the yard, whose relief can be changed, and the pilot.
const Flight=preload("res://scripts/frontier/transit/ballistic.gd")
class Basin extends Yard:
	var revision:=0
	var hill:=0.
	func height(x:float,z:float)->float:return hill if absf(x-150.)<7. and absf(z)<3. else 0.
var source:=[]
var paid:=0.

func _new()->void:
	if is_instance_valid(w):w.free()
	w=Basin.new()
	root.add_child(w)
	w.works.w=w
	w.actor.position=Vector3(12.,0.,26.)
	d=Dispatch.new()
	w.add_child(d)
	d.setup(w)
	source.clear()
	paid=0.

func _pad(id:int,p:Vector3,n:=0)->void:
	station(id,"hopper",p)
	var side:=1. if id in [3,4] else -1.
	station(10+id,"depot",p+Vector3(side*11.,0.,9.))
	station(20+id,"tank",p+Vector3(side*12.,0.,2.))
	station(30+id,"tank",p+Vector3(side*12.,0.,-5.))
	station(40+id,"tracking",p+Vector3(side*18.,0.,-1.))
	for index in 4:
		expect(w.net.wire(300+id+index*10,"power",40+id,index*10+id)=="","Connect pad and stores")
	w.net.deposit(10+id,"frame",n)
	source.append(id)

func _fuel(id:int,count:int)->void:
	w.net.deposit(id+20,"hydrogen_liquid",count)
	w.net.deposit(id+30,"oxygen_liquid",count)

func _tick(n:=1)->void:
	for j in n:
		var start:float=w.net.clock
		w.net.step(.2)
		if start!=w.net.clock:
			for uid:int in source:
				var m:Dictionary=w.net.machines[uid]
				if m.powered:paid+=.5*m.get("charger_kw",0.)
		d.step(.2)

func _send(a:int,b:int)->Dictionary:
	var result:=d.create(a,b,"frame")
	if result!="":push_error(result)
	expect(result=="","Commission Skipjack")
	return d.fleet.values()[-1]

func _reload()->void:
	var data:Dictionary=bytes_to_var(var_to_bytes(d.snapshot()))
	var utility:Dictionary=bytes_to_var(var_to_bytes(w.net.snapshot()))
	var pads:Dictionary=d.air.pads.duplicate()
	w.net=Net.new()
	expect(w.net.restore(utility),"Reload both grids")
	d.restore(data)
	expect(d.snapshot()==data and d.air.pads==pads,"Exact airborne state and ownership on restore")

func _arc()->void:
	_new()
	_pad(1,Vector3.ZERO)
	_pad(2,Vector3(300.,0.,0.))
	var route:=d.proposal(1,2)
	var c:Dictionary=route.ballistic
	expect(Flight.velocity(c,0.).is_zero_approx() and Flight.velocity(c,c.duration).is_zero_approx(),"Rest at either pad")
	expect(Flight.position(c,0.).is_equal_approx(c.a) and Flight.position(c,c.duration).is_equal_approx(c.b),"Land on the pad centre")
	expect(absf(Flight.position(c,c.vertical*.8).x)<.001,"Vertical departure before pitch-over")
	for t:float in [c.burn,c.duration-c.burn]:
		expect(Flight.velocity(c,t-.0001).distance_to(Flight.velocity(c,t+.0001))<.002,"No thrust impulse at stage change")
	var v:=Flight.velocity(c,c.burn+1.)
	var v2:=Flight.velocity(c,c.burn+2.)
	expect((v2-v).is_equal_approx(Vector3.DOWN*1.62),"Lunar acceleration through coast")
	var high:=Flight._curve(Vector3.ZERO,Vector3(300.,30.,0.),63.)
	expect(absf(Flight.position(high,high.peak_at).y-high.peak)<.001 and high.peak_at>high.duration*.5,"Asymmetric arc for unequal elevations")
	var long_leg:=Flight._curve(Vector3.ZERO,Vector3(4100.,0.,0.),861.)
	var light:=Flight.fuel(long_leg,5.)
	var heavy:=Flight.fuel(long_leg,90.)
	var short:=Flight.fuel(c,64.)
	expect(heavy.pairs>light.pairs and heavy.kj>light.kj and light.pairs>short.pairs,"Distance and mass set launch power and paired parcels")
	expect(short.pairs==1 and short.kg<=4.5,"Small full-load trip fits a pair including loaded return")
	expect(Flight.cuts(c,{"kind":"power","path":[Vector3(-29,10,-29),Vector3(29,10,29)]}),"Clip a diagonal overhead cable at the pad")
	expect(not Flight.cuts(c,{"kind":"power","path":[Vector3(-29,10,-5),Vector3(5,10,29)]}),"Ignore a safe diagonal whose bounding box spans the pad")
	print("SKIPJACK   300 m   ",snappedf(c.duration,.01)," s   ",snappedf(c.peak,.01)," m peak   ",snappedf(short.kg,.01)," kg budget   4100 m   ",light.pairs," / ",heavy.pairs," pairs")
	w.hill=85.
	var raised:=d.proposal(1,2)
	expect(raised.error=="" and raised.ballistic.peak>87. and raised.duration>c.duration,"Clear a ridge at the cost of a higher arc")
	w.hill=300.
	expect("Terrain" in d.proposal(1,2).error,"Reject unsafe crest")
	w.hill=0.
	station(63,"tank",Vector3(0.,14.,0.))
	expect("63" in d.proposal(1,2).error,"Identify the structure over a pad")

func _meter()->void:
	_new()
	_pad(1,Vector3.ZERO,8)
	_pad(2,Vector3(300.,0.,0.))
	var car:=_send(1,2)
	var uid:int=car.id
	var line:Dictionary=d.lines[car.line]
	var bill:=d.air.cost(line,"frame",8)
	w.net.deposit(21,"hydrogen_liquid",1)
	d.step(12.)
	expect(car.mode=="home" and car.load==8 and not car.get("grid_kj",0.),"No free power from advancing only dispatch")
	_tick(9)
	_reload()
	car=d.fleet[uid]
	_tick(100)
	expect(car.mode=="home" and w.net.machines[21].stock.get("hydrogen_liquid")==1 and "oxygen" in car.status,"Missing oxygen never debits hydrogen")
	expect(absf(car.grid_kj-paid)<.001 and absf(paid-bill.grid_kj)<.001,"Only meter credits prep")
	w.net.deposit(31,"oxygen_liquid",1)
	w.hill=300.
	w.revision+=1
	_tick(8)
	expect("Terrain" in car.status and d.air.pads.is_empty(),"Recheck edited terrain before spending fuel")
	w.hill=0.
	w.revision+=1
	w.actor.position=Vector3.ZERO
	_tick(9)
	expect("Step off" in car.status,"Keep a pilot clear of the launch deck")
	w.actor.position=Vector3(15.,0.,21.)
	_tick(50)
	expect(car.mode=="out" and car.reserve==1 and car.speed>5. and car.paid_pairs==1,"Prepay ascent, braking and loaded return")
	expect(d.air.pads=={1:uid,2:uid} and w.net.machines[21].stock.is_empty() and w.net.machines[31].stock.is_empty(),"Two pads, atomic fuel debit")
	var zone:=AABB(Vector3(149.,56.,-1.),Vector3(2.,18.,2.))
	for x in [0.,300.]:
		expect(d.flight_conflict(AABB(Vector3(x,11.,0.),Vector3.ONE))!="","Protect landing and takeoff")
	expect(d.flight_conflict(zone)!="" and d.flight_conflict(AABB(Vector3(149.,4.,0.),Vector3.ONE))=="","Protect the high corridor while allowing construction below it")
	_reload()
	car=d.fleet[uid]
	var flight:=d.snapshot()
	var grid:Dictionary=w.net.snapshot()
	var energy:=paid
	_tick(350)
	var finish:=d.snapshot()
	expect(car.mode=="home" and not car.reserve and d.flight_conflict(zone)=="" and d.trips==1,"Clear both pads after normal return")
	expect(w.net.machines[12].stock.get("frame")==8 and d.delivered.get("frame")==8 and d.tonnes==.064,"Consignment and statistics agree")
	expect(paid==energy and car.paid_pairs==1,"No second charge on return")
	expect(w.net.restore(grid),"Restore replay grid")
	d.restore(flight)
	_tick(350)
	expect(finish==d.snapshot(),"Reload mid-flight reaches identical arrival ticks and stock accounting")
	d.restore(flight)
	expect(w.net.restore(grid),"Restore outage grid")
	w.net.machines[41].enabled=false
	w.net.machines[42].enabled=false
	_tick(350)
	car=d.fleet[uid]
	expect(car.mode=="home" and car.load==8 and not d.trips and car.paid_pairs==1,"Dark receiver and origin return all cargo on reserved fuel")
	expect(d.air.pads.is_empty() and d.retire(car.line)=="" and w.returned.get("frame")==8,"Cold recovery refunds aboard cargo exactly once")

func _traffic()->void:
	_new()
	_pad(1,Vector3(-300.,0.,0.),16)
	_pad(2,Vector3(300.,0.,0.))
	_pad(3,Vector3(0.,0.,-300.),8)
	_pad(4,Vector3(0.,0.,300.))
	for uid in [1,3]:_fuel(uid,16)
	var a:=_send(1,2)
	var b:=_send(3,4)
	var c:=_send(1,4)
	var order:=[]
	var blocked:=false
	var overlap:=false
	var resumed:=false
	for i in 1550:
		_tick()
		if d.air.active.size()>1:overlap=true
		for id:int in d.air.active:
			if id not in order:order.append(id)
		if a.mode=="out" and b.blocked==a.id and c.blocked:
			blocked=true
			if not resumed:
				_reload()
				a=d.fleet[a.id]
				b=d.fleet[b.id]
				c=d.fleet[c.id]
				resumed=true
		if d.trips==3 and d.air.pads.is_empty():break
	expect(blocked and not overlap and order==[a.id,b.id,c.id],"Separate crossing flights and overlapping pads with stable oldest-ready priority")
	expect(d.trips==3 and d.delivered.get("frame")==24 and d.air.pads.is_empty(),"All waiting services clear without starvation")
	print("AIRSPACE   flights ",order,"   delivered ",d.delivered,"   ",snappedf(paid,.1)," kJ")

func _recall()->void:
	_new()
	_pad(1,Vector3.ZERO,8)
	_pad(2,Vector3(300.,0.,0.))
	_fuel(1,1)
	var v:=_send(1,2)
	_tick(88)
	expect(v.mode=="out" and d.retire(v.line)!="" and v.recall,"Recall in flight")
	_tick(107)
	expect(v.mode=="return" and v.load==8 and v.reserve==1,"Recall uses paid turnaround with its full payload")
	_reload()
	_tick(180)
	expect(w.net.machines[11].stock.get("frame")==8 and not d.delivered and d.retire(v.line)=="" and not w.returned.has("frame"),"Return exactly once to a live depot")

func _overflight()->void:
	_new()
	_pad(1,Vector3(-150.,0.,0.),8)
	_pad(2,Vector3(150.,0.,0.))
	_pad(3,Vector3(0.,0.,-600.),8)
	_pad(4,Vector3(0.,0.,600.))
	for uid in [1,3]:_fuel(uid,8)
	var a:=_send(1,2)
	var b:=_send(3,4)
	_tick(108)
	expect(a.mode=="out" and b.mode=="out" and d.air.pads.size()==4,"Flights separated by altitude use independent airspace")
	w.net.deposit(12,"ore",240)
	_tick(560)
	expect(a.mode=="home" and a.abort=="Receiving depot full" and a.paid_pairs==1,"A blocked depot triggers one loaded return")
	expect(w.net.machines[11].stock.get("frame")==8 and w.net.machines[14].stock.get("frame")==8 and d.trips==1,"Other flight delivers independently of the receiver failure")

func _legacy()->void:
	_new()
	_pad(1,Vector3.ZERO,8)
	_pad(2,Vector3(300.,0.,0.))
	_fuel(1,1)
	var v:=_send(1,2)
	_tick(92)
	var old:=d.snapshot()
	old.lines[v.line].erase("ballistic")
	for key in ["reserve","pad_kj","last_phase","paid_pairs","spent_kj","grid_kj"]:
		old.fleet[v.id].erase(key)
	d.restore(old)
	expect(d.air.pads.size()==2 and d.flight_conflict(AABB(Vector3(-1,0,-1),Vector3(2,4,2)))!="","Protect an older in-flight path")
	_tick(365)
	expect(d.fleet[v.id].mode=="home" and d.delivered.get("frame")==8,"An old paid flight completes without another debit")
	w.net.deposit(11,"frame",8)
	_fuel(1,1)
	_tick(102)
	expect(d.fleet[v.id].mode=="out" and d.lines[v.line].has("ballistic") and d.fleet[v.id].paid_pairs==1,"Resurvey legacy alignment for the next paid launch")

func _two_craft()->void:
	_new()
	_pad(1,Vector3.ZERO,16)
	_pad(2,Vector3(300.,0.,0.))
	_fuel(1,2)
	var lead:=_send(1,2)
	expect(d.add_vehicle(lead.line)=="","Add a second vehicle on one pad")
	var next:Dictionary=d.fleet.values()[-1]
	var landed:=0.
	var launch:=0.
	for i in 790:
		_tick()
		if not landed and lead.mode=="home" and lead.get("paid_pairs",0):landed=d.time
		if not launch and next.mode=="out":launch=d.time
		if d.trips==2 and d.air.pads.is_empty():break
	expect(landed>0. and launch-landed>=3.99,"Stow the first arrival before launching the next craft")
	expect(d.delivered.get("frame")==16 and w.net.machines[12].stock.get("frame")==16,"Shared pad preserves manifests")
	expect(absf(lead.grid_kj+next.grid_kj-paid)<.001 and lead.paid_pairs+next.paid_pairs==2,"Share one metered lead and pay once per craft")

func _run()->void:
	_arc()
	_meter()
	_traffic()
	_recall()
	_overflight()
	_legacy()
	_two_craft()
	w.free()
	print("Skipjack   ",checks," checks   ",faults," failures")
	quit(int(faults>0))
