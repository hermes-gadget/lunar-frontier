extends "res://tests/routes/dispatch.gd"
## Actual Tern stages, lifts, stock ownership, approach travel and
## service reversals on the dispatch fixture's short surveyed road.
const Feed:=preload("res://scripts/sim/feed.gd")
const Meter:=preload("res://scripts/ui/dispatch.gd")
var before:={}


func reset_road() -> void:
	yard.restore(before)
	task=f.lines[id]
	actual={"water":3,"ice":7,"silica":2,"hauler":1}
	delivered.clear()


func single() -> void:
	yard.units[b].stock.frame=43
	actual.frame=43
	advance(6.)
	check(task.stage=="stop" and task.parcel=="" and task.cargo.is_empty(),"Avoid starting a trip below the departure minimum")
	check("18 slots reserved" in task.status and yard.units[a].stock.water==3,"Explain reserve at the loading stop")
	check(Feed.configure(yard,b,{"reserve":17}),"Free three slots for Tern")
	if not until("transfer",false):return
	advance(.25)
	var budget:=Feed.intake(yard,b)
	check(budget.travelling=={"water":1},"Include an active lift at the sender")
	restore_and_check()
	if not until("moving",false):return
	check(task.cargo.water==3 and f.inbound(b)=={"water":3},"Count a moving manifest")
	check(Feed.configure(yard,b,{"reserve":72}),"Close automatically dispatched loads during the trip")
	if not until("transfer",true):return
	advance(.25)
	check(f.inbound(b)=={"water":3} and task.cargo.water==2 and task.parcel=="water","Include receiver lift exactly once")
	check(Line.room(yard.units[b],"ore")==19,"Manual room respects the physical crane")
	check(Meter.delivery_counter(task)=="0 of 3 landed","Do not count the pallet in the claw")
	check(Feed.configure(yard,b,{"reserve":16}) and Feed.intake(yard,b).free==1,"Three arriving loads plus sixteen reserved")
	restore_and_check()
	check(Feed.configure(yard,b,{"reserve":72}),"Hold new arrivals only")
	if not until("moving",true):return
	check(Meter.delivery_counter(task)=="1 load    /    3 pallets","Report the first complete load")
	check(delivered==[[b,{"water":3}]],"No loss after a policy change in transit")
	check(f.inbound(b).is_empty() and task.cargo=={"ice":7},"An outbound load does not consume the receiving reserve")
	check(yard.units[b].stock.water==3 and yard.units[b].stock.frame==43,"Existing and delivered freight retained")


func competition() -> void:
	reset_road()
	yard.unlimited=true
	var supplier:=install("depot",-572.2,-709.,PI*.5)
	if failures:return
	check(yard.wire(cell,supplier)>0,"Power competing feeder")
	var edge:=yard.rail(supplier,b)
	check(edge>0,"Connect both road and conveyor "+yard.last_error)
	if failures:return
	yard.units[b].stock.frame=41
	yard.units[supplier].stock.ore=5
	actual.frame=41
	actual.ore=5
	if not until("transfer",false):return
	advance(7.)
	check(yard.units[supplier].stock.ore==4,"A competing sled uses only the extra slot")
	restore_and_check()
	if not until("moving",false):return
	check(task.cargo=={"water":3},"A slower lift can still complete the minimum")
	if not until("transfer",true):return
	advance(31.)
	check(yard.units[b].stock.get("water",0)==3 and yard.units[b].stock.get("ore",0)==1,"One extra sled alongside three Tern arrivals")


func targets() -> void:
	reset_road()
	check(f.set_filter(id,0,"ice"),"Schedule frozen feed")
	yard.units[a].stock.ice=7
	actual.ice+=7
	check(Feed.configure(yard,b,{"ice":9}),"Two spaces remain for this material")
	advance(5.)
	check(task.parcel=="" and "target 9" in task.status,"Explain raw target below the required trip")
	check(f.set_filter(id,0,Fleet.ANY),"Choose any available cargo")
	check(Feed.configure(yard,b,{"ice":7}),"Block only ice")
	if not until("moving",false):return
	check(task.cargo=={"water":3} and yard.units[a].stock.ice==7,"Mixed truck skips blocked raw material")
	check(Feed.configure(yard,b,{"fill":true}),"Allow full use of the destination")
	if not until("moving",true):return
	check(task.cargo=={"ice":7},"Destination policies never cap exports")


func dedicated() -> void:
	reset_road()
	yard.unlimited=true
	f.pause(id)
	check(f.set_filter(id,0,""),"Outbound run to the ice mine is empty")
	var mine:=install("digger",-572.2,-709.,PI*.5)
	if failures:return
	check(yard.units[mine].mineral=="ice","Actual ice seam")
	yard.units[b].stock={"ice":71}
	yard.units[mine].stock={"ice":2}
	check(yard.wire(cell,mine)>0 and yard.rail(mine,b)>0,"Direct mining feeder")
	yard.tick(12.)
	var budget:=Feed.intake(yard,b)
	check(budget.limits.reserve==0 and budget.limits.targets.ice==72,"Single-purpose export keeps full capacity")
	check(yard.units[b].stock=={"ice":72},"Fill all seventy-two storage slots")
	f.set_filter(id,0,"water")
	yard.tick(.25)
	check(Feed.intake(yard,b).limits.reserve==18 and yard.units[b].stock.ice==72,"Changing to mixed use protects existing stock")
	f.set_filter(id,0,"")
	f.pause(id)
	for i in 900:
		yard.tick(.25)
		if task.stage=="moving" and task.reverse:break
	check(task.stage=="moving" and task.reverse and task.cargo=={"ice":9},"Depart with nine frozen pallets")


func _run() -> void:
	if not terrain.read():
		quit(1)
		return
	root.add_child(rocks)
	rocks.prepare(terrain,0)
	check(Meter.delivery_counter({"unloading":false,"journeys":1,"pallets":1})=="1 load    /    1 pallet","Single pallet")
	check(Meter.delivery_counter({"unloading":true,"receipt":{"ice":1},"cargo":{"water":7},"parcel":"ice"})=="1 of 9 landed","Count the first deposit, including a mixed consignment")
	commissioning()
	if not failures:
		before=yard.snapshot()
		single()
	if not failures:competition()
	if not failures:targets()
	if not failures:dedicated()
	print("Road intake. Checks ",checks,"  Errors ",failures)
	quit(int(failures>0))
