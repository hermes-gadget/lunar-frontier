extends "res://tests/frontier/gallery_ore.gd"
## Leave the rock and the seam intact for another visit. Reclaim all the
## structures and feeds without making spare cells from partial charge.
const ORES:={"nickel":8,"zircon":6}

func recover_tools()->bool:
	var id:int=w.works.nearest("bore",w.actor.position)
	var c:int=w.pilot.cargo.get("cartridge",0)
	# A longer zircon run may have needed the cartridge on the final cut.
	# The suit rejects another refill while the regulator is still full.
	var used:=int(w.pilot.reserve<1200.)
	if used:
		await tap(KEY_I)
		await tap(KEY_E)
		if not await pick("gas"):return false
		await close_pages()
	if not verify(w.pilot.reserve>900. and w.pilot.cargo.get("cartridge",0)==c-used,"Air and spare cartridge for the return journey"):return false
	if not await leave_seam(id):return false
	if not await walk(PORTAL+ADIT*90.,.5,false):return false
	for _bank in 2:
		var bank:int=w.works.nearest("battery",w.actor.position)
		if not verify(bank and w.actor.position.distance_to(w.works.sites[bank].pos)<7.,"Reach both isolated banks"):return false
		if not await leave_seam(bank):return false
	var kit:Dictionary=GALLERY.duplicate()
	kit.cell-=2
	kit.cartridge-=1
	if not verify(w.career.Supply.shortfall(kit,w.pilot.cargo).is_empty() and w.pilot.cargo.cell==1,"Bring the tools and cabling home"):return false
	await capture("27-reclaimed")
	if not await walk(PORTAL,1.4) or not await walk(w.freight.rover.position,5.):return false
	if w.pilot.lamp:await pad(JOY_BUTTON_RIGHT_STICK)
	if not await cargo(w.freight.vehicle,"zircon",6,false):return false
	if not verify(w.freight.cargo==ORES and w.freight.rover.load_kg==156.,"Stow both ores on the deck"):return false
	await capture("28-homeward")
	if not await inspect_station(w.freight.vehicle) or not await pick("board"):return false
	await wait(60)
	print("READY  ",w.freight.rover.position,"  ",w.freight.rover.rotation_degrees,"  ",w.freight.cargo,"    ",w.pilot.reserve)
	return await reload()

func westward(end:int)->bool:
	var rover=w.freight.rover
	if not verify(w.freight.driving and w.freight.cargo==ORES,"Resume with the ore shipment aboard"):return false
	var start:float=rover.position.x
	if start>7500.:
		# Turn on the shallow apron south of the adit.
		for p in [Vector2(7556,89),Vector2(7545,99),Vector2(7523,86)]:
			if not await run_to(p.x,p.y,3.5):return false
	var track:=eastern_track()
	track.reverse()
	for p in track:
		var marker:=roundi(p.x)
		if marker>=start-5.:continue
		var speed:=4. if marker<350 else 5.2 if marker in [7450,7050,6950,6750,6650,4150,4050,3950,3850,1050,950,850,750,650] else 8.4
		if not await run_to(p.x,p.y,speed,marker==end):
			print("RETURN STOP  ",rover.position,"  ",rover.rotation_degrees,"   ",w.visor.road_warning,"  ",w.visor.road_offset)
			return false
		if marker==end:
			release()
			await wait(60)
			print("WEST CAMP ",rover.position,"   ",rover.speed_mps," m/s   ",w.freight.energy,"  distance ",_drive_distance)
			if not verify(w.freight.cargo==ORES and rover.load_kg==156. and rover.speed_mps<.45,"Park with the full ore shipment"):return false
			await capture("return-%04d"%end)
			return await reload()
	return verify(false,"Park westbound")

func exercise()->void:
	if not await join_campaign():finish();return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--west="):
			await close_leg(await westward(int(arg.substr(7))))
			return
	await close_leg(await recover_tools())
