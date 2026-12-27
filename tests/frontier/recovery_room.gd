extends "res://tests/frontier/medical.gd"
## Carry a clinic to the inhabited end of the base. Reach Noor's new
## station through the galley and the lab, with the suit stowed.

func clinic_shell()->bool:
	rig()
	if not await stroll(-10,-10) or not await stroll(-31,-10):return false
	var p:Vector3=w.works.sites[home].pos
	if not await walk(surface(p+Vector3(27,0,16)),.65):return false
	if not await walk(surface(p+Vector3(11,0,16)),.65):return false
	return await extend_home(w.career.rooms.lab,{"medical":1,"cloth":1},"05-clinic")

func welcome_noor()->bool:
	var p:Vector3=w.works.sites[home].pos
	room_id=w.works.nearest("room",p+Vector3.FORWARD*25.)
	var room:Vector3=w.works.sites[room_id].pos
	if not await walk(room+Vector3.BACK*1.55,.34,false):return false
	if not verify(w.actor.comfortable and w.hab.zone_at(w.actor.position)==room_id,"Walk through all rooms on foot"):return false
	if not await place("clinic",room+Vector3(-2.,0,-1.9),2,"06-recovery"):return false
	await wait(260)
	print("NOOR ",w.career.crew,"  ",w.career.rooms,"  ",w.career.housing.blocked,"  ",w.career.powered_sites)
	await face(room+Vector3(-2,1.5,-2.))
	await capture("07-ready")
	if not verify(w.career.crew==3 and w.career.staff_ok and w.career.rooms.get("clinic")==room_id,"Three specialists in a working home"):return false
	if not await reload():return false
	if not verify(w.crew.staff.size()==3 and w.pilot.checklist.is_empty(),"Three specialists after reloading, kit used"):return false
	await tap(KEY_TAB)
	if not await pick("orders"):return false
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	await capture("08-roster")
	await close_pages()
	return true

func exercise()->void:
	if not await join_campaign():finish();return
	var args:=OS.get_cmdline_user_args()
	if not w.actor.comfortable and not await clinic_shell():await close_leg(false);return
	if "--room" in args:await close_leg(true)
	else:await close_leg(await welcome_noor())
