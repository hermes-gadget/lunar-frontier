extends "res://tests/frontier/settler.gd"
## High-detail stills can start from any of frontier.py's normal campaign
## saves. Preserve the original colony and let lighting and shadows settle.

func capture(label:String):
	if label=="00-title":return
	RenderingServer.render_loop_enabled=true
	for frame in range(3):await RenderingServer.frame_post_draw
	await super.capture(label)

func exercise():
	RenderingServer.render_loop_enabled=false
	if not images or not await join_campaign():
		finish()
		return
	print("QUALITY ",w.quality,"  VIEWPORT ",root.size)
	verify(w.career.objective(w)!="Choose a site","Restored HUD objective before first frame")
	await wait(5)
	if w.freight.driving:
		var rover:RigidBody3D=w.freight.rover
		if w.freight.chase:await tap(KEY_V)
		await wait(30)
		verify(w.camera.position.distance_to(rover.position)<4.,"Cockpit camera inside the vehicle")
		await capture("cockpit")
		await tap(KEY_V)
		await wait(70)
		verify(w.camera.position.distance_to(rover.position)<15.,"Chase camera follows the restored vehicle")
		await capture("rover")
	elif w.actor.comfortable:
		verify(w.hands.skeleton.get_node("WorkHands").is_visible_in_tree(),"Unsuit inside Hearth")
		await capture("home")
		await look(-.38,-1.461)
		await wait(6)
		verify(w.lower._shadow.is_visible_in_tree(),"Indoor shadow")
		await capture("daywear")
		await look(.64,-.08)
		await wait(6)
		await capture("bench")
	else:
		verify(w.hands.skeleton.get_node("Pressure").is_visible_in_tree(),"Pressure suit outside")
		var stop:int=w.works.nearest("terminal",w.actor.position,24.)
		if stop and not w.freight.transit.lines.is_empty():
			await face(w.works.sites[stop].pos+Vector3.UP*1.7)
			await capture("exchange")
			await close_leg(true,false)
			return
		var id:int=w.works.nearest("press",w.actor.position)
		if id:await face(w.works.sites[id].pos+Vector3.UP*1.4)
		await capture("works")
		await look(w.actor.yaw-.96,.065)
		await capture("horizon")
	await close_leg(true,false)
