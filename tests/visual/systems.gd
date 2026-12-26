extends "res://tests/visual/mirrors.gd"
## Look down at the actual second panel. The marker is an ordinary survey pin.
const Plot:=preload("res://scripts/vehicles/route_display.gd")


func verify() -> void:
	var field=game.chart
	var rig=game.instruments
	var real:=DisplayServer.get_name()!="headless"
	var plot:Plot=rig.console if real else Plot.new()
	if not plot:
		fail("Kestrel route display missing")
		return
	field.clear()
	mouse(0.,(game.pilot.pitch+.66)/root_app.controls.mouse_gain)
	await tick(30)
	if not real:plot.read(field)
	check(not plot._fix.is_finite() and plot.path.is_empty(),"Unmarked relief")
	check(plot.payload==roundi(rover.load_kg) and plot.energy<=44.,"Measured cargo and cell")
	check(plot.contacts>=4,"Ground contact readout")
	check(plot.bearings.count(0)==6-plot.contacts,"Six independent wheel indicators")
	check(absf(plot._nose.dot(plot._right))<.001,"Heading on a slope is orthogonal")
	var root:=plot.project(plot._at+Vector2.UP*50.)-Plot.ORIGIN
	check(absf(root.length()*Plot.METRES_PER_PIXEL-50.)<.01,"Ring radius in metres")
	var north:=Vector2(-plot._right.y,plot._nose.y)
	check(root.normalized().dot(north)>.999,"Compass bears north")
	if real:
		var start:=plot.refreshes
		await tick(60)
		check(absi(plot.refreshes-start-Plot.HZ[plot._zoom])<=1,"Plot obeys quality cadence")
		check(plot._nearby.size()>0 and not plot._clearance._loaded.is_empty(),"Collidable rock layer")
		check(plot._revision==game.yard.revision,"Current foundations")
	check(plot.project(Plot.flat(rover.position)).distance_to(Plot.ORIGIN)<1.,"Rover at origin")
	check(plot.project(plot._at+plot._nose*10.).y<Plot.ORIGIN.y,"Heading up")
	check(plot.project(plot._at+plot._right*10.).x>Plot.ORIGIN.x,"Starboard to right")
	capture("relief")
	field.set_marker("Switchback Pass",game.field.site("Switchback Pass"))
	for i in 240:
		await tick(3)
		if field.guided:break
	await tick(26)
	if not real:plot.read(field)
	print("Plot ",plot.heading," degrees  ",plot.payload," kg  grade ",plot.grade,"   vertices ",plot.path.size(),"  nearby ",plot.obstacle_count)
	check(field.guided and plot.path.size()>2,"Live assisted route")
	check(plot._remaining>50.,"Distance to Switchback")
	capture("guidance")
	if real:check(rig._plot_face.visible and not rig._screen.visible,"Only the plot feeds the panel")
	rear_button(true,true)
	await tick(18)
	var stamp:=plot.refreshes
	await tick(29)
	if real:
		check(not rig._plot_face.visible and rig._screen.visible,"Aft feed covers plot")
		check(plot.refreshes==stamp,"No hidden draws in reverse")
	capture("check_six")
	rear_button(false,true)
	await tick(16)
	if real:check(plot.refreshes>stamp and rig._plot_face.visible,"Reacquire forward course")
	tap(KEY_V)
	await tick(13)
	if real:check(not rig._plot_face.visible and not rig._screen.visible,"No screen in chase camera")
	else:plot.free()


func _run() -> void:
	await camera_test()
	if not failed:await verify()
	print("Traverse panel. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
