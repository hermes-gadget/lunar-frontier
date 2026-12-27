extends "res://tests/frontier/settler.gd"
## Copy an unmodified campaign save with a Kestrel part way through
## recording into a private LF_PROFILE as quick.lfc. All actions use input.

func _choose(id:String)->bool:
	if not verify(w.book.visible and w.book.page=="vehicle","Vehicle page"):return false
	for i in w.book.rows.size():
		if w.book.current().id==id:return true
		await pad(JOY_BUTTON_DPAD_DOWN)
	return verify(false,"Locate "+id)

func _stop()->bool:
	key(KEY_SPACE,true)
	await wait(160)
	key(KEY_SPACE,false)
	await tap(KEY_E)
	await wait(140)
	return verify(not w.freight.driving and w.freight.has_recording(),"Dismount seals the route")

func _drive(metres:float)->bool:
	var rig=w.freight.rover
	var start:Vector3=rig.position
	if not rig.low_range:await tap(KEY_SHIFT)
	key(KEY_W,true)
	for i in 730:
		await wait()
		if rig.position.distance_to(start)>=metres:break
	key(KEY_W,false)
	print("TRAVEL ",start," → ",rig.position,"    %.2f m"%rig.position.distance_to(start))
	return verify(rig.position.distance_to(start)>=metres,"Drove away under power")

func _extend()->bool:
	var f=w.freight
	var pin:Dictionary=w.pilot.pin.duplicate(true)
	var vehicle:int=f.vehicle
	var serial:int=f.trail_id
	var initial:Array=f.trail.duplicate()
	var cargo:Dictionary=f.cargo.duplicate()
	if not verify(serial>0 and f.driving and f.recording and initial.size()>=2,"In-progress recording has an identity"):return false
	if not await _stop():return false
	var old:Array=f.trail.duplicate()
	var metres:float=f.trace.length
	if not verify(old.slice(0,initial.size())==initial and f.trail_id==serial,"Keep every sample on leaving the cab"):return false
	await face(f.rover.position+Vector3.UP)
	await capture("01-outside")
	if not await inspect_station(vehicle) or not await _choose("resume"):return false
	await capture("02-resume")
	await pad(JOY_BUTTON_A)
	if not verify(f.recording and f.trail==old and f.trail_id==serial and not f.driving,"Opt in from outside without adding points"):return false
	if not await inspect_station(vehicle) or not await pick("board"):return false
	if not await _stop():return false
	if not verify(f.trail==old and f.trace.length==metres,"No spur from a second stop"):return false
	if not await inspect_station(vehicle) or not await pick("board"):return false
	await pad(JOY_BUTTON_BACK)
	if not await _choose("record"):return false
	await pad(JOY_BUTTON_A)
	if not verify(w.book.current().verb=="Replace" and f.trail==old,"Protect previous drive on first press"):return false
	await capture("03-overwrite")
	if not await _choose("resume"):return false
	await pad(JOY_BUTTON_A)
	if not verify(f.recording and f.trail==old and f.driving,"Continue aboard"):return false
	var join:Vector3=f.trace.join_at
	if not await reload():return false
	f=w.freight
	if not verify(f.recording and f.driving and f.trace.join_at==join and f.trail==old and f.trail_id==serial,"Reload during rejoin"):return false
	await capture("04-rejoined")
	if not await _drive(16.):return false
	if not await _stop():return false
	if not verify(f.trail.slice(0,old.size())==old and f.trail_id==serial and f.trace.length>metres+14.,"Append to same recording"):return false
	if not verify(f.trail[old.size()].distance_to(old.back())>=6.,"No duplicate join sample"):return false
	if not verify(w.pilot.pin==pin and f.cargo==cargo,"Survey target and cargo unchanged"):return false
	var complete:Array=f.trail.duplicate()
	print("RECORDED   #%02d   %d → %d   %.2f m → %.2f m"%[serial,old.size(),complete.size(),metres,f.trace.length])
	if not await inspect_station(vehicle) or not await pick("board"):return false
	if not await _drive(7.):return false
	key(KEY_SPACE,true)
	await wait(185)
	key(KEY_SPACE,false)
	await pad(JOY_BUTTON_BACK)
	if not await _choose("resume"):return false
	await capture("05-too-far")
	await pad(JOY_BUTTON_A)
	if not verify(w.book.visible and w.book.current().verb=="" and not f.recording and f.trail==complete,"Reject a disconnected spur"):return false
	await pad(JOY_BUTTON_X)
	if not verify(w.pilot.pin.get("trace")==1 and w.pilot.pin.pos==complete.back() and f.trail==complete,"Guide back to the exact endpoint"):return false
	if not await _choose("follow"):return false
	await pad(JOY_BUTTON_X)
	await capture("06-follow")
	if not verify(w.pilot.pin.get("trail_id")==serial and w.pilot.pin.get("trace")==-1,"Follow the extended recording home"):return false
	await close_pages()
	if not await reload():return false
	f=w.freight
	if not verify(f.trail==complete and not f.trail_reading().is_empty(),"Guidance survives another load"):return false
	await pad(JOY_BUTTON_BACK)
	if not await _choose("record"):return false
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_A)
	return verify(f.recording and f.trail.size()==1 and f.trail_id==serial+1 and w.pilot.pin.is_empty(),"Only confirmed replacement allocates a new identity")

func exercise():
	await cold()
	if shell.menu.latest=="":verify(false,"Supply a copy of a recording drive as quick.lfc");finish();return
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	starting_time=w.elapsed
	await close_leg(await _extend(),false)
