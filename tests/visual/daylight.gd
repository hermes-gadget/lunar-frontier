extends "res://tests/visual/recovery.gd"
## Take a running step across the feed rail, expand power and return to
## the workshop over an ordinary radio link. No actor or stock mutation.


func leap() -> void:
	for x:float in [27.,18.,9.,2.]:
		await head_to(x,-45.5)
		if failed:return
	await face(game.field.ground(Vector2(2.,-27.))+Vector3.UP*1.5)
	key(KEY_W,true)
	key(KEY_SHIFT,true)
	await tick(61)
	var before:Vector3=game.actor.position
	tap(KEY_SPACE)
	await tick(72)
	print("Flight ",before,"   ",game.actor.position)
	capture("crossing")
	await tick(75)
	key(KEY_W,false)
	key(KEY_SHIFT,false)
	await tick(59)
	print("On ground ",game.actor.position)
	check(game.actor.is_on_floor() and game.actor.position.z>-35.,"Running stride over workshop feed")


func expand_power() -> void:
	await leap()
	if failed:return
	await head_to(-4.,-28.)
	await head_to(-12.,-29.5)
	await quarry_loop()
	if failed:return
	await head_to(-62.,-46.)
	await head_to(-32.,-41.)
	await head_to(-11.,-29.)
	await head_to(4.,-26.)
	await head_to(17.,-23.)
	await save_session()


func ready_shop() -> void:
	await resume_job()
	if game and not failed and game.yard.time<2000.:await wait_for_sun()


func _run() -> void:
	await ready_shop()
	if not failed:await expand_power()
	print("Sintering through the shade. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
