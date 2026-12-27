extends "res://tests/frontier/switchyard.gd"
## Pick up the westerly station and power poles in one trip. The press has
## sent half the order to its old upper store, at the top of the stairs.
const TRACTION_MID:=Vector3(-1175,0,115)
const TRACTION_END:=Vector3(-2474,0,172)

func deck_stock(kit:Dictionary)->bool:
	if not await stroll(3,-12) or not await pipe_walk(3,-7) or not await stroll(4,-4):return false
	if not await stroll(5,5) or not await stroll(15,7):return false
	if not await stroll(15,17) or not await stroll(23,17):return false
	var ceiling:Vector3=w.works.sites[storehouse].pos
	if not await walk(ceiling+Vector3.BACK*3.5,.37,false):return false
	if not await collect_lot(storehouse,kit):return false
	await capture("126-store")
	if not await stroll(23,17) or not await stroll(15,17):return false
	if not await stroll(15,7) or not await stroll(5,5):return false
	if not await stroll(4,-4) or not await stroll(3,-7):return false
	return await pipe_walk(3,-12)

func batch()->bool:
	rig()
	if not await collect_lot(store,{"wire":25,"plate":1,"cable":2,"railstock":1,"frame":2}):return false
	if not await deck_stock({"wire":31,"frame":4}):return false
	if not await pipe_walk(-2,-10) or not await stroll(-4,-14):return false
	if not await stroll(-16,-13) or not await stroll(-27,-22):return false
	if not await stroll(-40,-22):return false
	if not verify(w.pilot.mass(w.pilot.cargo)<=135.,"Stay within EVA mass limit"):return false
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await batch())
