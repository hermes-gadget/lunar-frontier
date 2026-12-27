extends "res://tests/frontier/cultivation.gd"
## Collect the line's finished components and extend the home beyond Inez.

func carry_lab()->bool:
	if not await stroll(18,-21) or not await stroll(18,-10):return false
	for item in ["nutrient","processor","grow_bed"]:
		if not await cargo(store,item,1):return false
	if not await stroll(6,-10) or not await stroll(-10,-10) or not await stroll(-10,6):return false
	if not await stroll(5,6) or not await stroll(15,6) or not await stroll(15,17) or not await stroll(23,17):return false
	var deck:Vector3=w.works.sites[storehouse].pos
	if not await walk(deck+Vector3.BACK*3.5,.37,false):return false
	if not await cargo(storehouse,"frame",4):return false
	print("LAB PARTS ",w.pilot.cargo,"   kg ",w.pilot.load_kg(),"  time ",w.pilot.reserve)
	await capture("165-all-parts")
	if not await stroll(23,17) or not await stroll(15,17) or not await stroll(15,6):return false
	if not await stroll(5,6) or not await stroll(-10,6) or not await stroll(-10,-10):return false
	if not await stroll(-22,-8):return false
	var h:Vector3=w.works.sites[home].pos
	if not await walk(surface(h+Vector3(27,0,16)),.65):return false
	if not await walk(surface(h+Vector3(11,0,16)),.65):return false
	return await reload()

func shell_and_gas()->bool:
	var rear:int=w.works.nearest("room",w.works.sites[home].pos)
	return await extend_home(rear,{"glass":1,"processor":1,"grow_bed":1,"nutrient":1},"166-hull")

func extend_home(parent:int,remaining:Dictionary,shot:String)->bool:
	var p:Vector3=w.works.sites[home].pos
	var quarters:Dictionary=w.works.sites[parent]
	var rear:Vector3=quarters.pos+Vector3.FORWARD*8.
	if not await walk(surface(p+Vector3(-11,0,16)),.65):return false
	if not await walk(surface(rear+Vector3.LEFT*9.),.6):return false
	if not await place("room",surface(rear),2,shot):return false
	room_id=last_id
	if not verify(w.hab.links[quarters.id].values().has(room_id),"Habitat extended from rear collar"):return false
	if not verify(w.works.target_items(w.pilot.checklist)==remaining,"Only the equipment bill remains"):return false
	if not await walk(surface(p+Vector3(-11,0,16)),.65):return false
	var ramp:Vector3=w.hab.entry(home)
	if not await walk(surface(ramp+Vector3.BACK*3.),.45) or not await walk(ramp,.7,false):return false
	await look(0.,.025)
	await wait(10)
	if not verify(w._dock==home,"Return to expansion through H01"):return false
	await tap(KEY_E)
	await wait(250)
	if not await walk(p+Vector3.BACK*6.8,.46,false):return false
	if not verify(w.hab.chamber_at(w.actor.position)==home,"Inside chamber"):return false
	await tap(KEY_E)
	await wait(420)
	if not await walk(p,.5,false):return false
	await wait(80)
	if not await inspect_station(home):return false
	await tap(KEY_DOWN)
	if not verify(w.book.current().id=="air","Inspect new air requirement"):return false
	var info:Dictionary=w.hab.inspect(room_id)
	print("CONNECTED  ",info)
	await capture("167-manifold")
	if info.with_reserve>0:await pad(JOY_BUTTON_X)
	await close_pages()
	await wait(490)
	if not verify(w.hab.inspect(room_id).commissioned,"Air and power in the new room"):return false
	return await reload()

func grow()->bool:
	var h:Vector3=w.works.sites[home].pos
	room_id=w.works.nearest("room",h+Vector3.FORWARD*17.)
	var room:Vector3=w.works.sites[room_id].pos
	if not await walk(room+Vector3.BACK*1.6,.34,false):return false
	if not verify(w.actor.comfortable and w.hab.zone_at(w.actor.position)==room_id,"Walk through crew space without EVA"):return false
	if not await place("lab",room+Vector3(-2.,0,-2.4),2,"168-bench"):return false
	if not verify(w.career.crew==1 and w.works.target_items(w.pilot.checklist)=={"grow_bed":1,"nutrient":1},"Science still missing propagation"):return false
	if not await place("greenhouse",room+Vector3(2.25,0,-2.1),2,"169-beds"):return false
	await wait(180)
	await face(room+Vector3(0,1.,-2.))
	print("TEAM  ",w.career.crew,"   rooms ",w.career.rooms,"   ",w.career.housing.blocked)
	await capture("170-biosystems")
	if not verify(w.pilot.checklist.is_empty() and w.career.crew==2 and w.career.staff_ok,"Connected and staffed laboratory"):return false
	if not await reload():return false
	return verify(w.crew.staff.size()==2 and w.career.rooms.get("lab")==room_id and w.career.staff_ok,"Sam and Inez after a cold reload")

func exercise():
	if not await join_campaign():finish();return
	rig()
	var flags:=OS.get_cmdline_user_args()
	if not "--furnish" in flags:
		if not "--shell" in flags and not await carry_lab():await close_leg(false);return
		if not await shell_and_gas():await close_leg(false);return
	await close_leg(await grow())
