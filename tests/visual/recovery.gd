extends "res://tests/visual/work_order.gd"
## The rising loads and the ridge shadow should cause a real power cut.
## Restore it with the parked rover, interruptible time and additional arrays.
const Grid:=preload("res://scripts/sim/grid.gd")
var eastern:=0
var west:=0
var reserve:=0


func forecast() -> void:
	var grid=game.yard.grid
	var bus:Dictionary=grid.bus_for(shop)
	var samples:Array=grid.forecast(bus,game.yard.time,12,60.)
	var out:=[]
	for s in samples:out.append(snappedf(s.sun,.1))
	print("Forecast  ",out)
	for u:Dictionary in bus.arrays:print("Panel %d %.1f kW   %s"%[u.id,u.sun_kw,u.light_note])


func resume_job() -> void:
	await need_row()
	if not game or failed:return
	if not game.yard.jobs.has(shop):await start_job()


func restore_supply() -> void:
	current()
	forecast()
	if not await open_remote(shop):return
	tap(KEY_E)
	tap(KEY_E)
	await tick(4)
	capture("first_shadow")
	if not await on_row("rover:1"):return
	await tick(42)
	check(game.pilot.service.station==shop and game.pilot.service.flow>0.,"Power from parked rover")
	capture("drive_reserve")
	await dismiss()
	for id:int in [miner,foundry[1]]:
		if not await open_remote(id):return
		if not await on_row("switch"):return
		await dismiss()
	if failed:return
	await skip(180)
	current()
	forecast()
	await save_session()


func _run() -> void:
	await resume_job()
	if not failed:await wait_for_sun()
	print("Shadow recovery. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))


func wait_for_sun() -> void:
	if game.yard.units[miner].enabled or game.yard.units[foundry[1]].enabled:
		await restore_supply()
	if failed:return
	for id:int in [foundry[2],foundry[3]]:
		if not await open_remote(id):return
		if not await on_row("switch"):return
		await dismiss()
	var budget:=0
	while game.yard.time<2011. and budget<8:
		var left:float=2011.-game.yard.time
		await skip(600 if left>600. else (180 if left>140. else 60))
		current()
		budget+=1
		if failed:return
	forecast()
	await align(array_a)
	await align(array_b)
	if failed:return
	for id:int in [foundry[1],foundry[2],foundry[3],miner]:
		if not await open_remote(id):return
		if not await on_row("switch"):return
		await dismiss()
	current()
	forecast()
	await save_session()
