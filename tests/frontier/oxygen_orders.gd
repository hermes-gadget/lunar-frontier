extends "res://tests/frontier/interface.gd"
## Isolated opening interface fixture. Seed the two installed projects only
## after verifying that the preview itself never takes payment.
const Job:=preload("res://scripts/frontier/sim/field_job.gd")
const HosePrompts:=preload("res://scripts/frontier/ui/site_readout.gd")

func _draw_check(label:String)->void:
	var b=w.book
	b.queue_redraw()
	await wait(5)
	await capture(label)
	var canvas:=Rect2(Vector2.ZERO,b.span).grow(1.)
	var valid:=true
	for i in b.areas.size():
		var box:Rect2=b.areas[i].rect
		valid=valid and canvas.encloses(box)
		for j in range(i):valid=valid and not box.intersects(b.areas[j].rect)
	verify(valid and b.areas.size()>8,label+" has distinct on-screen controls")
	for t in b.cap_texts:
		if str(t.s).ends_with("…") or not canvas.encloses(Rect2(t.x,t.y-b.strong.get_ascent(t.px),t.w,b.strong.get_height(t.px))):
			verify(false,label+" clipped "+t.s)
	verify(b.cap_texts.any(func(t):return "From scratch" in t.s and "4 ×" in t.s and "1 ×" in t.s),label+" shows the price from field recipes")

func _activate(id:String)->bool:
	var b=w.book
	b.queue_redraw()
	await wait(4)
	var box:=find_box(id)
	if not verify(box.has_area(),"Visible action "+id):return false
	if images:return await click(id)
	b._pointer_action(b.hit(box.get_center()))
	await wait(4)
	return true

func _ingredient(key:String)->bool:
	var b=w.book
	var method:="field_"+key
	if not await _activate("ingredient/field_oxy_housing/"+key):return false
	if not verify(b.current().id==method and b.tab==0,"Inspect "+key+" within the project"):return false
	if not await _activate("ingredient/"+method+"/ore"):return false
	await wait(18)
	if not verify(not b.visible and w.pilot.preferred=="ore" and w.resume_recipe==method,"Scan iron from "+key):return false
	w.pilot.cargo.ore=1
	w.career.refresh(w)
	verify("Resume" in w.career.advice(w) and w.item(key) in w.career.advice(w),"New iron resumes the nested "+key+" recipe")
	await tap(KEY_C)
	verify(b.page=="craft" and b.current().id==method,"Resume "+key)
	await tap(KEY_ESCAPE)
	if not verify(b.page=="craft" and b.current().id=="field_oxy_housing","Back to the housing"):return false
	w.pilot.cargo.erase("ore")
	b.rebuild()
	return true

