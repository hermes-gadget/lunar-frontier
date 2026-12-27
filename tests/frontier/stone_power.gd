extends "res://tests/frontier/stone_belt.gd"
## Return beside the belt and commission the three spans under load.

func supply_pit()->bool:
	rig()
	var pit:int=w.works.nearest("digger",BASALT_PIT)
	var split:int=w.works.nearest("junction",PIT_SWING)
	var merge:int=w.works.nearest("junction",YARD_SWING)
	if not await span("power",store,merge,[Vector3(154,0,50),Vector3(140,0,66),YARD_SWING+Vector3.BACK*7.],"55-drop"):return false
	if not await span("power",merge,split,[PIT_SWING+Vector3.BACK*7.]):return false
	if not await span("power",split,pit,[BASALT_PIT+Vector3(6,0,5)]):return false
	await wait(60)
	var m:Dictionary=w.net.machines[pit]
	print("LINE  ",m.kw," kW  ",m.recipe,"   ",m.status,"   ",w.net.machines[store].stock,"  ",w.pilot.reserve)
	if not verify(w.works.power(pit) and m.bus==w.net.machines[home].bus,"Deliver reactor power to the quarry"):return false
	if not await rest("1"):return false
	var span_id:int=0
	for link:Dictionary in w.net.links.values():
		if link.kind=="belt" and link.a==pit:span_id=link.id
	var line:Dictionary=w.net.links[span_id]
	print("PIT  ",m.stock,"   ",m.status,"   ",line.status,"   ",line.packets.size())
	if not verify(not line.packets.is_empty(),"Automatic basalt in transit"):return false
	await face(w.works.sites[pit].pos+Vector3.UP*1.5)
	await capture("56-production")
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await supply_pit())
