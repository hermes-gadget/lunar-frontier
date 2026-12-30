extends "res://tests/frontier/first_light.gd"
## Isolated instrument fixture. No campaign sequence, stock grants or saves.
## Capture the real deferred canvas draws, including the atlas and field book.
const FreightOrder:=preload("res://scripts/frontier/ui/freight_goal.gd")
var w:Node
var v:Control

func frame()->String:
	v.queue_redraw()
	await process_frame
	await process_frame
	var words:=PackedStringArray()
	for entry in v.cap_texts:words.append(entry.s)
	return " ".join(words)

func capture(label:String):
	if not images or frames=="" or label=="00-title":return
	RenderingServer.render_loop_enabled=true
	await super.capture(label)
	RenderingServer.render_loop_enabled=false

func check_strip(page:Control,label:String)->void:
	verify(v.z_index>page.z_index and v.mouse_filter==Control.MOUSE_FILTER_IGNORE and v.focus_mode==Control.FOCUS_NONE,label+" paint only")
	if not verify(v._windows.size()==1 and v.cap_texts.size()==2,label+" one warning with one action"):return
	var box:Rect2=v._windows[0]
	verify(Rect2(Vector2.ZERO,v.span).encloses(box),label+" within view")
	for entry in v.cap_texts:
		verify(entry.x>=box.position.x and entry.x+entry.w<=box.end.x+1. and entry.y<box.end.y,label+" text fits "+entry.s)
		verify(entry.px*root.size.y/v.span.y>=11.,label+" physical letter size "+entry.s)
	if page==w.wheel:return
	var scaled:=Rect2(box.position*v.units,box.size*v.units)
	verify(not page.areas.is_empty(),label+" live controls")
	for area in page.areas:
		var hit:=Rect2(area.rect.position*page.units,area.rect.size*page.units)
		verify(not hit.intersects(scaled),label+" clear of "+area.id)

func pages(size:Vector2i,scale:float)->void:
	root.size=size
	for canvas in [w.book,w.map,w.wheel,v]:canvas.interface_scale=scale
	var label:="%s-%d-%d-"%[shell.options.TIERS[shell.options.quality()],size.x,roundi(scale*100.)]
	await wait(3)
	w.pilot.reserve=42.
	w.pilot.emergency=true
	for page in ["desk","craft","build","inventory","reference","orders","grid"]:
		w.book.open(page)
		var text:=await frame()
		verify("O₂ critical" in text and "00:42" in text and "Release reserve" in text,label+page+" live oxygen "+text)
		check_strip(w.book,label+page)
		if page=="reference" or (size.x==960 and page=="craft"):await capture(label+page)
		w.book.close()
	w.map.open()
	await frame()
	check_strip(w.map,label+"atlas")
	await capture(label+"atlas")
	w.map.open_journal()
	await frame()
	check_strip(w.map,label+"journal")
	w.map.back()
	if w.map.visible:w.map.back()
	w.wheel.begin(false)
	await frame()
	check_strip(w.wheel,label+"wheel")
	if size.x==960:await capture(label+"wheel")
	w.wheel.dismiss()
	v.minimal=true
	var text:=await frame()
	verify("O₂ critical" in text and v._windows.size()==1,label+" minimal visor keeps the urgent action")
	v.minimal=false
	w.pilot.emergency=false
	w.pilot.reserve=900.

