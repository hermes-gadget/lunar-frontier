extends "res://tests/frontier/transactions.gd"
## Disposable stock. Exercise the book's real action paths without rendering.

func exercise():
	await cold()
	seed(48211)
	if not await fresh(1):finish();return
	w=shell.world
	works=w.works
	at(42,15)
	w.pilot.cargo=works.cards.kestrel.cost.duplicate()
	if not verify(works.place([piece("kestrel")])=="","Place rover"):finish();return
	w.pilot.cargo=works.cards.depot.cost.duplicate()
	var depot:int=w.next_id
	if not verify(works.place([piece("depot",Vector3.RIGHT*10.)])=="","Place depot"):finish();return
	await wait(160)
	w.actor.position=foundation+Vector3(5.,0.,6.)
	await wait(12)
	_pack_review()
	_transfer_review(depot)
	_trip_review(depot)
	_reserve_review()
	await _food_review()
	_unplug()
	finish()

func _unplug()->void:
	var f=w.freight
	var g=w.net.grid
	f.energy=.985
	f.charging=true
	f.use_reserve=true
	g.dock(456,.27,true,[457])
	if not verify(works.can_remove(f.vehicle)=="","A nearly full rover can be packed"):return
	works._erase(f.vehicle)
	verify(not g.plug and g.shore_need==0. and not g.draw_reserve and not f.charging,"Packing cancels outstanding shore demand immediately")

func _pick(key:String)->bool:
	var b=w.book
	var index:int=b.rows.find_custom(func(row):return row.id==key)
	if not verify(index>=0,"Find "+key):return false
	b.choose(index)
	return true

func _pack_review()->void:
	var b=w.book
	w.pilot.cargo={}
	for key in w.net.items:
		if not w.net.items[key].fluid:w.pilot.cargo[key]=1
	w.pilot.cargo.wire=4
	w.pilot.checklist={"item":"wire","n":4}
	w.pilot.health=62.
	b.open("inventory")
	if not _pick("stack/ration"):return
	verify(b.current().verb=="Eat indoors" and b.current().get("disabled",false) and b.current().aux.contains("Drop"),"A sealed helmet changes the food action but keeps the stack accessible")
	b.secondary()
	verify(b.current().aux.begins_with("Confirm") and w.pilot.cargo.ration==1,"A disabled meal can still be set aside")
	b.change_tab(1)
	if not _pick("health"):return
	verify(b.current().get("disabled",false) and b.current().verb=="Eat indoors","Equipment explains why the meal is blocked")
	b.accept()
	verify(w.pilot.health==62. and w.pilot.cargo.ration==1,"A disabled meal spends no rations")
	b.change_tab(-1)
	if not _pick("stack/wire"):return
	verify(b.rows.size()>b.capacity and b.current().details.goal==4,"Dense pack shows the tracked requirement")
	b.secondary()
	verify(b.current().aux.begins_with("Confirm") and w.pilot.cargo.wire==4,"Drop requires review")
	b.adjust(1)
	b.adjust(-1)
	b.secondary()
	verify(w.pilot.cargo.wire==4,"Restoring an amount cannot restore consent")
	b.change_tab(1)
	b.change_tab(-1)
	if not _pick("stack/wire"):return
	b.secondary()
	verify(w.pilot.cargo.wire==4,"Tab round trip cancels drop")
	b.manifest.control(b,"sort")
	verify(b.current().id=="stack/wire" and not b.context.has("drop_confirm"),"Re-sort follows wire but cancels drop")
	b.secondary()
	w.pilot.cargo.wire=3
	b.secondary()
	verify(w.pilot.cargo.wire==3 and not b.context.has("drop_confirm"),"Stale confirmation rejected")
	b.secondary()
	b.secondary()
	verify(w.pilot.cargo.wire==2,"Fresh pair drops exactly one")
	w.pilot.charge=1.
	w.pilot.reserve=w.pilot.capacity()
	w.pilot.cargo.erase("cartridge")
	w.pilot.cargo.erase("oxygen_pack")
	b.change_tab(1)
	verify(b.current().id=="cell" and b.current().disabled,"Full battery stays focusable")
	w.pilot.charge=.5
	b.accept()
	verify(w.pilot.cargo.cell==1 and not b.current().disabled,"Disabled action cannot spend after a live change")
	b.accept()
	verify(not w.pilot.cargo.has("cell") and b.current().disabled,"Fit once and disable")
	if not _pick("gas"):return
	verify(b.current().verb=="Find air" and not b.current().get("disabled",false),"A gas cartridge is not suit air. Offer a safe source instead")
	var reserve:float=w.pilot.reserve
	b.accept()
	verify(not b.visible and w.pilot.reserve==reserve and w.pilot.preferred=="frost","Scan for shallow ice without spending or filling")
	b.close()

