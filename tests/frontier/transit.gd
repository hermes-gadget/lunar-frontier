extends SceneTree
const Dispatch=preload("res://scripts/frontier/transit/dispatch.gd")
const Net=preload("res://scripts/frontier/industry/network.gd")
const Works=preload("res://scripts/frontier/sim/works.gd")
var d:Dispatch
var w
var checks:=0
var faults:=0

class Yard extends Node:
	var net:=Net.new()
	var works:=Works.new()
	var unlimited:=true
	var actor:={"position":Vector3.ZERO}
	var hab:={"catalog":{}}
	var train:=0
	var trail:Array[Vector3]=[]
	var serial:=1000
	var returned:={}
	var geo:
		get:return self
	var freight:
		get:return self
	func allocate()->int:
		serial+=1
		return serial
	func floor_at(_p:Vector3)->float:return 0.
	func height(_x:float,_z:float)->float:return 0.
	func solid(p:Vector3)->bool:return p.y<0.
	func parked(_p:Vector3,_r:float)->Array:return []
	func has_recording()->bool:return false
	var transit:Dispatch
	func item(key:String)->String:return key
	func goods(s:Dictionary)->String:return str(s)
	func refund(stock:Dictionary,_p:Vector3)->void:returned=stock
	var pilot:=preload("res://scripts/frontier/sim/pilot_record.gd").new(net.items)
	var ops:=preload("res://scripts/frontier/sim/field_ops.gd").new()
	func era()->int:return 5


func station(id:int,kind:String,p:Vector3)->void:
	var record:={"id":id,"kind":kind,"pos":p,"yaw":0}
	w.works.sites[id]=record
	if kind in d.cards:d.install(record)
	else:w.net.add(id,kind,p,0.)
	if kind!="signal":w.net.machines[id].powered=true


