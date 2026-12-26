extends "res://tests/visual/daylight.gd"
## Feed the workshop through the busy shift and open a new pressure collar.
var generation:=[]


func return_from_quarry() -> void:
	await ready_shop()
	if not game or failed:return
	if game.actor.position.x>31. and game.frames<8:await expand_power()
	current()


func new_solar() -> void:
	await head_to(31.,-23.)
	if failed:return
	for z:float in [-21.,-10.]:
		var id:=await build("solar",40.,z,"sundial_"+str(generation.size()))
		if not id:return
		generation.append(id)
		if z<-18.:await head_to(34.,-17.)
	reserve=await build("battery",42.,-15.5,"extra_bank")
	if not reserve:return
	await tick(248)
	current()
	forecast()
	check(game.yard.units[reserve].bus==game.yard.units[shop].bus,"Added bank to workshop")
	for id:int in generation:
		check(game.yard.units[id].bus==game.yard.units[shop].bus,"Add solar generation")
	print("Remaining frames ",game.frames)
	await focus(generation[1],3.)
	capture("solar_farm")
	await save_session()


func new_wing() -> void:
	for p: Vector2 in [Vector2(34.,-23.),Vector2(24.,-22.),Vector2(24.,-4.)]:
		await head_to(p.x,p.y)
		if failed:return
	var id:=await build("crew_wing",17.,2.,"wing_fit")
	if not id:return
	wing=id
	await tick(431)
	current()
	await focus(id,3.)
	capture("extension")
	print("New wing ",game.yard.units[id].position," ",game.yard.units[id].powered," frames ",game.frames," suit ",game.oxygen)
	await save_session()


func occupied() -> void:
	await return_from_quarry()
	if not failed and game.frames>=14:await new_solar()
	if not failed and not wing:await new_wing()


func step_inside() -> void:
	await head_to(24.,-22.)
	if failed:return
	await head_to(17.,-23.)
	await walk_to(Vector3(17.,.9,-8.))
	print("Hearth ",game.actor.position,"  cabin ",game.camp.cabin,"  ",game.camp.zone)
	check(game.camp.cabin==home,"Enter Hearth to recharge")
	if failed:return
	capture("at_home")
	if not await open_remote(drill):return
	if game.yard.units[drill].enabled:await on_row("switch")
	await dismiss()
	await save_session()


func serve() -> void:
	var task:Dictionary=game.yard.jobs[shop]
	if not task.completed:
		if not await job_console():return
		if not await on_row("advance"):return
		var limit:=0
		while game.shift.remaining>0. and limit<2350:
			await tick(5)
			limit+=5
		print("Outcome ",game.shift.reason," suit ",game.oxygen)
		current()
		forecast()
		capture("end_of_shift")
		await dismiss()
		await dismiss()
		await save_session()


func _run() -> void:
	await occupied()
	if not failed and game.camp.cabin!=home:await step_inside()
	if not failed:await serve()
	print("Habitat expansion. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
