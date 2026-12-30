extends "res://tests/frontier/rail_ride.gd"
## Paid campaign orders use the same directional wiring as other layouts.
## Use an isolated yard so both directions are tested before buying a belt.
const Sheet:=preload("res://scripts/frontier/ui/work_order.gd")
const Line:=preload("res://scripts/frontier/sim/first_line.gd")
const BeltKeys:=preload("res://scripts/frontier/ui/site_readout.gd")

func _belt_mouse(button:MouseButton)->void:
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=button
		e.pressed=down
		event(e)
		await wait(2)

func _projection_checks()->void:
	var eye:Camera3D=w.camera
	var basis:=eye.get_camera_transform()
	var step:Vector3=-basis.basis.z
	var right:=basis.basis.x
	var top:=basis.basis.y
	var p:=basis.origin+step*6.
	var window:=eye.get_viewport().get_visible_rect()
	var center:=eye.unproject_position(p)
	var span:=Rect2(center-Vector2(56.,56.),Vector2(112.,112.))
	var l:=p-right*20.
	var r:=p+right*20.
	var across:=BeltKeys.project_segment(eye,1.,span,l,r)
	var back:=BeltKeys.project_segment(eye,1.,span,r,l)
	verify(across.size()==2 and across[0].distance_to(center-Vector2(56.,0.))<.3 and across[1].distance_to(center+Vector2(56.,0.))<.3,"Clip a long quote to the visible area")
	verify(back.size()==2 and across.size()==2 and across[0].distance_to(back[1])<.3 and across[1].distance_to(back[0])<.3,"Changing the source reverses flow")
	var up:=BeltKeys.project_segment(eye,1.,span,p-top*20.,p+top*20.)
	verify(up.size()==2 and up[0].y>up[1].y and absf(up[1].x-center.x)<.3,"Vertical lifts retain their direction")
	verify(BeltKeys.project_segment(eye,1.,span,l+top*20.,r+top*20.).is_empty(),"No stripe along the edge for an offscreen line")
	var away:=basis.origin-step*2.
	verify(BeltKeys.project_segment(eye,1.,span,away-right,away+right).is_empty(),"Two points behind the camera")
	verify(BeltKeys.project_segment(eye,1.,span,p,p).is_empty(),"No marker on coincident endpoints")
	for scale in [1.,1.25]:
		var area:=Rect2(window.position/scale,window.size/scale)
		var cut:=BeltKeys.project_segment(eye,scale,area,away+right,p)
		var rev:=BeltKeys.project_segment(eye,scale,area,p,away+right)
		verify(cut.size()==2 and rev.size()==2 and cut[0].x>cut[1].x and area.grow(.2).has_point(cut[0]) and cut[1].distance_to(center/scale)<.3 and cut[0].distance_to(rev[1])<.3,"Turning past a support cannot mirror the quote at scale "+str(scale))

func exercise()->void:
	RenderingServer.render_loop_enabled=false
	await cold()
	seed(48211)
	if not await fresh(2):finish();return
	w=shell.world
	_projection_checks()
	var press:=site("press",at(42,15))
	var depot:=site("depot",at(54,15))
	if not press or not depot:finish();return
	w.actor.warp(at(48,26)+Vector3.UP*.4)
	w.sandbox=false
	w.unlimited=false
	w.career.era=1
	w.pilot.cargo={"plate":10,"frame":5,"wire":8,"cable":5}
	w.career.refresh(w)
	var kit=w.work
	await wait(18)
	await tap(KEY_T)
	if not await pick("belt"):finish();return
	for outward in [false,true]:
		var a:=press if outward else depot
		var z:=depot if outward else press
		if not await target(a):break
		if not outward:verify("start at the press output" in kit.subtitle,"Warn before choosing a depot as the source")
		await _belt_mouse(MOUSE_BUTTON_LEFT)
		if not verify(kit.start==a and kit.target==a and kit.problem.contains("input"),"Selected outlet stays visible"):break
		verify(["RMB","Clear source"] in BeltKeys.link_keys(w.controls,kit),"Mouse can release a chosen source")
		verify(kit.terminals.any(func(t):return t.get("id")==a and t.out),"Show actual outlet even with suggestions")
		if not await target(z):break
		verify(kit.title.contains(kit.port_label(a)+" → "+kit.port_label(z)),"Direction is explicit before purchase")
		verify(kit.terminals.any(func(t):return t.get("id")==z and not t.out),"Identify the receiving port")
		if not verify(kit.problem=="","Both orientations allowed  "+kit.problem):break
		verify(kit.subtitle.contains("start at the press")!=outward,"Explain depot feed only on the reversed belt")
		await capture("02-outbound" if outward else "01-reversed")
		if not await _stopped_bend(a,z,outward):break
		if not outward:
			await tap(KEY_G)
			verify(kit.via.size()==1 and ["RMB","Undo support"] in BeltKeys.link_keys(w.controls,kit),"Show how to undo a support near a terminal")
			await _belt_mouse(MOUSE_BUTTON_RIGHT)
			verify(kit.via.is_empty() and kit.start==a,"Undo keeps the selected outlet")
			await _belt_mouse(MOUSE_BUTTON_RIGHT)
			verify(not kit.start and w.net.links.is_empty(),"Change direction without buying anything")
		else:
			var path:=Line.trace(w.net)
			verify(path.get("depot")==depot and path.get("press")==press,"Preview direction agrees with installed line")
			w.book.open("desk")
			var reading:Dictionary=w.book.rows[0].details
			verify(reading.get("path")==path and reading.get("outage")==Line.outage(w.net,path),"Diagram uses the same line and power reading as its rows")
			if await pick("links"):
				verify(w.book.page=="links" and w.book.current().id=="belt","One missing leg opens Connect on Conveyor")
			w.book.close()
			var extra:=site_for_status()
			if extra:
				w.net.machines[extra].running=true
				var state:=Sheet._line_state(w,"press",path)
				verify(state.id==press and state.count==2 and not state.running,"Unrelated live press never lights this line")
	finish()

