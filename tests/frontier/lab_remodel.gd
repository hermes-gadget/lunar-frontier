extends "res://tests/frontier/discovery.gd"
## Remodel the active lab before analysing the field instrument.

func return_with_finds()->bool:
	if not verify(w.ops.fragments.values().has("instrument") and w.ops.fragments.values().has("inclusion"),"Finds in the pack"):return false
	if not await walk(surface(Vector3(-174,0,160)),1.):return false
	if not await walk(surface(Vector3(-24,0,-17)),.85):return false
	if not await enter_home():return false
	var lab:int=w.works.nearest("lab",w.actor.position)
	room_id=w.career.rooms.lab
	var room:Vector3=w.works.sites[room_id].pos
	if not await walk(room+Vector3.BACK*1.65,.33,false):return false
	if not verify(w.career.room_here(w,"lab") and w.career.staff_ok,"Rejoin the lab"):return false
	await face(w.works.sites[lab].pos+Vector3.UP*.85)
	await capture("03-before")
	return await reload()

func remodel()->bool:
	var lab:int=w.works.nearest("lab",w.actor.position)
	room_id=w.career.rooms.lab
	var room:Vector3=w.works.sites[room_id].pos
	if not verify(w.works.can_remove(room_id).contains("occupants"),"Dismantle cannot remove an occupied module"):return false
	print("OCCUPIED ",w.occupants(),"   ",w.works.can_remove(lab))
	var pack:Dictionary=w.pilot.cargo.duplicate()
	if not await inspect_station(lab):return false
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not await pick("remove"):return false
	await tap(KEY_ENTER)
	await wait(95)
	print("WORK ",w.book.message,"  ",w.pilot.cargo,"  ",w.career.rooms)
	if not verify(not w.career.rooms.has("lab") and w.career.crew==2 and w.actor.comfortable,"Temporarily offline, crew safe at home"):return false
	if not await project("lab",room+Vector3(-2.65,0,-.5),1):return false
	if not verify(w.work.problem.contains("collar"),"Keep the connecting pressure collar clear"):return false
	await tap(KEY_ESCAPE)
	if not await project("lab",room+Vector3(-2.25,0,-1.75),1):return false
	var occupied:bool=w.work.problem==w.works.CREW_CLEARANCE
	var original:Array=w.crew.positions()
	if occupied:await capture("04-clearance")
	for i in 80:
		if not w.work.problem.contains("crew"):break
		await wait(18)
	if occupied and not verify(w.crew.positions()!=original,"Crew walked clear before any part was placed"):return false
	if not verify(w.pilot.cargo.get("processor",0)==1,"Preview has not spent the recovered processor"):return false
	if not await commit_projection("lab","04-rebuild"):return false
	await wait(165)
	print("STAFF ",w.occupants(),"   ",w.career.rooms," ",w.career.housing.blocked)
	if not verify(w.pilot.cargo==pack and w.career.rooms.get("lab")==room_id and w.career.staff_ok and w.crew.staff.size()==2,"Accessible bench after rotating and moving it"):return false
	await face(room+Vector3(0,.95,-2.3))
	await capture("05-workspace")
	if not await reload():return false
	if not verify(w.crew.staff.size()==2 and w.career.room_here(w,"lab"),"Staffed room persists"):return false
	if not await walk(room+Vector3(1.6,0,1.85),.31,false):return false
	for i in 75:
		for member in w.crew.staff:
			if member.post.get("station")==last_id and member.route.is_empty():
				await face(w.works.sites[last_id].pos+Vector3.UP)
				await capture("06-return-to-duty")
				return verify(true,"Operator returned to relocated bench")
		await wait(60)
	print("POSTS  ",w.crew.staff)
	return verify(false,"Reachable new bench")

func exercise()->void:
	if not await join_campaign():finish();return
	rig()
	var args:=OS.get_cmdline_user_args()
	if not "--remodel" in args and not await return_with_finds():await close_leg(false);return
	if "--arrive" in args:await close_leg(true)
	else:await close_leg(await remodel())
