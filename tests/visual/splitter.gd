extends "res://tests/visual/first_order.gd"
## A supervised sandbox shot at the same pair of rocks that forced
## relocation during the third campaign order. Geometry is original.
const Archive:=preload("res://scripts/storage/archive.gd")
const Spall:=preload("res://scripts/world/spall.gd")
var site:=Vector2(17.,-31.5)


func check_ray() -> bool:
	var top:Vector3=game.field.ground(Vector2(17.2,-31.8))+Vector3.UP*6.
	var b:Dictionary=game.valley.geology.target(top,Vector3.DOWN,game.actor.get_rid())
	return not b.is_empty()


func site_plan() -> Dictionary:
	return game.yard.preview("battery",game.field.ground(site),0.,[],false)


func clearance() -> void:
	game.actor.warp(game.field.ground(Vector2(17.,-25.))+Vector3.UP*.12)
	await tick(109)
	var front:=Vector2.DOWN
	var half:=Vector2(.55,.55)
	var box=game.yard.fleet.history._clearance.rock_at(site,front,half)
	if not box:
		fail("No survey obstacle")
		return
	game.chart.set_marker(game.chart.ROCK,game.field.ground(box.center))
	await tick(7)
	check(game.chart.road_rock and game.chart.road_rock.key==box.key,"Match the surveyed rock")
	tap(KEY_F5)
	await tick(22)
	tap(KEY_F9)
	tap(KEY_F9)
	await wait_game()
	await tick(51)
	var geo=game.valley.geology
	var survey=game.yard.fleet.history._clearance
	check(game.chart.road_rock and game.chart.road_rock.key==box.key,"Rebuild the rock marker from saved coordinates")
	await face(game.field.ground(box.center)+Vector3.UP*.2)
	capture("flagged")
	check(check_ray(),"Original rock has collision")
	check(survey.rock_at(site,front,half)!=null,"Prime route clearance")
	check("Boulder" in site_plan().message,"The installation collides with a real clast")
	var clast:Dictionary=geo.target(game.field.ground(Vector2(17.2,-31.8))+Vector3.UP*6.,Vector3.DOWN,game.actor.get_rid())
	var aim:Vector3=clast.contact.lerp(clast.position,.44)
	print("Strike ",clast,"  from ",game.camera.global_position,"  to ",aim)
	await face(aim+Vector3.RIGHT*2.85)
	await tool(KEY_0)
	check(game.chart.road_rock and game.chart.road_rock.key==box.key,"Marker stays up with the visor off")
	capture("outline")
	await face(aim)
	await tick(5)
	if failed:return
	var kit=game.fabricator
	print("Target ",kit.note," ",kit.boulder)
	check(not kit.boulder.is_empty(),"Find actual face below crosshair")
	if failed:return
	var id:Vector3i=kit.boulder.id
	var key:=Vector2i(id.x,id.y)
	var original:Array=geo._population(key)
	var cost:float=kit.boulder.cost*.01
	var before:Dictionary=game.yard.snapshot()
	var old:Dictionary=before.duplicate(true)
	old.erase("cuts")
	check(Archive._yard(old),"Earlier saves without cuts")
	for wrong in [0,[index],[Vector3i(-100,0,2)],[id,id],[Vector3i(0,0,-1)]]:
		var malformed:=before.duplicate(true)
		malformed.cuts=wrong
		check(not Archive._yard(malformed),"Reject invalid boulder keys")
	var power:float=game.energy
	button(MOUSE_BUTTON_LEFT,true)
	await tick(21)
	check(kit.hold>.12 and kit.valid,"Splitter engages on a press")
	button(MOUSE_BUTTON_LEFT,false)
	await tick(5)
	check(geo.cuts.is_empty() and kit.hold==0.,"Release cancels")
	button(MOUSE_BUTTON_LEFT,true)
	await tick(41)
	capture("fracture")
	await tick(ceili(kit.hold_duration*60.)-35)
	button(MOUSE_BUTTON_LEFT,false)
	await tick(8)
	check(geo.cuts.has(id) and not kit.operating(),"One rock per complete hold")
	check(not check_ray(),"Removed physical hull")
	check(game.chart.waypoint=="" and not game.chart.road_rock,"Marked clast gone")
	var chips:Spall=game.valley.get_node_or_null("Splitter fragments")
	check(chips!=null,"Ballistic fragments")
	capture("shards")
	check(absf((power-game.energy)-cost)<.004,"Only normal suit draw and splitter cost")
	var after:Dictionary=game.yard.snapshot()
	check(before.frames==after.frames and before.pack==after.pack and before.printed==after.printed,"No free materials from terrain")
	check(Archive._yard(after) and after.cuts==[id],"One serialisable change")
	check(not geo.clear_rock(id),"No double clearance")
	var remaining:Array=geo._population(key)
	original.remove_at(id.z)
	check(original==remaining,"Neighbours and seeds unchanged")
	check(survey.rock_at(site,front,half)==null,"New route can traverse cleared ground")
	print("Plan after clearance ",site_plan().message)
	check(site_plan().ok,"Release foundation survey cache")
	if failed:return
	await tick(34)
	capture("ejecta")
	await tick(395)
	check(not is_instance_valid(chips),"Finite ballistic debris")
	game.yard.restore(old)
	await tick(3)
	check(check_ray() and survey.rock_at(site,front,half)!=null,"Restoring pre-cut state rebuilds physics and routing")
	game.yard.restore(after)
	await tick(4)
	check(not check_ray() and site_plan().ok,"Restore reclaimed site")
	await aim_ground(site.x,site.y)
	await tool(KEY_3)
	check(kit.valid,"Build on cleared ground")
	capture("clear_pad")
	click()
	await tick(180)
	var bank:int=kit.last_built
	check(game.yard.units.has(bank),"Installed battery")
	tap(KEY_F5)
	await tick(22)
	tap(KEY_F9)
	tap(KEY_F9)
	await wait_game()
	await tick(51)
	check(game.valley.geology.cuts.has(id),"Persist clearance across a real file load")
	check(game.yard.units.has(bank),"Keep construction on new site")
	capture("new_bank")


func _run() -> void:
	await boot()
	root_app._start("unlimited")
	await wait_game()
	if game:await clearance()
	print("Boulder clearance. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
