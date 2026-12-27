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
		var drill:int=w.works.nearest("bore",w.actor.position,18.)
		if drill and w.geo.height(w.actor.position.x,w.actor.position.z)>w.actor.position.y+4.:
			if not w.pilot.lamp:await tap(KEY_F)
			await face(w.works.sites[drill].pos+Vector3.UP*1.35)
			await wait(12)
			verify(w.lamp.visible and w.pilot.charge>0.,"Use the suit light in the gallery")
			await capture("borer")
			var entry:int=w.works.nearest("battery",w.actor.position,20.)
			if entry:
				await face(w.works.sites[entry].pos+Vector3.UP)
				await capture("bank")
			await close_leg(true,false)
			return
		var core:int=w.works.nearest("fission",w.actor.position,19.)
		if core:
			await face(w.works.sites[core].pos+Vector3.UP*3.35)
			await capture("reactor")
			var cooler:int=w.works.nearest("radiator",w.actor.position,14.)
			if cooler:
				await face(w.works.sites[cooler].pos+Vector3.UP*1.7)
				await capture("radiators")
			await close_leg(true,false)
			return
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
