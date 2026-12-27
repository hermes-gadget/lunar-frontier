extends "res://tests/frontier/breakaway.gd"
## Inspect the driver's field of view at a real assisted stop using the
## first steering inputs from the independent overland run.

func approach()->bool:
	var r=w.freight.rover
	await wait(18)
	if not await inspect_station(w.freight.vehicle) or not await pick("board"):return false
	await wait(49)
	if not w.freight.chase:await tap(KEY_V)
	if not verify(w.freight.chase,"Outside view"):return false
	await capture("01-departure")
	await play(PULL_OUT[0])
	if not verify(r.obstacle_stop and w.freight._road_view>.92,"Look over the load at the stopped front axle"):return false
	var high:float=w.camera.position.y-r.position.y
	await capture("02-overhead")
	await tap(KEY_V)
	await wait(55)
	if not verify(w.camera.position.distance_to(r.eye_transform().origin)<.17,"Seat clearance"):return false
	await capture("03-cockpit")
	key(KEY_W,false)
	key(KEY_S,true)
	await wait(235)
	await tap(KEY_V)
	await wait(190)
	key(KEY_S,false)
	await capture("04-reverse")
	print("VIEW ",high," m at obstacle   ",w.camera.position.y-r.position.y," m normal")
	return verify(not r.obstacle_stop and high>w.camera.position.y-r.position.y+2.,"Return to the normal tracking height while reversing")

func exercise():
	await cold()
	await tap(KEY_ENTER)
	if await settle():
		w=shell.world
		verify(await approach(),"Obstacle view from an ordinary rover")
	finish()
