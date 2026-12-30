extends "res://tests/frontier/render_survey.gd"
## Opt-in --route=service. Use High or Ultra for the toggle and cuttings.
## Keep the factory's clock, orders, station transforms and streaming intact.

func _inspect(id:int,offset:Vector3,target:Vector3) -> void:
	var m:Dictionary=w.net.machines[id]
	var site:=Transform3D(Basis(Vector3.UP,m.yaw),m.pos)
	var at:=site*offset
	await _place(_ground(at.x,at.z),site*target,24)


func _service() -> void:
	w.visor.hide()
	# The saved assembler winds a coil. The cutting wheel is shedding ore.
	await _inspect(3,Vector3(1.25,0,-4.2),Vector3(.85,.22,-1.8))
	verify(w.net.machines[3].running,"Ore cutter in production")
	await _take("cuttings")

	await _inspect(4,Vector3(.47,0,-4.25),Vector3(0,2.24,-1.82))
	if not verify(w.net.deposit(4,"steel",1)==1,"Feed one billet to the tube order"):return
	var press:Dictionary=w.net.machines[4]
	var platen:Node3D=w.net_view.stations[4].rig.hinge.Platen
	var bar:=platen.get_node_or_null(^"PressLinks/RightShoeBar") as Node3D
	if w.net_view._quality>=2 and not verify(bar and bar.is_visible_in_tree(),"Visible press linkage"):return
	var seconds:float=w.net._interval(press,w.net.recipes["tube"])
	var height:={}
	var knee:={}
	for mark:int in [20,35,48,71,90]:
		# Match the fractional production clock used by the live plant view.
		for tick in 300:
			if press.running and press.progress+w.net._pending/seconds>=mark*.01:break
			await physics_frame
		if not verify(press.running and press.recipe=="tube" and absf(press.progress+w.net._pending/seconds-mark*.01)<.02,"Reach %d%% of the tube job"%mark):return
		await _take("toggle-%02d"%mark)
		height[mark]=platen.position.y
		if bar:
			knee[mark]=(bar.transform*Vector3(.552,0,0)).x
		print("WORKSHOP ",mark," platen_y=",height[mark]," knee_x=",knee.get(mark))
	verify(absf(height[20]-height[48]-.479)<.002,"Full 479 mm downstroke")
	verify(absf(height[90]-height[48]-.479)<.002,"Full return to crown")
	if bar:verify(knee[48]-knee[20]>.30 and absf(knee[90]-knee[20])<.002,"Elbow opens and reseats")

	await _inspect(4,Vector3(1.87,0,-3.66),Vector3(.45,2.21,-1.86))
	await _take("axles")
	# The Sundial's cells face local +Z on the inclined, deployed leaves.
	await _inspect(5,Vector3(1.85,0,2.24),Vector3(1.62,2.77,.17))
	await _take("wafers")
