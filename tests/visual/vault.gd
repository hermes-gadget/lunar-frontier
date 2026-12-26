extends "res://tests/visual/workshop.gd"
## Two working freight terminals place the regular S12 collision shapes.
## Cross using the actual suit controls, including a mid-jump quickload.


func exercise() -> void:
	var y=game.yard
	var west:int=y.construct("depot",Vector3(-97.,0,-14.),0.)
	var east:int=y.construct("depot",Vector3(-31.,0,-14.),0.)
	check(west>0 and east>0,"Prepare both terminals "+y.last_error)
	if failed:return
	var link:int=y.rail(west,east)
	check(link>0,"Lay the walking obstruction "+y.last_error)
	if failed:return
	var path:PackedVector3Array=y.lines[link].path.points
	var centre:=path[path.size()/2]
	print("Rail centre ",centre)
	game.actor.warp(game.field.ground(Vector2(centre.x,centre.z+2.6))+Vector3.UP*.08,0.,-.67)
	await tick(228)
	key(KEY_W,true)
	await tick(70)
	key(KEY_W,false)
	await tick(15)
	var from:Vector3=game.actor.position
	print("Brace ",from," at ",centre.y-from.y)
	check(from.z>centre.z+.82 and from.z<centre.z+1.2 and game.actor.is_on_floor(),"Ordinary walking stops at the solid edge")
	if failed:return
	capture("edge")
	pad(JOY_BUTTON_A)
	await tick(16)
	check(game.actor.rail_step!=Vector3.ZERO,"A braces the engineer without a sprint")
	if failed:return
	tap(KEY_F5)
	await tick(32)
	await face(centre)
	capture("vault")
	await tick(122)
	var landed:Vector3=game.actor.position
	print("Beyond guideway ",landed)
	check(landed.z<centre.z-.95 and game.actor.is_on_floor(),"Clear the installed rail")
	if failed:return
	tap(KEY_F9)
	tap(KEY_F9)
	await wait_game()
	await tick(175)
	print("Loaded landing ",game.actor.position)
	check(landed.distance_to(game.actor.position)<.09,"Saving during the lift preserves the landing")
	if failed:return
	await face(centre)
	key(KEY_W,true)
	await tick(114)
	key(KEY_W,false)
	await tick(25)
	tap(KEY_SPACE)
	await tick(172)
	check(game.actor.position.z>centre.z+.95 and game.actor.is_on_floor(),"Cross back with Space")
	capture("far_side")


func _run() -> void:
	await boot()
	root_app._start("unlimited")
	await wait_game()
	if game:await exercise()
	print("Rail vault. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
