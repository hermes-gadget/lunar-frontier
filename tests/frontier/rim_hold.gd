extends "res://tests/frontier/settler.gd"
## Replay the Frost Basin parking incident using a private, unmodified
## copy of slot 06 (1,943.5 s) as quick.lfc. No world or inventory writes.
var truck:=0
var footing:Transform3D
var initial_energy:=0.
var pump_start:=0.
var peak_step:=0.
var last_pose:=Transform3D.IDENTITY
var least_contact:=6
var cycle_frames:=0

func _observe()->void:
	if shell.loading or not is_instance_valid(w) or not w.live:return
	var f=w.freight
	if not f.swing.active:
		last_pose=Transform3D.IDENTITY
		return
	if last_pose!=Transform3D.IDENTITY:
		peak_step=maxf(peak_step,last_pose.origin.distance_to(f.rover.position))
	last_pose=f.rover.transform
	least_contact=mini(least_contact,f.rover.grounded_wheels)
	cycle_frames+=1

func _focus(id:String)->bool:
	if not await inspect_station(truck):return false
	for i in w.book.rows.size():
		if w.book.current().id==id:return true
		await pad(JOY_BUTTON_DPAD_DOWN)
	return verify(false,"Locate "+id)

func _pump_count(n:int)->bool:
	var f=w.freight
	var used:float=(initial_energy-f.energy)*f.PACK_KWH
	if f.lamps:used-=f.LIGHT_KW*(w.elapsed-pump_start)/3600.
	print("PUMP   %.4f kWh   %d cycles   %.1f%%   "%[used,n,100.*f.swing.phase],f.swing.obstacle)
	return verify(is_equal_approx(used,n*f.JACK_KWH),"One metered pump cycle per activation")

func _approach(old:Dictionary)->bool:
	var f=w.freight
	var pose:Transform3D=old.pose
	var remote:=Vector3(-35.,0.,39.) # Along the shelf, avoiding the steep rim.
	await wait(140)
	if not verify(f.rover.freeze and f.rover.transform.is_equal_approx(pose),"Load the real bank angle outside streamed terrain"):return false
	var near:=pose.origin+Vector3(-5.7,0.,1.85)
	if not await walk(near,1.,true):return false
	await face(f.rover.position+Vector3.UP)
	await wait(325)
	footing=f.rover.transform
	print("RIM   ",w.actor.position,"     ",f.rover.position,"    ",rad_to_deg(f.rover.roll_angle()),"°   ",f.rover.grounded_wheels," contacts")
	if not verify(f.rover.parking_hold and f.tipped() and pose.origin.distance_to(footing.origin)<.25,"Brake holds the settled incident near the original bank"):return false
	var axles:Dictionary=f.rover.parked_axles()
	if not verify(not axles.is_empty() and f.cargo==old.cargo and f.rover.load_kg==90.,"Parked loaded rig"):return false
	await capture("01-bank")
	if not await walk(near+remote,1.5,true):return false
	if not verify(f._unloaded and f.rover.freeze,"Wheels and chassis frozen away from the relief"):return false
	if not await reload():return false
	f=w.freight
	if not verify(f.rover.parking_hold and f.rover.parked_axles()==axles,"Contact geometry survives a distant load"):return false
	if not await walk(near,1.,true):return false
	await wait(150)
	if not verify(f.rover.transform.is_equal_approx(footing) and f.rover.parked_axles()==axles,"The stream boundary cannot release the brake"):return false
	initial_energy=f.energy
	pump_start=w.elapsed
	return true

func _begin(label:String)->bool:
	if not await _focus("jacks"):return false
	await capture(label)
	await pad(JOY_BUTTON_A)
	if w.book.visible:print("JACK RESPONSE ",w.book.message)
	return verify(w.freight.swing.active and not w.book.visible,"Start a surveyed pivot clear of the ledge")