func return_dial()->void:
	var route=w.return_walk
	var alarm=v.exposure
	var p=w.pilot
	var point:Vector3=route.point
	var pin:Dictionary=p.pin
	var focus:Dictionary=w.focus
	var reading:Dictionary=alarm.read(w)
	for az in [0.,90.,180.,270.,360.]:
		var expected:=Vector2.RIGHT.rotated(-deg_to_rad(az))
		verify(alarm.return_needle(reading,az).is_equal_approx(expected),"Refill dial tracks the compass at %d°"%int(az))
	route.point=w.actor.position+Vector3(1,35,-1)
	verify(alarm.return_needle(alarm.read(w),0.)==Vector2.ZERO,"Do not aim at a valve directly above the player")
	route.point=point
	p.emergency=true
	verify(alarm.return_needle(alarm.read(w),0.)==Vector2.ZERO,"Release reserve takes priority over steering")
	p.emergency=false
	root.size=Vector2i(960,540)
	v.minimal=false
	v.duration=0.
	p.pin={"id":-201,"name":"Iron breccia","pos":w.actor.position+Vector3.BACK*117.}
	w.focus={"id":"sample-305","kind":"sample","item":"basalt","pos":w.actor.position+Vector3.FORWARD*28.}
	var tracked:Dictionary=p.pin.duplicate()
	var scanned:Dictionary=w.focus.duplicate()
	for scale in [1.,1.25]:
		v.interface_scale=scale
		await wait(3)
		var text:=await frame()
		verify("short on foot" in text and "Iron breccia" in text and w.item("basalt") in text,"Keep the air deficit, personal pin and scan separate")
		verify(tracked==p.pin and scanned==w.focus,"Steering does not move or clear either target")
		for i in v._windows.size():
			var panel:Rect2=v._windows[i]
			verify(Rect2(Vector2.ZERO,v.span).encloses(panel),"Return instruments stay on the visor")
			for j in i:verify(not panel.intersects(v._windows[j]),"Both bearings clear the oxygen warning and the gauge")
		await capture("return-%d"%roundi(scale*100.))
	await transport_option()
	# The Water and Air journey can require a turn, an elevation change and
	# a separate vehicle pin whilst the suit is showing a return deficit.
	for key in ["ice","frost","basalt"]:
		var bearing:=Vector3.FORWARD.rotated(Vector3.UP,-deg_to_rad(v._az-31.))
		w.focus={"id":"ridge-contact","kind":"frost" if key=="frost" else "seam","item":key,
			"pos":w.actor.position+bearing*1227.+Vector3.UP*80.}
		var method:String=w.book.Seam.method(w,key,true)
		for scale in [1.,1.25]:
			v.interface_scale=scale
			await wait(3)
			var words:=await frame()
			verify(method!="" and method in words and w.item(key) in words,"Show the full extraction method · "+words)
			verify("1.23 km" in words and "+80 m vertical" in words and "Turn left 31°" in words,"Keep elevation, range and turn")
			verify("Iron breccia" in words and "short on foot" in words and p.pin==tracked,"Keep the pin and air estimate")
			for i in v._windows.size():
				var box:Rect2=v._windows[i]
				verify(Rect2(Vector2.ZERO,v.span).encloses(box),"Distant seam inside visor")
				for j in i:verify(not box.intersects(v._windows[j]),"Distant seam clears instruments")
	v.interface_scale=1.
	v.minimal=true
	p.pin=pin
	w.focus=focus

func transport_option()->void:
	var f=w.freight
	var p=w.pilot
	var route=w.return_walk
	var alarm=v.exposure
	var position:Vector3=w.actor.position
	var tracked:Dictionary=p.pin.duplicate(true)
	var scanned:Dictionary=w.focus.duplicate(true)
	var previous:float=p.reserve
	var sprint:bool=p.sprinting
	var id:int=w.allocate()
	f.install({"id":id,"kind":"kestrel","pos":position+Vector3.LEFT*210.,"yaw":0})
	var rover=f.rover
	var pose:Transform3D=rover.transform
	p.reserve=320.
	p.sprinting=true
	var cab:Dictionary=alarm.read(w)
	verify("Valve walk short by 01:56   /   Kestrel" in cab.action and "Kestrel" in cab.action and "270°" in cab.action and "210 m" in cab.action,"Aim at a closer usable truck when walking back would run out of air")
	verify(alarm.return_needle(cab,0.).is_equal_approx(Vector2.LEFT),"The warning needle follows the vehicle")
	for scale in [1.,1.25]:
		v.interface_scale=scale
		var text:=await frame()
		verify("Kestrel" in text and "Valve walk short by 01:56" in text and "02:40" in text,"Sprinting changes the clock but retains the walking deficit")
		for i in v._windows.size():
			var box:Rect2=v._windows[i]
			verify(Rect2(Vector2.ZERO,v.span).encloses(box),"Transport bearing is inside the viewport")
			for j in i:verify(not box.intersects(v._windows[j]),"Transport option clears the other instruments")
	w.return_walk.valve=false
	verify("Airlock walk short by 01:56   /   Kestrel" in alarm.read(w).action,"Name the airlock before offering a reachable cab")
	w.return_walk.valve=true
	p.emergency=true
	verify("Release reserve" in alarm.read(w).action,"An available reserve still comes first")
	p.emergency=false
	f.energy=0.
	verify("Valve" in alarm.read(w).action,"A flat battery cannot offer a ride")
	f.energy=.5
	rover.transform=Transform3D(Basis(Vector3.RIGHT,PI),pose.origin)
	verify("Valve" in alarm.read(w).action,"Do not route to an overturned rover")
	rover.transform=pose
	p.reserve=70.
	verify("Valve" in alarm.read(w).action,"The truck is also out of walking range")
	p.reserve=0.
	verify("Kestrel" not in alarm.read(w).action,"The vehicle is not a source of air")
	p.reserve=470.
	verify("Walk to the valve" in alarm.read(w).action,"A walkable return retains its own guidance")
	verify(p.pin==tracked and w.focus==scanned and route.valve and route.seconds==436,"No replacement of pin, scan or walking destination")
	f.remove(id)
	p.sprinting=sprint
	p.reserve=previous

