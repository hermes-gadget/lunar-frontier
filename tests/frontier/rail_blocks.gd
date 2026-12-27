extends "res://tests/frontier/transit.gd"
## Geometric junctions, direction changes and protected following under
## real half-second grid dispatch. Only the flat test terrain is synthetic.
class Bridge extends Yard:
	func floor_at(p:Vector3)->float:return 8. if p.y>6. else 0.

class Embankment extends Yard:
	var height_m:=.68
	var roof:=false
	func floor_at(p:Vector3)->float:
		return height_m if p.x>42. and p.x<56. and p.z>1. else 0.
	func solid(p:Vector3)->bool:
		return p.y<floor_at(p) or (roof and p.x>61. and p.x<67. and p.y>2.)

func _bed()->void:
	var site:=Embankment.new()
	var path:=[Vector3.ZERO,Vector3(100,0,0)]
	var track:Dictionary=Dispatch.Profile._rail(site,path)
	expect(not track.has("error"),"Level a modest high shoulder across both rails")
	if track.has("path"):
		var peak:=0.
		for i in range(1,track.path.size()):
			var p:Vector3=track.path[i]
			var step:Vector3=p-track.path[i-1]
			peak=maxf(peak,p.y)
			expect(absf(step.y)<=.14*step.slide(Vector3.UP).length()+.00001,"Keep eased grade under the 14 percent limit")
		expect(peak>.68 and peak<1. and is_equal_approx(track.path[0].y,.44),"Shims apply locally")
	site.height_m=1.2
	track=Dispatch.Profile._rail(site,path)
	expect(track.has("obstruction") and track.obstruction.z>1. and track.fault_index>0,"A high bank still needs a cut or signal")
	site.height_m=0.
	site.roof=true
	track=Dispatch.Profile._rail(site,path)
	expect(track.has("obstruction") and track.obstruction.x>61.,"A low tunnel roof cannot be treated as ballast")
	site.free()

var metered:=0.
var feed:={}

func _new()->void:
	if is_instance_valid(w):w.free()
	w=Bridge.new()
	root.add_child(w)
	w.works.w=w
	d=Dispatch.new()
	w.add_child(d)
	d.setup(w)
	metered=0.
	feed={}

func _station(id:int,x:float,z:float,y:=0.)->void:
	var p:=Vector3(x,y,z)
	station(id,"station",p)
	station(100+id,"tracking",p+Vector3.RIGHT*10.)
	expect(w.net.wire(500+id,"power",100+id,id)=="","Dedicated supply %d"%id)
	feed[id]=true

func _tick(count:=1)->void:
	for tick in count:
		var clock:float=w.net.clock
		w.net.step(.2)
		if w.net.clock!=clock:
			for id in feed:
				var m:Dictionary=w.net.machines[id]
				if m.powered:metered+=m.get("charger_kw",0.)*.5
		d.step(.2)

func _call(a:int,b:int,via:Array=[])->Dictionary:
	expect(d.create(a,b,"",via)=="","Passenger route")
	var line:Dictionary=d.lines[d.lines.keys()[-1]]
	expect("called" in d.call_train(line.id,b),"Request empty train")
	return d.fleet[d.fleet.keys()[-1]]

func _reload()->void:
	var state:Dictionary=bytes_to_var(var_to_bytes(d.snapshot()))
	var utility:Dictionary=bytes_to_var(var_to_bytes(w.net.snapshot()))
	var queue:Dictionary=d.rail._owners.duplicate()
	w.net=Net.new()
	expect(w.net.restore(utility),"Reload paid grid state")
	d.restore(state)
	expect(d.rail._owners==queue,"Occupancy restored before the next tick")
	expect(d.snapshot()==state,"Dispatch state survives a save exactly")

