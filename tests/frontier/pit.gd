extends "res://tests/frontier/quarry.gd"
## Lay out and build the pylons before walking the belt back to the workshop.

func mine_bench()->bool:
	rig()
	if not await pipe_walk(-5,-11) or not await stroll(-12,-10):return false
	var strike:Dictionary=await survey("basalt",true)
	if strike.is_empty() or not verify(strike.pos.distance_to(BASALT_PIT)<3.,"Nearest basalt outcrop"):return false
	await capture("50-basalt")
	if not await walk(surface(Vector3(140,0,56)),1.):return false
	for bend in [YARD_SWING,PIT_SWING]:
		if not await walk(surface(bend+Vector3(2,0,6)),.9):return false
		if not await place("junction",surface(bend),0,"51-span" if bend==YARD_SWING else ""):return false
		if not verify(w.works.sites[last_id].pos.distance_to(surface(bend))<1.1,"Support at surveyed turn"):return false
	if not await walk(surface(strike.pos+Vector3(5,0,5)),.7):return false
	if not await place("digger",strike.pos,0,"52-basalt-pit"):return false
	if not verify(w.net.machines[last_id].ore=="basalt","Basalt miner on the correct seam"):return false
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await mine_bench())
