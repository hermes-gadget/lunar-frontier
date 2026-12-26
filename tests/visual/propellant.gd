extends "res://tests/visual/first_consignment.gd"
## Finish the second shipment while inside Hearth. The six-tool conveyor
## must feed both cold stages and leave the first load untouched.


func flight_fuel() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await first_load()
	if failed or not game:return
	var y=game.yard
	var first:Dictionary=y.truck.duplicate()
	var want:Dictionary=game.orders.flight_load(true)
	print("Cabin ",game.camp.zone,"  ",game.provisions.stock,"  ",game.pilot.charge," kWh  ",game.orders.steady)
	check(y.Line.mass(first)==1018. and y.Line.mass(want)==864.,"First run loaded before second")
	if not game.lamp.visible and not game.camp.cabin:tap(KEY_F)
	if not y.Line.has_all(y.units[shop].stock,want) or y.jobs.has(shop):
		await supply_belt(true,true)
		if failed:return
		await machine_parts("cryogens")
	if failed:return
	var p=game.provisions
	print("Stores ",p.stock,"   ",p.status(),"  ",p.nursery(),"   crew ",game.orders.steady,"    ",game.pilot.charge," kWh")
	check(first==y.truck and y.Line.has_all(y.units[shop].stock,want),"Independent cold and dry manifests")
	check(p.supplied and p.harvests>=3 and game.orders.steady>=180.,"Watch back on duty")
	if not failed:await save_session()


func _run() -> void:
	await flight_fuel()
	print("Cold stores. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
