extends "res://tests/sim/provisions.gd"
## Simulate a complete flight island with a finite reserve and a separate
## habitation service. All demand passes through normal dispatch.
const Site:=preload("res://scripts/sim/flight_range.gd")
var order:=Orders.new()
var pad:=0
var room:=0
var isolator:=0


func supply(at:Vector3) -> void:
	for i in 8:
		var device:=install("battery",at.x-20.+i*6.,at.z-27.) if i<6 else install("battery",at.x+33.+(i-6)*6.,at.z-21.)
		if device<0:return
		var wire:=yard.wire(device,pad if i<6 else room)
		check(wire>0,"Power cable for bank")
		yard.units[device].energy=.85
		if i==0:isolator=wire


func operate() -> void:
	var tower:Dictionary=yard.units[pad]
	var at:Vector3=tower.position
	yard.fleet.rover=at+Vector3.FORWARD*18.
	yard.parked=yard.fleet.rover
	var offered:Dictionary=order.stage().goods
	for k:String in offered:order.delivered[k]=offered[k]
	order.delivered.hydrogen_liquid-=1
	check(order.field_status()=="Tanker cargo    53/54","Show a partial signed cargo manifest")
	check(not order.set_conditioning(true),"Only a full receipt can request a cooldown")
	order.delivered.hydrogen_liquid+=1
	check(order.signed() and "Start tank" in order.block_reason(),"Hold is explicit before power")
	check(is_equal_approx(tower.flow,-3.6),"Rest load")
	check(order.set_conditioning(true),"Apply full load")
	check(is_equal_approx(tower.flow,-19.6),"All 16 kW on the physical grid")
	yard.tick(29.75)
	check(order.checkout()==29.75 and not Site.ready(tower),"Require full 30 seconds")
	var backup:=yard.snapshot()
	var wrong:=tower.duplicate(true)
	wrong.chilled=NAN
	check(not Site.valid(wrong),"Reject an invalid test clock")
	wrong.chilled=35.
	check(not Site.valid(wrong),"Reject an overlong proof")
	wrong.chilled=1.
	wrong.conditioning=false
	check(not Site.valid(wrong),"An inactive plant cannot be ready")
	yard.tick(.25)
	check(Site.ready(tower) and not order.qualified(),"Vehicle is in exclusion zone")
	check("Kestrel" in order.block_reason(),"Direct the driver away from the apron")
	yard.restore(backup)
	tower=yard.units[pad]
	check(Site.valid(tower) and order.checkout()==29.75,"Restore a paid partial test")
	yard.fleet.rover=at+Vector3.RIGHT*154.99
	yard.tick(.25)
	check("Kestrel" in order.block_reason(),"155 metre boundary")
	yard.fleet.rover=at+Vector3.RIGHT*155.
	check(Site.exclusion(yard,pad)=="","Clear at the survey boundary")
	var second:int=yard.adjacent(pad,yard.leads)[1]
	yard.toggle(isolator)
	yard.toggle(second)
	yard.tick(.25)
	check(not tower.powered and order.checkout()==0. and not Site.ready(tower),"One missed interval voids test")
	check("19.6" in order.block_reason(),"Explain shortage")
	yard.toggle(second)
	yard.toggle(isolator)
	yard.tick(21.)
	check(not Site.ready(tower) and tower.powered,"Power restored beneath the minimum time")
	check(order.set_conditioning(false) and order.checkout()==0. and tower.flow<0.,"Manual hold")
	check(order.set_conditioning(true),"Second attempt")
	yard.tick(30.)
	stores.advance(.25)
	order.steady=180.
	check(order.block_reason()=="" and order.qualified(),"All conditions met  "+order.block_reason())
	check(order.field_status()=="Launch window open","Promote fully cleared, loaded vehicle")
	check(order.guidance(yard.units[room].position).title=="Go for departure","Cleared inside G01")
	var receipt=order.delivered.duplicate()
	check(not order.complete_flight(),"Cannot sign before ignition")
	order.underway=true
	check(not order.set_conditioning(false),"Prevent a duplicate switch after commitment")
	order.disconnect_ground()
	check(not tower.conditioning and order.checkout()==0. and is_equal_approx(tower.flow,-3.6),"Release chill demand on ignition")
	check(order.underway and not order.postflight and order.history.is_empty(),"No receipt before transfer")
	check(order.complete_flight(),"Sign on separation")
	check(order.postflight and not order.underway and order.history[-1].goods==receipt,"Shipment on file")
	check(not order.complete_flight() and not order.qualified() and not order.set_conditioning(true),"Exactly one receipt")
	check(not tower.conditioning and order.checkout()==0. and is_equal_approx(tower.flow,-3.6),"Release all chill demand")


func _run() -> void:
	if not terrain.read():
		quit(1)
		return
	root.add_child(rocks)
	rocks.prepare(terrain,0)
	yard.setup(terrain,rocks)
	yard.phase=5
	yard.frames=200
	stores.setup(yard)
	order.setup(yard)
	order.provisions=stores
	home=install("hearth",17.,-8.)
	cabin=install("crew_wing",17.,2.)
	lab=install("workshop",17.,12.)
	mast=install("mast",7.,-13.)
	for i in 3:
		var panel:=install("solar",99.,-76.-8.*i,Grid.face_sun(80.))
		if panel>0:check(yard.wire(panel,home)>0,"Panel connected")
	check(yard.wire(mast,home)>0,"Relay connected")
	var at:=terrain.site(Site.SITE)
	yard.pack=order.range_parts(false)
	pad=install("launch",at.x,at.z)
	room=install("gallery",Site.SHELVES[1].x,Site.SHELVES[1].y)
	if not failures:supply(at)
	if not failures:
		yard.tick(33.)
		stores.attach(cabin,lab,3,3)
		order.residents=3
		stores.harvests=1
		wait_for(6)
		operate()
	print("Flight power and receipts. Checks ",checks,"  Errors ",failures)
	quit(int(failures>0))