func expect(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		faults+=1
		printerr(msg)


func powered_departure(car:int)->void:
	# The isolated dispatch yard supplies a continuously powered socket.
	# Use the same half-second consumer meter as a live network.
	var m:Dictionary=w.net.machines[7]
	w.net.grid.networks[m.bus]={"cooling":0.,"dissipation":0.}
	var energy:=0.
	for i in 2000:
		w.net._prepare(m)
		w.net._operate(m)
		energy+=m.get("charger_kw",0.)*w.net.TICK
		d.step(w.net.TICK)
		if d.fleet[car].mode=="out":break
	var v:Dictionary=d.fleet[car]
	var line:Dictionary=d.lines[v.line]
	var reserve:=d.Traction.legs(line,w.net.items[line.item].kg*v.load)
	expect(energy>0. and is_equal_approx(v.used_kj,reserve.x),"Debit outward work once")
	expect(absf(energy*d.Traction.CHARGER-v.battery_kj-v.used_kj)<.01,"Metered grid draw equals travel and reserve")
	expect(v.battery_kj>=reserve.y-.005,"Loaded recall already funded")


func rail_power(seconds:float)->void:
	# The same isolated live socket as powered_departure, at both ends.
	# Do not synthesize credits in the vehicle or skip a meter interval.
	for i in roundi(seconds/w.net.TICK):
		for id in [1,2]:
			var m:Dictionary=w.net.machines[id]
			w.net._prepare(m)
			w.net._operate(m)
		d.step(w.net.TICK)

func hopper_power(seconds:float)->void:
	# Initial conditioning is metered even while waiting for the tanks.
	for i in roundi(seconds/w.net.TICK):
		var m:Dictionary=w.net.machines[9]
		w.net._prepare(m)
		w.net._operate(m)
		d.step(w.net.TICK)

func _initialize()->void:_run.call_deferred()


func check_offline_manifest()->void:
	var ui=d._menu
	var online:Dictionary=ui._manifest(7,8,"ore")
	var bill:Dictionary=d.cargo_window(7,8,"ore")
	expect(online.ready and bill.available==100 and bill.ready>0,"Powered pickup sees its iron")
	var stock:Dictionary=w.net.machines[5].stock.duplicate()
	w.works.sites[5].label="East ridge"
	w.net.machines[5].powered=false
	var list:=preload("res://scripts/frontier/ui/ledger.gd").new()
	ui._builder(list,{"id":7,"stage":"goods"})
	var cargo:Array=list.rows.filter(func(row):return row.id=="goods/ore")
	expect(cargo.size()==1 and cargo[0].note=="100 offline" and "East ridge" in cargo[0].description,"At stop lists offline goods and identifies their pickup store")
	expect(list.rows.all(func(row):return row.id!="show") and d.inventory(7).get("ore",0)==0,"No empty yard fallback or false availability")
	list.rows.clear()
	ui._pickups(list,{"kind":"terminal","item":"frame","b":7})
	var back:Array=list.rows.filter(func(row):return row.id=="pickup/ore")
	expect(back.size()==1 and back[0].note=="100 offline" and "005" in back[0].description,"Return planning identifies the dark depot")
	var dark:Dictionary=ui._manifest(7,8,"ore")
	expect(not dark.ready and "Pickup offline" in dark.label and "East ridge" in dark.detail and "005" in dark.detail and "100 stored" in dark.detail,"Find cargo at the named offline store")
	expect("No stock" not in dark.label and "Bring cargo" not in dark.detail and "power" in dark.detail,"Explain the outage instead of advising a second delivery")
	expect(d.stock(7,"ore")==0 and d.stores(7,"ore").is_empty() and d.cargo_window(7,8,"ore").ready==0,"Offline stock is information only")
	expect(ui._manifest(1,2,"water").ready and ui._manifest(1,2,"").ready,"An offline depot cannot block fluid or passenger quotes")
	w.net.machines[6].powered=false
	var both:Dictionary=ui._manifest(7,8,"ore")
	expect("Stores offline" in both.label and "005" in both.detail and "006" in both.detail,"Distinguish outages on both sides of the route")
	w.net.machines[5].powered=true
	var arrival:Dictionary=ui._manifest(7,8,"ore")
	expect("Delivery offline" in arrival.label and "006" in arrival.detail and "Supply a powered" not in arrival.detail and not arrival.ready,"Find the receiving depot without requesting a new one")
	w.net.machines[6].powered=true
	w.works.sites[5].erase("label")
	expect(ui._manifest(7,8,"ore")==online and d.cargo_window(7,8,"ore")==bill and w.net.machines[5].stock==stock,"Restored power restores the original quote without moving goods")
	w.net.machines[11].powered=false
	var water:Dictionary=ui._manifest(1,2,"water")
	expect("Tank" in water.detail and "011" in water.detail and "6 stored" in water.detail and not water.ready,"Name the tank with stranded liquid even with a second powered tank")
	w.net.deposit(12,"water",2)
	var mixed:Dictionary=d.stranded_cargo(1)
	expect(mixed.water.total==6 and mixed.water.site==11 and d.stock(1,"water")==2,"Keep the powered share available and exclude the offline tank")
	list.rows.clear()
	ui._builder(list,{"id":1,"stage":"goods"})
	var tanks:Array=list.rows.filter(func(row):return row.id=="goods/water")
	expect(tanks.size()==1 and tanks[0].note=="2 ready   ·   6 offline","List both the live and offline share exactly once")
	w.net.machines[12].powered=false
	mixed=d.stranded_cargo(1)
	expect(mixed.water.total==8 and mixed.water.largest==6 and mixed.water.site==11 and d.stock(1,"water")==0,"Multiple dark tanks report the total with the largest recovery site")
	w.net.machines[12].stock.erase("water")
	list.free()
	w.net.machines[11].powered=true
	expect(d.offline_store(1,"water",true)==0 and ui._manifest(1,2,"water").ready,"An empty offline tank cannot mask a live pickup")
	w.net.machines[12].powered=true
	var empty:Dictionary=ui._manifest(8,7,"ore")
	expect(not empty.ready and "No stock" in empty.label and "Bring cargo" in empty.detail,"An empty powered store still requests cargo")


func _run()->void:
	w=Yard.new()
	root.add_child(w)
	w.works.w=w
	d=Dispatch.new()
	w.add_child(d)
	d.setup(w)
	w.transit=d
	for pair in [[1,"station",Vector3.ZERO],[2,"station",Vector3(300,0,0)],
			[3,"signal",Vector3(100,0,-20)],[4,"signal",Vector3(180,0,-20)],
			[5,"depot",Vector3(0,0,12)],[6,"depot",Vector3(300,0,12)],
			[7,"terminal",Vector3(0,0,24)],[8,"terminal",Vector3(300,0,24)],
			[9,"hopper",Vector3(-8,0,12)],[10,"hopper",Vector3(292,0,12)],
			[11,"tank",Vector3(-15,0,0)],[12,"tank",Vector3(-15,0,15)],
			[13,"tank",Vector3(312,0,0)]]:
		station(pair[0],pair[1],pair[2])
	for card:Dictionary in d.cards.values():
		for key:String in card.cost:expect(key in w.net.items,"unknown material "+key)
	w.net.deposit(5,"ore",100)
	w.net.deposit(11,"water",6)
	check_offline_manifest()
	expect(d.create(7,8,"ore")!="","missing drive")
	w.trail.assign([Vector3(290,0,24),Vector3(135,0,29),Vector3(6,0,24)])
	w.unlimited=false
	var review:=preload("res://scripts/frontier/ui/ledger.gd").new()
	var proposal:=d.proposal(7,8)
	review.context={"id":7,"b":8,"stage":"review","proposal":proposal,"via":[],"item":"ore"}
	var kit:Dictionary=d.VEHICLE.terminal
	w.actor.position=d.stops[8].pos
	w.pilot.cargo={"hauler":1}
	w.pilot.checklist={"item":"hauler","n":1}
	expect(not d.preparation(7,kit).ready,"Remote pack cannot supply a remote origin")
	d.populate(review)
	expect(review.rows[0].description.contains("Still needed") and review.rows[0].description.contains("Return to"),"Explain missing origin stock and distance")
	var stock:Dictionary=w.net.machines[5].stock
	w.net.deposit(5,"hauler",1)
	review.rows=[]
	d.populate(review)
	expect(review.rows[0].description.contains("Ready at") and not review.rows[0].description.contains("Still needed"),"Stocked drive kit is ready")
	expect(d.create(7,8,"ore").contains("22 m") and stock.hauler==1 and w.pilot.cargo.hauler==1,"No remote payment or remote operation")
	expect(w.pilot.checklist.get("n")==1,"Keep the kit pinned after unsuccessful commissioning")
	w.actor.position=d.stops[7].pos
	review.rows=[]
	d.populate(review)
	expect(review.rows[0].description.contains("Field pack"),"Operator with kit pays first")
	w.pilot.cargo={}
	var before:=stock.duplicate()
	review.rows=[]
	d.populate(review)
	expect(d.preparation(7,kit).ticket.lines==[{"id":5,"parts":kit}],"Quote the complete kit from the origin depot")
	expect(review.rows[0].description.contains("Depot 005") and not review.rows[0].description.contains("Field pack"),"Preview identifies the paying depot")
	expect(stock==before and stock.hauler==1 and w.pilot.cargo.is_empty(),"Reviewing a freight quote debits neither store")
	review.free()
	expect(d.create(7,8,"ore")=="","reverse recording")
	expect(w.pilot.checklist.is_empty(),"Clear the completed drive kit order")
	expect(not stock.has("hauler") and d.lines[1001].paid==kit,"Use the real kit exactly once")
	w.unlimited=true
	w.actor.position=Vector3.ZERO
	var panel:=preload("res://scripts/frontier/ui/ledger.gd").new()
	panel.w=w
	w.works.cards.merge(d.cards)
	w.works.cards.merge(w.net.cards)
	panel.context={"id":0}
	d.populate(panel)
	expect(panel.rows.size()==8 and panel.rows[5].id.begins_with("stop/"),"selector shows all six powered berths")
	expect(panel.rows[6].id=="kitlist/terminal" and panel.rows[7].id=="kitlist/station","Two priced freight kits before the first trip")
	panel.rows.clear()
	panel.context={"id":1,"stage":"goods"}
	d.populate(panel)
	expect(panel.rows.size()>=2,"local manifests")
	panel.rows.clear()
	panel.context={"line":1001}
	d.populate(panel)
	expect(panel.rows[0].id=="car/1002","vehicle control")
	panel.free()
	d.step(14.)
	expect(d.fleet[1002].mode=="home" and d.fleet[1002].load>0 and d.fleet[1002].get("battery_kj",0.)==0.,"No free first departure")
	expect(is_equal_approx(w.net.machines[7].demand,d.cards.terminal.kw+d.Traction.DEFAULT_KW),"Charger is part of actual grid demand")
	powered_departure(1002)
	d.step(6.)
	expect(d.fleet[1002].mode=="out" and d.fleet[1002].load>0,"cargo in transit")
	var state:=d.snapshot()
	var speed:float=d.fleet[1002].s
	d.restore(state)
	expect(d.fleet[1002].s==speed,"restore exact phase")
	expect(d.can_remove(7)!="","interlocked dismantle")
	d.refresh(Vector3.ZERO)
	d.recall(1001)
	d.step(125.)
	expect(d.fleet[1002].mode=="home" and w.net.machines[5].stock.ore==100,"recall and return cargo")
	expect(d.retire(1001)=="","retire home")
	expect(d.create(1,2,"ore",[3,4])=="","signal alignment")
	expect(w.works.rename("West Quarry",1)=="" and w.works.rename("Hearth Works",2)=="","Rename both ends of a running line")
	var atlas:=preload("res://scripts/frontier/ui/readouts.gd").status(w,3)
	expect(atlas.front().name=="West Quarry → Hearth Works","Freight layer uses both station names")
	w.pilot.pin=atlas.front().pin
	expect(w.works.rename("Twin Peaks",1)=="" and w.pilot.pin.name==d.label(1) and d.label(1)=="Twin Peaks","Tracked origin follows the station")
	w.works.rename("",2)
	expect(d.label(2)=="Switchback 2" and d.label(10001)=="Missing stop","Restored default and removed stop labels")
	var line:Dictionary=d.lines[1003]
	d.stops[3].path=true
	expect(d.path_end(line,0,false)==1,"reserve through path signal")
	d.stops[3].path=false
	expect(d.path_end(line,0,false)==0,"stop before block signal")
	expect(line.blocks.size()==4,"physical signal blocks")
	expect(d.add_vehicle(1003)=="","second vehicle")
	w.freight.train=1004
	expect(d.platform(1004).is_finite(),"boarding platform")
	rail_power(3.)
	expect(d.fleet[1004].load==100 and not d.fleet[1005].load,"Boarding preserves the first available load")
	var hold:=d.cargo_window(1,2,"ore")
	expect(hold.booked.get("ore")==100 and hold.free==d.room(2,"ore") and hold.ready==0,"The route review accounts for an inbound load")
	expect(d.cargo_window(1,2,"").is_empty(),"A seat-only service has no freight claim")
	rail_power(8.)
	d.refresh(Vector3.ZERO)
	expect(d.fleet[1004].mode=="out" and not d.platform(1004).is_finite(),"passenger trip")
	var eye:=d.passenger(1004)
	expect(eye.origin.y>2.,"cab eye")
	w.net.machines[2].powered=false
	var stopped:float=d.fleet[1004].s
	d.step(10.)
	expect(d.fleet[1004].s==stopped,"power loss")
	w.net.machines[2].powered=true
	w.freight.train=0
	rail_power(180.)
	expect(w.net.machines[6].stock.get("ore")==100,"bulk arrival")
	expect(d.trips==1 and is_equal_approx(d.tonnes,.8),"accounting")
	expect(d.retire(1003)=="","retire rail")
	expect(d.create(1,2,"water")=="","tank car")
	rail_power(133.)
	expect(w.net.machines[13].stock.get("water")==6,"tank to reservoir")
	expect(d.retire(1006)=="","retire tank car")
	w.net.deposit(5,"frame",8)
	expect(d.create(9,10,"frame")=="","hopper route")
	hopper_power(15.)
	d.refresh(Vector3.ZERO)
	expect(d.fleet[1009].mode=="home" and d.fleet[1009].load==8,"no departure without propellant")
	w.net.deposit(11,"oxygen_liquid",1)
	w.net.deposit(12,"hydrogen_liquid",1)
	hopper_power(9.)
	d.refresh(Vector3.ZERO)
	expect(d.fleet[1009].mode=="out" and d.pose(1009).origin.y>10.,"ballistic climb")
	d.step(95.)
	expect(w.net.machines[6].stock.get("frame")==8,"delivery")
	expect(w.net.machines[11].stock.is_empty() and w.net.machines[12].stock.is_empty(),"fuel conservation")
	d.recall(1008)
	d.step(12.)
	d.retire(1008)
	w.net.deposit(5,"basalt",12)
	w.pilot.checklist={"item":"wire","n":1}
	expect(d.create(7,8,"basalt")=="","new road line")
	expect(w.pilot.checklist=={"item":"wire","n":1},"Unrelated planned stock stays pinned")
	d.step(2.)
	powered_departure(1011)
	d.step(20.)
	w.net.deposit(6,"ore",500)
	d.step(43.)
	expect(d.fleet[1011].load==12,"blocked destination preserves cargo")
	d.recall(1010)
	d.step(100.)
	expect(w.net.machines[5].stock.get("basalt")==12,"reverse recovery")
	w.unlimited=false
	w.actor.position=d.stops[7].pos
	w.pilot.checklist={"trip":{"item/hauler":1,"item/cell":1}}
	w.pilot.cargo={"hauler":1}
	expect(d.add_vehicle(1010)=="","Add a truck from a trip kit")
	expect(w.pilot.checklist=={"trip":{"item/cell":1}},"Credit the paid truck, keep unrelated supplies")
	w.queue_free()
	await process_frame
	print("%d freight checks · %d failed"%[checks,faults])
	quit(1 if faults else 0)
