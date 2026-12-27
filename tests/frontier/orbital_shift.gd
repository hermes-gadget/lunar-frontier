extends "res://tests/frontier/cold_overflow.gd"
## The permanent launch complex draws from five working stations while the
## engineer takes a shift at home. Local solar and thermal setbacks still stop time.
func back_to_air()->bool:
	var centre:Vector3=w.works.sites[home].pos
	# The new inclined ice line climbs across the old southern approach.
	if not await walk(yard(Vector3(9,0,-21)),1.25,false) or not await walk(yard(Vector3(8,0,-13)),1.25,false):return false
	if not await stroll(6,-10) or not await stroll(3,-12):return false
	if not await pipe_walk(-2,-10) or not await stroll(-4,-14):return false
	if not await stroll(-14,-13) or not await walk(yard(Vector3(-22,0,-12)),1.):return false
	return await walk(surface(centre+Vector3(27,0,16)),.9) and await enter_home(true)

func out_to_work()->bool:
	var centre:Vector3=w.works.sites[home].pos
	if not await exit_hearth():return false
	if not await walk(surface(centre+Vector3(27,0,16)),.65):return false
	if not await walk(yard(Vector3(-22,0,-12)),.9) or not await stroll(-14,-13):return false
	if not await walk(yard(Vector3(-4,0,-14)),1.25) or not await walk(yard(Vector3(-2,0,-10)),1.25):return false
	return await pipe_walk(3,-12) and await stroll(6,-10)

func return_to_site()->bool:
	rig()
	if not await back_to_air():return false
	if not await work_shift("PORT",26):return false
	if not await out_to_work():return false
	if not await inspect_station(store):return false
	await capture("98-integration")
	await close_pages()
	account("READY")
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await return_to_site())
