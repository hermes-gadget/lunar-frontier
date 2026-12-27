extends "res://tests/frontier/glass_power.gd"
## Delivery and load limits after travelling out of sight of all three links.
func glass_receipt()->bool:
	rig()
	var pit:int=w.works.nearest("digger",GLASS_PIT)
	var high:int=w.works.nearest("junction",HIGH_RELAY)
	var low:int=w.works.nearest("junction",LOW_RELAY)
	var lines:={}
	var length:=0.
	var efficiency:=1.
	for link:Dictionary in w.net.links.values():
		if link.kind=="belt" and link.a in [pit,high,low]:
			lines[link.a]=link
			length+=link.length
		if link.kind=="power" and link.b in [pit,high,low]:efficiency*=1.-link.loss
	if not verify(lines.size()==3 and not lines[pit].packets.is_empty(),"Restore moving silica"):return false
	var sent:float=lines[pit].packets[0].sent
	var depot:Dictionary=w.net.machines[store]
	var before:int=depot.stock.get("silica",0)
	var oldest:float=lines[low].delivered
	if not await walk(surface(HIGH_RELAY+SHOULDER),1.25):return false
	await face(w.works.sites[high].pos+Vector3.UP)
	await capture("90-corner")
	for p:Vector3 in [LOW_RELAY+SHOULDER,NORTH_GATE,WEST_GATE,yard(Vector3(-13,0,-13))]:
		if not await walk(surface(p),1.25):return false
	if not await walk(yard(Vector3(-4,0,-14)),1.25) or not await walk(yard(Vector3(-2,0,-10)),1.25):return false
	if not await pipe_walk(3,-12) or not await stroll(6,-10):return false
	await face(w.works.sites[store].pos+Vector3.UP)
	for i in 6:
		if lines[low].delivered>0:break
		if not await rest("1"):return false
	if not verify(lines[low].delivered>0 and not lines[low].history.is_empty(),"First arrival at the yard"):return false
	var trip:float=lines[low].history[0]-sent
	print("GLASS %.2f m   %.2f s   %.2f%% feed efficiency"%[length,trip,efficiency*100.])
	if not verify(absf(trip-length/1.8)<2.,"Three real conveyor spans"):return false
	for i in 6:
		if depot.stock.get("silica",0)>=12:break
		if not await rest("1"):return false
	print("DELIVERY ",depot.stock,"   ",lines[low].delivered," total")
	if not verify(depot.stock.get("silica")==12 and lines[low].delivered+before-oldest==12,"Stop at the yard intake limit"):return false
	if not await inspect_station(store):return false
	await capture("91-delivery")
	await close_pages()
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await glass_receipt())