func oxygen()->void:
	var p=w.pilot
	var s=w.survival
	w.book.open("reference")
	var before:float=w.elapsed
	p.reserve=270.03
	await wait(11)
	verify(w.elapsed>before and p.reserve<270.,"Book keeps the colony clock and suit live")
	w.set_physics_process(false)
	var text:=await frame()
	verify("Low oxygen" in text and "oxygen station" in text,"30% reserve in manual")
	w.report("Assembly completed","Routine notice")
	v.radio("Routine transmission")
	v.read_survey()
	var selected:int=w.book.selected
	shell._pause()
	await wait(2)
	verify(paused and not v.is_visible_in_tree(),"No warning above Pause")
	shell._resume()
	text=await frame()
	verify("Low oxygen" in text and not "Routine" in text and w.book.visible and w.book.selected==selected,"Resume to the same page and warning")
	p.reserve=135.
	p.sprinting=true
	text=await frame()
	verify("Oxygen 15%" in text and "01:08" in text,"15% warning uses the live sprint rate")
	p.sprinting=false
	p.reserve=.1
	s.vitals(1.1,false)
	text=await frame()
	verify(text.count("No oxygen")==1 and "Health 99 ↓" in text and "Reach air" in text,"Loss of health supersedes the countdown "+text)
	s.vitals(6.,false)
	text=await frame()
	verify("Health 89 ↓" in text and v.headline=="Assembly completed","Damage updates without replacing routine notices")
	await capture("deprivation")
	w.book.close()
	text=await frame()
	verify(text.count("No oxygen")==1 and not "NO AIR" in text and "Health 89 ↓" in text,"Single live field alarm")
	await capture("field")
	v.minimal=true
	s.station=1
	verify((await frame()).is_empty(),"A connected hose stops deprivation")
	s.station=0
	w.actor.comfortable=true
	verify((await frame()).is_empty(),"No exposure in a breathable room")
	w.actor.comfortable=false
	w.unlimited=true
	verify((await frame()).is_empty(),"Unlimited mode has no suit alarm")
	w.unlimited=false
	p.emergency=true
	s.use_reserve()
	verify((await frame()).is_empty(),"Manual reserve clears the alarm immediately")
	p.health=100.
	p.reserve=900.
	w.return_walk.safe=true
	w.return_walk.urgent=true
	w.return_walk.valve=true
	var pin:Dictionary=p.pin.duplicate(true)
	w.return_walk.point=w.actor.position+Vector3.RIGHT*400.
	var warning:=await frame()
	verify("Reach the valve" in warning,"Bad return margin before the percentage alarm")
	verify("090°" in warning and "400 m" in warning,"Distant refill has a compass bearing and distance on the urgent strip")
	# Paid ice-mine return. A tank with 05:20 remaining cannot cover a
	# 07:16 walk. The shortfall must stay legible when the tank clock halves.
	w.return_walk.point=w.actor.position+Vector3.RIGHT*1050.
	w.return_walk.seconds=436
	p.reserve=320.
	warning=await frame()
	verify("05:20" in warning and "01:56 short on foot" in warning and "Reach the valve" not in warning,"Warn about the shortfall rather than promising a walk "+warning)
	verify("Valve" in warning and "090°" in warning and "1.05 km" in warning,"Keep the bearing beside the shortage")
	verify("01:56 short on foot" in w.return_walk.detail(w),"Equipment explains the same deficit")
	await return_dial()
	w.book.open("reference")
	await frame()
	# A headless display need not have a physical game window at startup.
	# Measure the live book at supported sizes before testing letter height.
	for size in [Vector2i(960,540),Vector2i(1920,1080)]:
		root.size=size
		for scale in [1.,1.25]:
			for canvas in [w.book,v]:canvas.interface_scale=scale
			await wait(3)
			var measured:=await frame()
			verify("01:56 short on foot" in measured and "1.05 km" in measured,"Preserve the full warning on the page")
			check_strip(w.book,"Walking deficit %s × %.2f"%[size,scale])
	for canvas in [w.book,v]:canvas.interface_scale=1.
	w.book.close()
	p.sprinting=true
	warning=await frame()
	verify("02:40" in warning and "01:56 short on foot" in warning,"Sprinting changes the active tank clock, not the available walking range")
	p.reserve=460.
	warning=await frame()
	verify("Walk to the valve" in warning and "short on foot" not in warning,"Give a walking instruction when the trip is still possible")
	p.sprinting=false
	p.reserve=320.
	w.return_walk.valve=false
	warning=await frame()
	verify("01:56 short on foot" in warning and "Airlock" in warning,"The same rule covers a distant airlock")
	w.return_walk.valve=true
	p.emergency=true
	warning=await frame()
	verify("01:56 short on foot" in warning and "Release reserve" in warning and p.reserve==320.,"Offer the fitted cartridge without spending it")
	p.emergency=false
	w.return_walk.point=w.actor.position+Vector3.RIGHT*400.
	p.health=5.
	p.reserve=0.
	w.return_walk.seconds=10
	warning=await frame()
	verify("3 s left" in warning and "Valve ~10 s" in warning and "090°" in warning and "Reach the valve" not in warning,"Do not promise a ten-second walk on three seconds of health")
	p.health=100.
	p.reserve=900.
	w.return_walk.valve=false
	w.return_walk.point=w.actor.position+Vector3.LEFT*1200.
	warning=await frame()
	verify("Reach the airlock" in warning and "270°" in warning and "1.20 km" in warning,"The airlock uses the same scale and bearing as a scan")
	verify(pin==p.pin,"Refill guidance does not take over a player pin")
	w.return_walk.update(w,true)

