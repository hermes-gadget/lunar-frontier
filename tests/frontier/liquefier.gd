extends "res://tests/frontier/cold_fit.gd"
## Use the open lane beyond the stacks to fit two typed dewar lines.
const COLD_SITE:=Vector3(31,0,-35)
const REJECTOR:=Vector3(24,0,-35)
const OX_SITE:=Vector3(40,0,-34)
const FUEL_SITE:=Vector3(38,0,-42)

func install_chiller()->bool:
	rig()
	stack_id=w.works.nearest("electrolyser",origin)
	if not await stroll(13,-12) or not await stroll(18,-12) or not await stroll(18,-21):return false
	if not await pipe_walk(30,-21) or not await stroll(32,-28):return false
	if not await place("cold",yard(COLD_SITE),0,"64-chiller"):return false
	var cooler:=last_id
	if not await place("radiator",yard(REJECTOR)):return false
	var shed:=last_id
	if not await wire("power",stack_id,cooler) or not await wire("power",cooler,shed):return false
	await tap(KEY_ESCAPE)
	if not await wire("pipe",stack_id,cooler,"65-gas-in"):return false
	await tap(KEY_ESCAPE)
	if not await stroll(34,-31):return false
	if not await place("tank",yard(OX_SITE)):return false
	var oxidant:=last_id
	if not await place("tank",yard(FUEL_SITE),0,"66-hydrogen"):return false
	var fuel:=last_id
	if not await wire("power",cooler,oxidant) or not await wire("power",oxidant,fuel):return false
	await tap(KEY_ESCAPE)
	for item in ["oxygen_liquid","hydrogen_liquid"]:
		await tap(KEY_T)
		if not await pick("pipe"):return false
		await tap(KEY_Q)
		if not await pick("filter") or not await pick(item):return verify(false,"Choose "+item)
		await close_pages()
		if not verify(w.work.filter==item,"Filter the outlet"):return false
		var tank:int=fuel if item=="hydrogen_liquid" else oxidant
		if not await wire("pipe",cooler,tank,"67-"+item):return false
		await tap(KEY_ESCAPE)
	await wait(90)
	for id in [cooler,oxidant,fuel,shed]:
		if not verify(w.works.power(id),"Power to "+w.works.site_name(id)):return false
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await install_chiller())
