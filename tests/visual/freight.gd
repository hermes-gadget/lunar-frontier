extends "res://tests/visual/power.gd"
## Controlled lighting, operation and road clearance fixture. A normal sandbox
## receives the same propellant feed for each comparison.
var road:=0
var cold:=0
var inlet:=0
var supply:=0


func clearance() -> void:
	var gate:Model=game.camp.rigs[road]
	var fridge:Model=game.camp.rigs[cold]
	for plant:Model in [gate,fridge]:
		check(plant.body.get_child_count()>=5,"Collision parts in "+plant.kind)
		check(plant.lamp!=null,"Status circuit attached to "+plant.kind)
		check(plant.hinge.has("PowerPort"),"Power inlet "+plant.kind)
	var world:PhysicsDirectSpaceState3D=gate.get_world_3d().direct_space_state
	for h:float in [0.34,1.5,2.7,3.9]:
		for x:float in [-3.35,-2.,-1.2,0.,.94]:
			var origin:=gate.to_global(Vector3(x,h,6.5))
			var end:=gate.to_global(Vector3(x,h,-6.5))
			var query:=PhysicsRayQueryParameters3D.create(origin,end,1)
			check(world.intersect_ray(query).is_empty(),"Open road at %.2f / %.2f"%[x,h])
	check(gate.hinge.DispatchGuide.visible and not gate.hinge.DispatchActive.visible,"Road arrival state")
	frame(road,Vector3(-8.4,5.3,12.4),Vector3(.05,2.67,.07),"lane",63.)
	frame(road,Vector3(-1.2,2.1,10.4),Vector3(-1.2,2.83,-4.),"portal",65.)
	var before:Vector3=gate.hinge.TransitBase.position
	var depot:Vector3=gate.hinge.LoadPad.position
	for i in 101:
		var p:Vector3=before.lerp(depot,i*.01)
		gate.gantry(p,1.)
		check(gate.hinge.DispatchLines.scale.y>=.99 and gate.hinge.DispatchLines.scale.y<10.81,"Reel travel")
		check(gate.hinge.DispatchSpreader.position.distance_to(p)<.001,"Authored hoist axis")
	gate.gantry(before,0.)


func cooling() -> void:
	var y=game.yard
	var rig:Model=game.camp.rigs[cold]
	y.units[cold].stock={"oxygen":1,"hydrogen":1}
	await tick(72)
	check(y.units[cold].running and rig.hinge.ColdPulse.visible,"Cold head running")
	check(rig.hinge.ColdOxygen.visible and not rig.hinge.ColdHydrogen.visible,"Oxygen neck only")
	check(y.grid.bus_for(cold).request>13.,"Production plus auxiliary power")
	frame(cold,Vector3(4.69,2.94,-6.6),Vector3(-.09,2.43,-.51),"oxygen")
	var shaft:float=rig.hinge.ColdImpeller.rotation.z
	y.toggle(supply)
	await tick(45)
	check(not y.units[cold].powered and not rig.hinge.ColdPulse.visible,"Cold trip")
	await tick(19)
	check(absf(shaft-rig.hinge.ColdImpeller.rotation.z)<.56,"Coast to a stop")
	y.toggle(supply)
	check(y.choose_recipe(cold,"hydrogen_liquid"),"Reconfigure before completion")
	await tick(439)
	check(y.units[cold].running and y.units[cold].powered,"Power recovery following six second delay")
	check(y.units[cold].stock.get("oxygen")==1,"Unused gas recovered")
	check(not rig.hinge.ColdOxygen.visible and rig.hinge.ColdHydrogen.visible,"Hydrogen neck only")
	frame(cold,Vector3(-2.7,2.14,-4.67),Vector3(-.44,2.42,-1.78),"hydrogen",49.)
	var start:float=y.time
	while y.time<start+34. and y.units[cold].stock.get("hydrogen_liquid",0)==0:
		await tick(28)
	check(y.units[cold].stock.get("hydrogen_liquid")==1,"Liquid produced under load")


func _run() -> void:
	await boot()
	root_app._start("unlimited")
	await wait_game()
	if not game:
		quit(1)
		return
	game.visor.compact=true
	base=game.field.site("Departure Terrace")
	road=place("dispatch",0.,0.)
	cold=place("cold",3.48,-14.,PI*.5)
	supply=place("fission",-18.,-14.)
	if not failed:
		var y=game.yard
		inlet=y.rail(road,cold)
		check(inlet>0,"Road exchange conveyor "+y.last_error)
		y.wire(road,cold)
		y.wire(supply,road)
		await eye(-6.,1.5,Vector3(0,2.,0))
		await tick(790)
		await clearance()
		await cooling()
	print("Road exchange and cryoplant. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
