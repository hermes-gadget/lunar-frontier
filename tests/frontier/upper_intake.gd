extends "res://tests/frontier/tanker_tooling.gd"
## The press can make more plate than the ground depot can accept before
## the assembler starts drawing. Recommission the old deck lift and use
## two downhill feeds to return parts directly to the machines.
func storage()->bool:
	rig()
	if not await apron_to_store():return false
	if not await cargo(store,"ore",1) or not await craft("plate",1):return false
	if not await stroll(3,-12) or not await pipe_walk(3,-7) or not await stroll(4,-4):return false
	var raise_id:=0
	for link in w.net.links.values():
		if link.a==press_id and link.b==storehouse and link.kind=="lift":raise_id=link.id
	if not verify(raise_id>0 and not w.net.links[raise_id].enabled,"Original lift still available"):return false
	if not await toggle_line(press_id,raise_id):return false
	if not await stroll(5,5) or not await stroll(15,7):return false
	if not await wire("belt",storehouse,press_id,"105-return"):return false
	# The mill is out of sight from the mezzanine. Carry the live
	# projection around the southern side of the press.
	if not await target(storehouse):return false
	await tap(KEY_E)
	if not verify(w.work.start==storehouse,"Dispatch from upper deck"):return false
	if not await stroll(5,5) or not await stroll(4,-4):return false
	if not await stroll(3,-7) or not await pipe_walk(3,-12):return false
	if not verify(w.work.start==storehouse,"Crouch beneath pipes without cancelling a live feed"):return false
	if not await stroll(10,-11) or not await stroll(18,-12):return false
	if not await target(mill):return false
	await capture("105-bypass")
	if not verify(w.work.problem=="","Return feed to integration cell "+w.work.problem):return false
	var n:int=w.net.links.size()
	await tap(KEY_E)
	if not verify(w.net.links.size()==n+1,"Installed mill feed"):return false
	await tap(KEY_ESCAPE)
	if not await stroll(18,-21) or not await walk(yard(Vector3(9,0,-21)),1.25,false):return false
	if not await walk(yard(Vector3(8,0,-13)),1.25,false) or not await stroll(6,-10):return false
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await storage())