func _services()->void:
	# Seed installed projects to inspect the hand-off without walking a route.
	var b=w.book
	w.work.cancel()
	var station:int=w.next_id
	var patch:Dictionary=w.geo.nearest("frost",w.actor.position,1,"frost")[0]
	var probe:Dictionary=w.works.snap("oxy_station",patch.pos,0,false,0)
	w.job_part="plate"
	w.resume_recipe="field_plate"
	w._recipe_path=[b.location().duplicate(true)]
	var issue:String=w.works.place([probe])
	if not verify(issue=="","Place a supplied station on a shallow-ice patch · "+issue):return
	verify(w.job_part=="" and w.resume_recipe=="" and w._recipe_path.is_empty(),"Installing a supplied station clears the unfinished recipe path")
	await tap(KEY_TAB)
	verify(b.current().id=="valve" and b.rows.any(func(e):return e.id=="next/hearth"),"Station first offers a real refill or shelter")
	var m:Dictionary=w.net.machines[station]
	var installed:bool=m.commissioned
	var saved_pin:Dictionary=w.pilot.pin.duplicate(true)
	m.commissioned=true
	b.rebuild()
	verify(b.current().id=="valve" and b.current().verb=="Mark valve","Orders identifies the active valve")
	m.tripped=true
	b.invoke("valve",false)
	verify(b.visible and b.current().verb=="Mark station" and w.pilot.pin==saved_pin,"A stale order cannot pin a failed valve as breathable")
	m.tripped=false
	m.commissioned=installed
	b.rebuild()
	if not await _activate("row/next/hearth"):return
	verify(Job.project(w)=="hearth" and b.current().id=="part/frame","Accepting the other project switches the bill")
	b.close()
	var cabin:={"kind":"hearth","pos":Vector3(0.,1.5,-38.),"yaw":2,"color":0}
	var id:int=w.next_id
	w.pilot.cargo=w.works.proposal([cabin]).cost.duplicate()
	issue=w.works.place([cabin])
	if not verify(issue=="","Add an uncommissioned cabin · "+issue):return
	await tap(KEY_TAB)
	if not await _activate("row/project/oxy_station"):return
	await wait(4)
	await capture("oxygen-services")
	var route:={"kind":"pipe","a":station,"b":id,"filter":"water","tier":1,"via":[]}
	var direct:String=w.works.validate_wire(route)
	var estimate:Dictionary=w.works.service_cost(id,station)
	var quote:int=w.works.line_cost(route).cable if not direct else -1
	verify(estimate.cable==quote and estimate.cable!=1,"Estimate actual route, or request projection · "+str(estimate)+" "+direct)
	verify(b.rows.any(func(e):return e.id=="part/cable" and e.details.quote==quote and e.readout!="0 / 1"),"Work order prices the installed water span")
	verify(b.rows.any(func(e):return e.id=="part/wire" and e.details.quote<0 and e.readout.ends_with("held")),"Unplaced power sites cannot promise one wire")
	verify(is_same(estimate,w.works.service_cost(id,station)) and not w.net.links,"Reuse a read-only quote until a site or link changes")
	if quote>0:verify(Job.parts(w).get("cable",0)>=quote,"The local fabrication bill includes the whole hose")
	var labels:=["ramp","valve","proof","line/solar","line/battery","hose","power","part/cable","part/wire"]
	for key in labels:
		var area:=find_box("row/"+key)
		verify(area.size.y>=40. and Rect2(Vector2.ZERO,b.span).encloses(area),"Compact service row "+key)
	verify(b.rows.any(func(e):return e.id=="proof" and e.name=="Respawn test" and e.readout=="After seal"),"The pressure seal has no two-minute proof countdown")
	if not await _activate("row/proof"):return
	verify(b.page=="life" and b.context.get("id")==id and b.current().id=="home","Inspect the right Hearth qualification remotely")
	await tap(KEY_ESCAPE)
	if not await _activate("row/part/cable"):return
	verify(b.page=="craft" and b.current().id=="field_cable","Inspect a water hose harness")
	await tap(KEY_ESCAPE)
	w.work.tier=2
	if not await _activate("row/hose"):return
	verify(not b.visible and w.work.tool=="link" and w.work.kind=="pipe" and w.work.filter=="water" and w.work.tier==1,"Every early hose selects water and the field tier")
	verify(w.work.pipe_label({"id":id})=="WATER","The hose callout names the water, not the gas in the suit")
	w.work.target=id
	w.work._wire_preview()
	verify("inlet" in w.work.problem and "station" in w.work.problem,"The cabin is the receiver, not the hose source")
	verify(HosePrompts.link_keys(w.controls,w.work)==[[w.controls.hint("back"),"Put away"]],"An inlet does not offer Pick source")
	var previously_inside:bool=w.actor.comfortable
	w.actor.comfortable=true
	w.work._wire_preview()
	var keys:Array=HosePrompts.link_keys(w.controls,w.work)
	verify("outside" in w.work.problem and keys==[[w.controls.hint("back"),"Stow hose to use airlock"]],"Leave the cabin before hooking up the station")
	w.actor.comfortable=previously_inside
	w.work.target=station
	w.work.problem=""
	w.work._wire_preview()
	verify(w.work.problem=="" and HosePrompts.link_keys(w.controls,w.work)[0][1]=="Pick source","Pick the exterior outlet normally")
	verify(w.career.era==0 and not w.survival.proven(),"Uncommissioned homes cannot qualify")
	w.work.cancel()
	var array:Dictionary=w.works.snap("solar",w.geo.ground(Vector2(42.,15.)),0,false,0)
	w.pilot.cargo=w.works.proposal([array]).cost.duplicate()
	issue=w.works.place([array])
	if not verify(issue=="","Install a disconnected array · "+issue):return
	await tap(KEY_TAB)
	verify(b.rows.any(func(e):return e.id=="line/solar" and e.verb=="Add array"),"Can still add generation if the first array is shaded or offline")
	verify(b.rows.any(func(e):return e.id=="line/solar" and e.readout=="1 built" and "Unlinked" in e.note and "Power leads" in e.description),"Offer the lead before implying another array is needed")
	if not await _activate("row/line/solar"):return
	verify(b.page=="build" and b.current().id=="solar","Return to the power estimate and site preview")
	b.close()
	var bank:Dictionary=w.works.snap("battery",w.geo.ground(Vector2(42.,27.)),0,false,0)
	w.pilot.cargo=w.works.proposal([bank]).cost.duplicate()
	issue=w.works.place([bank])
	if not verify(issue=="","Install the bank for a power estimate · "+issue):return
	var latest:Dictionary=w.works.service_cost(id,station)
	verify(not is_same(estimate,latest) and latest.wire>=3,"Estimate all three power branches · "+str(latest))
	verify(not w.net.links,"Reviewing the estimate connects no lines")
	var old_stage:int=w.hab.seal_stage(id)
	var original:Dictionary=w.net.machines[id].life.duplicate(true)
	w.hab.set_stage(id,4)
	b.open("desk")
	for pair in [[0.,"Pending"],[23.5,"23 / 60 s"],[60.,"Bank 0 / 60 s"],[98.6,"Bank 38 / 60 s"],[120.,"Passed"]]:
		w.net.machines[id].life.seconds=pair[0]
		b.rebuild()
		verify(b.rows.any(func(e):return e.id=="proof" and e.readout==pair[1]),"Separate generation and bank readings at "+str(pair[0]))
	b.close()
	w.net.machines[id].life=original
	w.hab.set_stage(id,old_stage)
	for path in [["proof",0,"life","water"],["proof",1,"life","power"],["proof",2,"life","home"],["shade",1,"shift","1"],["gear",0,"inventory","gas"],["gear",2,"inventory","health"]]:
		b.open("desk")
		b.Manual.article(b,path[0],path[1])
		await pad(JOY_BUTTON_X)
		verify(b.page==path[2] and b.current().get("id")==path[3],"Manual opens "+path[2]+" / "+path[3])
		b.close()
	# Save on the final tenth of a second before a zero-air casualty, with
	# the hand pump already connected and its next dispatch due.
	w.set_physics_process(false)
	w.actor.warp(w.net_view.valve_at(station)+Vector3.FORWARD*1.9)
	w.pilot.reserve=0.
	w.pilot.health=100./600.
	w.net._pending=.4
	w._sim_dt=.09
	w.survival.connect_suit(station)
	if not verify(w.survival.station==station and shell._save("quick",true),"Save a connected station at the suffocation boundary"):return
	await shell._load("quick")
	if not verify(shell.world!=w and is_instance_valid(shell.world),"Cold restore the live valve"):return
	w=shell.world
	await wait(4)
	if not verify(is_instance_valid(w),"Restored hose prevents an unearned fatality"):return
	verify(w.survival.station==station and w.pilot.reserve>=22. and w.pilot.health>0.,"First dispatch after reload supplies oxygen before health loss")
	await _service_readings(id,station)

