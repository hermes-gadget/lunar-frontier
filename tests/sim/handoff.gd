extends "res://tests/sim/long_shadow.gd"
## Releasing the machine row leaves products in stores. Follow the guidance
## all the way through a short pack shuttle, the truck and a direct transfer.
const FAR:=Vector3(-30.,0.,-50.)
const AISLE:=Vector3(22.,.3,-6.5)


func objective(expect:String,at:=AISLE) -> void:
	var brief:=mission._road(at)
	check(expect in brief.title,"Expected "+expect+" at "+str(at)+", got "+brief.title)
	check(not brief.note.is_empty(),"Delivery guidance includes a next action")


func _run() -> void:
	if not terrain.read():
		quit(1)
		return
	root.add_child(rocks)
	rocks.prepare(terrain,0)
	yard.setup(terrain,rocks)
	yard.phase=3
	yard.frames=150
	mission.setup(yard)
	check(mission.field_status()=="Open a freight route","Unsigned line")
	mission.registered=1
	check(mission.field_status()=="First Tern delivery","Commissioned line waiting for first load")
	mission.consignments=1
	check(mission.field_status()=="Crew wing cargo    0/15","A real delivery moves the visor to crew supplies")
	mission.registered=0
	home=install("hearth",17.,-8.)
	cabin=install("crew_wing",17.,2.)
	lab=install("workshop",17.,12.)
	mast=install("mast",7.,-13.)
	depot=install("depot",26.,-12.)
	var near:=install("depot",26.,2.)
	var remote:=install("depot",-3.,-20.)
	for i in 3:
		var panel:=install("solar",99.,-76.-8.*i,Grid.face_sun(80.))
		if panel>0:check(yard.wire(panel,home)>0,"Panel connected")
	if failures:
		quit(1)
		return
	check(yard.wire(depot,home)>0 and yard.wire(mast,home)>0,"Instrumented base")
	yard.tick(24.)
	yard.parked=FAR
	yard.pack.clear()
	yard.truck.clear()
	var goods:Dictionary=mission.stage().goods
	var local:Dictionary=yard.units[depot]
	var close:Dictionary=yard.units[near]
	var other:Dictionary=yard.units[remote]
	check(mission.continuous(true),"Crew wing supplied")
	check(local.position.distance_to(yard.units[cabin].position)>12.,"Indirect depot")
	check(AISLE.distance_to(local.position)<10. and AISLE.distance_to(yard.units[cabin].position)<12.,"Two consoles in range")
	objective("Prepare The Long Road")
	local.stock=goods.duplicate()
	yard.jobs[depot]={"completed":true}
	objective("Collect from")
	yard.jobs.erase(depot)
	var moves:=0
	var received:=0
	while not local.stock.is_empty() and moves<15:
		objective("Collect from D01 %02d"%depot)
		var loaded:=mission.load_order(depot,AISLE,FAR,false,false)
		check(loaded>0,"Pack has room for a lift")
		if loaded==0:break
		objective("Deliver at" if mission.ready_to_travel() else "Present cargo")
		objective("Deliver at",FAR)
		var amount:=mission.deliver(cabin,AISLE,FAR)
		check(amount==loaded,"Partial shipment signed")
		moves+=1
		received+=amount
	check(received==15 and moves>=2,"Split all fifteen cases between lifts")
	check(mission._deliveries(AISLE,depot).is_empty(),"No spurious delivery once the bill clears")
	mission.delivered.clear()
	close.stock=goods.duplicate()
	objective("Sign for the order",FAR)
	objective("Sign for the order")
	check(mission.deliver(cabin,AISLE,FAR)==15,"Direct transfer works without Kestrel")
	mission.delivered.clear()
	close.stock={"water":6}
	other.stock=goods.duplicate()
	other.stock.erase("water")
	yard.jobs[remote]={"completed":false}
	check(mission._deliveries(AISLE,depot).is_empty(),"Leave an active row alone")
	yard.jobs.erase(remote)
	objective("Present cargo")
	check(mission.deliver(cabin,AISLE,FAR)==6,"Start with local supply")
	objective("Collect from D01 %02d"%remote)
	yard.parked=other.position
	check(mission.load_order(remote,FAR,yard.parked)==9,"Collect balance by truck")
	objective("Deliver at")
	check("12 m" in mission._road(AISLE).note,"Distant freight needs Kestrel")
	yard.parked=AISLE
	check(mission.deliver(cabin,AISLE,AISLE)==9,"Finish by truck")
	print("Freight handoff. ",moves," pack lifts for ",received," units. Checks ",checks,"  Errors ",failures)
	quit(int(failures>0))
