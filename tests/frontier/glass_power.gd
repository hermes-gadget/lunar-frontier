extends "res://tests/frontier/glass_trunk.gd"
## Commission the northern line from the depot, following the buried cable.
func glass_current()->bool:
	rig()
	await wait(90)
	var bank:int=w.works.nearest("battery",yard(Vector3(0,0,-8)))
	var pit:int=w.works.nearest("digger",GLASS_PIT)
	var high:int=w.works.nearest("junction",HIGH_RELAY)
	var low:int=w.works.nearest("junction",LOW_RELAY)
	var path:=[yard(Vector3(-4,0,-14)),yard(Vector3(-13,0,-13)),WEST_GATE,NORTH_GATE,LOW_RELAY+SHOULDER]
	if not await span("power",bank,low,path,"88-power"):return false
	if not await span("power",low,high,[HIGH_RELAY+SHOULDER]):return false
	if not await span("power",high,pit,[GLASS_PIT+SHOULDER]):return false
	await wait(60)
	if not verify(w.works.power(pit) and w.net.machines[pit].bus==w.net.machines[home].bus,"Grid reaches silica miner"):return false
	if not await rest("1"):return false
	var sent:=false
	for link:Dictionary in w.net.links.values():
		if link.kind=="belt" and link.a==pit:sent=not link.packets.is_empty()
	if not verify(sent,"Silica leaves the northern pit"):return false
	await face(w.works.sites[pit].pos+Vector3.UP*1.5)
	await capture("89-feeder")
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await glass_current())
