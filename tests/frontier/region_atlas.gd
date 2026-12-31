extends "res://tests/frontier/settler.gd"
## All profiles enter through the landing menu. --start=2 chooses Frost Basin.
func exercise():
	var choice:=0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--start="):choice=clampi(int(arg.get_slice("=",1)),0,4)
	await cold()
	seed(48211)
	if not await fresh(0,choice):finish();return
	w=shell.world
	starting_time=w.elapsed
	var selected:Vector3=w.geo.survey.landings[choice]
	verify(w.works.sites.is_empty(),"No facilities included")
	verify(w.actor.position.distance_to(selected)<12. and w.sector()==w.geo.SPAWNS[choice],"Correct district")
	await look(.13,-.17)
	await capture("ground")
	await tap(KEY_M)
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	var a=w.map
	if not verify(a.visible and a.layer==6 and a.rows.size()==5,"Select Regions"):await close_leg(false,false);return
	for i in 5:
		var row:Dictionary=a.rows[i]
		verify(row.name==w.geo.SPAWNS[i] and row.pos==w.geo.survey.landings[i],"Survey marker "+str(i))
		verify(a.area_map.has_point(a._screen(row.pos)),"Regional fit "+str(i))
		if i<3:await tap(KEY_DOWN)
	await capture("ore-map")
	verify(a.cursor==2,"Keyboard list")
	await pad(JOY_BUTTON_A)
	verify(w.pilot.pin.get("pos")==w.geo.survey.landings[2],"Select Frost Basin without revealing the exact ice location")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await capture("sites")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	verify(a.layer==0 and w.pilot.pin.name=="Frost Basin","Return to Survey with pin")
	await tap(KEY_ESCAPE)
	await close_leg(true)
