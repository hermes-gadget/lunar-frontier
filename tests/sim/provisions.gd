extends "res://tests/sim/yard.gd"
const Pantry:=preload("res://scripts/sim/provisions.gd")
const Orders:=preload("res://scripts/session/orders.gd")
var stores:=Pantry.new()
var notices:=[]
var signals:=[]
var home:=0
var cabin:=0
var lab:=0
var depot:=0
var mast:=0


func wait_for(seconds:int) -> void:
	for i in seconds*4:
		yard.tick(.25)
		stores.advance(.25)


func _run() -> void:
	if not terrain.read():
		quit(1)
		return
	root.add_child(rocks)
	rocks.prepare(terrain,0)
	yard.setup(terrain,rocks,true,true)
	stores.setup(yard)
	stores.alert.connect(func(a:String,_detail:String):notices.append(a))
	stores.call_crew.connect(func(line:String):signals.append(line))
	home=install("hearth",17.,-8.)
	cabin=install("crew_wing",17.,2.)
	lab=install("workshop",17.,12.)
	depot=install("depot",26.,2.)
	mast=install("mast",7.,-13.)
	var other:=install("depot",-3.,-20.)
	if failures:
		quit(1)
		return
	for i in 3:
		var panel:=install("solar",99.,-76.-8.*i,Grid.face_sun(80.))
		if panel>0:check(yard.wire(panel,home)>0,"Panel connected")
	check(yard.wire(depot,home)>0,"Stores connected")
	check(yard.wire(mast,home)>0,"Relay connected")
	yard.tick(30.)
	stores.attach(cabin,lab,1,0)
	check(stores.stock.water==6 and stores.stock.oxygen==3 and stores.stock.meals==8,"First cargo credited")
	check(not stores.operational,"Wait for occupied quarters")
	wait_for(3)
	var early:=Orders.new()
	early.setup(yard)
	early.provisions=stores
	stores.attach(cabin,lab,1,1)
	stores.stock.meals=0
	stores.advance(.25)
	check(early.continuous(true),"Running out before first planting still admits the grow bed")
	check(not early.continuous(),"Emergency stores cannot qualify the flight watch")
	stores.stock.water=0
	stores.advance(.25)
	check(not early.continuous(true),"Water remains necessary before first planting")
	stores.stock.water=6
	stores.stock.meals=8
	var baseline:float=yard.units[lab].draw
	var quarters_load:float=yard.units[cabin].draw
	stores.attach(cabin,lab,2,1)
	check(stores.nursery()=="Crew arriving" and "checks in" in stores.nursery_hint(),"Explain standby while Sam comes aboard")
	stores.attach(cabin,lab,2,2)
	stores.attach(cabin,lab,2,2)
	wait_for(7)
	check(stores.stock.water==11 and stores.stock.oxygen==7,"Second delivery credited once, one water bound to tray")
	check(stores.growing and stores.stock.nutrient==0,"Deduct first nutrient just once")
	check(stores.operational and stores.supplied,"Working life support")
	check(is_equal_approx(yard.units[lab].draw,baseline+Pantry.LAMPS),"Pay for photosynthesis")
	check(is_equal_approx(yard.units[cabin].draw,quarters_load+.21),"Shared quarters load rises")
	check("Harvest in" in stores.nursery_hint(),"Show the current growing timer")
	var progress:=stores.garden
	stores.set_lights(false)
	wait_for(13)
	check("Switch on" in stores.nursery_hint(),"Give light instructions only for a paused tray")
	check(is_equal_approx(stores.garden,progress) and is_equal_approx(yard.units[lab].draw,baseline),"Pause growth to keep pumps alive")
	check(stores.in_reach(depot) and stores.toggle_store(depot),"Opt in within 12 m")
	check(not stores.toggle_store(other),"Reject a distant depot")
	var supply:Dictionary=yard.units[depot].stock
	supply.nutrient=4
	supply.oxygen=3
	supply.water=12
	yard.jobs[depot]={"completed":false}
	stores.advance(.25)
	check(supply.nutrient==4,"Active order retains its stock")
	yard.jobs.clear()
	yard.toggle(depot)
	wait_for(2)
	check(supply.nutrient==4,"Idle power interlock")
	yard.toggle(depot)
	wait_for(1)
	check(supply.nutrient==2 and stores.stock.nutrient==2,"Top up to target")
	wait_for(1)
	check(supply.nutrient==2 and supply.water==12,"Already full")
	var saved:=stores.snapshot()
	check(Pantry.valid(saved),"Mid-crop archive")
	var invalid:=saved.duplicate(true)
	invalid.stock.water=-1
	check(not Pantry.valid(invalid),"Impossible inventory")
	invalid=saved.duplicate(true)
	invalid.used.oxygen=INF
	check(not Pantry.valid(invalid),"Corrupt timer")
	stores.restore(saved)
	stores.attach(cabin,lab,2,2)
	check(not stores.lamps and stores.garden==progress and stores.stores.has(depot),"Valve, crop and supplier restored")
	stores.set_lights(true)
	wait_for(153)
	check(stores.harvests==1 and stores.stock.meals==16,"A single tray fills the mess")
	check("space" in stores.nursery_hint(),"Explain the pause after harvest")
	check(notices.count("Nursery harvest")==1,"One harvest report")
	stores.attach(cabin,lab,3,3)
	wait_for(1)
	check(stores.stock.water==11 and stores.enrolled==3,"No repeated landing grant")
	var orders:=Orders.new()
	orders.setup(yard)
	orders.provisions=stores
	yard.phase=5
	orders.monitor(180.,Vector3.ZERO,false,stores.operational and stores.supplied)
	check(orders.steady==180.,"Clock advances under live supply")
	yard.toggle(home)
	wait_for(2)
	check(not stores.operational,"No unmanned power credit")
	orders.monitor(20.,Vector3.ZERO,false,false)
	check(orders.steady<180.,"Shortage erodes launch reserve")
	yard.toggle(home)
	wait_for(1)
	check(stores.operational,"Station restarts")
	var p:Vector3=yard.units[cabin].position
	var far:=terrain.site("Cold Cut")
	check(not stores.toggle_store(depot),"Supplier detached")
	stores.stock.oxygen=1
	stores.used.oxygen=Pantry.PERIOD.oxygen-3.
	wait_for(2)
	check(not stores.supplied and stores.stock.oxygen==0,"Fallback on the last pallet")
	check(notices.has("Out of oxygen"),"Name failed supply")
	yard.truck.oxygen=5
	yard.pack.oxygen=1
	check(stores.transfer(cabin,"oxygen",far,p,5)==0,"Operator must be present")
	check(stores.transfer(cabin,"oxygen",p,far,5)==1,"Only hand-carried supplies")
	check(stores.transfer(cabin,"oxygen",p,p,4)==4,"Nearby truck")
	check(stores.transfer(cabin,"frame",p,p,3)==0,"Only provisions accepted")
	check(stores.supplied and stores.stock.oxygen==5 and yard.truck.oxygen==1,"Recover with accounted mixed inventory")
	stores.stock.water=1
	stores.toggle_store(depot)
	wait_for(1)
	check(stores.stock.water==6 and supply.water==7 and "sam_water" in signals,"Water replenished from nearby real stock")
	var before:=stores.stock.duplicate()
	stores.attach(0,0,3,0)
	wait_for(1)
	check(not stores.operational and stores.stores.is_empty(),"Detaching station disconnects supplier")
	stores.attach(cabin,lab,3,3)
	wait_for(1)
	check(stores.stock==before,"Rebuilding cabins cannot mint a second grant")
	# A watch set is four ordinary pallets. An interrupted pickup or
	# a missing location check cannot split, drop or duplicate the set.
	yard.sandbox=false
	yard.unlimited=false
	yard.units[other].stock=yard.WATCH_PACK.duplicate()
	var dock:Vector3=yard.units[other].position
	yard.pack={"oxygen":1}
	check(yard.take_provisions(other,dock,false)<0,"Not enough free space")
	check(yard.units[other].stock==yard.WATCH_PACK and yard.pack=={"oxygen":1},"No partial withdrawal")
	yard.pack.clear()
	check(yard.take_provisions(other,far,false)<0 and yard.take_provisions(other,dock,true)<0,"No distant pickups")
	check(yard.take_provisions(other,dock,false)==4 and yard.units[other].stock.is_empty(),"Collect once")
	check(yard.take_provisions(other,dock,false)<0,"No repeat")
	check(not stores.unload(cabin,far,p),"No distant deliveries")
	yard.Line.move(yard.pack,yard.truck,"water",1)
	check(not stores.can_unload(cabin,p,far),"Split shipment requires rover at destination")
	var prior_water:int=stores.stock.water
	stores.stock.water=Pantry.LIMIT.water-1
	check(not stores.unload(cabin,p,p),"Refuse overflow")
	stores.stock.water=prior_water
	check(stores.unload(cabin,p,p),"Stow the whole set")
	check(stores.stock.water==prior_water+2 and yard.pack.is_empty() and yard.truck=={"oxygen":1},"Debit the pack before the truck")
	check(not stores.unload(cabin,p,p),"No duplicate credit")
	print("Life support and power. Checks ",checks,"  Errors ",failures)
	quit(int(failures>0))