func _stopped_bend(a:int,z:int,pay:bool)->bool:
	var kit=w.work
	var n=w.net
	var before:Dictionary=w.pilot.cargo.duplicate()
	var prior:int=w.next_id
	var straight:={"kind":"belt","a":a,"b":z,"tier":kit.tier,"filter":kit.filter,"via":[]}
	var reason:String=w.works.validate_wire(straight)
	if not verify(reason.is_empty(),"A feasible alternative · "+reason):return false
	var path:PackedVector3Array=n.path("belt",a,z,straight.via)
	var bill:Dictionary=w.works.line_cost(straight)
	# A point on the far side of the receiving machine leaves the last
	# span cutting through the machine, as on the failed furnace route.
	var input:Vector3=n.port(z,"belt",false)
	var outside:Vector3=n.port(z,"belt",true)+Vector3.RIGHT*.85
	var points:=[outside]
	kit.via=points.duplicate()
	kit._timer=0.
	await wait(9)
	print("SUPPORT ",a," -> ",z," problem=",kit.problem," point=",outside," input=",input," path=",path," price=",bill)
	if not verify(kit.route_option() and not kit.reviewing_route() and kit.problem!="","Freehand span is blocked, automatic quote is available"):return false
	var manual:PackedVector3Array=kit.preview_path()
	verify(kit.path_blocked() and manual==kit._proposal.path and manual!=path and not manual.is_empty(),"Trace the blocked quote, never an unrequested alternative")
	var actions:Array=BeltKeys.link_keys(w.controls,kit)
	verify(actions[0][1]=="Preview auto" and actions[-1][1]=="Undo support" and not actions.any(func(pair):return pair[1]=="Connect"),"Blocked span offers a preview, not a purchase")
	await capture("05-blocked" if pay else "03-blocked")
	await _belt_mouse(MOUSE_BUTTON_LEFT)
	await wait(15)
	actions=BeltKeys.link_keys(w.controls,kit)
	if not verify(kit.reviewing_route() and kit.via==points and kit._proposal.path==path and kit.problem=="","The valid second quote keeps original supports"):return false
	verify(not kit.path_blocked() and kit.preview_path()==path,"Trace matches the route that will be paid")
	verify(kit._route.automatic and w.works.line_cost(kit._route)==bill and kit.subtitle.contains(w.goods(bill)),"Charge shown for exactly the new path")
	verify(actions.size()==2 and actions[0][1]=="Connect" and actions[-1][1]=="Restore points","Connect and Restore are separate")
	verify(w.next_id==prior and n.links.is_empty() and before==w.pilot.cargo,"Inspecting the alternative costs nothing")
	await capture("06-choice" if pay else "04-choice")
	if not pay:
		await _belt_mouse(MOUSE_BUTTON_RIGHT)
		await wait(7)
		verify(kit.preview_path()==manual,"Restoring bends restores the exact trace")
		verify(not kit.reviewing_route() and kit.route_option() and kit.via==points and kit.target==z and kit.start==a,"Restore the bend without releasing either port")
		await tap(KEY_E)
		await wait(15)
		if not await target(a):return false
		verify(not kit.reviewing_route() and kit.via==points and kit.start==a,"A changed target cancels the alternative")
		if not await target(z):return false
		verify(kit.route_option() and before==w.pilot.cargo and n.links.is_empty(),"Reacquire the original invalid route")
		await _belt_mouse(MOUSE_BUTTON_RIGHT)
		await wait(6)
		return verify(kit.via.is_empty() and kit.start==a and kit.target==z and kit.problem=="","Ordinary undo still removes one bend")
	# A changed preview never commits. Cancelled input preserves original
	# points even when the new quote can no longer be funded.
	w.pilot.cargo.erase("plate")
	await wait(9)
	actions=BeltKeys.link_keys(w.controls,kit)
	verify(kit.reviewing_route() and kit.problem.begins_with("Need ") and actions.size()==1 and actions[0][1]=="Restore points","Only restore when materials are missing")
	await tap(KEY_E)
	verify(not kit.path_blocked() and kit.preview_path()==path,"Insufficient stock does not invalidate a route")
	verify(n.links.is_empty() and w.next_id==prior,"Unfunded preview cannot reach Connect")
	w.pilot.cargo=before.duplicate()
	await wait(10)
	await tap(KEY_E)
	await wait(8)
	if not verify(n.links.has(prior) and not kit.reviewing_route() and kit.via.is_empty() and not kit.start,"Only a second explicit action buys the alternative"):return false
	verify(kit.preview_path().is_empty(),"Stop drawing after Connect")
	var line:Dictionary=n.links[prior]
	before.plate-=bill.plate
	return verify(line.path==path and line.cost==bill and line.automatic and line.a==a and line.b==z and w.pilot.cargo==before,"Purchased route matches the exact alternative and debit")

func site_for_status()->int:
	w.sandbox=true
	w.unlimited=true
	return site("press",at(42,34))
