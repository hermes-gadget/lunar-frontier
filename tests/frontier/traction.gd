extends "res://tests/frontier/lineman.gd"
## Follow the pass to survey the western grade. Place the midpoint relay
## and block post on the outward walk, then string the feeds on return.

func corner(pos:Vector3)->Vector3:
	return w.geo.ground(Vector2(pos.x,pos.z))

func hike(route:Array)->bool:
	for point:Vector3 in route:
		if not await walk(corner(point),1.15):return false
		print("WALK  ",w.actor.position,"  ",w.pilot.reserve," s   ",w.elapsed)
	return true

func high_point()->bool:
	rig()
	if not await hike([Vector3(-172,0,56),Vector3(-636,0,83),TRACTION_MID+Vector3(6,0,3)]):return false
	if not await place("pylon",corner(TRACTION_MID),0,"127-traction"):return false
	var mid:int=last_id
	if not await hike([PASS+Vector3(6,0,-2)]):return false
	if not await place("signal",corner(PASS),0,"128-approach"):return false
	if not verify(w.works.sites[last_id].pos.distance_to(corner(PASS))<1.1,"Western pass signal"):return false
	print("APPROACH ",w.works.sites[mid].pos,"  ",w.works.sites[last_id].pos)
	return await reload()

func west_end()->bool:
	rig()
	if not await hike([Vector3(-1850,0,157),TRACTION_END+Vector3(6,0,3)]):return false
	if not await place("pylon",corner(TRACTION_END)):return false
	var end_id:=last_id
	if not await hike([LOADER+Vector3(6,0,-7)]):return false
	if not await place("station",corner(LOADER),1,"129-titanium"):return false
	if not await span("power",last_id,end_id,[],"130-platform",5.):return false
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await west_end() if "--west" in OS.get_cmdline_user_args() else await high_point())
