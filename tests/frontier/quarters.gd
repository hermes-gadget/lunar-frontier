extends "res://tests/frontier/heavy.gd"
## Bring the first resident to an individually furnished home.
var room_id:=0

func load_crew_parts()->bool:
	if not await cargo(store,"ore",3) or not await craft("plate",3):return false
	if not await stroll(-10,-10) or not await stroll(-10,6):return false
	if not await stroll(5,6) or not await stroll(15,6):return false
	if not await stroll(15,17) or not await stroll(23,17):return false
	var deck:Vector3=w.works.sites[storehouse].pos
	if not await walk(deck+Vector3.BACK*3.5,.37,false):return false
	if not await cargo(storehouse,"frame",4):return false
	await capture("98-loft-stock")
	if not await stroll(23,17) or not await stroll(15,17):return false
	if not await stroll(15,6) or not await stroll(5,6):return false
	if not await stroll(-10,6) or not await stroll(-10,-10):return false
	# Leave space for the boulder between the parked rover and the bank.
	if not await stroll(-7,-14) or not await stroll(-9,-24):return false
	if not await harvest("basalt",6) or not await craft("tiles",3):return false
	print("MASS  ",w.pilot.load_kg(),"  silica slots ",w.pilot.room("silica"))
	if not await harvest("silica",3) or not await craft("seal",3):return false
	print("PACK  ",w.pilot.load_kg())
	return true

func rear_collar()->bool:
	var rear:Vector3=w.works.sites[home].pos+Vector3.FORWARD*9.
	if not await walk(surface(rear+Vector3.LEFT*9.),.6):return false
	if not await place("room",surface(rear),2,"99-room"):return false
	room_id=last_id
	if not verify(w.hab.links[home].get(2)==room_id,"Connected expansion collar"):return false
	if not verify(w.works.target_items(w.pilot.checklist)=={"plate":3,"tiles":1},"Only furnishings left in tracked plan"):return false
	return true

func select_air_supply()->bool:
	# A commissioned Hearth now includes the work order and shift clock.
	# Follow the actual control, including any optional station services.
	if not await inspect_station(home):return false
	for i in w.book.rows.size()+1:
		var row:Dictionary=w.book.current()
		if row.get("id")=="air":
			return verify(w.book.page=="station" and w.book.subject()==home,"Select Air reserve on the installed Hearth")
		await tap(KEY_DOWN)
	return verify(false,"Air reserve reachable from the Hearth console")

func transfer_air_cartridge()->bool:
	var row:Dictionary=w.book.current()
	var before:int=w.pilot.cargo.get("cartridge",0)
	if not verify(row.get("id")=="air" and before>0,"Bring a cabin gas cartridge to Air reserve"):return false
	var secondary:bool=row.aux=="Use cartridge"
	if not verify(secondary or row.verb=="Use cartridge","Air reserve accepts a carried cartridge"):return false
	await pad(JOY_BUTTON_X if secondary else JOY_BUTTON_A)
	return verify(w.pilot.cargo.get("cartridge",0)==before-1,"Air transfer spends one gas cartridge")

func charge_room()->bool:
	var p:Vector3=w.works.sites[home].pos
	if not await walk(surface(p+Vector3(-11,0,19)),.55):return false
	if not await harvest("ore",3) or not await craft("plate",1) or not await craft("cartridge",1):return false
	var ramp:Vector3=w.hab.entry(home)
	if not await walk(surface(ramp+Vector3.BACK*4.),.45):return false
	if not await walk(ramp,.7,false):return false
	await look(0.,.025)
	await wait(10)
	if not verify(w._dock==home,"At the airlock"):return false
	await tap(KEY_E)
	await wait(220)
	if not await walk(p+Vector3.BACK*6.8,.46,false):return false
	if not verify(w.hab.chamber_at(w.actor.position)==home,"Inside the chamber"):return false
	await tap(KEY_E)
	await wait(420)
	if not await walk(p,.5,false):return false
	await wait(75)
	if not verify(w.actor.comfortable,"Back in the heated cabin"):return false
	if not await select_air_supply():return false
	var info:Dictionary=w.hab.inspect(room_id)
	print("PUMP  ",info)
	if not verify(not info.safe and info.cartridges==1 and info.with_reserve==1,"Meter one cartridge"):return false
	await capture("100-pressure")
	if not await transfer_air_cartridge():return false
	await close_pages()
	await wait(430)
	return verify(w.hab.inspect(room_id).commissioned and not w.pilot.cargo.has("cartridge"),"Extension breathable after pumping")

func furnish()->bool:
	var room:Vector3=w.works.sites[room_id].pos
	if not await walk(room+Vector3.BACK*1.6,.34,false):return false
	if not verify(w.hab.zone_at(w.actor.position)==room_id and w.actor.comfortable,"Walk through rear collar into new room"):return false
	if not await place("bunk",room+Vector3(-1.8,0,-2.4),2,"101-berth"):return false
	if not verify(w.career.crew==0,"No guest without food service"):return false
	if not await place("mess",room+Vector3(2.25,0,-2.1),2,"102-table"):return false
	if not verify(w.pilot.checklist.is_empty(),"Furnishing plan finished"):return false
	await wait(160)
	if not verify(w.career.crew==1 and w.career.staff_ok,"Inez has a complete route"):return false
	await face(room+Vector3(0,1.,-2.))
	await capture("103-fitted")
	if not await reload():return false
	if not verify(w.career.staff_ok and w.crew.staff.size()==1,"One resident after restore"):return false
	if not await rest("5"):return false
	return verify(w.career.stable>=120.,"Two-minute watch maintained")

func plan_home()->bool:
	await tap(KEY_TAB)
	if not await pick("orders") or not await pick("crew/1"):return false
	await capture("96-crew")
	if not await pick("quarters"):return false
	await pad(JOY_BUTTON_X)
	await pad(JOY_BUTTON_A)
	if not verify(w.pilot.checklist.get("quarters",false),"Pin combined living quarters plan"):return false
	await capture("97-house-plan")
	await close_pages()
	return true

func build_quarters()->bool:
	if not verify(w.career.era==3 and not w.career.crew,"Arrive in Water and Air"):return false
	var args:=OS.get_cmdline_user_args()
	if "--shell" in args or "--indoors" in args:room_id=w.works.nearest("room",w.actor.position)
	else:
		if not await plan_home():return false
		if not await load_crew_parts():return false
		if not await rear_collar():return false
	if "--indoors" not in args and not await charge_room():return false
	if "--to-doors" in args:return true
	return await furnish()

func exercise():
	if not await join_campaign():finish();return
	rig()
	await close_leg(await build_quarters())
