extends "res://tests/frontier/integration_hall.gd"
## Finish the service loop on the same grid that powers the yard. Keep a
## clear path between the tank farm and the Apron for the final walk-around.
func apron()->bool:
	rig()
	var hall_id:int=w.works.nearest("assembly_hall",yard(BAY))
	if not await bring("telemetry") or not await bring("pad"):return false
	if not await behind_depot():return false
	if not await stroll(5,-40) or not await stroll(5,-54):return false
	if not await place("telemetry",yard(DISH),0,"101-gallery"):return false
	var control:=last_id
	if not await wire("power",hall_id,control):return false
	await tap(KEY_ESCAPE)
	if not await stroll(19,-54) or not await stroll(19,-60):return false
	if not await place("pad",yard(APRON),0,"102-apron"):return false
	var pad_id:=last_id
	if not await wire("power",control,pad_id,"103-range"):return false
	await tap(KEY_ESCAPE)
	if not await rest("1"):return false
	for id in [hall_id,control,pad_id]:
		var cell:Dictionary=w.net.machines[id]
		print("STATION ",id," ",cell.kind,"   ",cell.status," active ",w.works.power(id))
	print("PORT ",w.port._block(pad_id),"    ",w.career.name_for(),"    store ",w.ops.stock(store))
	if not verify(w.port._block(pad_id)=="","Commissioned spaceport and local ground support"):return false
	if not await inspect_station(pad_id):return false
	await capture("104-checklist")
	await close_pages()
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await apron())
