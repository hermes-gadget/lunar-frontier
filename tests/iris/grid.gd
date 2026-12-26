extends "res://tests/sim/yard.gd"
## Real terrain, districts, occlusion, priorities, archives and orders.
const Archive:=preload("res://scripts/storage/archive.gd")
const Orders:=preload("res://scripts/session/orders.gd")
const Heat:=preload("res://scripts/sim/concentrator.gd")


func _run() -> void:
	check(terrain.read(),"Polar survey")
	root.add_child(rocks)
	rocks.prepare(terrain,0)
	yard.setup(terrain,rocks,true,true)
	var id:=install("iris",1370.,850.)
	var store_id:=install("depot",1384.,850.)
	var mast_id:=install("mast",1389.,850.)
	if failures:quit(1);return
	check(yard.wire(id,store_id)>0 and yard.wire(store_id,mast_id)>0,"Connect station")
	var dish:Dictionary=yard.units[id]
	var bus:=yard.grid.bus_for(id)
	check(bus.dishes.size()==1 and bus.banks.is_empty(),"No electric storage")
	check(is_zero_approx(dish.hot_kwh),"No free power")
	var rise:=-1.
	var night:=-1.
	var partial:=false
	for i in range(0,2160,6):
		var view:=yard.grid.dish_at(dish.position,i,id)
		check(view.aperture>=0. and view.aperture<=1. and (view.aperture==1.)==view.reason.is_empty(),"Valid aperture")
		if view.aperture>0. and view.aperture<1.:partial=true
		if view.aperture==1. and rise<0.:rise=i
		if view.aperture==0. and night<0.:night=i
	print("Flight terrace full light ",rise,"  night ",night,"  partial ",partial)
	check(rise>=0. and night>=0. and partial,"Two boundaries with partial light")
	if failures:quit(1);return
	yard.time=rise
	for i in 55:yard.tick(.25)
	check(dish.powered and dish.hot_kwh>0. and dish.aperture>0.,"Collect light after deployment")
	check(is_equal_approx(bus.request,.32) and bus.shed.is_empty(),"Near loads")
	check(is_equal_approx(bus.dynamic,bus.request) and bus.bridge==0. and bus.waste<.0001,"Recover spilled energy")
	var old:float=dish.hot_kwh
	check(yard.store_heat(id) and not yard.store_heat(store_id) and dish.heat_first,"Change priorities")
	check(is_equal_approx(old,dish.hot_kwh),"Switch at rest is not an energy source")
	var before:=yard.snapshot()
	check(Archive._yard(before),"Archive populated instrument")
	for invalid in [INF,2.,-1.,1,""]:
		var edited:=before.duplicate(true)
		edited.units[id].hot_kwh=invalid
		check(not Archive._yard(edited),"Reject invalid heat")
	var plan:=yard.grid.forecast(bus,yard.time,12,3.)
	check(is_equal_approx(dish.hot_kwh,old),"Forecast cannot spend heat")
	for i in range(1,13):
		for step in 12:yard.tick(.25)
		check(absf(plan[i].hot_kwh-bus.hot_kwh)<.034,"Reserve agrees with measured light")
		check(plan[i].shed==(not bus.shed.is_empty()),"Forecast continuity")
	yard.restore(before)
	dish=yard.units[id]
	bus=yard.grid.bus_for(id)
	check(dish.heat_first and is_equal_approx(dish.hot_kwh,old),"Reopen part-charged store")
	yard.time=night
	yard.grid.refresh_panels(night,true)
	yard.tick(.25)
	check(dish.sun_kw==0. and dish.draw_kw>0. and bus.dynamic==0.,"Reserve only")
	check(is_equal_approx(bus.bridge,bus.request),"Supply net including losses")
	check(dish.hot_kwh<old and is_zero_approx(bus.solar),"Do not claim photovoltaics")
	check(yard.toggle(id),"Disconnect")
	bus=yard.grid.bus_for(id)
	var parked:float=dish.hot_kwh
	for i in 30:yard.tick(.25)
	check(bus.bridge==0. and not yard.units[store_id].powered,"Local blackout")
	check(absf(dish.hot_kwh-parked+Heat.LEAK*7.5/3600.)<.0001,"Standby heat loss only")
	check(yard.toggle(id),"Reconnect")
	yard.tick(.25)
	check(yard.units[store_id].powered,"Restart")
	check(yard.dismantle(id)==0 and not yard.units.has(id),"Recover unpaid sandbox plant without credit")
	check(yard.grid.bus_for(store_id).dishes.is_empty(),"Remove from dispatch")
	print("C16 grid. Checks ",checks,"  Errors ",failures)
	quit(int(failures>0))
