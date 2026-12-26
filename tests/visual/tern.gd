extends "res://tests/visual/power.gd"
## Exercise a dispatch with real regolith and pallets, a working power
## circuit, an actual lane and a moving gantry. The test fixture sets up
## the two stops and driving evidence. Campaign input replay is separate.
const Rig:=preload("res://scripts/vehicles/tern.gd")
var depot:=0
var station:=0
var line:Dictionary={}
var carrier:Rig
var deck:Model
var fleet


func goal(seconds:float,stage:String,reverse:bool,time:=0.) -> bool:
	var begin:float=game.yard.time
	while game.yard.time-begin<seconds:
		if line.reverse==reverse and line.stage==stage and (line.at if stage=="moving" else line.timer)>=time:return true
		await tick(3)
	fail("Truck timeout "+stage+" "+line.status)
	return false


func inspect_lift() -> void:
	var highest:=0.
	var cargo:Node3D=carrier.cargo[line.slot]
	check(cargo.get_meta("product")=="water","Water pallet")
	var stop:Vector3=deck.hinge.LoadPad.global_position
	check(cargo.global_position.distance_to(stop)<.002,"Loading at the stopped sled")
	game.hands.hide()
	frame(station,Vector3(10.3,5.1,-11.9),Vector3(1.26,3.,-.8),"first_tray",46.)
	var moving:=false
	var last:Vector3=deck.hinge.DispatchSpreader.global_position
	var count:=0
	while line.stage=="transfer" and count<430:
		var head:Vector3=deck.hinge.DispatchSpreader.global_position
		if absf(last.z-head.z)>.002 or absf(last.x-head.x)>.002:
			check(absf(head.y-deck.position.y-Rig.HEIGHT)<.003,"Travel clear of the load")
			moving=true
		highest=maxf(highest,cargo.global_position.y-deck.position.y)
		check(carrier.cargo.size()==1 and is_instance_valid(cargo),"No duplicated cargo")
		if count==162:
			var y=game.yard
			check(y.toggle(station),"Cut power")
			await tick(48)
			var still:=cargo.global_transform
			await tick(45)
			check(still.is_equal_approx(cargo.global_transform),"Hold over the bed")
			y.toggle(station)
			await tick(18)
		if count==178:
			game.hands.hide()
			frame(station,Vector3(7.42,2.16,-1.77),Vector3(2.61,2.58,-1.70),"jaws",59.)
		if count==219:
			game.hands.hide()
			frame(station,Vector3(7.55,2.14,-.79),Vector3(2.65,3.46,-1.49),"traverse",60.)
		last=head
		count+=1
		await tick(1)
	check(highest>4.21 and moving,"Crossing at height")
	check(carrier.cargo.size()==1 and carrier.last_bay<0,"Stowed and clear")


func route() -> void:
	var y=game.yard
	fleet=y.fleet
	y.units[station].stock.water=1
	y.units[depot].stock.ice=3
	for i in 36:fleet.history.record(base+Vector3(-1.2,0.,15.-i))
	var plan:Dictionary=fleet.planned(station,depot)
	check(plan.ok,"Truck route "+plan.message)
	if failed:return
	var id:int=fleet.sign_route(station,depot,plan,"water","ice")
	check(id>0,"Launch vehicle "+fleet.error)
	if failed:return
	line=fleet.lines[id]
	carrier=game.camp.trucks[id]
	deck=game.camp.rigs[station]
	check(game.camp.wires.values().any(func(lead):return not lead.buried.is_empty()),"Protect leads at road crossings")
	if not await goal(4.,"transfer",false):return
	await inspect_lift()
	if failed:return
	if not await goal(8.,"moving",false,2.9):return
	game.hands.hide()
	var target:Vector3=carrier.position-deck.position
	frame(station,target+Vector3(9.,3.1,-9.),target+Vector3(0,2.,0.),"road",47.)
	if not await goal(25.,"transfer",true,4.8):return
	game.hands.hide()
	frame(depot,Vector3(-11.,3.55,8.54),Vector3(-4.,1.95,.49),"receiving",48.)
	if not await goal(50.,"moving",true,4.4):return
	check(line.loads.size()==3,"Three load return")
	game.hands.hide()
	target=carrier.position-deck.position
	frame(station,target+Vector3(-10.74,3.92,8.65),target+Vector3(0,1.82,0.),"loaded",45.)
	if not await goal(26.,"transfer",false,3.26):return
	game.hands.hide()
	frame(station,Vector3(8.21,2.21,.06),Vector3(2.07,3.34,-.85),"emptying",53.)
	var started:float=y.time
	while line.journeys<2 and y.time-started<28.:await tick(7)
	check(y.units[station].stock.get("ice",0)==3 and y.units[depot].stock.get("water",0)==1,"Two complete deliveries")
	check(game.orders.consignments==2,"Service record")
	check(fleet.retire(id),"Clear route")
	await tick(6)
	check(not game.camp.trucks.has(id) and deck.hinge.DispatchSpreader.position.distance_to(Rig.IDLE)<.001,"Park hoist after removal")


func _run() -> void:
	await boot()
	root_app._start("unlimited")
	await wait_game()
	if not game:
		quit(1)
		return
	game.visor.compact=true
	base=game.field.site("Departure Terrace")
	station=place("dispatch",0.,15.)
	depot=place("depot",4.6,-20.,PI*.5)
	lander=place("fission",-18.,-14.)
	if not failed:
		var y=game.yard
		check(y.wire(station,depot)>0 and y.wire(lander,station)>0,"Energise test route")
		await eye(-8.1,15.,Vector3(0.,2.5,14.))
		await tick(779)
		if not failed:await route()
	print("Truck and exchange. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
