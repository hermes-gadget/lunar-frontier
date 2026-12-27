extends "res://tests/frontier/survey_load.gd"
## Replace the westbound cargo with the gallery kit at the western gate.
## Shifting the rock and ice between separate sites requires a hand carry.

func haul_out()->bool:
	rig()
	var car:int=w.freight.vehicle
	if not await stroll(-10,-10) or not await stroll(-15,-14):return false
	await tap(KEY_TAB)
	if not await pick("packing") or not await highlight("stow"):return false
	var quoted:Dictionary=w.book.current().quote
	if not verify(quoted.parts==GALLERY and quoted.kg==45.,"Load the entire expedition before unloading rock"):return false
	await capture("14-load")
	await pad(JOY_BUTTON_A)
	if not verify(w.career.Supply.shortfall(GALLERY,w.freight.cargo).is_empty(),"All equipment aboard"):return false
	await close_pages()
	for material in ["ilmenite","ilmenite","ice"]:
		var n:=10 if material=="ice" else 8
		if not await cargo(car,material,n):return false
		if not await stroll(-10,-11) or not await stroll(6,-10):return false
		if w.net.manual_space(store,material)==0:
			if not await inspect_station(store) or not await pick("cargo"):return false
			await tap(KEY_E)
			for i in n-1:await tap(KEY_RIGHT)
			if not await highlight("stack/"+material):return false
			await capture("14-ice-cap")
			if not verify(w.book.current().verb=="Edit limit","Intake advice beside a blocked transfer"):return false
			await pad(JOY_BUTTON_A)
			if not verify(w.book.page=="intake" and w.book.quantity()==w.ops.stock(store)[material]+n,"Quote space for the whole load"):return false
			await pad(JOY_BUTTON_A)
			if not verify(w.book.page=="transfer" and w.pilot.cargo.get(material)==n,"Raising the cap does not move goods"):return false
			await pad(JOY_BUTTON_A)
			if not verify(not w.pilot.cargo.has(material),"Complete the transfer in the same menu"):return false
			await close_pages()
		elif not await cargo(store,material,n,false):return false
		if not await stroll(-10,-11) or not await stroll(-15,-14):return false
	var rover=w.freight.rover
	print("DEPART  ",w.freight.cargo,"  ",rover.position,"  ",rover.rotation_degrees,"  ",rover.load_kg," kg  battery ",w.freight.energy)
	if not verify(w.freight.cargo==GALLERY and is_equal_approx(rover.load_kg,45.),"Empty of landing bench cargo"):return false
	return await reload()

func mark_cave()->bool:
	var seam:Dictionary=await survey("nickel",true)
	if seam.is_empty():return false
	print("NORTHGLASS ",seam)
	if not verify(seam.name.begins_with("Northglass") and seam.depth>10.,"Deep nickel return beyond the eastern rim"):return false
	await tap(KEY_M)
	await wait(8)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	if not verify(w.pilot.pin.get("item")=="nickel" and w.pilot.pin.pos.distance_to(seam.pos)<.1,"Mark the nickel vein"):return false
	await capture("15-eastern")
	if w.map.visible:await tap(KEY_ESCAPE)
	if not await inspect_station(w.freight.vehicle) or not await pick("board"):return false
	await wait(80)
	var rover=w.freight.rover
	if rover.low_range:await tap(KEY_SHIFT)
	if not verify(w.freight.driving and not rover.low_range,"Board Kestrel"):return false
	await capture("16-aboard")
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	var args:=OS.get_cmdline_user_args()
	if not "--mark" in args and not await haul_out():await close_leg(false);return
	if "--load" in args:await close_leg(true)
	else:await close_leg(await mark_cave())