func _crossing()->void:
	_new()
	_station(1,-600,0)
	_station(2,600,0)
	_station(3,0,-600)
	_station(4,0,600)
	var a:=_call(1,2)
	var b:=_call(3,4)
	var concurrent:=false
	var red:=false
	var released:=false
	var closest:=INF
	var replay:={}
	var min_speed:=INF
	var approach:=0.
	for i in 1700:
		_tick()
		if a.mode=="out" and b.mode=="out":
			if a.s<300. and b.s<300.:concurrent=true
			var sep:float=d.pose(a.id).origin.distance_to(d.pose(b.id).origin)
			closest=minf(closest,sep)
			if a.s>650. and b.s>600.:released=true
		if b.blocked:
			if not red:
				expect(b.blocked==a.id and "Junction" in b.status,"First conflicting approach has the route")
				red=true
				approach=b.speed
				_reload()
				a=d.fleet[a.id]
				b=d.fleet[b.id]
				replay={"net":w.net.snapshot(),"service":d.snapshot(),"paid":metered}
			min_speed=minf(min_speed,b.speed)
		if a.mode=="away" and b.mode=="away":break
	expect(concurrent and released,"Only the crossing is interlocked, both approaches and exits stay usable")
	expect(red and closest>8.5 and min_speed<approach-1.0,"Brake and stay clear at occupied diamond")
	expect(a.mode=="away" and b.mode=="away","Both services park safely")
	expect(absf(a.grid_kj+b.grid_kj-metered)<.001 and metered>800.,"Only metered energy propels trains")
	print("CROSSING   ",snappedf(closest,.1)," m separation    ",snappedf(approach,.1)," → ",snappedf(min_speed,.1)," m/s   ",snappedf(metered/3600.,.001)," kWh")
	if replay:
		var finish:Dictionary=d.snapshot()
		expect(w.net.restore(replay.net),"Cold replay utility")
		d.restore(replay.service)
		metered=replay.paid
		_tick(roundi((finish.time-d.time)/.2))
		expect(d.snapshot()==finish,"Mid-conflict replay preserves priority, energy, and exact arrival ticks")

func _bridge()->void:
	_new()
	_station(1,-230,0)
	_station(2,230,0)
	_station(3,0,-230,8.)
	_station(4,0,230,8.)
	var a:=_call(1,2)
	var b:=_call(3,4)
	expect(d.rail.zones[a.line].is_empty() and d.rail.zones[b.line].is_empty(),"Independent crossing above the lower line")
	_tick(520)
	expect(a.mode=="away" and b.mode=="away" and is_equal_approx(a.grid_kj,b.grid_kj),"Both parallel profiles run without spurious braking")

func _followers()->void:
	_new()
	_station(1,0,0)
	_station(2,1000,0)
	_station(3,360,-300)
	_station(4,360,300)
	for uid in [5,6,7,8,9]:
		station(uid,"signal",Vector3((uid-4)*100,0,0))
	var barrier:=_call(3,4)
	for i in 500:
		_tick()
		if barrier.s>296.:break
	w.net.machines[103].enabled=false
	_tick(5)
	expect(absf(barrier.s-300.)<10. and barrier.speed==0.,"Loss of traction protects a fouled junction")
	var lead:=_call(1,2,[5,6,7,8,9])
	d.stops[5].path=true
	d.rail.compile_routes()
	expect(d.add_vehicle(lead.line)=="","Build follower")
	var tail:Dictionary=d.fleet[d.fleet.keys()[-1]]
	tail.call=2
	var first:=-1.
	var clear:=INF
	var holds:=false
	var locked:=false
	for i in 830:
		_tick()
		if lead.s>40. and lead.s<60. and d.signal_owner(6)==lead.id:
			locked=d.toggle_signal(6)!=""
		if tail.mode=="out":
			if first<0.:first=lead.s
			clear=minf(clear,lead.s-tail.s)
		if lead.blocked==barrier.id and tail.blocked==lead.id and not lead.speed and not tail.speed:
			holds=true
			break
	print("FOLLOW   path released at ",snappedf(first,.1)," m    gap ",snappedf(clear,.1)," m   ",lead.status,"   ",tail.status)
	expect(locked,"Occupied path cannot be changed")
	expect(first>=206.39 and first<230.,"Release after tail clears the second block")
	expect(holds and clear>12.,"Follower obeys signal during travel and protects the stalled leader")
	_reload()
	w.net.machines[103].enabled=true
	_tick(1300)
	for car in d.fleet.values():expect(car.mode=="away","Depart in turn after power returns")

