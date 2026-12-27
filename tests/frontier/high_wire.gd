extends "res://tests/frontier/traction.gd"
## Walk the line home. Place interval supports on the western ridge and
## string one clear span over the open ground back to the receiving yard.

func overhead()->bool:
	rig()
	var start:int=w.works.nearest("pylon",TRACTION_END)
	var end_id:int=w.works.nearest("pylon",TRACTION_MID)
	var quote:={"kind":"power","a":start,"b":end_id,"filter":"","tier":1,"via":[]}
	print("WITHOUT SUPPORTS  ",w.works.validate_wire(quote))
	var initial:int=w.pilot.cargo.get("wire",0)
	await tap(KEY_T)
	if not await pick("power") or not await target(start):return false
	await tap(KEY_E)
	if not verify(w.work.start==start,"String from the western substation"):return false
	for i in 12:
		var at:=TRACTION_END.lerp(TRACTION_MID,(i+1.)/13.)
		if not await walk(corner(at+Vector3.LEFT*4.),.93):return false
		await face(corner(at))
		await wait(4)
		await tap(KEY_G)
		print("STAND ",i+1,"  ",w.work.via.back(),"   ",w.work.problem)
		if not verify(w.work.via.size()==i+1 and w.work.via.back().distance_to(corner(at)+Vector3.UP*4.45)<8.0,"Position the support over the ridge"):return false
		if i==6:await capture("131-crest")
	if not await walk(corner(TRACTION_MID+Vector3(-6,0,-2)),1.25):return false
	if not await target(end_id):return false
	if not verify(w.work.problem=="","Cable to the pass   "+w.work.problem):return false
	await capture("132-suspension")
	await tap(KEY_E)
	await tap(KEY_ESCAPE)
	await wait(20)
	var line:Dictionary=w.net.links.values().back()
	print("FEEDER ",line.id,"   ",line.length," m   ",line.cost)
	if not verify(line.a==start and line.b==end_id and line.via.size()==12 and line.length>1300.,"Install the long cable on its supports"):return false
	if not verify(initial-w.pilot.cargo.get("wire",0)==line.cost.wire,"Pay from field pack for the full span"):return false
	return await reload()

func grid_return()->bool:
	rig()
	var middle:int=w.works.nearest("pylon",TRACTION_MID)
	var yard_id:int=w.works.nearest("pylon",YARD_BUS)
	var west:int=w.works.nearest("station",LOADER)
	if not verify(not w.works.power(west),"Western platform starts off-grid"):return false
	var route:=[corner(Vector3(-636,0,83)),corner(Vector3(-172,0,56)),corner(YARD_BUS+Vector3(-6,0,2))]
	if not await span("power",middle,yard_id,route,"133-intertie",1300.):return false
	await wait(300)
	var grid:Dictionary=w.net.links.values().back()
	print("TIE ",grid.id,"   ",grid.flow," kW   ",grid.loss," loss   ",w.works.power(west),"  ",w.pilot.reserve)
	if not verify(w.works.power(west) and grid.flow>0.,"Western platform takes workshop power"):return false
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await grid_return() if "--return" in OS.get_cmdline_user_args() else await overhead())
