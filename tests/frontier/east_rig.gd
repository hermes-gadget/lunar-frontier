extends "res://tests/frontier/east_drive.gd"
## Follow the mapped low entrance. Tool placement, cable ends and power
## settings all go through the same controls as an on-foot player.
const PORTAL:=Vector3(7591.29,152.62,61.15)
const ADIT:=Vector3(.572867,0.,-.819648)
const CROSS:=Vector3(.819648,0.,.572867)

func unpack()->bool:
	await tap(KEY_E)
	await wait(60)
	print("TRAILHEAD ",w.actor.position," rover ",w.freight.rover.position,"  ",w.pilot.pin)
	if not verify(not w.freight.driving and w.freight.cargo==GALLERY,"Step out with cargo safe"):return false
	await tap(KEY_TAB)
	if not await pick("packing") or not await pick("collect"):return false
	await close_pages()
	print("PACKED  ",w.pilot.cargo,"  ",w.pilot.load_kg()," kg")
	if not verify(w.freight.cargo.is_empty() and w.career.Supply.shortfall(GALLERY,w.pilot.cargo).is_empty(),"Unload the deck at the gallery"):return false
	var nickel:Dictionary=await survey("nickel",true)
	if nickel.is_empty():return false
	await face(PORTAL)
	await capture("17-east")
	if not await walk(PORTAL,1.4):return false
	await face(nickel.pos)
	await capture("18-mouth")
	if not w.pilot.lamp:await pad(JOY_BUTTON_RIGHT_STICK)
	for distance in [22,47,69,88]:
		if not await walk(PORTAL+ADIT*distance,1.):return false
		print("ADIT  ",distance," m  ",w.actor.position,"   clearance ",w.actor.position.y-nickel.pos.y)
		if distance==47:await capture("19-shaft")
	await face(nickel.pos)
	await wait(12)
	await capture("20-nickel")
	if not verify(absf(w.actor.position.y-nickel.pos.y)<2. and w.actor.position.distance_to(nickel.pos)<10.,"Reach the floor of the gallery on foot"):return false
	return await reload()

func rig_bore()->bool:
	if not w.pilot.lamp:await tap(KEY_F)
	if not verify(w.pilot.lamp and w.pilot.charge>0.,"Operate below the rim by headlamp"):return false
	var seam:Dictionary=await survey("nickel",true)
	if seam.is_empty():return false
	if not await place("bore",seam.pos,0,"21-bore"):return false
	var drill:int=last_id
	var banks:=[]
	for signum in [-1.,1.]:
		var p:Vector3=seam.pos-ADIT*5.+CROSS*4.*signum
		if not await place("battery",p):return false
		banks.append(last_id)
	for bank in banks:
		if not await wire("power",bank,drill):return false
	await tap(KEY_ESCAPE)
	await wait(90)
	var m:Dictionary=w.net.machines[drill]
	print("BORE  ",m.recipe,"  ",m.status,"   ",w.pilot.cargo,"   ",w.net.grid.networks[m.bus].charge)
	if not verify(not m.powered and w.net.grid.networks[m.bus].charge==0.,"Installed banks arrive empty"):return false
	for bank in banks:
		if not await inspect_station(bank) or not await pick("prime"):return false
		await close_pages()
	await wait(48)
	if not verify(w.pilot.cargo.cell==1 and not m.powered and w.net.grid.networks[m.bus].charge>1.87,"Charge both banks, check line losses at full speed"):return false
	if not await inspect_station(drill):return false
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not await pick("pace"):return false
	await wait(90)
	var hint:String=w.book.current().description
	if not verify(hint.contains("101.2 °C    TRIP") and hint.contains("85.0 °C") and hint.contains("21.5 s per run"),"Compare sustainable heat with a short burst"):return false
	await capture("22-rpm")
	await close_pages()
	print("MOTOR  ",m.pace,"   ",m.status,"   ",m.progress,"   ",w.net.grid.networks[m.bus].charge)
	if not verify(m.pace==90 and m.powered and m.progress>0.,"Bore below the two-bank discharge limit"):return false
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	if w.freight.driving and not await unpack():await close_leg(false);return
	if "--mouth" in OS.get_cmdline_user_args():await close_leg(true)
	else:await close_leg(await rig_bore())
