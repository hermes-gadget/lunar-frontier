extends "res://tests/visual/second_haul.gd"
## The vehicle supplies its stored traction power during the long polar
## shadow. Watch for real shortages while the workshop runs unattended.


func into_hearth() -> void:
	await head_to(-6.,-26.)
	if failed:return
	await head_to(17.,-24.)
	if failed:return
	await walk_to(Vector3(17.,.9,-8.))
	check(game.camp.cabin==home,"Arrive in Hearth")
	current()
	forecast()
	capture("watch_start")


func shipment_pass(epoch:int) -> void:
	if not await job_console():return
	if not await on_row("advance"):return
	var first:float=game.yard.time
	while game.shift.remaining>0. and game.yard.time-first<902.:await tick(4)
	print("Wait ",epoch," ",game.shift.reason,"   power lead ",game.pilot.service.flow,"   state ",game.provisions.status())
	current()
	forecast()
	capture("wait_"+str(epoch))
	await dismiss()
	await dismiss()
	await save_session()


func hold_load(id:int) -> void:
	if not game.yard.units[id].enabled:return
	if not await open_remote(id):return
	if not await on_row("switch"):return
	await dismiss()


func dawn() -> void:
	var y=game.yard
	if game.can_reach(lab):await hold_load(lab)
	if failed:return
	tap(KEY_TAB)
	await tick(5)
	tap(KEY_Q)
	await tick(4)
	if not await on_row("sun"):return
	var first:float=y.time
	while game.shift.remaining>0. and y.time-first<902.:
		await tick(12)
		if first+150.<y.time and first+155.>=y.time:capture("eclipse")
	print("Dawn ",game.shift.reason," at ",y.time," state ",game.provisions.status())
	current()
	forecast()
	capture("dawn")
	await dismiss()
	if y.grid.bus_for(shop).solar>3.:
		await align_yard()
		if failed:return
		if not y.units[lab].enabled and await open_remote(lab):
			await on_row("switch")
			await dismiss()
	await save_session()


## A different arrival time can leave a running furnace on the shed list
## long enough to interrupt the wait for dawn. Use the same remote contactor
## check available to the engineer, then resume the forecast wait.
func reset_furnace() -> void:
	var y=game.yard
	var id:int=y.condition.target
	var cycle:float=y.Condition.REMOTE
	var furnace:Dictionary=y.units[id]
	var batch:Dictionary=furnace.batch.duplicate()
	var notice:Dictionary=y.condition.read(furnace)
	print("Furnace ",id," ",notice.status," at ",y.time,"  batch ",batch)
	if notice.status=="warning" or (notice.status=="hold" and notice.seconds>cycle+1.):
		if not await open_remote(id):return
		if y.condition.target==id:
			if not await on_row("maintain"):return
			check(y.condition.read(furnace).status=="test","Remote contactor check started")
			check(batch==furnace.batch,"Furnace keeps the interrupted batch")
			capture("contactor")
		await dismiss()
	if failed:return
	var start:float=y.time
	while y.condition.target==id and y.time-start<cycle+2.:await tick(6)
	check(y.condition.target!=id and not furnace.fault,"Furnace ready to restart")


func ride_out_shade() -> void:
	var y=game.yard
	if game.camp.cabin!=home:await into_hearth()
	if failed:return
	var work:Dictionary=y.jobs.get(shop,{})
	if work.is_empty():return
	if y.grid.bus_for(shop).solar<.2:
		if y.jobs[shop].turns<45:await shipment_pass(0)
		if failed or work.completed:return
		await dawn()
		if failed:return
		var id:int=y.condition.target
		if id and y.units[id].kind=="smelter" and y.grid.bus_for(shop).solar<3.:
			await reset_furnace()
			if failed:return
			await dawn()
		if failed or y.grid.bus_for(shop).solar<3.:return
	for i in range(1,7):
		if work.completed or failed:return
		var t:float=y.time
		await shipment_pass(i)
		if y.time-t<10. and not work.completed:return


func ready_for_tern() -> void:
	await near_bench()
	if failed or not game:return
	if not exchange:await ride_out_shade()


func _run() -> void:
	await ready_for_tern()
	if not failed and not exchange:
		check(game.yard.jobs.get(shop,{}).get("completed",false),"Complete the road order before dispatch")
	print("Powering Tern manufacture. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
