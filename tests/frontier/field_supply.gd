extends "res://tests/frontier/packing.gd"
## Both routes have exhausted local basalt samples. Use the cutter at
## permanent seams, taking a little more than one gallery expedition needs.
func cut_seam(key_name:String,amount:int)->bool:
	var seam:Dictionary=await survey(key_name,true)
	if seam.is_empty():return false
	print("SEAM ",seam,"  kit ",w.pilot.cargo)
	if not verify(seam.tier==0 and seam.amount<0,"Permanent surface seam"):return false
	if not await walk(seam.pos,2.95):return false
	await face(seam.pos+Vector3.UP*.42)
	await wait(8)
	if not verify(w._resource.get("id")==seam.id,"Reach the "+key_name+" outcrop"):return false
	await capture("07-"+key_name)
	var goal:int=w.pilot.cargo.get(key_name,0)+amount
	key(KEY_E,true)
	for i in range(amount*52):
		await wait(5)
		if w.pilot.cargo.get(key_name,0)>=goal:break
	key(KEY_E,false)
	await wait(7)
	print("SEAM LOAD ",w.pilot.cargo," air ",w.pilot.reserve)
	return verify(w.pilot.cargo.get(key_name,0)==goal and seam.amount<0,"Extract "+str(amount)+" × "+key_name+" by hand")

func cross_wing()->bool:
	var hearth:Vector3=w.works.sites[home].pos
	for space in ["lab","mess"]:
		if space not in w.career.rooms:continue
		var room:Dictionary=w.works.sites[w.career.rooms[space]]
		if not await walk(room.pos,.62,false):return false
	if not await walk(hearth,.7,false):return false
	return await exit_hearth()

func fetch()->bool:
	rig()
	if not verify(w.works.target_items(w.pilot.checklist)==GALLERY,"Restore the gallery shopping list"):return false
	if not await cross_wing():return false
	if not await walk(surface(Vector3(-23,0,-22)),.85):return false
	if not await cut_seam("silica",9):return false
	if "--silica" in OS.get_cmdline_user_args():return true
	return await basalt_run()

func basalt_run()->bool:
	if not await cut_seam("basalt",6):return false
	if not await walk(surface(Vector3(103,0,134)),.75):return false
	if not await walk(surface(Vector3(129,0,51)),.9):return false
	return true

func exercise()->void:
	if not await join_campaign():finish();return
	if "--basalt" in OS.get_cmdline_user_args():await close_leg(await basalt_run())
	else:await close_leg(await fetch())