func _hose_feedback(home:int,station:int,expected:String)->void:
	var kit=w.work
	var stock:Dictionary=w.pilot.cargo.duplicate(true)
	var count:int=w.net.links.size()
	kit.select("link","pipe")
	kit.target=home
	kit._wire_preview()
	verify("Hose linked" in kit.title and kit.port_label(station) in kit.title and kit.port_label(home) in kit.title,"The installed hose identifies the physical terminals")
	verify(kit.problem=="" and expected in kit.subtitle,"Show the live hose state · "+expected)
	verify(HosePrompts.link_keys(w.controls,kit)==[[w.controls.hint("back"),"Put away"]],"Stow after connecting instead of retracing the line")
	kit.start=station
	kit._wire_preview()
	verify(kit.problem=="" and expected in kit.subtitle and not kit.can_add_support(),"An existing pair is not a support or a failed build")
	verify(HosePrompts.link_keys(w.controls,kit)==[[w.controls.hint("back"),"Clear source"]],"Leave the existing hose with the current binding")
	kit.undo_step()
	kit.target=station
	kit._wire_preview()
	verify(HosePrompts.link_keys(w.controls,kit)[0][1]=="Pick source","The station can still feed another home")
	kit.cancel()
	verify(stock==w.pilot.cargo and count==w.net.links.size(),"Checking a link never charges another harness")