func valve()->void:
	var pos:Vector3=w.actor.position
	var frost:Dictionary=w.geo.nearest("frost",pos,1,"frost").front()
	var site:Dictionary=w.works.snap("oxy_station",frost.pos,0,false,0)
	var id:int=w.works._install(site)
	w.on_constructed([id])
	w.works.step(10.)
	w.pilot.reserve=24.
	w.book.open("life",{"id":id})
	verify("Reach the valve" in await frame(),"Remote panel cannot connect a hose")
	var valve_pos:Vector3=w.net_view.valve_at(id)
	if not valve_pos.is_finite():valve_pos=frost.pos+Vector3.UP
	w.actor.warp(valve_pos+Vector3.BACK)
	w.return_walk.update(w,true)
	w.book.rebuild()
	var text:=await frame()
	verify("Connect suit" in text and "Reach the valve" not in text,"Reachable valve follows the panel action")
	check_strip(w.book,"Station")
	await capture("station")
	w.book.close()
	w.work.select("link","power")
	w.work.start=id
	verify("Clear source" in v.exposure.read(w).get("action",""),"Unwind the active cable before offering Connect")
	w.work.cancel()
	w._target=id
	w.prompt=w.controls.hint("use")+"   Connect suit"
	w.pilot.pin={"id":-201,"name":"Other home","pos":pos}
	w.focus={"id":"sample-305","kind":"sample","item":"ore","pos":pos+Vector3.RIGHT}
	var pin:Dictionary=w.pilot.pin.duplicate()
	var focus:Dictionary=w.focus.duplicate()
	v.duration=0.
	text=await frame()
	verify(text.count("Connect suit")==1 and "Other home" not in text and "Turn " not in text,"Keep the valve dial clear of unrelated bearings")
	verify(v.exposure.return_needle(v.exposure.read(w),0.)==Vector2.ZERO,"Connection replaces the steering cue")
	# Scanning a recipe at the probe is intentional. Its result should
	# appear immediately even while the valve itself is the local action.
	var preferred:String=w.pilot.preferred
	w.pilot.preferred="ore"
	w.scan()
	text=await frame()
	verify("Connect suit" in text and w.item("ore") in text and "Other home" not in text,"A requested sweep beside the valve shows its contact without reviving old pins")
	verify(w.pilot.pin==pin and w.focus.item=="ore","Scanning at the station keeps the atlas pin separate")
	await capture("valve-scan")
	v.radio("There is enough ice here. Stop beside the valve and keep the suit hose connected while you fill the tank.",8.)
	text=await frame()
	verify("enough ice" in text and w.item("ore") in text and "Connect suit" in text,"Read a fresh valve scan during radio and oxygen alarms")
	for i in v._windows.size():
		var box:Rect2=v._windows[i]
		for j in i:
			verify(not box.intersects(v._windows[j]),"Keep scan, valve prompt, alarm and radio clear")
	v.radio_t=0.
	v.read_survey()
	text=await frame()
	verify(w.item("ore") not in text and "Connect suit" in text,"The dial clears again when the result fades")
	w.pilot.preferred=preferred
	w.focus=focus.duplicate()
	w.book.open("life",{"id":id})
	w.book.invoke("couple",false)
	w.book.close()
	w._target=0
	w.prompt=""
	w.survival.prepare({},true)
	w.net.step(.5)
	w.survival.supplied({})
	w.survival.vitals(.5,false)
	text=await frame()
	verify(w.survival.station==id and w.pilot.reserve>24. and "O₂ connected" in text,"A real hand fill takes over the visor")
	verify(not v.exposure.active and "Valve   ~" not in text and "Other home" not in text,"No return cue or unrelated pin while filling")
	w.book.open("life",{"id":id})
	verify((await frame()).is_empty() and w.book.current().verb=="Disconnect","Filling panel stays clear")
	await capture("filling")
	w.survival.disconnect_suit()
	w.book.rebuild()
	verify("Connect suit" in await frame(),"Early disconnect restores the available action")
	w.book.close()
	w.actor.warp(pos)
	w.pilot.reserve=900.
	w.return_walk.update(w,true)
	text=await frame()
	verify("Other home" in text and w.pilot.pin==pin and w.focus==focus,"Disconnect restores bearings without changing pin or focus")
	w.pilot.pin={}
	w.focus={}

