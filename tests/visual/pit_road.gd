extends "res://tests/visual/recorder.gd"
## Walk back to the pit after reading Plover. Check its yield during the
## absence and fetch another eight parcels of titanium ore for the new works.


func retake() -> void:
	var y=game.yard
	if game.actor.position.z<1675.:
		if not game.lamp.visible:
			tap(KEY_F)
			await tick(4)
		await leg(Vector2(-1865.06,1648.41))
		await leg(Vector2(-1819.01,1674.87))
	if failed:return
	if game.actor.position.z<1720.:await leg(Vector2(-1846.,1726.))
	if failed:return
	pit=y.closest("digger",rover.position,23.)
	if not pit:
		fail("No mine at Far Spur")
		return
	var u:Dictionary=y.units[pit]
	print("At pit ",game.actor.position,"  ",u.stock," charge ",game.pilot.charge,"  truck direction ",-rover.basis.z)
	check(u.stock.get("ilmenite",0)>=8,"Working stock after the earlier run")
	if failed:return
	await save_session()
	if not await inspect_near(pit):return
	await truck_mode()
	if not await on_row("take:ilmenite"):return
	await tick(47)
	check(rover.load_kg==1008. and y.truck.ilmenite==8,"Full weight back to Harbor")
	if failed:return
	await dismiss()
	await face(rover.position+Vector3.UP*1.7)
	capture("weight_reading")
	await save_session()


func on_course() -> void:
	if not game.pilot.driving:await board()
	if failed:return
	var from:=Vector2(rover.position.x,rover.position.z)
	var turn:=PackedVector2Array([from,Vector2(-1848,1735),Vector2(-1849,1741),
		Vector2(-1855,1744),Vector2(-1863,1741),Vector2(-1868,1734),
		Vector2(-1868,1726),Vector2(-1864,1716),Vector2(-1856,1706)])
	if not await drive(turn,"departure",80):return
	await save_session()


func pit_road() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await second_crossing()
	if not game or failed:return
	if not game.yard.archives.ready("crawler"):
		await approach()
		if not failed:await return_sample()
		if failed:return
	var y=game.yard
	check(y.archives.ready("crawler") and y.field_spares()>0,"Plover and a Helios spare retained")
	if failed:return
	if y.truck.is_empty():await retake()
	if failed or "--weight" in OS.get_cmdline_user_args():return
	if rover.position.z>1722.:await on_course()
	if failed or "--exit" in OS.get_cmdline_user_args():return
	if rover.position.length()>200.:await across()
	if not failed and not y.truck.is_empty() and y.Line.room(y.units[shop],"ilmenite")>=y.truck.ilmenite:
		await leave_freight("ilmenite")


func _run() -> void:
	await pit_road()
	print("Far Spur to Landing Bench. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
