extends "res://tests/visual/tern.gd"
## Live transfer across the quarter-turn of the Harbor berth. Follow the
## same two cargo identities in the manifest, carrier and receiving lift.
const Lift:=preload("res://scripts/structures/handler.gd")
var receiver:Model


func picture(at:Vector3,aim:Vector3,label:String,fov:=49.) -> void:
	game.hands.hide()
	frame(depot,receiver.basis*at,receiver.basis*aim,label,fov)


func roundtrip(loading:bool) -> void:
	var lift:=receiver.handler
	var index:=0
	var early:=false
	var late:=false
	var labels:=["ice","water"]
	var item:String=labels[int(not loading)]
	var still:Transform3D
	var paused:=false
	var recorded:={}
	while line.stage=="transfer" and index<800:
		var slot:int=line.slot
		var on_truck:Node3D=carrier.cargo[slot]
		var t:float=(line.timer+(game.yard._accum if line.advancing else 0.))/Lift.SECONDS
		var q:=1.-t if loading else t
		check(lift.freight.get_meta("product")==item,"ID plate throughout "+item)
		check(on_truck.get_meta("product")==item,"Carrier tag")
		check(line.parcel==item,"Reservation survives the full stroke")
		check(not (on_truck.visible and lift.freight.visible),"Single visible pallet")
		if .012<q and q<.99:
			check(on_truck.visible or lift.freight.visible,"Continuous hand-off")
		early=early or (on_truck.visible and q<.33)
		late=late or (lift.freight.visible and q>.34)
		if q>.19 and q<.29 and not recorded.has(1):
			recorded[1]=true
			if loading:picture(Vector3(-5.8,4.,-8.),Vector3(-.4,2.67,-4.),"carrier")
			else:picture(Vector3(-9.7,5.1,-11.65),Vector3(0.,2.88,-3.1),"berth")
		if q>.48 and q<.59 and not recorded.has(2):
			recorded[2]=true
			if loading:picture(Vector3(6.6,3.2,-7.87),Vector3(.24,4.1,-3.7),"sling")
			else:picture(Vector3(7.,3.2,-5.15),Vector3(.67,3.54,-3.3),"receiving")
		if q>.72 and q<.76 and not recorded.has(3):
			recorded[3]=true
			if loading:picture(Vector3(3.82,2.43,-3.39),Vector3(.77,1.98,-2.6),"drawer",48.)
			else:picture(Vector3(-5.7,1.41,-3.7),Vector3(.37,2.13,-2.6),"throat",48.)
		if q>.57 and q<.65 and not paused:
			paused=true
			check(game.yard.toggle(depot),"Remove handling power")
			await tick(29)
			still=lift.freight.global_transform
			var clock:float=line.timer
			await tick(54)
			check(still.is_equal_approx(lift.freight.global_transform) and is_equal_approx(clock,line.timer),"No drift on power loss")
			check(game.yard.toggle(depot),"Resume lifting")
			await tick(17)
		index+=1
		await tick(2)
	check(early and late and paused,"Observed pickup and deposit")
	check(not lift.freight.visible and carrier.cradle==0,"Park the grab empty")


func route() -> void:
	var y=game.yard
	fleet=y.fleet
	y.units[station].stock.water=1
	y.units[depot].stock.ice=1
	for i in 36:fleet.history.record(base+Vector3(-1.2,0.,15.-i))
	var plan:Dictionary=fleet.planned(station,depot)
	check(plan.ok,"Truck route "+plan.message)
	if failed:return
	var id:int=fleet.sign_route(station,depot,plan,"water","ice")
	check(id>0,"Commission truck")
	if failed:return
	line=fleet.lines[id]
	carrier=game.camp.trucks[id]
	deck=game.camp.rigs[station]
	receiver=game.camp.rigs[depot]
	check(receiver.handler and not receiver.hinge.StockFrontRight.visible,"Convert front shelf into loading drawer")
	var u:Dictionary=y.units[depot]
	var old:Vector3=fleet.boots
	fleet.boots=receiver.to_global(Vector3(1.74,.02,-8.63))
	check(fleet._conflict(u),"Foot below the right stabiliser")
	fleet.boots=receiver.to_global(Vector3(-2.1,.06,2.56))
	check(not fleet._conflict(u),"Free access from the rear")
	fleet.boots=old
	if not await goal(38.,"transfer",true):return
	await roundtrip(false)
	if failed:return
	if not await goal(3.,"transfer",true):return
	await roundtrip(true)
	if failed:return
	if not await goal(28.,"transfer",false,4.):return
	var first:float=y.time
	while line.journeys<2 and y.time-first<10.:await tick(7)
	check(y.units[depot].stock=={"water":1} and y.units[station].stock=={"ice":1},"Every pallet arrived once")
	check(fleet.retire(id),"Remove the crane")
	await tick(5)
	check(receiver.handler==null and not receiver.has_node("HarborHandler"),"Free the roof")
