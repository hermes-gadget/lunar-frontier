extends "res://tests/frontier/provision.gd"
## Take construction stock to the first ice seam and record the Tern trail.

func sign_out()->bool:
	var car:int=w.freight.vehicle
	if not await stroll(-11,-14):return false
	if not await cargo(car,"frame",9,false):return false
	if not verify(is_equal_approx(w.freight.rover.load_kg,72.),"Loaded construction deck"):return false
	var sample:Dictionary=await survey("ice",true)
	if sample.is_empty():return false
	await tap(KEY_M)
	await wait(6)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	if not verify(w.pilot.pin.get("item")=="ice","Set navigation to the seam"):return false
	print("ROUTE ",w.pilot.pin," charge ",w.freight.energy)
	await capture("111-frozen")
	if w.map.visible:await tap(KEY_ESCAPE)
	if not await inspect_station(car) or not await pick("record"):return false
	if not await inspect_station(car) or not await pick("board"):return false
	await wait(75)
	if w.freight.rover.low_range:await tap(KEY_SHIFT)
	if not verify(w.freight.driving and w.freight.recording,"Record from the landing works"):return false
	await capture("112-deck")
	return true

func drive_leg(path:Array,speed:=8.,park:=false)->bool:
	for i in path.size():
		var at:Vector2=path[i]
		if not await run_to(at.x,at.y,speed,park and i==path.size()-1,4.):
			var r=w.freight.rover
			print("BOG ",r.position," roll ",r.rotation_degrees," wheels ",r.grounded_wheels," keel ",r.keel_on_rock,"  ",w.visor.headline)
			return false
	release()
	if park:await wait(90)
	return true

func trail()->bool:
	if not w.freight.driving and not await sign_out():return false
	var args:=OS.get_cmdline_user_args()
	if "--board" in args:return true
	if not await drive_leg([Vector2(148,55),Vector2(134,65),Vector2(117,60),Vector2(101,31)],5.2):return false
	if not await drive_leg([Vector2(42,-77),Vector2(-7,-149),Vector2(-40,-212),Vector2(-51,-253),Vector2(-137,-309)],8.):return false
	await capture("113-approach")
	# Skirt the steep rubble fan to the west. Swing south after clearing
	# the ridge, then take the long smooth approach to the frost field.
	if not await drive_leg([Vector2(-169,-311),Vector2(-199,-310),Vector2(-229,-322),
		Vector2(-252,-340),Vector2(-279,-354),Vector2(-291,-383),Vector2(-308,-449),
		Vector2(-324,-474),Vector2(-350,-490),Vector2(-412,-509)],6.8):return false
	if not await drive_leg([Vector2(-439,-523),Vector2(-460,-543),Vector2(-475,-570),
		Vector2(-487,-599),Vector2(-493,-635),Vector2(-516,-695),Vector2(-533,-719)],8.2):return false
	await capture("114-glint")
	if not await drive_leg([Vector2(-552,-742),Vector2(-614,-803),Vector2(-677,-864)],5.8,true):return false
	var rover=w.freight.rover
	print("RANGE  %.1f m   speed %.1f m/s   charge %.2f kWh   airborne %d/%d"%[_drive_distance,_discontinuity,w.freight.energy*w.freight.PACK_KWH,_air,_running])
	await capture("115-stop")
	return verify(rover.position.distance_to(w.pilot.pin.pos)<20. and w.freight.trail.size()>75,"Arrive with a recorded trail")

func exercise():
	if not await join_campaign():finish();return
	rig()
	await close_leg(await trail())
