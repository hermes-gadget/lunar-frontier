extends "res://tests/frontier/rail_ride.gd"
## Paid campaign orders use the same directional wiring as other layouts.
## Use an isolated yard so both directions are tested before buying a belt.
const Sheet:=preload("res://scripts/frontier/ui/work_order.gd")
const Line:=preload("res://scripts/frontier/sim/first_line.gd")

func exercise()->void:
	RenderingServer.render_loop_enabled=false
	await cold()
	seed(48211)
	if not await fresh(2):finish();return
	w=shell.world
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
		await tap(KEY_E)
		if not verify(kit.start==a and kit.target==a and kit.problem.contains("input"),"Selected outlet stays visible"):break
		verify(kit.terminals.any(func(t):return t.get("id")==a and t.out),"Show actual outlet even with suggestions")
		if not await target(z):break
		verify(kit.title.contains(kit.port_label(a)+" → "+kit.port_label(z)),"Direction is explicit before purchase")
		verify(kit.terminals.any(func(t):return t.get("id")==z and not t.out),"Identify the receiving port")
		if not verify(kit.problem=="","Both orientations allowed  "+kit.problem):break
		verify(kit.subtitle.contains("start at the press")!=outward,"Explain depot feed only on the reversed belt")
		await capture("02-outbound" if outward else "01-reversed")
		if not outward:
			await tap(KEY_ESCAPE)
			verify(not kit.start and w.net.links.is_empty(),"Change direction without buying anything")
		else:
			await tap(KEY_E)
			await wait(8)
			var path:=Line.trace(w.net)
			verify(path.get("depot")==depot and path.get("press")==press,"Preview direction agrees with installed line")
			var extra:=site_for_status()
			if extra:
				w.net.machines[extra].running=true
				var state:=Sheet._line_state(w,"press",path)
				verify(state.id==press and state.count==2 and not state.running,"Unrelated live press never lights this line")
	finish()

func site_for_status()->int:
	w.sandbox=true
	w.unlimited=true
	return site("press",at(42,34))