func hazards()->void:
	v.minimal=true
	var s=w.survival
	var pos:Vector3=w.actor.position
	var press:int=w.works._install({"kind":"press","pos":pos+Vector3.RIGHT*26.,"yaw":0,"color":0})
	w.net.machines[press].heat=81.
	w.actor.warp(w.net.machines[press].pos+Vector3.UP)
	s.vitals(.5,false)
	var text:=await frame()
	verify("Hot surface" in text and "Move clear" in text and "Health" not in text,"Contact warns before injury")
	for i in 4:s.vitals(.5,false)
	text=await frame()
	verify("Health 98 ↓" in text,"Ongoing contact shows actual health")
	w.pilot.reserve=0.
	text=await frame()
	verify("No oxygen" in text and "Heat" in text and text.count("Health")==1,"Combined exposure has one health reading")
	w.actor.warp(pos)
	w.pilot.reserve=900.
	s.vitals(.5,false)
	verify((await frame()).is_empty(),"Moving clear removes contact alarm")
	s.converted=true
	s.grace=1800.5
	s.active_time(1.)
	v.notify("Routine","Details")
	v.read_survey()
	verify("Migration protection  30:00" in await frame(),"Migration warning survives a routine message and scan dismissal")
	v.exposure.tick(11.)
	verify((await frame()).is_empty(),"Early checkpoint clears")
	s.grace=120.
	verify("02:00" in await frame(),"Final two minutes remain visible")
	s.active_time(120.)
	verify("Protection ended" in await frame(),"Expiry makes loss of respawn explicit")
	s.protected_home=true
	verify((await frame()).is_empty(),"Home proof clears the warning")

