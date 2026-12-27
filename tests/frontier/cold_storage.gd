extends "res://tests/frontier/cold_start.gd"
## The first oxygen parcel was already in storage before the hydrogen
## cycle. Let both batches complete, then inspect the physical reservoirs.
func fill_dewars()->bool:
	rig()
	var plant:int=w.works.nearest("cold",origin)
	var oxidant:int=w.works.nearest("tank",origin+OX_SITE)
	var fuel:int=w.works.nearest("tank",origin+FUEL_SITE)
	var a:Dictionary=w.net.machines[oxidant]
	var b:Dictionary=w.net.machines[fuel]
	if not verify(oxidant!=fuel and w.net.cold_reading(w.net.machines[plant]).seconds>=60.,"Qualification and both tanks survived reload"):return false
	for i in 12:
		if a.stock.get("oxygen_liquid",0)>=8 and b.stock.get("hydrogen_liquid",0)>=8 and w.net.machines[plant].jobs.is_empty():break
		if not await rest("5" if i<3 else "1"):return false
		cryo_state(plant)
	if not verify(a.stock.size()==1 and a.stock.get("oxygen_liquid",0)>=8,"Oxygen reservoir filled"):return false
	if not verify(b.stock.size()==1 and b.stock.get("hydrogen_liquid",0)>=8,"Fuel held separately"):return false
	if not await pipe_walk(30,-21) or not await stroll(32,-28) or not await stroll(34,-31):return false
	if not await inspect_station(oxidant):return false
	await capture("71-oxygen")
	await close_pages()
	if not await pipe_walk(35,-37) or not await inspect_station(fuel):return false
	await capture("72-fuel")
	await close_pages()
	print("GATEWAY  ",w.career.outstanding(),"    ",w.net.produced.get("oxygen_liquid",0)," LOX   ",w.net.produced.get("hydrogen_liquid",0)," LH2")
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await fill_dewars())
