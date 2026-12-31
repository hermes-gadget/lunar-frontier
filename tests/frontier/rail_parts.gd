extends "res://tests/frontier/high_wire.gd"
## Recharge after the initial survey and carry the train components out to
## the loading platform. Dispatch debits the construction site, not home.

func change_shift()->bool:
	rig()
	var centre:Vector3=w.works.sites[home].pos
	if not await hike([Vector3(119,0,21),centre+Vector3(27,0,16)]):return false
	if not await enter_home(true):return false
	if not await rest("1"):return false
	if not verify(w.pilot.reserve>1450.,"Refill before a second traverse"):return false
	if not await out_to_work():return false
	if not await stroll(8,-12):return false
	print("DISPATCH  ",w.pilot.cargo,"    ",w.ops.stock(store),"   ",w.ops.stock(storehouse))
	if not await collect_lot(store,{"motor":2,"cable":8,"railstock":15}):return false
	if not await deck_stock({"frame":4}):return false
	if not await pipe_walk(-2,-10) or not await stroll(-4,-14):return false
	if not await stroll(-16,-13) or not await stroll(-27,-22):return false
	if not await stroll(-40,-22):return false
	await tap(KEY_I)
	await capture("134-train-parts")
	await close_pages()
	return await reload()

func deliver()->bool:
	rig()
	if not await hike([Vector3(-172,0,56),Vector3(-636,0,83),TRACTION_MID+Vector3(6,0,3)]):return false
	if not await hike([PASS+Vector3(6,0,-2),Vector3(-1850,0,157),LOADER+Vector3(6,0,-6)]):return false
	var station:int=w.works.nearest("station",LOADER)
	if not verify(w.works.power(station),"Live power at the far end"):return false
	if not await target(station):return false
	await capture("135-platform")
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	# This is a late chapter in tools/frontier.py. A fresh settlement
	# cannot supply the railway. Fail explicitly before looking up sites.
	if not verify(w.works.count("digger")>0 and w.works.count("depot")>0,"Resume grid_return before rail_parts"):
		finish()
		return
	await close_leg(await deliver() if "--deliver" in OS.get_cmdline_user_args() else await change_shift())
