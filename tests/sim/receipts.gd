extends "res://tests/sim/yard.gd"
## Orders, relay reach and transfer constraints outside the UI.
const Orders:=preload("res://scripts/session/orders.gd")
const Line:=preload("res://scripts/sim/production.gd")
const Network:=preload("res://scripts/sim/radio.gd")
const Archive:=preload("res://scripts/storage/archive.gd")


func _run() -> void:
	if not terrain.read():
		quit(1)
		return
	root.add_child(rocks)
	rocks.prepare(terrain,0)
	yard.setup(terrain,rocks)
	var orders:=Orders.new()
	orders.setup(yard)
	var net:=Network.new()
	net.setup(yard)
	yard.frames=18
	var home:=install("hearth",17.,-8.)
	var cell:=install("battery",9.5,-16.)
	var relay:=install("mast",9.,-11.)
	var array:=install("solar",29.,-4.,Grid.face_sun(0.))
	var depot:=install("depot",-3.,-20.)
	var miner:=install("digger",-74.,-57.)
	var neighbour:=install("depot",9.,-24.)
	var battery_to_array:=yard.wire(cell,array)
	var battery_to_home:=yard.wire(cell,home)
	yard.wire(home,relay)
	yard.wire(relay,depot)
	yard.wire(depot,miner)
	yard.tick(11.)
	var feet:Vector3=yard.units[home].position
	var docked:Vector3=feet+Vector3(5,0,0)
	var far:Vector3=yard.units[miner].position
	check(orders.requirements()[2][1],"Bank on the correct circuit")
	yard.toggle(battery_to_home)
	yard.toggle(battery_to_array)
	var direct:=yard.wire(home,array)
	check(direct>0,"Keep panels connected during reserve test")
	yard.tick(.5)
	check(yard.units[cell].powered and not orders.requirements()[2][1],"An isolated bank cannot buffer Hearth")
	check(orders._opening(feet).title=="Wire the reserve bank","Direct the player to connect it")
	yard.toggle(battery_to_home)
	yard.toggle(cell)
	check(not orders.requirements()[2][1] and orders._opening(feet).title=="Enable the reserve bank","Connected bank is switched off")
	yard.toggle(cell)
	yard.toggle(battery_to_array)
	yard.toggle(direct)
	check(orders.requirements()[2][1],"Reconnected")
	check(net.contact(miner,feet),"Beam a command along the harness")
	check(net.contact(home,far),"Inspect the cabin from the quarry")
	check(not net.contact(neighbour,feet),"An isolated depot is off line")
	check(not net.contact(home,terrain.site("Cold Cut")),"A distant station has no direct suit link")
	yard.toggle(relay)
	check(not net.contact(home,far),"Disabling the mast drops communications")
	check(net.contact(home,feet),"Local inspection works without power")
	yard.toggle(relay)
	check(orders.deliver(home,feet,docked)==0,"Cannot spend landing kit as production")
	yard.printed.frame=3
	check(orders.field_status()=="Frames pressed    3/12","Report frames produced on the powered bench")
	yard.truck.frame=3
	check(orders.deliver(home,far,docked)==0,"A remote observer cannot submit cargo")
	check(orders.deliver(home,feet,far)==min(3,18-4-2-1-2-1-2-1),"Only hand-carried prints count")
	check(orders.deliver(home,feet,docked)==0,"One printed frame cannot release a second payment")
	check(not orders.commission(),"Three frames do not complete First Light")
	var ticket:=orders.snapshot()
	var restored:=Orders.new()
	restored.setup(yard)
	restored.restore(ticket)
	check(restored.delivered=={"frame":3},"Partial receipt restored")
	yard.printed.frame=12
	check(restored.field_status()=="Hearth frames    3/12","Switch to the actual receipt after production")
	yard.frames=6
	check(restored.deliver(home,feet,docked)==9,"Combine nearby stock with an on-foot delivery")
	check(yard.frames==0 and not yard.truck.has("frame"),"Consume exactly the accepted amount")
	check(restored.deliver(home,feet,docked)==0,"No duplicate payments")
	yard.toggle(relay)
	yard.tick(1.)
	check(not restored.commission(),"Do not unlock during an outage")
	check(restored.field_status()=="Connect a survey relay","Explain a fully delivered order that is on hold")
	yard.toggle(relay)
	yard.tick(1.)
	check(restored.commission(),"Commission on restoration")
	check(yard.phase==2 and restored.history.size()==1,"Single completed order")
	check(restored.field_status()=="Drive to an ice deposit","Show the outstanding trip")
	check(restored.history[0].goods=={"frame":12},"Receipt is immutable across phases")
	check(restored.deliver(home,feet,docked)==0,"New phase requests new products")
	restored.monitor(1.,terrain.site("Cold Cut"),false,true)
	check(not restored.visited.has("Cold Cut"),"No driving credit for a walk")
	for other in Catalog.OUTCROPS.ice:
		var p:=terrain.ground(other)
		var label:=Catalog.outcrop_name(terrain,"ice",p)
		var alt:=Orders.new()
		alt.setup(yard)
		alt.restore(restored.snapshot())
		alt.guidance(feet,label)
		check(alt._deposit("ice",feet)==label,"Guide the chosen ice route")
		alt.monitor(1.,p,false,true)
		check(not alt.requirements()[0][1],"A walk or pin cannot replace an ice drive")
		alt.monitor(1.,p,true,true)
		check(alt.requirements()[0][1] and alt.visited.has(label),"Recognise alternate drive at "+label)
		check(not alt.visited.has("Cold Cut"),"Keep the landmark distinct from its alternatives")
		var saved:=alt.snapshot()
		alt.restore(saved)
		check(alt.requirements()[0][1],"Keep the drive after a restore")
		check(alt.field_status()=="Hearth cargo    0/14","Alternate discoveries also clear the visor trip")
	restored.monitor(1.,terrain.site("Cold Cut"),true,true)
	check(restored.visited.has("Cold Cut"),"Credit the first manual drive")
	var bin:Dictionary=yard.units[depot].stock
	Line.add(bin,{"ice":8,"water":7,"cable":1,"ore":15})
	var berth:Vector3=yard.units[depot].position
	check(restored.pickup_list(depot)=={"ice":2,"water":6,"cable":1},"Manifest uses outstanding amounts, no spare stock")
	check(restored.load_order(depot,berth,far)==0 and yard.truck.is_empty(),"Truck must actually be docked")
	yard.truck={"ice":1,"ore":10}
	check(restored.load_order(depot,berth,berth)>0,"Skip overweight cargo and load what fits")
	check(Line.mass(yard.truck)<=Yard.TRUCK_LIMIT and bin.ice==8 and bin.ore==15,"Preserve unrelated goods and overlimit item")
	yard.truck.erase("ore")
	check(restored.load_order(depot,berth,berth)>0 and yard.truck=={"ice":2,"water":6,"cable":1},"Complete the load")
	check(restored.load_order(depot,berth,berth)==0 and bin.ice==7 and bin.water==1,"Never load twice")
	check(yard.tailgate("ice",far,berth,false)<0 and yard.pack.is_empty(),"No distant cargo transfers")
	check(yard.tailgate("ice",berth,berth,false)==1 and yard.truck.ice==1,"Pack limited to 135 kg")
	check(restored.pickup_list(depot).is_empty(),"The pack covers the missing ice pallet")
	check(yard.tailgate("water",berth,berth,false)==-1,"Pack rejects overflow")
	check(yard.tailgate("ice",berth,berth,true)==1 and yard.truck.ice==2,"Return a pallet")
	yard.frames=14
	var n:=yard.tailgate("frame",berth,berth,true)
	check(n>0 and n<14 and yard.frames+n==14,"Conserve heavy frames")
	check(yard.tailgate("frame",berth,berth,false)==n and yard.frames==14 and not yard.pack.has("frame"),"Separate kit returns intact")
	check(yard.tailgate("frame",berth,berth,true,-1)<0 and yard.frames==14,"Reject invalid count")
	yard.truck.clear()
	yard.pack.clear()
	var kit:Dictionary=Yard.Catalog.CARDS.fission.parts
	Line.add(bin,kit)
	var original:=bin.duplicate()
	yard.parked=berth
	check(yard.take_kit(depot,"fission",berth,true)<0 and bin==original,"Respect order unlocks")
	yard.phase=4
	yard.parked=Vector3.INF
	check(yard.take_kit(depot,"fission",berth,true)<0,"Hold moving or locked")
	yard.parked=berth+Vector3.RIGHT*12.05
	check(yard.take_kit(depot,"fission",berth,true)<0,"Rover outside reach")
	yard.parked=berth+Vector3.RIGHT*12.
	check(yard.take_kit(depot,"fission",far,false)<0,"Remote pack")
	yard.units[depot].owner=neighbour
	check(yard.take_kit(depot,"fission",berth,true)<0,"Protected inputs")
	yard.units[depot].erase("owner")
	yard.truck={"ice":10}
	check(yard.take_kit(depot,"fission",berth,true)<0 and bin==original and yard.truck=={"ice":10},"No partial kit")
	yard.truck.clear()
	bin.radiator-=1
	check(yard.take_kit(depot,"fission",berth,true)<0 and yard.truck.is_empty(),"Require two radiators")
	bin.radiator+=1
	check(yard.take_kit(depot,"fission",far,true)==4 and yard.truck==kit,"Relay can load a local truck")
	check(Line.mass(yard.truck)==95. and not bin.has("radiator") and bin.ore==15,"Exactly the kit")
	yard.parked=far
	yard.frames=15
	yard.truck.frame=3
	check(yard.missing(kit,berth)!="","No parked parts across the yard")
	check(yard.available_frames(far)==18 and yard.from_rover("fission",far)==yard.truck,"Preview uses only known stock")
	check(yard.spend(19,far)<0 and yard.frames==15 and yard.truck.frame==3,"No partial frames")
	check(yard.spend(18,far)==18 and not yard.frames and not yard.truck.has("frame"),"Spend frames once")
	yard.pack.radiator=1
	check(yard.from_rover("fission",far).radiator==1,"Pack credited before vehicle")
	check(yard.consume(kit,far)==kit and yard.truck=={"radiator":1} and yard.pack.is_empty(),"Keep duplicate spare")
	check(yard.consume(kit,far).is_empty() and yard.truck.size()==1,"Second purchase cannot double spend")
	Line.add(bin,kit)
	yard.pack.ice=1
	check(yard.take_kit(depot,"fission",berth,false)<0 and bin==original,"Pack mass limit")
	yard.pack.clear()
	check(yard.take_kit(depot,"fission",berth,false)==4 and yard.pack==kit,"Whole field pack load")
	print("Delivery receipts and relay coverage. Checks ",checks,"  Errors ",failures)
	quit(int(failures>0))