func districts()->void:
	var d=w.districts
	var home:int=w.works._install({"kind":"hearth","pos":w.actor.position+Vector3.RIGHT*51.,"yaw":0,"color":0})
	d.admit(0,home)
	var h:Dictionary=d.homes[home]
	h.credit=1800.
	d._alarm(home,1)
	w.book.open("inventory")
	var first:=await frame()
	verify("Kits 30:00" in first and "Plan 1 kit" in first,"The supplied watch gives an early planning reminder in Pack")
	var held:Dictionary=w.pilot.cargo.duplicate()
	w.pilot.cargo.life_kit=1
	verify("Transfer 1 kit at Hearth" in await frame(),"Point to a kit already carried instead of suggesting another")
	w.pilot.cargo.clear()
	w.pilot.cargo.merge(held)
	v.exposure.tick(11.)
	verify("Kits 30:" not in await frame(),"The advisory leaves the visor after ten seconds")
	verify(FreightOrder.crew_route(w).is_empty(),"Do not add a freight action for a passing advisory")
	h.credit=600.
	d._alarm(home,2)
	v.exposure.tick(20.)
	var low:=await frame()
	verify("Kits 10:00" in low and "Deliver 1 kit" in low,"Low supply remains visible with the count to deliver")
	var route:=FreightOrder.crew_route(w)
	verify(route.get("home")==home and route.get("key")=="rack","Freight and visor agree on the low rack")
	h.air_stop=true
	verify("Restore water and power" in await frame(),"District oxygen outage")
	verify(FreightOrder.crew_route(w).get("key")=="life","Air failure takes priority over low supplies")
	h.refuge=true
	h.air_stop=false
	h.credit=0.
	d._alarm(home,3)
	var text:=await frame()
	verify("Hearth" in text and "restart" in text,"Shelter identifies the affected home and restart action")
	verify(FreightOrder.crew_route(w).get("key")=="restart","Shelter directs freight to recovery")
	verify("Bring 1 more kit" in text,"Shelter names the exact shortage")
	w.net.machines[home].stock.life_kit=1
	verify("Restore air, power and water" in await frame(),"A stocked, unproven cabin asks for utilities instead of more kits")
	w.net.machines[home].stock.erase("life_kit")
	w.survival.protected_home=false
	w.survival.grace=0.
	v.exposure.owns("Prove your home")
	text=await frame()
	verify("Bring 1 more kit" in text and "No respawn" in text,"Expiry during refuge keeps both the restart action and the consequence of death")
	check_strip(w.book,"Expiry during refuge")
	w.survival.grace=115.
	w.pilot.reserve=0.
	w.pilot.emergency=true
	w.survival._heat_delay=3.
	w.book.close()
	w.map.open()
	text=await frame()
	verify("No oxygen" in text and "Heat" in text and "Shelter" in text and "01:55" in text,"Concurrent alerts preserve the urgent action and both colony warnings")
	check_strip(w.map,"Concurrent alerts")
	await capture("concurrent")
	w.map.back()
	w.book.open("inventory")
	w.survival.protected_home=true
	w.pilot.reserve=900.
	w.survival._heat_delay=0.
	h.refuge=false
	h.alarm=0
	verify((await frame()).is_empty(),"Restored watch clears the warning")
	verify(FreightOrder.crew_route(w).is_empty(),"Clear the supply link with the warning")
	w.book.close()

func exercise():
	RenderingServer.render_loop_enabled=false
	await cold()
	shell.options.data.autosave=0
	shell.menu.world_seed=48211
	shell._start("campaign")
	if not await settle():finish();return
	w=shell.world
	v=w.visor
	w._descend(w.descent)
	v.capturing=true
	await oxygen()
	await pages(Vector2i(960,540),1.)
	await pages(Vector2i(960,540),1.25)
	await valve()
	if images:
		shell.options.set_preset(2)
		shell.options.render(root)
		shell.options.world_effects(w)
		await pages(Vector2i(960,540),1.25)
	await pages(Vector2i(1920,1080),1.25)
	await hazards()
	await districts()
	finish()
