extends "res://tests/frontier/roadheader.gd"
## Stationary inspection of the real atlas, geological dial and Kestrel.
## Add --station for a real intake or --probes for the two field instruments.
## Isolated fixtures only. No normal player archives or progression.
var output:=""

func _photo(label:String)->void:
	if output=="":return
	RenderingServer.render_loop_enabled=true
	for i in 2:await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	check(image.save_png(output.path_join(label+".png"))==OK,"Capture "+label)
	print("PLATE ",label,"  ",image.get_size())
	RenderingServer.render_loop_enabled=false

func _survey_ui()->void:
	w.wheel.interface_scale=1.25
	w.map.interface_scale=1.25
	w.pilot.preferred="frost"
	for late in [false,true]:
		w.sandbox=late
		w.wheel.begin(true)
		w.elapsed+=.3
		w.wheel._process(.3)
		check(w.wheel.visible and w.wheel.options.size()==(9 if late else 4),"Show the available geological dial")
		await _photo("02-late" if late else "01-early")
		w.wheel.dismiss()
	w.sandbox=false
	w.scan()
	w.map.open()
	check(w.map.survey_item()=="frost","Bearing to shallow ice")
	if output=="":
		w.map.span=Vector2(1690,950)
		w.map._bounds()
		w.map._fit(true)
	await _photo("03-ice")
	var chart=w.map
	check(chart.metres<.85 and chart.rows.size()==3,"Initial view favours local lenses without discarding the remote one")
	if output!="":
		var hits:Array=chart._readout_hits.filter(func(hit):return hit.has("remote"))
		if check(hits.size()==1 and hits[0].remote==2,"Distant gallery has a numbered edge bearing"):
			chart._pin(hits[0].rect.get_center())
			check(w.pilot.pin.id==chart.rows[2].pin.id and chart.origin==chart._xz(chart.rows[2].pos),"Clicking the edge bearing tracks the actual gallery")
			chart.secondary()
			chart._fit(true)
	for n in 2:
		check(chart.area_map.grow(-34.).has_point(chart._screen(chart.rows[n].pos)),"Local intake "+str(n+1)+" is visible")
	check(chart.area_map.grow(-34.).has_point(chart._screen(w.caches[-10001].pos)),"Local emergency rations visible with the intakes")
	chart._fit()
	for row in chart.rows:
		check(chart.area_map.grow(-34.).has_point(chart._screen(row.pos)),"Manual Fit includes "+str(row.name))
	chart._fit(true)
	var focus:String=w.focus.id
	chart._select(-1)
	check(chart.cursor==2 and chart.area_map.has_point(chart._screen(chart.rows[2].pos)) and w.pilot.pin.is_empty(),"Browse remote ice without replacing a pin")
	chart.accept()
	check(w.pilot.pin.id==chart.rows[2].pin.id and w.focus.id==focus,"Keyboard tracking keeps the independent visor contact")
	chart.secondary()
	chart._fit(true)
	w.map._layer(5)
	w.map.queue_redraw()
	await _photo("04-cases")
	for i in 7:chart.rows.push_front({"name":"Freight yard","pos":w.geo.spawn})
	chart.accept("cases")
	check(chart.cursor==7 and chart.first==6 and chart.rows[chart.cursor].pin.id==-10001,"Cases shortcut bypasses long construction registers")
	chart._kit()
	check(chart.cursor==0 and chart.first==0 and w.pilot.pin.is_empty(),"Return to the first site without committing a pin")
	chart._refresh_sidebar(true)
	for id in ["survey_water","survey_industry"]:w.pilot.journal.receive(w,id)
	w.ops.collection.echoes={"sable_probe":true,"morrow_probe":true}
	w.map.open_journal()
	check(w.map.journal.current().get("key") in ["echo_sable_probe","echo_morrow_probe"],"Delayed relay in journal")
	await _photo("05-relay")
	w.map.journal._select(w.map,1)
	await _photo("06-spectrometer")
	w.map.back()
	w.map.back()
	check(not w.map.visible,"Return to visor")

