extends "res://tests/frontier/console_matrix.gd"
## Inspect the first industrial order and the corresponding live machine.
## Supplies a local bill and survey, then operates through the visible controls.
## Use tools/replay.sh for physical captures. The default test also works headless.
# Sample the actual drawing, including the nominal type and hit rectangles.
# Changing only ui_scale in the capture record must fail this regression.
func _instrument(label:String,page:String,expected:Dictionary={})->void:
	await _plate(label,page)
	if not w.book.compact_instrument():return
	var record:=await sample_panel(label)
	if not verify(record.coverage.texts=="copy_calls" and record.units!=null,"Measured "+label):return
	verify(record.min_target_px>=110.*record.units-.1 and record.min_gap_px>=20.*record.units-.1,"Full-size seats and clearance "+label)
	verify(find_box("back").has_area(),"Back remains reachable "+label)
	var labels:={}
	for t in record.texts:
		if t.s=="Objectives":verify(not labels.has(t.s),"Single Objectives tab")
		labels[t.s]=int(t.size)
	if label=="08-tray":
		verify(labels.keys().any(func(t):return t.ends_with("× 4")),"The stocked press retains its output count")
	if label=="02-breaker":
		verify(labels.has("Breaker closed") and not labels.keys().any(func(t):return t.begins_with("Drawing now ")),"Compact shows live draw once")
	verify(not labels.keys().any(func(t):return "…" in t),"No truncated readings "+label)
	expected["Back"]=44
	for key in expected:
		verify(labels.get(key,0)>=roundi(expected[key]*record.ui_scale),"Scaled "+key+" on "+label+suffix)

func _press()->void:
	var b=w.book
	var origin:Vector3=w.actor.position+Vector3.RIGHT*18.
	var press:int=w.works._install({"kind":"press","pos":origin,"yaw":0,"color":0})
	if not verify(w.net.configure(press,"press")=="","Mount the structural frame die"):return
	var array:int=w.works._install({"kind":"solar","pos":origin+Vector3.BACK*10.,"yaw":0,"color":0})
	if not verify(w.net.wire(w.allocate(),"power",array,press)=="","Power the press"):return
	var m:Dictionary=w.net.machines[press]
	m.stock={"ore":6,"frame":4}
	w.net.step(w.net.cycle_seconds(m)*.5)
	if not verify(m.progress>0. and m.stock.get("frame")==4,"Running press and a stocked tray"):return
	for scale in scales:
		_size(scale)
		b.open("station",{"id":press})
		await _instrument("07-press","station",{"Feed throat":40,"Inputs":40,"Trace supply":40})
		b.accept("face/zone/2")
		await _instrument("08-tray","station",{"Output stock":40,"Transfer":40})
		if b.compact_instrument():
			await tap(KEY_RIGHT)
			await _instrument("09-rates","station",{"Reading 2 / 3":40})
			verify(b.context.face_page==1 and b.context.face_focus==2,"Rates keep tray focus")
			await tap(KEY_LEFT)
			verify(b.context.face_page==0,"Previous returns to tray stock")
		b.close()

func _progress()->void:
	# The depot receipt is a flag. Deliberately keep output and handover
	# different so a label backed by the wrong counter fails visibly.
	var b=w.book
	w.net.produced={"ore":1,"frame":5}
	w.career.counts.stored=1
	w.career.deliveries={"frame":3,"tiles":2}
	for scale in scales:
		_size(scale)
		b.open("orders")
		if not verify(b.current().id=="make/press","Select the first unmet objective"):return
		await _instrument("10-progress","orders",{"5 / 12":44,"Received":44,"Frames   3 / 12":40,"Tiles   2 / 8":40})
		if b.compact_instrument():
			# Requirements is long, while Pack has a short seat. Neither may
			# be squeezed when the confirmation prompt follows focus.
			for i in 5:
				await tap(KEY_RIGHT)
				if i==2 or i==4:
					var route:="Requirements" if i==2 else "Pack"
					verify(b.detail_focus==i,"Move focus to "+route)
					await _instrument("14-requirements" if i==2 else "15-pack","orders",{route:40})
			await tap(KEY_ESCAPE)
			await tap(KEY_LEFT)
			await _instrument("11-index","orders",{"Objectives":38})
			await pad(JOY_BUTTON_A)
			verify(b.current().id=="make/press" and b.context.oc_leaf=="detail","Pad restores the same objective")
			await tap(KEY_DOWN)
			await _instrument("12-belt","orders",{"Belt tool":40})
			await tap(KEY_DOWN)
			await _instrument("13-delivery","orders",{"View shipment":40})
			await tap(KEY_ESCAPE)
			verify(b.context.oc_leaf=="index" and b.current().id=="goal/delivery","Back retains shipment focus")
			# Switch from mouse paging to keyboard and pad without clicking a row.
			await wait(5)
			await click("oc/ipage/0")
			await wait(5)
			verify(b.selected==0 and find_box("oc/row/"+str(b.current().id)).has_area(),"Previous page selects a visible goal")
			await click("oc/ipage/1")
			await wait(5)
			verify(b.selected==3 and find_box("oc/row/goal/delivery").has_area(),"Forward page selects the shipment")
			await tap(KEY_ENTER)
			verify(b.current().id=="goal/delivery" and b.context.oc_leaf=="detail","Enter uses the new page")
			await tap(KEY_UP)
			await pad(JOY_BUTTON_DPAD_RIGHT)
			await pad(JOY_BUTTON_DPAD_RIGHT)
			verify(b.current().readout=="DONE" and b.OrdersCompact.confirm_target(b,b.current())=="next/aux","Completed belt tool still has a reachable secondary action")
		b.close()

