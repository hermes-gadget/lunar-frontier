extends "res://tests/sim/grid.gd"
## At 7,995 s in the input campaign, 4 W of spare capacity pulsed the
## distant pylon about once every 2.75 s. Preserve human life support,
## including the last fractional charge, while keeping a stable trunk.
const Yard:=preload("res://scripts/sim/yard.gd")
const Shift:=preload("res://scripts/session/shift.gd")
const Inverter:=preload("res://scripts/sim/shore.gd")


func _init() -> void:
	if not world.read():
		quit(1)
		return
	net.field=world
	var p:=world.site("Cold Cut")
	var cabin:=add("hearth",p)
	var wing:=add("crew_wing",p+Vector3.BACK*10.)
	var near:=add("pylon",p+Vector3.RIGHT*7.)
	var far:=add("pylon",p+Vector3.RIGHT*17.)
	var bank:=add("thermal",p+Vector3.LEFT*7.)
	net.rebuild(units,leads)
	var bus:=net.bus_for(cabin.id)
	var reel:=net.service
	reel.attach(cabin.id,Inverter.SOURCE)
	var full:=reel.limit(.25)*(1.-float(bus.loss))
	wing.draw=full-cabin.draw-near.draw-.004
	for i in 480:
		net.dispatch(float(i)*.25,.25)
		expect(wing.powered and cabin.powered and near.powered and not far.powered,"Small surplus must accumulate, no pulsed operation")
	expect(bank.energy>0. and bank.energy<.001,"Energy still accounted for")
	var state:=Yard.new()
	state.grid=net
	state.units=units
	var shift:=Shift.new()
	shift.yard=state
	shift._unserved=shift._essential_out()
	expect(shift._critical().is_empty(),"Resume with previously reported blackout")
	# Partial restoration does not re-arm an alert, sustained recovery does.
	bus.shed.clear()
	expect(shift._critical().is_empty(),"Brief recovery")
	state.time+=.25
	bus.shed.append(far.id)
	expect(shift._critical().is_empty(),"No repeat after short voltage spike")
	bus.shed.clear()
	shift._critical()
	state.time+=6.3
	shift._critical()
	bus.shed.append(far.id)
	expect("Transmission pylon" in shift._critical(),"Subsequent outage warned")
	shift._unserved=shift._essential_out()
	bus.shed.append(wing.id)
	expect("Crew quarters" in shift._critical(),"New outage on the same island")
	bank.energy=.002
	net.dispatch(120.25,.25)
	expect(far.powered and bus.shed.is_empty(),"Restart after charging")
	wing.powered=false
	wing.draw+=.02
	bank.energy=.000002
	net.dispatch(120.5,.25)
	expect(cabin.powered and wing.powered and not far.powered,"Life support can draw the final joules")
	var depot:=add("depot",p+Vector3.RIGHT*45.)
	var workshop:=add("press",p+Vector3.RIGHT*60.)
	var miner:=add("digger",p+Vector3.RIGHT*75.)
	for id:int in [depot.id,workshop.id,miner.id]:leads[id].closed=false
	net.rebuild(units,leads)
	state.jobs[depot.id]={"nodes":[depot.id,workshop.id]}
	state.fleet.lines[8]={"a":miner.id,"b":depot.id}
	expect(shift._monitored(miner.id),"An open wait observes all grids")
	shift.until_job=depot.id
	expect(shift._monitored(depot.id) and shift._monitored(workshop.id),"Both workshop circuits interrupt the order")
	expect(not shift._monitored(miner.id),"An unrelated remote miner does not interrupt the order")
	shift.until_job=0
	shift.until_truck=8
	expect(shift._monitored(depot.id) and shift._monitored(miner.id),"Both Tern stops interrupt the wait")
	expect(not shift._monitored(workshop.id),"An unrelated press does not interrupt a delivery")
	shift._unserved=shift._essential_out()
	net.bus_for(cabin.id).shed.append(cabin.id)
	expect("Hearth" in shift._critical(),"Remote life support still interrupts a delivery")
	print("Trunk recovery and shift clock. Checks ",checks,"  Errors ",failed)
	quit(int(failed>0))
