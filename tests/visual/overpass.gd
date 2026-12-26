extends "res://tests/visual/workshop.gd"
## Put two powered depots on the survey grid. The engineer installs both
## leads of the S13, halts a load on the grade and signs back on after a save.
const Ports:=preload("res://scripts/sim/catalog.gd")
var inlet:=0
var outlet:=0
var span:=0
var intake_line:=0
var return_line:=0


func fittings() -> void:
	var y=game.yard
	inlet=y.construct("depot",Vector3(-97.,0,-14.),0.)
	outlet=y.construct("depot",Vector3(-31.,0,-14.),0.)
	var bank:int=y.construct("battery",Vector3(-73.,0,-4.),0.)
	check(inlet>0 and outlet>0 and bank>0,"Bay fixtures "+y.last_error)
	if failed:return
	y.units[bank].energy=1.31
	check(y.wire(inlet,bank)>0 and y.wire(outlet,bank)>0,"Connect both depots")
	game.actor.warp(game.field.ground(Vector2(-64.,-3.))+Vector3.UP*.14)
	await tick(451)
	check(y.units[inlet].powered and y.units[outlet].powered,"Both stations commissioned")
	if failed:return
	await aim_ground(-64.,-14.)
	await select_build("overpass","plate")
	if failed:return
	var site=game.fabricator
	print("Plan ",site.plan.get("position")," / ",site.note," / ",site.detail)
	check(site.valid,"Build across road "+site.note)
	capture("proposal")
	if failed:return
	click()
	await tick(12)
	span=site.last_built
	check(y.units.has(span) and y.units[span].kind=="overpass","Confirm S13")
	if failed:return
	await tick(535)
	capture("deck")
	var u:Dictionary=y.units[span]
	check(u.powered and u.bus==y.units[inlet].bus,"Find a power feed at the cabinet "+u.duty)
	print("Bridged ",u.position,"  ",u.bus,"  ",u.duty," ",u.flow)


func connect_span(from:int,to:int,label:String) -> int:
	var y=game.yard
	var site=game.fabricator
	var rack:Dictionary=y.units[span]
	if from==span:await face(Ports.port(rack,"B")+Vector3.UP*.07)
	else:await focus(from)
	await select_build("rail")
	if failed:return 0
	print("Start ",game.actor.position,"  ",site.target," ",site.note," / ",site.detail)
	check(site.valid and site.target==from,"Choose outgoing port of "+label)
	if failed:return 0
	click()
	await tick(6)
	if to==span:await face(Ports.port(rack,"A")+Vector3.UP*.07)
	else:await focus(to)
	await tick(4)
	print("Finish ",game.actor.position,"  ",site.target," ",site.note," / ",site.detail)
	capture(label)
	check(site.valid and site.target==to,"End "+label)
	if failed:return 0
	click()
	await tick(7)
	var built:int=site.last_built
	check(not site.operating() and y.lines.has(built),"Complete "+label)
	return built


func controller() -> bool:
	var u:Dictionary=game.yard.units[span]
	await face(Ports.panel(u))
	await tick(4)
	print("Controller ",game.actor.position,"  ",Ports.panel(u)," ",game.target)
	check(game.target==span,"Reach the local cabinet")
	if failed:return false
	tap(KEY_E)
	await tick(6)
	check(game.panel==game.terminal,"Inspect deck")
	return not failed


func test_drive() -> void:
	await fittings()
	if failed:return
	await head_to(-50.,-6.)
	await head_to(-36.,-9.)
	if failed:return
	return_line=await connect_span(span,outlet,"outlet")
	if failed:return
	await head_to(-55.,-9.)
	await head_to(-72.,-9.)
	await head_to(-91.,-9.)
	if failed:return
	intake_line=await connect_span(inlet,span,"inlet")
	if failed:return
	await head_to(-86.,-11.)
	if failed:return
	var y=game.yard
	var rack:Dictionary=y.units[span]
	y.units[inlet].stock={"ice":3,"ore":5}
	await face(rack.position+Vector3.UP*4.9)
	await tick(542)
	print("Freight ",rack.cars," feed ",y.lines[intake_line].duty," drain ",y.lines[return_line].duty)
	capture("rise")
	if not await controller():return
	check(not rack.cars.is_empty(),"Loads present")
	if failed:return
	capture("moving")
	if not await on_row("switch"):return
	await tick(30)
	capture("stopped")
	var hold:Array=rack.cars.duplicate(true)
	check(not rack.powered and not hold.is_empty(),"Isolate the crossing")
	await dismiss()
	await tick(116)
	check(rack.cars==hold,"No sliding down grade")
	if failed:return
	tap(KEY_F5)
	await tick(29)
	tap(KEY_F9)
	tap(KEY_F9)
	await wait_game()
	await tick(74)
	if not game:return
	y=game.yard
	rack=y.units[span]
	check(not rack.enabled and hold==rack.cars,"Saved every suspended pallet")
	if not await controller():return
	if not await on_row("switch"):return
	await dismiss()
	await tick(36)
	check(rack.powered and rack.cars!=hold,"Restart laden")
	if failed:return
	await head_to(-74.,-8.)
	await face(rack.position+Vector3.UP*5.5)
	await tick(48)
	capture("overhead")
	await tick(2220)
	print("Arrival ",y.units[outlet].stock,"  ",rack.cars)
	check(y.units[outlet].stock=={"ice":3,"ore":5} and rack.cars.is_empty(),"Receive all eight exactly once")


func _run() -> void:
	await boot()
	root_app._start("unlimited")
	await wait_game()
	if game:await test_drive()
	print("Crossing in service. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
