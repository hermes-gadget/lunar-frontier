extends "res://tests/frontier/west_load.gd"
## Bring the cargo home along the marked western pass. The battery,
## cargo, heading and position must survive both cold stops.

func return_road()->bool:
	var r=w.freight.rover
	if not verify(w.freight.driving and r.load_kg==398.,"398 kg on the return deck"):return false
	var lanes:=ROAD_WEST.duplicate()
	lanes.reverse()
	# With almost 400 kg on deck take a wider line down the rock face.
	var bend:=lanes.find(Vector2(-240,52))
	lanes.insert(bend,Vector2(-380,97))
	lanes.insert(bend+1,Vector2(-330,55))
	var args:=OS.get_cmdline_user_args()
	if r.position.x<-2460:
		if not await run_to(-2486,209,3.55,false,4.):return false
		if not await run_to(-2467,211,4.,false,4.):return false
	for dest:Vector2 in lanes:
		if r.position.x>dest.x-5.:continue
		var halt:bool=dest.x==126 or (dest.x==-630 and "--bench" in args) or (dest.x==-1620 and "--ridge" in args)
		var pace:=4.6 if dest.x in [-380,-330] else 7.9 if dest.x<0 else 5.5
		if not await run_to(dest.x,dest.y,pace,halt,4.):
			print("LOAD  ",r.position,"  ",r.rotation_degrees,"   ",r.obstacle_stop,"  ",w.visor.road_warning)
			return false
		if dest.x in [-2210,-1210,-240]:await capture("cargo-"+str(-int(dest.x)))
		if halt:
			release()
			await wait(65)
			print("ON THE ROAD ",r.position,"   ",r.speed_mps," m/s    ",w.freight.energy," charge    travel ",_drive_distance)
			if not verify(r.load_kg==398. and w.freight.cargo.get("ilmenite")==24,"Preserve the alloy shipment"):return false
			return await reload()
	return verify(false,"Return all the way to the bench")

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await return_road())