func _cockpit()->void:
	var id:=w.allocate()
	var xz:=Vector2(w.actor.position.x+12.,w.actor.position.z)
	var p:={"id":id,"kind":"kestrel","pos":w.geo.ground(xz),"yaw":0}
	w.freight.install(p)
	var rover=w.freight.rover
	rover.process_mode=Node.PROCESS_MODE_ALWAYS
	rover.drive(0.,0.,1.,true)
	# Let the new chassis settle on the actual surface before inspecting
	# the contact indicators. The driver never applies throttle.
	for tick in 240:
		await physics_frame
		if tick>70 and rover.grounded_wheels==6 and rover.linear_velocity.length()<.04:break
	check(rover.grounded_wheels>=4,"Physical tyre contact on the landing bench")
	w.pilot.pin=w.returns[0].duplicate()
	w.freight.chase=false
	w.freight.board(id)
	w.freight.drive(.2,false)
	check(w.freight.driving and not w.freight.chase,"Seated in Kestrel")
	var screen=w.freight.console.console
	if not screen:
		screen=w.freight.CabMap.new()
		screen.setup(w,w.quality)
		w.freight.add_child(screen)
	screen.sample(.25,true)
	check(screen.refreshes>0 and screen._fix.is_finite(),"In-cab bearing tracks the map pin")
	check(screen.contacts==rover.grounded_wheels and screen.bearings.count(1)==screen.contacts,"Display agrees with the six physical suspension contacts")
	check(screen.air_seconds==w.return_walk.reserve_seconds(w) and screen.air_seconds>w.return_walk.walking_seconds(w),"Seated oxygen clock uses the current life-support load")
	var tank:float=w.pilot.reserve
	var foot:int=w.return_walk.walking_seconds(w)
	check(w.visor.walking_clock()=="ON FOOT   "+w.return_walk.duration(foot),"Dismount clock quotes the walking rate before the pilot exits")
	check(tank==w.pilot.reserve and foot==ceili(tank/(.75 if w.career.has("life") else 1.)-.000001),"Reading the walking estimate uses no oxygen")
	if output!="":
		w.visor.queue_redraw()
		await _photo("07-cockpit")
		check(screen.get_texture().get_image().save_png(output.path_join("08-plot.png"))==OK,"Capture physical chart")
	w.pilot.reserve=w.pilot.capacity()*.2
	screen.sample(.25,true)
	check(is_equal_approx(screen.air_fraction,.2) and screen.air_seconds==w.return_walk.reserve_seconds(w),"Cockpit reflects low air")
	var low:int=w.return_walk.walking_seconds(w)
	check(low<foot and low<screen.air_seconds and w.visor.walking_clock().ends_with(w.return_walk.duration(low)),"The low suit estimate follows the same tank without the seat reduction")
	var refreshes:int=screen.refreshes
	screen.sample(.25,false)
	check(screen.refreshes==refreshes,"No hidden updates in chase view")
	if output!="":
		w.freight.switch_view()
		w.freight.drive(.2,false)
		w.visor.queue_redraw()
		await _photo("09-chase")

func _observe(eye:Vector3,target:Vector3)->void:
	var feet:=w.geo.ground(Vector2(eye.x,eye.z))
	feet.y=minf(feet.y,w.geo.floor_at(eye))
	w.actor.warp(feet+Vector3.UP*.05)
	w.camera.position=eye
	w.camera.look_at(target)
	w.camera.reset_physics_interpolation()
	w.geo.follow(feet,eye)
	for t in 500:
		w.geo._surface._drain()
		if t>=5 and w.geo._surface._tasks.is_empty():break
		await process_frame
		w.geo.follow(feet,eye)
	await physics_frame
	var look:=w.cast_ray(eye,eye-w.camera.global_basis.z*8.)
	var length:=eye.distance_to(look.position) if look else 8.
	w.lamp.light_energy=w.lamp_power(length)
	print("Inspection lamp  %.2f m  %.2f power   hit %d"%[length,w.lamp.light_energy,w.hit_id(look)])

