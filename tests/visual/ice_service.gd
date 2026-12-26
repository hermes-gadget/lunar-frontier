extends "res://tests/visual/signing.gd"
## Verify a kilometre-scale loaded run using the live service panel,
## including real power at both ends and a halt at the unloading event.


func service_watch() -> void:
	var y=game.yard
	var t:Dictionary=y.fleet.lines.values()[0]
	if t.journeys>0:return
	if not t.road.ok:
		fail("On reload "+t.road.message)
		return
	print("Service ",t.id,"  ",t.status,"  ",t.road.distance," m   ",t.road.seconds," s   drive ",t.energy)
	tap(KEY_TAB)
	await tick(4)
	if not await on_row("dispatch:"+str(exchange)):return
	if not await on_row("wait"):return
	var start:float=y.time
	var steps:={}
	while game.shift.remaining>0. and y.time-start<902.:
		await tick(3)
		var label:String=("home_" if t.reverse else "out_")+t.stage
		if steps.has(label):continue
		print(label," ",t.status," ice ",t.cargo," at ",y.time,"  ",y.fleet.pose(t).origin)
		if t.stage=="transfer" or label=="home_moving":capture(label)
		steps[label]=true
	print("After delivery ",t.status,"   clock ",game.shift.reason,"   charge ",t.energy,"  ",y.units[exchange].stock)
	current()
	forecast()
	capture("bay_receipt")
	await dismiss()
	await dismiss()
	if failed:return
	check(t.journeys==1 and y.units[exchange].stock.get("ice",0)==9 and game.orders.consignments==1,"Nine paid ice pallets delivered on a real road")
	await focus(exchange)
	capture("iced_in")
	await save_session()


func receive_ice() -> void:
	await launch_freight()
	if failed or not game:return
	await service_watch()


func _run() -> void:
	await receive_ice()
	print("First autonomous expedition to Cold Cut. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