func _transfer_review(depot:int)->void:
	var b=w.book
	var rover:int=w.freight.vehicle
	w.pilot.cargo={}
	w.pilot.checklist={"item":"plate","n":6}
	w.freight.cargo={"plate":1}
	w.net.machines[depot].stock={"plate":2}
	var crate:int=w.next_id
	w.make_cache({"plate":3},w.actor.position+Vector3.LEFT*2.)
	b.open("inventory")
	b.change_tab(-1)
	if not _pick("collect"):return
	var review:String=b.current().description
	verify(review.contains("Kestrel %03d"%rover) and review.contains("Depot %03d"%depot) and review.contains("Case %03d"%crate),"Review all contributing holds")
	if not _pick("near/"+str(crate)):return
	var pos:Vector3=w.caches[crate].pos
	w.caches[crate].pos+=Vector3.RIGHT*30.
	b.accept()
	verify(b.page=="inventory","Expired source cannot open")
	w.caches[crate].pos=pos
	b.rebuild()
	if not _pick("near/"+str(crate)):return
	b.accept()
	if not _pick("stack/plate"):return
	verify(b.title=="Field case %03d"%crate,"Transfer keeps the selected case number")
	b.accept("all")
	w.caches[crate].stock.plate=4
	b.accept()
	verify(w.pilot.cargo.is_empty(),"All cannot take a newly enlarged stack")
	w.pilot.reserved_kg=w.pilot.load_limit
	b.rebuild()
	verify(b.current().disabled,"Tool mass disables take")
	w.pilot.reserved_kg=0.
	b.accept()
	verify(w.pilot.cargo.is_empty(),"Previously disabled take cannot spend")
	b.manifest.control(b,"quick")
	verify(w.pilot.cargo=={"plate":4} and crate not in w.caches,"Quick move removes empty case")
	b.open("transfer",{"id":depot})
	w.net.machines[depot].limits.plate=3
	b.change_tab(1)
	if not _pick("stack/plate"):return
	b.accept("all")
	w.net.machines[depot].limits.plate=5
	b.accept()
	verify(w.pilot.cargo.plate==4,"Changed intake cannot silently enlarge a move")
	b.accept()
	verify(w.pilot.cargo.plate==1 and w.ops.stock(depot).plate==5,"Fresh move respects intake")
	b.open("transfer",{"id":rover})
	if not _pick("stack/plate"):return
	b.accept()
	verify(w.pilot.cargo.plate==2 and w.freight.cargo.is_empty(),"Take from parked Kestrel")
	b.close()