func _turns()->void:
	_new()
	_station(1,0,0)
	_station(2,600,0)
	station(3,"signal",Vector3(150,0,0))
	var lead:=_call(1,2,[3])
	_tick(20)
	d.add_vehicle(lead.line)
	var back:Dictionary=d.fleet[d.fleet.keys()[-1]]
	back.mode="away"
	back.s=600.
	back.call=1
	_tick(10)
	d.add_vehicle(lead.line)
	var follower:Dictionary=d.fleet[d.fleet.keys()[-1]]
	follower.call=2
	var bad:=false
	var yielded:=false
	for i in 1800:
		_tick()
		if back.mode=="return":
			if lead.mode=="out" or follower.mode=="out":bad=true
			if follower.mode=="home":yielded=true
		if follower.mode=="away":break
	expect(not bad and yielded and back.mode=="home" and follower.mode=="away","Older opposing request drains convoy without starvation")
	var result:=d.call_train(lead.line,1)
	expect("platform" in result,"Call on an occupied platform is harmless")

func _platform()->void:
	_new()
	_station(1,0,0)
	_station(2,460,0)
	_station(3,460,460)
	var lead:=_call(1,2)
	w.train=lead.id
	_tick(530)
	expect(lead.mode=="away" and lead.alight and d.rail.berth(2)==lead.id,"Passenger remains on platform")
	expect("seat" in d.retire(lead.line),"Protect seated train from retirement")
	var incoming:=_call(3,2)
	var branch:Dictionary=d.lines[incoming.line]
	var old:Dictionary=d.lines[lead.line]
	var converged:=d.Profile.sample(branch,branch.length-9.)
	expect(absf(converged.z)<.001 and absf(converged.x-old.length)<9.01,"The shared branch merges onto the gantry heading outside the station")
	_tick(500)
	var left:float=branch.length-incoming.s
	expect(incoming.blocked==lead.id and left>10. and left<50. and not incoming.speed,"Hold clear of occupied passenger berth")
	expect(d.platform(lead.id).is_finite(),"Can dismount at occupied platform")
	_reload()
	w.train=0
	_tick(1)
	expect(not d.platform(lead.id).is_finite(),"Do not board from a siding across an arriving train")
	_tick(130)
	expect(d.fleet[incoming.id].mode=="away" and d.platform(lead.id).is_finite(),"Apron clears after dismount")

func _recall()->void:
	_new()
	_station(1,0,0)
	_station(2,480,0)
	station(3,"depot",Vector3(0,0,10))
	station(4,"depot",Vector3(480,0,10))
	expect(w.net.wire(610,"power",101,3)=="" and w.net.wire(611,"power",102,4)=="","Wire both cargo depots")
	w.net.deposit(3,"ore",60)
	expect(d.create(1,2,"ore")=="","Commission loaded return service")
	var v:Dictionary=d.fleet.values()[0]
	for n in 560:
		_tick()
		if v.s>75.:break
	expect(v.s>75. and v.load==60,"Loaded train in motion")
	w.net.machines[102].enabled=false
	_tick(15)
	var outage:float=v.s
	_tick(15)
	expect(v.speed==0. and v.s==outage and "offline" in v.status,"Emergency stop on loss of traction")
	expect("Returning" in d.retire(v.line) and v.recall,"Retire request recalls without teleporting")
	_tick(20)
	expect(v.mode=="out" and v.s>outage and v.load==60,"Continue forward to the turnout using the live feed")
	_reload()
	v=d.fleet[v.id]
	var turn:=false
	var paid:float=v.grid_kj
	for n in 1400:
		_tick()
		if v.mode=="return" and v.load==60:turn=true
		if v.mode=="home" and not v.load:break
	expect(turn and v.mode=="home" and not v.load,"Complete both legs on one feed")
	expect(v.grid_kj>paid and absf(metered-v.grid_kj)<.001,"No free or duplicate emergency traction")
	expect(w.net.machines[3].stock.get("ore")==60 and not w.net.machines[4].stock.get("ore",0) and not d.delivered,"All cargo returns to the payer exactly once")
	expect(d.retire(v.line)=="" and not w.returned.get("ore",0),"Retire without a second refund")

