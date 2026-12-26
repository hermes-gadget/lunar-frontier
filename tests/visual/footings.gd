extends "res://tests/visual/workshop.gd"
## Stand on the uphill side of an actual road exchange. Check physics,
## visual grade and lifetime when the engineer removes and rebuilds it.
const Contact:=preload("res://scripts/structures/footing.gd")
const BAY:=Vector2(-17.,-14.)


func check_grade(id:int,label:String) -> void:
	var station:Node3D=game.camp.rigs[id]
	var footing:=station.get_node_or_null("RegolithContact") as Contact
	check(footing!=null,"Installed contact rim")
	if not footing:return
	var surface=game.field.get_meta("regolith_surface").get_ref()
	check(not surface._beds.is_empty(),"Installations reserve terrain")
	if DisplayServer.get_name()!="headless":
		check(footing.mesh!=null and footing.mesh.get_surface_count()==1,"One surface for the pad and backfill")
	check(footing.material_overlay==null,"Soil has no projection")
	check(footing.visibility_range_end==Contact.DISTANCE[game.camp.quality],"Detail follows the selected preset")
	await face(station.position+Vector3(-4.1,.21,-5.7))
	await tick(20)
	capture(label)


func study() -> void:
	game.actor.warp(game.field.ground(Vector2(-22.,-22.))+Vector3.UP*.14)
	await tick(75)
	var surface=game.field.get_meta("regolith_surface").get_ref()
	var before:Dictionary=surface._beds.duplicate()
	var id:=await build("dispatch",BAY.x,BAY.y,"prospect")
	if failed:return
	await check_grade(id,"fresh")
	await tick(327)
	await check_grade(id,"apron")
	var occupied:Dictionary=surface._beds.duplicate()
	check(before!=occupied,"Grading owns a tile")
	check(game.target==id,"Reach the visible leg")
	if failed:return
	tap(KEY_E)
	await tick(7)
	check(game.panel==game.terminal,"Review the deck controls")
	if failed:return
	if not await on_row("reclaim"):return
	if not await on_row("reclaim"):return
	await tick(42)
	check(not game.yard.units.has(id),"Remove equipment")
	check(surface._beds==before,"Remove only owned terrain")
	capture("after")
	if failed:return
	id=await build("dispatch",BAY.x,BAY.y)
	if failed:return
	await tick(335)
	check(surface._beds==occupied,"No additional tile references")
	tap(KEY_F5)
	await tick(29)
	tap(KEY_F9)
	tap(KEY_F9)
	await wait_game()
	await tick(74)
	if not game:return
	check(game.yard.units.has(id),"Reload the second installation")
	if failed:return
	surface=game.field.get_meta("regolith_surface").get_ref()
	check(surface._beds==occupied,"Rebuild live terrain on recovery")
	await check_grade(id,"restored")


func _run() -> void:
	await boot()
	root_app._start("unlimited")
	await wait_game()
	if game:await study()
	print("Regolith and grade. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
