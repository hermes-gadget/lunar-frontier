extends "res://tests/frontier/relays.gd"
## Move a crated miner, depot and reserve grid to the first metal district.
## The assembly cell makes its order in parallel with the traverse.

func field_kit()->bool:
	if not await cargo(store,"ore",14):return false
	if not await craft("frame",4) or not await craft("wire",5) or not await craft("plate",1):return false
	if not await cargo(store,"ore",1) or not await craft("plate",1):return false
	print("BUILD KIT  ",w.pilot.cargo,"   ",w.pilot.load_kg()," kg")
	if not await stroll(6,-10) or not await stroll(-9,-10) or not await stroll(-30,-10):return false
	if not await walk(surface(Vector3(104,0,134)),.9):return false
	if not await harvest("silica",3) or not await craft("cell",1):return false
	if not await walk(surface(Vector3(110,0,106)),.9):return false
	if not await walk(surface(Vector3(129,0,51)),.9):return false
	if not await stroll(-19,-11):return false
	await capture("01-shift-change")
	return await reload()

func load_deck()->bool:
	var car:int=w.freight.vehicle
	if not await cargo(car,"frame",4,false) or not await cargo(car,"plate",6,false):return false
	if not await cargo(car,"wire",12,false) or not await cargo(car,"glass",1,false):return false
	if not await cargo(car,"silica",1,false):return false
	var rover=w.freight.rover
	print("WORKING DECK  ",w.freight.cargo,"  ",rover.load_kg," kg  charge ",w.freight.energy,"   ",rover.rotation_degrees)
	if not verify(w.freight.energy>.5 and w.pilot.cargo.get("cell",0)>=1,"Rover charge and reserve bank cell"):return false
	var seam:Dictionary=await survey("ilmenite",true)
	if seam.is_empty():return false
	await tap(KEY_M)
	await wait(6)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	if not verify(w.pilot.pin.get("item")=="ilmenite" and w.pilot.pin.pos.distance_to(rover.position)>2500.,"Pin distant ilmenite"):return false
	await capture("02-west")
	if w.map.visible:await tap(KEY_ESCAPE)
	if not await inspect_station(car) or not await pick("board"):return false
	await wait(75)
	if rover.low_range:await tap(KEY_SHIFT)
	if not verify(w.freight.driving and not rover.low_range,"Pull out in high range"):return false
	await capture("03-aboard")
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	rig()
	var args:=OS.get_cmdline_user_args()
	if "--load" not in args and not await field_kit():await close_leg(false);return
	if "--pack" in args:await close_leg(true)
	else:await close_leg(await load_deck())