func _overload()->void:
	_new()
	_station(1,0,0)
	_station(2,840,0)
	d.stops[1].rail_kw=16.
	d.stops[2].rail_kw=16.
	var v:=_call(1,2)
	_tick(40)
	expect(v.s==0. and v.grid_kj==0. and not w.works.power(1) and not w.works.power(2),"Shed both oversized inverters before departure")
	var panel:=preload("res://scripts/frontier/ui/ledger.gd").new()
	panel.visible=false
	panel.context={"line":v.line}
	for n in 2:
		for id in [1,2]:d.invoke(panel,"feed/%d"%id,true)
	expect(d.stops[1].rail_kw==6. and d.stops[2].rail_kw==6.,"Lower both inverters in Dispatch")
	panel.free()
	_tick(610)
	expect(v.mode=="away" and v.grid_kj>100. and absf(v.grid_kj-metered)<.001,"Lowering demand restarts the electric service")
	expect(v.recovered_kj>1. and v.cap_kj<=d.motor.CAP_KJ,"Brake into the bounded capacitor")

func _merge()->void:
	_new()
	_station(1,0,0)
	_station(2,900,0)
	_station(3,1200,0)
	_station(4,300,0)
	var a:=_call(1,2)
	var b:=_call(3,4)
	var min_sep:=INF
	var waiting:=false
	for i in 1900:
		_tick()
		if a.mode=="out" and b.mode=="out":
			min_sep=minf(min_sep,1200.-a.s-b.s)
			if a.s>30. and b.s>30. and b.blocked==a.id:waiting=true
		if a.mode=="away" and b.mode=="away":break
	expect(min_sep>8. and waiting and a.mode=="away" and b.mode=="away","Enter the single-track merge only when the far exit is clear")

func _shared_post()->void:
	_new()
	_station(1,-300,0)
	_station(2,0,-300)
	_station(3,300,0)
	_station(4,0,300)
	station(5,"signal",Vector3.ZERO)
	var a:=_call(1,2,[5])
	var b:=_call(3,4,[5])
	var held:=false
	for i in 600:
		_tick()
		if b.blocked==a.id and b.s>150.:held=true
	expect(held and b.mode=="away" and a.mode=="away","Disjoint curved routes through a common signal share its switch")
	station(6,"signal",Vector3(-300,0,90))
	var proposed:=d.proposal(1,3,[6])
	expect(proposed.error=="" and proposed.blocks.size()==3 and proposed.signals[6]==proposed.blocks[1] and proposed.blocks[1]>85.,"Turnouts preserve the signal map")

func _road()->void:
	_new()
	_station(1,0,-300)
	_station(2,0,300)
	var barrier:=_call(1,2)
	for i in 500:
		_tick()
		if barrier.s>296.:break
	w.net.machines[101].enabled=false
	for i in 2:
		var p:=Vector3(-180+360*i,0,0)
		station(3+i,"terminal",p)
		station(5+i,"depot",p+Vector3.BACK*10.)
		station(7+i,"tracking",p+Vector3.RIGHT*10.)
		expect(w.net.wire(201+i,"power",7+i,3+i)=="" and w.net.wire(203+i,"power",7+i,5+i)=="","Connect road terminal and store")
	w.net.deposit(5,"ore",42)
	w.trail.assign([Vector3(-175,0,0),Vector3(175,0,0)])
	expect(d.create(3,4,"ore")=="","Open a Tern route crossing the occupied railway")
	var tern:Dictionary=d.fleet.values()[-1]
	_tick(1180)
	expect(tern.blocked==barrier.id and tern.s>145. and tern.s<174. and not tern.speed and tern.load==42,"Loaded Tern brakes before the crossing, not at departure")
	_reload()
	w.net.machines[101].enabled=true
	_tick(600)
	expect(d.fleet[tern.id].mode=="home" and d.delivered.get("ore")==42 and w.net.machines[6].stock.get("ore")==42,"Tern clears the crossing and unloads once after a cold restart")

func _run():
	_bed()
	_crossing()
	_bridge()
	_followers()
	_turns()
	_merge()
	_platform()
	_recall()
	_overload()
	_shared_post()
	_road()
	w.free()
	print("Switchback    ",checks," checks    ",faults," failures")
	quit(int(faults>0))
