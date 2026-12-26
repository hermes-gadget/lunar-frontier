extends "res://tests/sim/yard.gd"
const RangeSite:=preload("res://scripts/sim/flight_range.gd")
const Orders:=preload("res://scripts/session/orders.gd")
const Line:=preload("res://scripts/sim/production.gd")
const Vehicle:=preload("res://scripts/vehicles/flight_art.gd")
var order:=Orders.new()


func dry_run() -> void:
	var dry:=order.flight_load(false)
	var cold:=order.flight_load(true)
	check(Line.mass(dry)==1018. and Line.mass(cold)==864.,"Two consignments")
	check(Line.mass(order.range_parts())==416.,"Site kits and separate structural frames")
	check(Line.mass(Vehicle.HOLD)==1466. and Vehicle.HOLD==order.stage().goods,"Manifest matches the rig")
	var source:={"id":317,"kind":"depot","position":Vector3.ZERO,"stock":dry.duplicate()}
	Line.add(source.stock,cold)
	yard.units[317]=source
	check(order.pickup_list(317)==dry and order.pickup_list(317,true)==cold,"Do not mix cryogens and kits")
	check(order.load_order(317,Vector3.ZERO,Vector3.RIGHT*13.)==0,"Park nearby to load hardware")
	yard.pack={"pad":1}
	yard.truck={"railstock":1}
	var plan:=order.flight_load(false)
	check(plan.pad==1 and not plan.has("railstock"),"Count partially stowed kits")
	check(order.load_order(317,Vector3.ZERO,Vector3.ZERO)>0,"One action for all hardware")
	check(order.pickup_list(317).is_empty() and order.flight_load(false).is_empty(),"No duplicate parts")
	check(source.stock.pad==1 and source.stock.railstock==1 and Line.has_all(source.stock,cold),"Surplus and cryogens stay in store")
	yard.pack={}
	yard.truck={}
	check(order.load_order(317,Vector3.ZERO,Vector3.ZERO,true)==48 and yard.truck==cold,"Separate propellant action")
	yard.units.erase(317)
	var p:=terrain.site(RangeSite.SITE)
	var shelf:=terrain.ground(RangeSite.SHELVES[0])
	yard.frames=29
	yard.truck=dry.duplicate()
	yard.parked=p+Vector3(-6,0,-17)
	check(not yard.preview("gallery",shelf,0.).ok,"Wait for an apron to aim at")
	check(not yard.preview("launch",p+Vector3(56,0,0),0.).ok,"Terrace boundary")
	var preview:=yard.preview("launch",p,0.)
	print("Pad ",preview.message,"  ",preview.grade,"  ",preview.position,"  receiving at ",preview.receiving)
	check(preview.ok,"Clear slab from approach ramp outside perimeter")
	check(yard.from_rover("launch",p)==Catalog.CARDS.launch.parts,"Preview budgets cargo at inspection stand")
	check(not yard.in_reach(p) and yard.in_reach(preview.receiving),"Outside apron with a valid delivery")
	var stand:Vector3=preview.receiving
	yard.parked=stand+Vector3.FORWARD*12.005
	check(yard.construct("launch",p,0.)<0 and yard.truck==dry and yard.frames==29,"Dock radius denies remote spend")
	check("Kestrel" in yard.last_error and "stand" in yard.last_error,"Complete but distant kit needs parking guidance")
	check(Orders.dock_distance(12.005)>12.,"A failed reach check cannot display 12.0 m")
	yard.truck.erase("motor")
	var short:=yard.preview("launch",p,0.)
	check(not short.ok and "Hub motor" in short.message and "Kestrel" not in short.message,"Do not promise a complete kit if a motor is missing")
	yard.truck=dry.duplicate()
	yard.parked=stand+Vector3.FORWARD*11.99
	var site:=install("launch",p.x,p.z)
	if site<0:return
	var u:Dictionary=yard.units[site]
	check(yard.frames==7 and Line.mass(yard.truck)==729.,"Launch debit")
	check(not yard.preview("launch",p+Vector3(31,0,0),0.,[],false).ok,"One L01")
	check(not yard.preview("gallery",p+Vector3.RIGHT*161.,0.,[],false).ok,"Sight setback")
	check(not yard.preview("gallery",p-Vector3.RIGHT*423.,0.,[],false).ok,"Window limit")
	var hints:=RangeSite.hints(yard,site)
	print("Sights ",hints)
	check(hints.size()>=3,"Multiple physical observation benches")
	check(RangeSite.tower_side(u,terrain.ground(RangeSite.SHELVES[1])),"Flag feed tower in the near view")
	check(not RangeSite.tower_side(u,terrain.ground(RangeSite.SHELVES[0])),"Clear view across the basin")
	var turned:=u.duplicate()
	turned.yaw=PI
	check(not RangeSite.tower_side(turned,terrain.ground(RangeSite.SHELVES[1])),"Rotating the pad changes the sight lines")
	if hints.is_empty():return
	var target:Vector3=hints[0].position
	for option:Dictionary in hints:
		var view:=yard.preview("gallery",option.position,.23,[],false)
		check(view.ok,"Bench remains possible after grading")
		var forward:=Vector3.BACK.rotated(Vector3.UP,view.yaw)
		var facing:=Vector3(p.x-view.position.x,0.,p.z-view.position.z).normalized()
		check(facing.dot(forward)>.99999,"Facing the actual modified site")
	var position:Vector3=u.position
	var eye:=RangeSite.scope(yard.preview("gallery",target,.1,[],false))
	var between:=eye.lerp(position+RangeSite.BASE,.55)
	var proposed:={"kind":"mast","yaw":.8,"position":between-Vector3.UP}
	check(RangeSite.placement(terrain,yard.units,proposed,site,0)=="","No sight is reserved yet")
	check(order.deliver(site,stand+Vector3.FORWARD*14.,yard.parked)==0,"Walk up to the desk")
	check(order.deliver(site,stand,yard.parked)==6 and Line.mass(yard.truck)==127.,"Dry hardware clear of the gallery kit")
	check(order.deliver(site,stand,yard.parked)==0,"No duplicate")
	check(order.flight_load(false).is_empty(),"Two installs and tendered hardware covered")
	var carried:=yard.truck.duplicate()
	yard.truck=cold.duplicate()
	yard.pack=carried
	check(order.deliver(site,stand,yard.parked)==48,"Cold cargo")
	check(order.delivered==Vehicle.HOLD,"Both shipments signed")
	var g:=install("gallery",target.x,target.z,.1)
	if g<0:return
	check(yard.pack.is_empty() and yard.frames==0,"Assembly on foot")
	var room:Dictionary=yard.units[g]
	check(RangeSite.placement(terrain,yard.units,proposed,site,g)!="","Keep the optical path open")
	check(yard.dismantle(site)<0,"Cannot remove the sight target first")
	var saved:=yard.snapshot()
	yard.restore(saved)
	check(yard.units[g].yaw==room.yaw and yard.units[site].parts==u.parts,"Restore yaw and sockets")
	check(yard.dismantle(g)==7 and yard.dismantle(site)==22 and yard.frames==29,"Recover both installations")


func _run() -> void:
	if not terrain.read():
		quit(1)
		return
	root.add_child(rocks)
	rocks.prepare(terrain,0)
	yard.setup(terrain,rocks)
	yard.phase=5
	order.setup(yard)
	dry_run()
	print("Departure survey. Checks ",checks,"  Errors ",failures)
	quit(int(failures>0))