func _trip_review(depot:int)->void:
	var b=w.book
	var f=w.freight
	w.pilot.checklist={}
	w.pilot.cargo={"cell":2,"silica":1}
	f.cargo={"basalt":3,"silica":2}
	w.net.machines[depot].stock={"wire":1}
	b.open("vehicle",{"id":f.vehicle})
	if not _pick("trip"):return
	b.accept()
	if not _pick("trip_item/wire"):return
	verify(b.current().verb=="" and b.current().aux=="","The nearby depot is informational")
	if not _pick("trip_item/cell"):return
	b.accept()
	verify(b.page=="transfer" and b.tab==1 and b.current().id=="stack/cell","Pack-only row opens Store on the reviewed cell")
	b.back()
	verify(b.current().id=="trip_item/cell" and w.pilot.cargo.cell==2,"Review preserves parent and stock")
	if not _pick("trip_item/silica"):return
	verify(b.current().verb=="Take" and b.current().aux=="Store","Both directions available")
	b.secondary()
	verify(b.tab==1 and b.current().id=="stack/silica","Store the matching material")
	b.back()
	b.accept()
	verify(b.tab==0 and b.current().id=="stack/silica","Take the matching material")
	b.back()
	f.cargo.erase("silica")
	b.accept()
	verify(b.context.has("trip_cargo") and b.current().verb=="Store","A stale Take cannot become Store or select basalt")
	b.accept()
	if not verify(b.current().id=="stack/silica","New Store review"):return
	b.manifest.control(b,"quick")
	verify(f.cargo=={"basalt":3,"silica":1} and w.pilot.cargo=={"cell":2},"Quick move affects only the reviewed material")
	b.close()

func _food_review()->void:
	var b=w.book
	var p=w.pilot
	var loop:=RenderingServer.render_loop_enabled
	var scale:float=b.interface_scale
	var rendering:=root.disable_3d
	var window:=root.size
	var canvas:=root.content_scale_size
	var mode:=root.content_scale_mode
	var ticks:bool=w.is_physics_processing()
	w.set_physics_process(false)
	root.disable_3d=true
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	RenderingServer.render_loop_enabled=true
	b.capturing=true
	p.cargo={"produce":4,"meal":2,"ration":3}
	p.health=33.0000000000456
	b.open("inventory")
	for size in [Vector2i(960,540),Vector2i(1920,1080)]:
		root.content_scale_size=size
		root.size=size
		for zoom in [1.,1.25]:
			b.interface_scale=zoom
			for food in ["produce","meal","ration"]:
				if not _pick("stack/"+food):continue
				b.queue_redraw()
				await process_frame
				await process_frame
				var cap:="Indoors   %d / 100"%(68 if food=="produce" else 100)
				var now:Array=b.cap_texts.filter(func(t):return t.s=="Health   33 / 100")
				var after:Array=b.cap_texts.filter(func(t):return t.s==cap)
				var why:="%s · %s × %s"%[food,size,zoom]
				if not verify(now.size()==1 and after.size()==1,"Two readings on the selected food · "+why):continue
				verify(now[0].x+now[0].w<after[0].x and after[0].x+after[0].w<=b.span.x and after[0].y+after[0].px<b.amount_area.position.y,"Health fits above Drop · "+why)
				verify(b.cap_texts.any(func(t):return t.s=="Eat indoors") and b.cap_texts.any(func(t):return t.s=="Drop qty"),"Separate a blocked serving from the drop amount · "+why)
	verify(p.health_points()==33 and p.cargo=={"produce":4,"meal":2,"ration":3},"Previewing leaves every serving in the pack")
	b.close()
	b.capturing=false
	b.interface_scale=scale
	root.size=window
	root.content_scale_mode=mode
	root.content_scale_size=canvas
	root.disable_3d=rendering
	RenderingServer.render_loop_enabled=loop
	w.set_physics_process(ticks)

func _reserve_review()->void:
	var b=w.book
	var p=w.pilot
	p.emergency=true
	p.reserve=p.capacity()-.5
	w.career.era=2
	b.open("inventory")
	b.change_tab(1)
	if not _pick("gas"):return
	verify(b.current().get("disabled",false) and b.current().verb=="Tank full" and b.current().aux=="Tank upgrade","Disable release alone when no second fits")
	p.reserve=p.capacity()-300.
	b.accept()
	verify(p.emergency and b.current().details.gain==300,"Closed action cannot spend after live breathing")
	p.reserve+=22.5
	b.accept()
	verify(p.emergency and b.current().details.gain==277,"A refill changes the review before spending")
	b.accept()
	verify(not p.emergency and p.reserve==p.capacity(),"Fresh partial release fills once")
	b.close()
