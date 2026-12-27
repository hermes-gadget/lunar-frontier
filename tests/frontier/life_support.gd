extends "res://tests/frontier/quarters.gd"
## Secure a power source for H01 and Inez before a long ice expedition.

func exterior_parts()->bool:
	if not await walk(w.works.sites[home].pos,.55,false):return false
	if not await exit_hearth():return false
	if not await harvest("ore",7):return false
	if not await craft("frame",2) or not await craft("wire",2) or not await craft("plate",1):return false
	if not await walk(surface(Vector3(-12,0,-22)),.7):return false
	# The pressurised shell separates two remaining outcrops. Walk
	# around the outer lock rather than aiming through the cabin wall.
	if not await harvest("silica",1):return false
	if not await walk(surface(Vector3(-12,0,-21)),.7):return false
	if not await walk(surface(Vector3(11,0,-21)),.7):return false
	if not await harvest("silica",2) or not await craft("glass",1):return false
	print("SOLAR KIT ",w.pilot.cargo)
	return true

func power_house()->bool:
	var p:Vector3=w.works.sites[home].pos
	if not await walk(surface(p+Vector3(25,0,17)),.6):return false
	if not await walk(surface(p+Vector3(9,0,17)),.6):return false
	if not await place("battery",surface(p+Vector3(10,0,8)),0,"104-standby"):return false
	var charge_id:=last_id
	if not await wire("power",home,charge_id,"105-shore"):return false
	await tap(KEY_ESCAPE)
	if not await walk(surface(p+Vector3(15,0,11)),.6):return false
	if not await place("solar",surface(p+Vector3(21,0,7))):return false
	var first:=last_id
	if not await place("solar",surface(p+Vector3(17,0,1)),2,"106-facing"):return false
	if not await wire("power",charge_id,first) or not await wire("power",first,last_id):return false
	await tap(KEY_ESCAPE)
	await wait(75)
	if not await inspect_station(charge_id):return false
	await tap(KEY_E)
	if not await pick("forecast"):return false
	await capture("107-balance")
	await close_pages()
	var charge:float=w.hab.state[home].charge
	for i in 5:
		if not await rest("5"):return false
		print("LOAD ",w.hab.demand()," H01 ",w.hab.state[home].charge," kJ bank ",w.net.machines[charge_id].charge," kWh crew ",w.career.stable)
		if w.hab.state[home].charge>charge and w.net.machines[charge_id].charge>.12:break
	if not verify(w.hab.state[home].charge>charge and w.career.stable>=120,"Permanent power on H01"):return false
	return await reload()

func exercise():
	if not await join_campaign():finish();return
	rig()
	if "--kit" not in OS.get_cmdline_user_args() and not await exterior_parts():
		await close_leg(false)
		return
	if "--parts" in OS.get_cmdline_user_args():await close_leg(true)
	else:await close_leg(await power_house())
