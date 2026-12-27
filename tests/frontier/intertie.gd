extends "res://tests/frontier/industrial_grid.gd"
## Give the settlement a permanent second supply before chilling gas.
## Keep the individual feeds in place for the next shadow.

func run_cable()->bool:
	rig()
	var centre:Vector3=w.works.sites[home].pos
	var reserve:int=w.works.nearest("battery",centre)
	if not verify(w.net.machines[home].bus!=w.net.machines[mill].bus,"Separate house and factory supplies"):return false
	if not await stroll(30,-21) or not await pipe_walk(18,-21):return false
	if not await cargo(store,"ore",2) or not await craft("wire",2):return false
	if not await stroll(18,-12) or not await stroll(3,-12):return false
	if not await pipe_walk(-5,-11):return false
	await tap(KEY_T)
	if not await pick("power") or not await target(furnace):return false
	await tap(KEY_E)
	if not verify(w.work.start==furnace,"Connect to the yard"):return false
	if not await stroll(-8,-10) or not await walk(yard(Vector3(-22,0,-12)),1.):return false
	if not await walk(surface(centre+Vector3(27,0,16)),1.):return false
	if not await walk(surface(centre+Vector3(9,0,17)),.7):return false
	if not await target(reserve):return false
	await capture("47-intertie")
	print("CABLE ",w.work.problem,"  ",w.pilot.cargo)
	if not verify(w.work.problem=="","Long feeder to the house"):return false
	await tap(KEY_E)
	await tap(KEY_ESCAPE)
	await wait(90)
	var reactor:int=w.works.nearest("fission",origin)
	var b:int=w.net.machines[home].bus
	if not verify(w.net.machines[reactor].bus==b and w.works.power(home),"House receives reactor output"):return false
	for i in 8:
		var net:Dictionary=w.net.grid.networks[b]
		print("H01 ",w.hab.state[home].charge," kJ   ",w.net.machines[reserve].charge," kWh   ",net.generation,"   ",net.shed,"   crew ",w.career.stable)
		if w.career.stable>=300. and w.works.power(home):break
		if not await rest("5"):return false
	if not verify(w.career.stable>=300. and w.net.machines[reserve].charge>.001,"Sustain crew while charging the local reserve"):return false
	if not await walk(surface(centre+Vector3(10,0,13)),.6,false):return false
	if not await inspect_station(reserve):return false
	await tap(KEY_E)
	if not await pick("forecast"):return false
	await capture("48-secure")
	await close_pages()
	if not await enter_home(true):return false
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await run_cable())
