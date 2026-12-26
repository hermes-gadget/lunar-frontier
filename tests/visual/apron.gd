extends "res://tests/visual/finish_line.gd"
## An unlimited sandbox on the measured terrace. An eastbound belt,
## truck and apron would all share a strip of ground if unmarked.
const Road:=preload("res://scripts/routes/road.gd")


func _run() -> void:
	await boot()
	root_app._start("unlimited")
	await wait_game()
	if not game:
		quit(1)
		return
	base=game.field.site("Departure Terrace")
	var y=game.yard
	var f=game.fabricator
	var mast:=place("mast",14.,9.)
	var bank:=place("battery",17.,13.)
	check(y.wire(bank,mast)>0,"Feed survey camera")
	y.units[bank].energy=.88
	await eye(4.,14.,Vector3(0.,0.,0.))
	await tick(310)
	f.equip("depot")
	await tick(5)
	check(f.use_mast(mast),"Survey from the powered mast")
	f.pivot=base
	f.heading=.04
	f.height=34.
	await tick(6)
	if f.approach.is_empty():
		fail("Missing depot approach")
		await root_app.shutdown(1)
		return
	var at:Vector2=f.approach.at
	var dock:Vector3=y.fleet.history.stop(f.plan.position,f.plan.yaw)
	check(at.is_equal_approx(y.Foundation.xz(dock)),"Same berth as the actual road")
	print("Open ",at," ",f.approach," ",f.plan.message)
	check(f.valid and f.approach.open==2,"Two straight approaches clear")
	capture("sides")
	var cause:=place("battery",10.,-6.)
	await tick(5)
	check(f.valid and f.approach.open==1 and f.approach.sides[1].id==cause,"Layout change updates east entry")
	capture("obstructed")
	var idle:=place("battery",0.,-6.)
	await tick(5)
	check(f.valid and not f.approach.park and f.approach.open==0,"Jacks cannot deploy but depot can be built")
	check(f.approach.sides[0].id==idle,"Correct obstruction")
	capture("parking")
	for i in 6:
		pad(JOY_BUTTON_DPAD_RIGHT)
		await tick(3)
	check(f.approach.at.distance_to(at)>7. and f.approach.park,"Rotate the building to open a berth")
	capture("rotated")
	f.equip("dispatch")
	f.pivot=base+Vector3(-13.,0.,0.)
	await tick(6)
	check(f.valid and f.approach.at.is_equal_approx(y.Foundation.xz(f.plan.position+Road.LANE)),"Exchange centre aisle")
	check(absf(f.approach.sides[1].axis.x)<.00001 and f.approach.open==2,"Portal approaches run perpendicular to depot")
	capture("aisle")
	var obstruction:=place("battery",-14.,-11.)
	await tick(6)
	check(f.valid and f.approach.sides[0].id==obstruction and f.approach.open==1,"North exit obstructed")
	capture("north")
	f.cancel(true)
	await tick(3)
	check(f.approach.is_empty() and not f.operating(),"Leave the site with no stale warning")
	print("Freight approach. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
