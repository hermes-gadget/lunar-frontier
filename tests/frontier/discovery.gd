extends "res://tests/frontier/spectrometer.gd"
## An optional excursion from Hearth. No required industrial process or
## programme order depends on finding this instrument.

func trace_find(item:String)->bool:
	var pin:Dictionary={}
	for d in w.returns:
		if d.item==item:
			pin=d
			break
	if not verify(not pin.is_empty() and pin.kind=="rare","Geology identified "+item):return false
	await tap(KEY_M)
	for i in w.map.rows.size()+1:
		if w.map.cursor>=0 and w.map.rows[w.map.cursor].pin.id==pin.id:break
		await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	if not verify(w.pilot.pin.get("id")==pin.id,"Track discovery on the visor"):return false
	if item=="instrument":await capture("01-anomaly")
	await tap(KEY_M)
	print("TRACK ",item,"  ",pin.id,"   ",pin.pos)
	if not await walk(pin.pos,2.5):return false
	await face(pin.pos+Vector3.UP*.42)
	await wait(12)
	if not verify(w._resource.get("id")==pin.id,"Target actual discovery"):return false
	if item=="instrument":await capture("02-field")
	key(KEY_E,true)
	for i in 120:
		await wait(5)
		if pin.amount==0:break
	key(KEY_E,false)
	await wait(8)
	return verify(w.pilot.pin.is_empty() and pin.amount==0 and w.ops.fragments.get(pin.id)==item and w.pilot.cargo.get(item)==1,"Recover a single unique "+item)

func excursion()->bool:
	if not verify(w.career.has("geology") and w.actor.comfortable,"Exit after fitting geological optics"):return false
	if not await exit_hearth():return false
	var seam:Dictionary=await survey("basalt",true)
	if seam.is_empty() or not await walk(seam.pos,3.):return false
	if not await harvest("basalt",4):return false
	print("RETURNS ",w.returns.map(func(p):return p.id))
	if not await trace_find("instrument"):return false
	if not await reload():return false
	if not verify(w.ops.fragments.values().has("instrument") and w.pilot.cargo.get("instrument")==1,"Expedition evidence through reload"):return false
	if (await survey("silica")).is_empty():return false
	if not await trace_find("inclusion"):return false
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	rig()
	await close_leg(await excursion())