func _interrupt()->bool:
	if not await _begin("02-recovery"):return false
	var f=w.freight
	await wait(49)
	await tap(KEY_ESCAPE)
	var stopped:float=f.swing.phase
	await wait(36)
	if not verify(paused and f.swing.phase==stopped,"Pause freezes the hydraulic stroke"):return false
	await tap(KEY_ESCAPE)
	if not await _focus("jack_cycle"):return false
	await pad(JOY_BUTTON_A)
	var position:Transform3D=f.rover.transform
	var phase:float=f.swing.phase
	await wait(38)
	if not verify(f.swing.held and f.rover.transform==position and phase==f.swing.phase,"Operator holds the lift"):return false
	await capture("03-hold")
	await close_pages()
	if not await reload():return false
	f=w.freight
	await wait(65)
	if not verify(f.swing.active and f.swing.held and f.swing.phase==phase and f.rover.transform.is_equal_approx(position),"Archive held lift at the same pose"):return false
	if not _pump_count(1) or not await _focus("jack_cycle"):return false
	await pad(JOY_BUTTON_X)
	if not verify(f.swing.returning and not f.swing.held,"Cancel returns on the same arc"):return false
	await wait(485)
	if not verify(not f.swing.active and f.tipped() and f.rover.position.distance_to(footing.origin)<.15,"Cancellation returns to the bank without free righting"):return false
	return _pump_count(1)

func _recover()->bool:
	if not await _begin("04-retry"):return false
	var f=w.freight
	await wait(90)
	var phase:float=f.swing.phase
	if not verify(f.swing.axle==-1 and phase>.3 and phase<.6,"Clear the ledge over the front axle"):return false
	if not await reload():return false
	f=w.freight
	if not verify(f.swing.active and not f.swing.held and absf(f.swing.phase-phase)<.05,"Reload a moving jack"):return false
	await wait(43)
	await capture("05-lifting")
	if not verify(f.swing.phase>phase and f.swing.obstacle=="","Motion resumes after loading"):return false
	await wait(705)
	var rig=f.rover
	var offset:Vector3=rig.position-footing.origin
	var lateral:=Vector2(offset.x,offset.z).length()
	print("LAND   ",rig.position,"    ",rad_to_deg(rig.roll_angle()),"°  %.3f m travel   %.1f mm/step   %d frames   %d contacts minimum"%[lateral,peak_step*1000.,cycle_frames,least_contact])
	if not verify(not f.swing.active and rig.parking_hold and rig.basis.y.y>.95 and rig.grounded_wheels==6,"Suspension supports the upright rig"):return false
	if not verify(lateral<.6 and peak_step<.045 and least_contact>0 and cycle_frames>300,"No horizontal jump or unsupported swing"):return false
	if not _pump_count(2):return false
	await face(rig.position+Vector3.UP)
	await capture("06-rest")
	if not await _focus("jacks"):return false
	await capture("07-support")
	await pad(JOY_BUTTON_A)
	if not verify(w.book.visible and not f.swing.active and _pump_count(2),"No second debit while supported"):return false
	await close_pages()
	if not await inspect_station(truck) or not await pick("board"):return false
	if not rig.low_range:await pad(JOY_BUTTON_LEFT_STICK)
	var rest:Vector3=rig.position
	key(KEY_W,true)
	for i in 690:
		await wait()
		if rest.distance_to(rig.position)>12.:break
	key(KEY_W,false)
	await capture("08-clear")
	print("CLEAR   %.2f m   %.1f kg   %.2f m/s"%[rest.distance_to(rig.position),rig.load_kg,rig.speed_mps])
	return verify(f.driving and not rig.freeze and rig.low_range and rig.position.distance_to(rest)>12. and f.cargo=={"basalt":10} and w.pilot.pin.get("item")=="ice","Drive out in low range with cargo and destination")

func exercise():
	await cold()
	var source:Dictionary=shell.archive.read("quick")
	if not verify(source.has("state"),"Supply the stranded pilot’s campaign"):finish();return
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	starting_time=w.elapsed
	truck=w.freight.vehicle
	physics_frame.connect(_observe)
	var ok:=await _approach(source.state.freight)
	if ok:ok=await _interrupt()
	if ok:ok=await _recover()
	physics_frame.disconnect(_observe)
	await close_leg(ok,false)
