extends "res://tests/frontier/kit_delivery.gd"
## Operate the first recorded freight route with local stock. Cold load
## the charging vehicle and the moving vehicle before its first handover.
var run_id:=0

func park_clear()->bool:
	var f=w.freight
	var d=f.transit
	var line:Dictionary=d.lines[run_id]
	if d.road_ahead(line).is_empty():return true
	var car=f.rover
	if not await inspect_station(f.vehicle) or not await pick("board"):return false
	await wait(15)
	if not verify(f.driving,"Back out of the recorded lane"):return false
	var origin:Transform3D=car.transform
	key(KEY_A,true)
	key(KEY_S,true)
	for i in 63:
		await wait(10)
		if absf((origin.affine_inverse()*car.position).x)>5.7:break
	key(KEY_A,false)
	key(KEY_S,false)
	key(KEY_SPACE,true)
	await wait(200)
	key(KEY_SPACE,false)
	print("BAY   ",_position(car),"   ",d.road_ahead(line,0.,false,50.))
	await tap(KEY_E)
	await wait(15)
	return verify(not f.driving and d.road_ahead(line,0.,false,50.).is_empty(),"Park off the haul road without rewriting the route")

func service()->bool:
	var d=w.freight.transit
	if not verify(d.lines.is_empty() and w.pilot.cargo.get("hauler")==1,"Arrive with an unspent kit"):return false
	print("EXCHANGE  ",w.actor.position,"  ",d.label(far_stop)," → ",d.label(local_stop),"  ice ",d.stock(far_stop,"ice"),"  destination stock ",d.stock(local_stop,"ice"),"  space ",d.room(local_stop,"ice"))
	if not verify(w.actor.position.distance_to(d.stops[far_stop].pos)<=22.,"Stand by the exchange"):return false
	await tap(KEY_TAB)
	if not await pick("dispatch") or not await pick("stop/"+str(far_stop)):return false
	if not await pick("new"):return false
	if not await pick("goods/ice"):return verify(false,"Select stored ice")
	if not await pick("target/"+str(local_stop)):return false
	if not verify(w.book.current().id=="confirm","Route quote available · "+w.book.current().description):return false
	await capture("151-freight")
	if not await pick("confirm"):return false
	if not verify(d.lines.size()==1 and not w.pilot.cargo.has("hauler"),"Commission one paid Tern"):return false
	if not verify(w.pilot.checklist.is_empty(),"Retire the satisfied drive kit list"):return false
	run_id=d.lines.keys()[0]
	var line:Dictionary=d.lines[run_id]
	var quote:Dictionary=d.running_cost(line,"ice")
	print("ROAD   %.1f m   %.1f s   %.3f kWh   reserve %.3f   %.1f/min"%[line.length,quote.seconds,quote.energy/3600.,quote.reserve/3600.,quote.rate])
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not await pick("charger"):return false
	if not verify(is_equal_approx(d.charger_kw(far_stop),4.8),"Increase exchange power"):return false
	await pad(JOY_BUTTON_X)
	await pad(JOY_BUTTON_X)
	if not verify(is_equal_approx(d.charger_kw(far_stop),2.4),"Limit charging to 2.4 kW"):return false
	await capture("152-throttle")
	await close_pages()
	return await park_clear()

func consign()->bool:
	var source:Vector3=w.works.sites[far_stop].pos
	cold_site=w.works.sites[w.works.nearest("digger",source)].pos
	if not await walk(frost(8,15),.65,false) or not await walk(frost(19,14),.65,false):return false
	await face(source+Vector3.UP*1.4)
	var charge:=0.
	for i in 12:
		var d=w.freight.transit
		var v:Dictionary=d.vehicles(run_id)[0]
		print("SOCKET  ",v,"  ",w.net.machines[far_stop].demand,"  ",w.net.machines[far_stop].status)
		if v.load>0 and v.get("battery_kj",0.)>1. and v.mode=="home":
			charge=v.battery_kj
			break
		if not await rest("1"):return false
	if not verify(charge>0.,"Charge from the remote solar and battery system"):return false
	await capture("153-feeder")
	if not await reload():return false
	var restored=w.freight.transit
	var rigged:Dictionary=restored.vehicles(run_id)[0]
	if not verify(rigged.battery_kj>=charge-.01 and is_equal_approx(restored.charger_kw(far_stop),2.4),"Resume a metered top-up"):return false
	return true

func unloading()->bool:
	var restored:=false
	for i in 22:
		var d=w.freight.transit
		var v:Dictionary=d.vehicles(run_id)[0]
		var line:Dictionary=d.lines[run_id]
		print("ROAD   ",i,"  ",v.mode,"  ",v.status,"  ",v.load," aboard  %.1f m  %.1f Wh   %.1f Wh used"%[v.s,v.get("battery_kj",0.)/3.6,v.get("used_kj",0.)/3.6],"   receipt ",line.delivered,"   store ",d.stock(local_stop,"ice"))
		if v.mode=="out" and not restored:
			var cargo_count:int=v.load
			var position:float=v.s
			var energy:float=v.battery_kj
			if not await reload():return false
			var copy:Dictionary=w.freight.transit.vehicles(run_id)[0]
			if not verify(copy.load==cargo_count and absf(copy.s-position)<20. and is_equal_approx(copy.battery_kj,energy),"Restore motion, cargo and return reserve"):return false
			restored=true
			continue
		if line.arrivals>0:
			if not verify(restored and line.delivered>0 and d.trips==1 and d.delivered.ice==line.delivered,"Unload the manifest exactly once"):return false
			if not verify(d.stock(local_stop,"ice")>=4+line.delivered,"Ice physically in receiving depot"):return false
			await tap(KEY_TAB)
			if not await pick("dispatch"):return false
			await pad(JOY_BUTTON_RIGHT_SHOULDER)
			await capture("154-proof")
			await close_pages()
			return true
		if not await rest("1"):return false
	return verify(false,"Automatic ice delivery")

func exercise():
	if not await join_campaign() or not stations():finish();return
	if w.freight.transit.lines.is_empty():
		if not await service() or not await consign():await close_leg(false);return
	else:run_id=w.freight.transit.lines.keys()[0]
	if "--plug" in OS.get_cmdline_user_args():await close_leg(true);return
	await close_leg(await unloading())