func _valve_changes(station:int)->void:
	var b=w.book
	var pos:Vector3=w.actor.position
	var prior:Dictionary=w.pilot.pin.duplicate(true)
	var air:float=w.pilot.reserve
	var probe:Dictionary=w.net.machines[station]
	# The live launch branch advances the yard with allow_suit=false.
	w.survival.prepare({},true)
	verify(w.net.life_reading(station).docked,"An attached hose requests compression")
	w.survival.prepare({},false)
	verify(not w.net.life_reading(station).docked and not w.survival.source and w.survival.station==station,"A launch suspends the request without detaching the hose")
	w.survival.prepare({},true)
	verify(w.net.life_reading(station).docked and w.pilot.reserve==air,"Returning to the valve resumes demand without free air")
	b.open("life",{"id":station})
	b.choose(0)
	verify(b.current().verb=="Disconnect","The restored hose can be released")
	w.survival.disconnect_suit()
	b.invoke("couple",false)
	verify(b.visible and not w.survival.station,"A stale Disconnect cannot reconnect a released hose")
	b.rebuild()
	verify(b.current().verb=="Connect","A live valve is still in reach")
	w.survival.connect_suit(station)
	b.invoke("couple",false)
	verify(b.visible and w.survival.station==station,"A stale Connect cannot release a new hose")
	w.survival.disconnect_suit()
	w.survival.prepare({},true)
	w.pilot.reserve=w.pilot.capacity()
	b.rebuild()
	verify(b.current().get("disabled",false) and b.current().verb=="Tank full","No Connect action for a full tank")
	w.pilot.reserve=air
	w.actor.warp(pos+Vector3.RIGHT*30.)
	for flag in ["tripped","enabled","commissioned"]:
		b.rebuild()
		verify(b.current().verb=="Mark valve","A distant working coupling can be marked")
		probe[flag]=not probe[flag]
		b.invoke("couple",false)
		verify(b.visible and w.pilot.pin==prior and b.current().verb=="Mark station","Only a service marker after a change to "+flag)
		probe[flag]=not probe[flag]
	w.net.held[station]=true
	b.rebuild()
	verify(b.current().verb=="Mark station","A held probe is not a refill destination")
	w.net.held.erase(station)
	b.rebuild()
	b.invoke("couple",false)
	verify(not b.visible and w.pilot.pin.get("pos")==w.net_view.valve_at(station),"The life panel marks the same coupling as Equipment")
	verify(w.pilot.reserve==air and not w.survival.station,"Inspecting a remote valve transfers no air")
	w.pilot.pin=prior
	w.actor.warp(pos)

