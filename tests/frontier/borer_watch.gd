extends "res://tests/frontier/settler.gd"
## The Northglass production save, normal game controls, no edits to the save.

func capture(label:String):
	if label=="00-title":return
	RenderingServer.render_loop_enabled=true
	for frame in range(3):await RenderingServer.frame_post_draw
	await super.capture(label)


func exercise():
	RenderingServer.render_loop_enabled=false
	var folder:=OS.get_environment("LF_PROFILE")
	if not verify(images and folder.begins_with("/tmp/lf-") and OS.get_user_data_dir().begins_with(folder+"/"),"Use a display and an isolated profile"):
		finish()
		return
	if not verify(FileAccess.file_exists("user://colonies/quick.lfc"),"Use a disposable Northglass save") or not await join_campaign():
		finish()
		return
	var id:int=w.works.nearest("bore",w.actor.position,18.)
	if not verify(id>0,"Installed Northglass borer"):
		finish()
		return
	var site:Vector3=w.works.sites[id].pos
	var m:Dictionary=w.net.machines[id]
	var rig:Node3D=w.net_view.stations[id].rig
	verify(m.running and not w.sandbox and not w.fast and w.geo.height(site.x,site.z)>site.y+4.,"Ordinary powered gallery production")
	print("QUALITY ",w.quality,"  VIEWPORT ",root.size,"  RIG ",id,"  PHASE ",m.progress)
	if not w.pilot.lamp:await tap(KEY_F)
	await face(site+Vector3.UP*1.35)
	await wait(12)
	var initial:Transform3D=rig.get_node("RotorA").transform
	var head:Vector3=rig.get_node("Headstock").position
	verify(w.lamp.visible and w.pilot.charge>0.,"Suit lamp on")
	await capture("borer")
	await face(site+Vector3.UP*2.01)
	await tap(KEY_F)
	await wait(78)
	verify(not w.lamp.visible and rig.get_node("Work").visible,"Work lights without suit light")
	verify(not initial.is_equal_approx(rig.get_node("RotorA").transform),"Powered screw turns")
	await capture("field")
	await tap(KEY_F)
	await face(site+Vector3.UP*1.96-Vector3.RIGHT*.31)
	await wait(133)
	verify(rig.get_node("Headstock").position.distance_to(head)>.01,"Pressure block feeds the flight")
	print("HEAT ",m.heat," SHAFT ",m.shaft,"  PHASE ",m.progress)
	await capture("drive")
	await close_leg(true,false)