func exercise():
	RenderingServer.render_loop_enabled=false
	await cold()
	seed(48211)
	if not await fresh():finish();return
	w=shell.world
	w.career.era=1
	w.career.deliveries.clear()
	var b=w.book
	var compact_count:=0
	for scale in scales:
		_size(scale)
		b.open("orders")
		if b.compact_instrument():compact_count+=1
		await _instrument("00-first-use","orders",{"Foundations":60,"Mining kits":40,"All goals":40})
		if not b.compact_instrument():
			var first:=await sample_panel("wide-haul-label")
			verify(first.texts.any(func(t):return t.s=="Orders and mining targets"),"The Haul estimate description fits beside Compare")
		await tap(KEY_ENTER)
		verify(b.page=="seam" and b.current().id.begins_with("kit/"),"Enter opens the pictured kit list")
		b.back()
		b.secondary()
		verify(b.page=="seam" and b.current().id=="pulse","Second action still selects the seam survey")
		b.close()
	var strike:Dictionary=w.geo.nearest("ore",w.actor.position,1,"seam")[0]
	w.actor.warp(surface(strike.pos+Vector3.BACK*5.)+Vector3.UP*.09,0.,-.12)
	await wait(34)
	var site:Dictionary=w.works.snap("digger",strike.pos,0,false,0)
	w.pilot.cargo=w.works.proposal([site]).cost.duplicate()
	var id:int=w.next_id
	var error:String=w.works.place([site])
	if not verify(error=="" and w.net.machines.has(id),"Place the first mine: "+error):finish();return
	await wait(45)
	w.set_physics_process(false)
	for scale in scales:
		_size(scale)
		b.open("orders")
		for i in b.rows.size():
			if b.rows[i].id=="mine/ore":b.choose(i);break
		await _instrument("01-foundations","orders",{"Foundations":60,"Ore mined":34,"Pending":44,"Frames   0 / 12":40,"Tiles   0 / 8":40})
		b.close()
		b.open("station",{"id":id})
		await _instrument("02-breaker","station",{"REAR":34,"Rear breaker":40,"Operation":40,"Connect power":40,"No cable":34})
		verify(b.context.get("face_focus")==8 and b.context.get("face_zone")==3,"Isolated mine leads to its own breaker")
		if scale==1.:await tap(KEY_ENTER)
		else:b.accept("face/act/mains")
		await wait(4)
		verify(not b.visible and w.work.tool=="link" and w.work.kind=="power" and w.work.start==id,"Connect power begins at the inspected machine")
		w.work.cancel()
		b.open("station",{"id":id})
		for i in 3:
			b.accept("face/zone/"+str(i))
			await _instrument(["03-hopper","04-drive","05-outlet"][i],"station",{"Operation":40,"Drawing now":34,"Drive speed":34})
		if b.compact_instrument():
			b.accept("face/pager/tools")
			await _instrument("06-tools","station",{"Meter":36,"Haul estimate":36,"Pin on visor":36})
		b.accept("face/zone/0")
		b.accept("face/act/feed")
		await wait(4)
		verify(not b.visible and w.work.tool=="link" and w.work.kind=="belt" and w.work.start==id,"Start belt uses this mine as the source")
		w.work.cancel()
		b.open("station",{"id":id})
		b.accept("face/recipes")
		await wait(5)
		verify(b.page=="configure","Keep recipes within reach")
		b.close()
	await _press()
	await _progress()
	verify(examined==9*scales.size()+7*compact_count,"Every order and machine view was inspected")
	finish()
