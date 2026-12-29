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
	if not await _activate("row/hose"):return
	verify(not b.visible and w.work.tool=="link" and w.work.kind=="pipe" and w.work.filter=="water","Early hose selects only water")
	verify(w.work.pipe_label({"id":id})=="WATER","The hose callout names the water, not the gas in the suit")
	w.work.target=id
	w.work._wire_preview()
	verify("inlet" in w.work.problem and "station" in w.work.problem,"The cabin is the receiver, not the hose source")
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
