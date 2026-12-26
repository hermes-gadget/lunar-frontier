extends "res://tests/visual/finish_line.gd"
## A rotated launch apron has a freight ramp more than ten metres away
## from its origin. Drive a real route search to the same target drawn
## by the map, then revisit a marker created from the field desk.
const Catalog:=preload("res://scripts/sim/catalog.gd")
var site_id:=0
var landing:=Vector3.ZERO
var atlas
var chart


func _find(id:int) -> bool:
	for i in atlas._list.size():
		if atlas._list[atlas.selected].id==id:return true
		pad(JOY_BUTTON_DPAD_DOWN)
	return false


func _check_row(layer:String) -> void:
	if not _find(site_id):
		fail("Missing L01 in "+layer)
		return
	var row:Dictionary=atlas._list[atlas.selected]
	var delta:float=atlas.flat(row.position-landing).length()
	print(layer," L01 marker error ",delta," m")
	check(row.position.is_equal_approx(landing),layer+" row gives the receiving ramp")


func _test_map() -> void:
	base=game.field.site("Departure Terrace")
	atlas=game.atlas
	chart=game.chart
	site_id=place("launch",0.,0.,PI*.5)
	if failed:return
	var site:Dictionary=game.yard.units[site_id]
	landing=Catalog.receiving(site.kind,site.position,site.yaw)
	check(landing.distance_to(site.position)>10.,"The physical delivery point differs from the pad centre")
	var start:Vector3=game.field.ground(Vector2(base.x-87.,base.z+22.))
	game.pilot.rover.recover(Transform3D(Basis(Vector3.UP,-PI*.5),start+Vector3.UP*.04))
	game.actor.warp(start+Vector3.LEFT*5.+Vector3.UP*.5)
	await tick(47)
	tap(KEY_M)
	await tick(5)
	for i in 3:pad(JOY_BUTTON_RIGHT_SHOULDER)
	await tick(5)
	check(atlas.tab==3 and game.panel==atlas,"Power layer")
	_check_row("Power")
	pad(JOY_BUTTON_A)
	await tick(6)
	check(game.free_look and chart.unit_id==site_id and chart.point.is_equal_approx(landing),"Track the site from Power")
	for i in 300:
		if not chart.guide.pending():break
		await tick(2)
	check(chart.guide.state==chart.Guidance.READY,"Route settles on a clear approach")
	if chart.guide.state==chart.Guidance.READY:
		print("Estimated ",chart.drive_note()," endpoint ",chart.guide.path[-1].distance_to(landing)," m from ramp")
		check(chart.guide.path[-1].distance_to(landing)<12.,"Route reaches Kestrel transfer range")
		check(chart.guide.destination.is_equal_approx(atlas.flat(landing)),"Route and ramp coincide")
	tap(KEY_M)
	await tick(6)
	if atlas._list.size():
		var site_row:Dictionary=atlas._list[atlas.selected]
		check(not atlas._cursor_free and atlas.flat(site_row.position-chart.point).length()<2.,"Route estimate appears on the selected installation")
	capture("apron_road")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	await tick(4)
	check(atlas.tab==4,"Freight layer")
	_check_row("Freight")
	capture("apron_freight")
	pad(JOY_BUTTON_LEFT_SHOULDER)
	pad(JOY_BUTTON_B)
	await tick(4)
	chart.set_marker(game.fabricator.tag(site_id),site.position,site_id)
	tap(KEY_M)
	await tick(5)
	check(not atlas._cursor_free and atlas._list[atlas.selected].id==site_id,"Find a field desk marker despite its short label")
	check(atlas.focus.is_equal_approx(atlas.flat(landing)),"Focus at the ramp instead of the driver")
	capture("desk_marker")
	pad(JOY_BUTTON_A)
	check(chart.waypoint=="" and chart.unit_id==0,"Clear the field desk marker from its Atlas row")


func _run() -> void:
	await boot()
	root_app._start("unlimited")
	await wait_game()
	if not game:
		quit(1)
		return
	await _test_map()
	print("Apron route and marker. Checks ",checks," Errors ",failed)
	await root_app.shutdown(int(failed>0))