func _local_lead(home:int,station:int,hose:int)->void:
	var b=w.book
	var eye:Vector3=w.camera.position
	var old_pos:Vector3=w.actor.position
	var prior:Dictionary=w.pilot.pin.duplicate(true)
	var goods:Dictionary=w.pilot.cargo.duplicate(true)
	var count:int=w.net.links.size()
	var near:Vector3=w.works.site_pin(home).pos
	w.actor.warp(near)
	w.camera.position=near+Vector3.UP*1.6
	b.open("life",{"id":station})
	var slot:int=b.rows.find_custom(func(row):return row.id=="home_lead")
	if verify(slot>=0,"Offer the supplied Hearth end of a long cable at the ramp"):
		b.choose(slot)
		verify(b.current().details.hose==hose and b.current().verb=="Start here","Quote a cable for the actual hose pair")
		w.camera.position+=Vector3.RIGHT*50.
		b.invoke("home_lead",false)
		verify(not w.work.tool and b.visible,"Recheck local range before selecting the cable")
		w.camera.position=near+Vector3.UP*1.6
		verify(w.net.water_split(hose,0),"Close the selected hose without replacing it")
		b.invoke("home_lead",false)
		verify(not w.work.tool and b.visible,"A stale lead cannot start on a closed valve")
		b.rebuild()
		verify(not b.rows.any(func(row):return row.id=="home_lead"),"No local start until the feed is open")
		verify(w.net.water_split(hose,100),"Restore water flow")
		var line:Dictionary=w.net.links[hose]
		var head:float=line.head
		line.head=-1.
		b.rebuild()
		verify(not b.rows.any(func(row):return row.id=="home_lead"),"A blocked rise is not a power-only repair")
		line.head=head
		w.net.held[home]=true
		b.rebuild()
		verify(not b.rows.any(func(row):return row.id=="home_lead"),"A held Hearth cannot start a local cable")
		w.net.held.erase(home)
		b.rebuild()
		for i in b.rows.size():
			if b.rows[i].id=="home_lead":b.choose(i);break
		b.invoke("home_lead",false)
		verify(w.work.tool=="link" and w.work.kind=="power" and w.work.start==home,"Start at the local Hearth without installing a line")
		verify(w.pilot.pin==prior and w.net.links.size()==count and w.pilot.cargo==goods,"No remote purchase or pin change")
		w.work.cancel()
	if b.visible:b.close()
	w.actor.warp(old_pos)
	w.camera.position=eye