func _intake()->void:
	w.visor.hide()
	w.hands.hide()
	w.lower.hide()
	w.lamp.visible=true
	w.camera.fov=55.
	w.net_view.process_mode=Node.PROCESS_MODE_ALWAYS
	w._cache_nodes[-10001].process_mode=Node.PROCESS_MODE_ALWAYS
	var here:Vector3=w.geo.nearest("frost",w.geo.spawn,1,"frost")[0].pos
	await _observe(here+Vector3(.96,1.58,-2.62),here)
	await _photo("01-frost")
	var id:=_buy("oxy_station",Vector2(here.x,here.z))
	if not id:return
	w.works.step(12.)
	var station:Dictionary=w.works.sites[id]
	check(station.pos.is_equal_approx(here),"Field equipment mounts on the surface lens")
	w.net_view.refresh(w.camera.position)
	await _observe(here+Vector3(1.66,1.62,-3.29),here+Vector3.UP)
	w.lamp.visible=false
	await _photo("02-station")
	await _observe(here+Vector3(-.23,1.62,-2.36),here+Vector3.UP*1.30)
	check(w.lamp.light_energy<2.,"Helmet light responds to the physical valve assembly")
	w.pilot.reserve=225.
	var result:String=w.survival.connect_suit(id)
	if not check(w.survival.station==id,"Connect at the actual valve · "+result):return
	w.survival.refresh_hose()
	var rig=w.net_view.stations[id].rig
	check(rig._hose.visible and rig._connected,"Connected line appears on the mounted station")
	var crank:float=rig._arm.rotation.z
	for tick in 10:
		w.survival.prepare({},true)
		w.net.step(.5)
		w.survival.supplied({})
		w.survival.refresh_hose()
		w.net_view.refresh(w.camera.position)
	check(is_equal_approx(w.pilot.reserve,450.),"Five seconds of hand generation delivers a quarter tank")
	check(not is_equal_approx(crank,rig._arm.rotation.z) and is_zero_approx(rig._needle.rotation.z),"Crank turns and mechanical gauge indicates half")
	await _photo("03-shade")
	w.lamp.visible=true
	await _photo("03-coupling")
	w.survival.disconnect_suit()
	w.survival.refresh_hose()
	check(not rig._hose.visible and is_equal_approx(w.pilot.reserve,450.),"Release retracts the line and keeps partial oxygen")
	var box:Vector3=w.caches[-10001].pos
	await _observe(box+Vector3(.54,1.1,-1.42),box+Vector3.UP*.18)
	check(w.lamp.light_energy<2.,"Helmet light responds to the small lid")
	check(w._cache_nodes[-10001].has_node("Relief"),"Map relief marker has the matching physical trim")
	await _photo("04-supplies")

func _instruments()->void:
	w.visor.hide()
	w.hands.hide()
	w.lower.hide()
	w.lamp.visible=true
	w.camera.fov=49.
	for spec in w.geo.survey.Probes.SITES.values():
		var site:Dictionary=w.geo.survey.catalog[spec.id]
		var bearing:=float(spec.id.hash()%30)*.15+.65
		var eye:Vector3=site.pos+Vector3.BACK.rotated(Vector3.UP,bearing)*2.25+Vector3.UP*1.49
		check(not w.geo.solid(eye),spec.title+" camera inside gallery")
		await _observe(eye,site.pos+Vector3.UP*.59)
		var physical:Dictionary=w.geo._geology._finder
		if not check(physical.has(spec.id),spec.title+" streamed with the real cave"):continue
		var probe:Node3D=physical[spec.id]
		check(probe.is_visible_in_tree() and probe.global_position.distance_to(site.pos)<.01,spec.title+" matches the pickup contact")
		check(probe.has_node("Reflector")==(site.item=="morrow_probe"),spec.title+" head matches the radio clue")
		var detail:Array=probe.get_meta(&"industrial_detail",[])
		var paired:=not detail.is_empty()
		for pair in detail:
			paired=paired and pair[1].visibility_range_begin==19.
			for part in pair[0]:
				paired=paired and part.visibility_range_end==19. and part.custom_aabb==pair[1].custom_aabb
		check(paired,spec.title+" near and distant fittings switch together")
		var labels:=0
		for part in probe.get_children():
			if part is MeshInstance3D and part.mesh is TextMesh:labels+=1
		check(labels==4,spec.title+" name and serial on both faces")
		check(not probe.is_processing() and probe.get_child_count()<35,spec.title+" uses static batches without frame callbacks")
		await _photo(spec.id)

func _run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--frames=") and DisplayServer.get_name()!="headless":output=arg.trim_prefix("--frames=")
	controls.configure()
	root.add_child(mix)
	mix.library.clear()
	_world()
	var flags:=OS.get_cmdline_user_args()
	if "--station" in flags or "--probes" in flags:
		if "--station" in flags:await _intake()
		if "--probes" in flags:await _instruments()
	else:
		await _survey_ui()
		await _cockpit()
	w.free()
	mix.stand_down()
	mix.queue_free()
	await process_frame
	print("%d field equipment checks · %d failures"%[checks,failures])
	quit(1 if failures else 0)
