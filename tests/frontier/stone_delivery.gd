extends "res://tests/frontier/stone_power.gd"
## Audit packet timing and quantity on a line long enough to leave the
## simulation's local render radius. No depot contents are set by the test.

func first_rock()->bool:
	rig()
	var mine_id:int=w.works.nearest("digger",BASALT_PIT)
	var split:int=w.works.nearest("junction",PIT_SWING)
	var merge:int=w.works.nearest("junction",YARD_SWING)
	var lines:={}
	var length:=0.
	var transmission:=1.
	for link:Dictionary in w.net.links.values():
		if link.kind=="belt" and link.a in [mine_id,split,merge]:
			lines[link.a]=link
			length+=link.length
		if link.kind=="power" and link.b in [mine_id,split,merge]:transmission*=1.-link.loss
	if not verify(lines.size()==3 and not lines[mine_id].packets.is_empty(),"Restore a shipment in motion"):return false
	var sent:float=lines[mine_id].packets[0].sent
	var dest:Dictionary=w.net.machines[store]
	var before:int=dest.stock.get("basalt",0)
	if not await walk(surface(PIT_SWING+Vector3.BACK*7.),1.3):return false
	await face(w.works.sites[split].pos+Vector3.UP)
	await capture("57-transfer")
	if not await walk(surface(YARD_SWING+Vector3.BACK*7.),1.3):return false
	if not await walk(surface(Vector3(140,0,66)),1.1):return false
	if not await walk(surface(Vector3(157,0,58)),.75):return false
	if not await walk(surface(Vector3(154,0,50)),1.):return false
	if not await stroll(-5,-11) or not await pipe_walk(4,-12):return false
	await face(w.works.sites[store].pos+Vector3.UP)
	for i in 5:
		if lines[merge].delivered>0:break
		if not await rest("1"):return false
	if not verify(lines[merge].delivered>0 and not lines[merge].history.is_empty(),"Basalt arrives at the depot"):return false
	var trip:float=lines[merge].history[0]-sent
	print("DELIVERY %.2f m   %.2f s   %.2f%% feed efficiency"%[length,trip,transmission*100.])
	if not verify(absf(trip-length/1.8)<2.,"Finite travel time through both supports"):return false
	for i in 6:
		if dest.stock.get("basalt",0)>=16:break
		if not await rest("1"):return false
	print("DEPOT  ",dest.stock,"    first  ",before,"   received  ",lines[merge].delivered)
	if not verify(dest.stock.get("basalt")==16 and lines[merge].delivered+before==16,"Automatic intake honours the depot limit"):return false
	if not await inspect_station(store):return false
	await capture("58-stone")
	await close_pages()
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await first_rock())