func _service_readings(home:int,station:int)->void:
	# Use the installed sites from the restored campaign. Freeze the clock
	# between real dispatches so the terrain cannot change the sample.
	w.set_physics_process(false)
	w.works.step(20.)
	_valve_changes(station)
	w.hab.set_stage(home,4)
	var b=w.book
	var net=w.net
	var panel:int=w.works.nearest("solar",w.actor.position)
	var bank:int=w.works.nearest("battery",w.actor.position)
	var cabin:Dictionary=net.machines[home]
	cabin.life.note="Restore grid power to Hearth"
	cabin.life.seconds=0.
	cabin.kw=3.07
	net.machines[station].kw=.35
	net.clock=44.
	net.grid.evaluate(net,.5,0.)
	b.open("life",{"id":home})
	verify(b.rows.any(func(e):return e.id=="power" and "Isolated" in e.note and e.verb=="Run cable" and e.aux=="Craft wire"),"An isolated home needs leads, not a sunlight forecast")
	b.close()
	var hose:int=w.allocate()
	var issue:String=net.wire(hose,"pipe",station,home,"water")
	if not verify(issue=="","Run a water supply · "+issue):return
	_hose_feedback(home,station,"Check power at both ends")
	if not verify(net.wire(w.allocate(),"power",bank,home)=="","Wire the reserve first"):return
	net.machines[bank].charge=.75
	net.grid.evaluate(net,.5,0.)
	_hose_feedback(home,station,"Check power at "+w.work.port_label(station))
	var storage:Dictionary=b.LifePanel.circuit(w,home)
	verify(storage.reason=="Storage only" and "Stored" in storage.reserve and cabin.powered,"Stored energy can run the load without live generation")
	for site in [home,station]:
		if site==station:
			net.grid.evaluate(net,.5,1.)
			_local_lead(home,station,hose)
		issue=net.wire(w.allocate(),"power",panel,site)
		if not verify(issue=="","Run a power lead · "+issue):return
	# A closer but unconnected array must not override the working circuit.
	var spare:int=w.works._install({"kind":"solar","pos":cabin.pos+Vector3.RIGHT*12.,"yaw":0,"color":0})
	w.actor.warp(net.machines[spare].pos+Vector3.FORWARD*3.)
	net.machines[bank].charge=0.
	net.grid.evaluate(net,.5,0.)
	var grid:int=cabin.bus
	if not verify(grid!=net.machines[spare].bus and net.machines[station].bus==grid,"Two distinct grids under test"):return
	b.open("desk")
	verify(b.rows.any(func(e):return e.id=="proof" and "Ridge shadow" in e.note and "3.42 kW" in e.note and e.readout=="Pending"),"A shadow explains the deficit without awarding test time")
	verify(b.rows.any(func(e):return e.id=="line/solar" and e.readout=="2 built" and "0.00 kW" in e.note and "Ridge shadow" in e.note),"A shaded Hearth grid names the installed output without counting an isolated array")
	verify(b.rows.any(func(e):return e.id=="power" and e.readout=="Linked" and e.details.grid==grid and "Bank empty" in e.description and e.verb=="Forecast"),"Power leads remain linked while the bank is empty")
	verify(b.rows.any(func(e):return e.id=="part/wire" and e.details.quote==0 and e.verb=="Recipe"),"An unrelated array adds no wire shortfall")
	verify(b.rows.any(func(e):return e.id=="hose" and e.readout=="Linked" and e.verb=="Inspect"),"Identify the hose independently of water flow")
	if not await _activate("row/power"):return
	if not verify(b.page=="grid" and net.machines.get(int(b.current().get("id",0)),{}).get("bus")==grid,"Orders opens this Hearth’s power forecast before Foundations"):return
	verify(int(b.rows[0].id)==spare and b.selected>0,"The forecast selects Hearth over a nearer isolated array")
	verify(b.powerinst._switch==1 and b.powerinst._focus_id=="p/cursor","Forecast opens the timeline at its reading, not the terminal list")
	b.move_focus(Vector2i.RIGHT)
	verify(b.powerinst._cursor==1,"Step through predicted generation with Right")
	b.accept("p/sw/0")
	verify(b.powerinst._switch==0,"The network view is still selectable")
	b.back()
	verify(b.page=="desk" and b.current().id=="power","Back restores the connected power row")
	if not verify(net.water_split(hose,0),"Close an installed valve"):return
	b.rebuild()
	verify(b.rows.any(func(e):return e.id=="hose" and e.note=="Valve closed" and e.readout=="Linked"),"A closed valve is distinct from a missing hose")
	if not await _activate("row/hose"):return
	verify(b.page=="life" and b.subject()==station and b.current().id=="valve/"+str(hose),"Inspect the closed valve at its source")
	b.close()
	_hose_feedback(home,station,"Valve closed")
	b.open("life",{"id":home})
	verify(b.rows.any(func(e):return e.id=="lead" and e.verb=="Run cable" and e.aux=="Craft wire"),"Connected homes can still extend the circuit or make wire")
	for i in b.rows.size():
		if b.rows[i].id=="power":b.choose(i);break
	verify(b.current().id=="power" and b.current().verb=="Forecast" and "Ridge shadow" in b.current().note,"The power reading explains the shaded circuit")
	b.accept()
	verify(b.page=="grid" and net.machines.get(int(b.current().get("id",0)),{}).get("bus")==grid,"Life support opens the same circuit forecast")
	verify(b.powerinst._switch==1 and b.powerinst._focus_id=="p/cursor" and b.powerinst._cursor==0,"Reopening Forecast from Life support restores the timeline at Now")
	b.close()
	cabin.kw=6.
	net.grid.evaluate(net,.5,1.)
	var shortfall:Dictionary=b.LifePanel.circuit(w,home)
	verify(shortfall.reason=="Installed power short" and "4.60 kW peak" in shortfall.note,"Even full sunlight cannot cover an undersized installation")
	cabin.kw=1.
	net.grid.evaluate(net,.5,1.)
	b.open("desk")
	var produced:String="%.2f kW"%net.machines[panel].generation
	verify(net.machines[spare].generation>0. and net.machines[panel].generation>0. and b.rows.any(func(e):return e.id=="line/solar" and produced in e.note and ("Grid %03d"%grid) in e.note and "Ridge shadow" not in e.note),"The live Sundial row counts only generation reaching the home circuit")
	b.close()
	var charging:Dictionary=b.LifePanel.circuit(w,home)
	verify(charging.reason=="" and "Charging" in charging.reserve and cabin.life.seconds==0.,"Positive surplus reports real charging without changing proof")
	net.machines[bank].enabled=false
	net.machines[bank].charge=.75
	net.grid.evaluate(net,.5,1.)
	verify(b.LifePanel.circuit(w,home).reserve=="Bank offline","A disconnected breaker keeps stored charge out of the usable reserve")

