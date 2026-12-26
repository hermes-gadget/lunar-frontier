extends "res://tests/visual/workshop.gd"
## Controlled light study at the unbuilt terrace. Only the starting location
## and Sun position are fixtures. Deploy both units with the normal controls.


func observe_dish() -> void:
	var y=game.yard
	var dish:=await build("iris",1370.,850.,"proposal")
	if not dish:return
	var u:Dictionary=y.units[dish]
	var at:Vector3=u.position
	print("Iris location ",at,"  azimuth ",u.yaw,"   ",y.time)
	await face(at+Vector3.UP*4.8)
	await tick(285)
	capture("raising")
	await tick(356)
	await face(at+Vector3.UP*5.5)
	capture("pointing")
	check(u.aperture>0. and u.hot_kwh>0. and u.powered,"Produce power from tracked light")
	if failed:return
	var rig=game.camp.rigs[dish]
	check((rig.basis*rig._axis).dot(y.Power.sun(y.time))>.9999,"Aim at the moving Sun")
	check(is_zero_approx(y.grid.bus_for(dish).solar),"No fixed panels")
	check(game.shift.sunrise_site()==0,"No sunrise wait in full light")
	var close:=at+Vector3(.55,0.,-7.2).rotated(Vector3.UP,u.yaw)
	await head_to(close.x,close.z)
	if failed:return
	check(y.Catalog.panel(u).distance_to(rig.socket("OperatorPanel"))<.002,"Approach the physical gauge")
	await face(y.Catalog.panel(u))
	capture("panel")
	check(game.target==dish,"Pick the heat engine by the service gauge")
	if failed:return
	pad(JOY_BUTTON_X)
	await tick(5)
	if not await on_row("heat",false):return
	capture("lights")
	pad(JOY_BUTTON_A)
	await tick(8)
	check(u.heat_first,"Divert to the core with controller")
	capture("priority")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	await tick(6)
	capture("bus")
	await dismiss()
	if failed:return
	var relay:=await build("mast",1381.,845.,"signal")
	if not relay:return
	await tick(290)
	if y.units[relay].bus!=u.bus:
		if not await link(dish,relay,"cable","wire"):return
	await face(at+Vector3.UP*4.8)
	var bus:Dictionary=y.grid.bus_for(dish)
	check(bus.dynamic>0. and u.hot_kwh>.01,"Supply a relay and save heat")
	print("Light ",u.aperture,"  ",bus.dynamic," kW   ",u.hot_kwh," kWh saved")
	if failed:return
	# Select a long fully shaded arc with light returning within 15 minutes.
	# Do not change the core temperature, storage or deployment.
	var night:=-1.
	for i in range(2100,0,-30):
		if y.grid.dish_at(at,i,dish).kw==0. and y.grid.dish_at(at,i+60.,dish).kw==0.:
			night=i
			break
	check(night>=0.,"A shaded interval")
	if failed:return
	y.time=night
	y.grid.refresh_panels(y.time,true)
	await tick(20)
	check(bus.bridge>.01 and bus.dynamic==0. and y.units[relay].powered,"Run from heat")
	check(game.shift.sunrise_site()==dish,"A hot core cannot cancel the sunrise wait")
	capture("dark")
	if failed:return
	if not await inspect_near(dish):return
	capture("recovery")
	await dismiss()
	tap(KEY_TAB)
	await tick(5)
	tap(KEY_Q)
	await tick(3)
	if not await on_row("sun"):return
	await tick(2)
	check(game.shift.until_sun==dish,"Select the dish in the shift panel")
	capture("waiting")
	for step in 720:
		if game.shift.remaining<=0.:break
		await tick(4)
	print("Resume ",y.time,"  ",game.shift.reason,"  after ",y.time-night)
	check(game.shift.reason.contains("back in sunlight") and y.units[relay].powered,"Finish in steady light without losing the relay")
	check(y.time>night+60. and y.time<night+899. and u.aperture>0. and game.shift.remaining<=0.,"Wait for new light")
	await dismiss()
	await face(at+Vector3.UP*5.2)
	capture("sunrise")


func _run() -> void:
	await boot()
	root_app._start("unlimited")
	await wait_game()
	if not game:
		quit(1)
		return
	game.actor.warp(game.field.ground(Vector2(1366.,833.))+Vector3.UP*.08)
	await tick(90)
	await observe_dish()
	print("C16 in the field. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