func exercise()->void:
	RenderingServer.render_loop_enabled=false
	await cold()
	seed(48211)
	if not await fresh():finish();return
	w=shell.world
	var b=w.book
	b.capturing=true
	b.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	b.size=Vector2(1920.,1080.)
	var original:Dictionary=w.pilot.cargo.duplicate()
	w.pilot.pin={"name":"Camp","pos":w.actor.position+Vector3.RIGHT*6.,"id":-1}
	var pin:Dictionary=w.pilot.pin.duplicate(true)
	verify(Job.project(w)=="oxy_station" and w.pilot.cargo.get("ration",0)==5,"Independent oxygen and five landing rations")
	verify(Job.station_plan(w).missing=={"ore":4,"basalt":1},"Housing, frame and filter yields give the advertised raw bill")
	await tap(KEY_TAB)
	if not verify(b.page=="desk" and b.current().id=="part/frame" and b.current().readout=="0 / 1","Focus the station frame"):finish();return
	for scale in [1.,1.25]:
		b.interface_scale=scale
		await _draw_check("oxygen-"+str(roundi(scale*100.)))
	if not await _activate("row/project/hearth"):finish();return
	verify(Job.project(w)=="hearth" and b.current().id=="part/frame" and b.current().readout=="0 / 4","Click switches to shelter")
	if not await _activate("row/project/oxy_station"):finish();return
	verify(Job.project(w)=="oxy_station" and b.current().readout=="0 / 1","Click restores the station bill")
	if not await _activate("row/part/oxy_housing"):finish();return
	verify(b.page=="craft" and b.tab==0 and b.current().id=="field_oxy_housing","Direct project recipe")
	await capture("oxygen-housing")
	if not await _ingredient("plate") or not await _ingredient("wire"):finish();return
	await tap(KEY_ESCAPE)
	if not verify(b.page=="desk" and b.current().id=="part/oxy_housing","Back to the original Orders row"):finish();return
	if not await _activate("row/materials"):finish();return
	verify(b.page=="plan" and b.current().details.plan.missing=={"ore":4,"basalt":1},"Live bill matches the station quote")
	if not await _activate("bill_scan/basalt"):finish();return
	verify(not b.visible and w.resume_recipe=="field_filter","Basalt points to the filter recipe")
	await tap(KEY_C)
	verify(b.current().get("id")=="field_filter","Resume filters")
	await tap(KEY_ESCAPE)
	if not verify(b.page=="plan" and b.current().id=="bill","Back retains the station bill"):finish();return
	await tap(KEY_ESCAPE)
	if not await _activate("row/frost"):finish();return
	await wait(15)
	verify(not b.visible and w.pilot.preferred=="frost" and w.focus.get("item")=="frost","Survey shallow ice from Orders")
	verify(w.pilot.pin==pin and w.pilot.cargo==original and w.ops.forge.is_empty(),"Browsing and scanning preserve the map pin, pack and suit queue")
	w.survival.select_project("oxy_station")
	w.pilot.cargo.ore=2
	w.career.refresh(w)
	verify(w.career.objective(w)=="You can craft a frame","Two iron trigger the first frame lesson")
	w.pilot.cargo=Job.project_bill(w)
	w.career.refresh(w)
	await tap(KEY_TAB)
	if not verify(b.current().id=="install" and b.current().details.machine=="oxy_station","Complete station kit offers placement"):finish();return
	await _draw_check("oxygen-place")
	await tap(KEY_ENTER)
	verify(not b.visible and w.work.tool=="place" and w.work.kind=="oxy_station" and w.works.sites.is_empty(),"Enter starts an unpaid station preview")
	await _services()
	finish()
