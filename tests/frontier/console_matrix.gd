extends "res://tests/frontier/panel_metrics.gd"
## Representative 2.2 screens at the actual viewport and two type sizes.
## The optional late half uses an operator-supplied COPY of a legacy game.
## Isolated screenshots and control bounds only, never campaign evidence.
var scales:=[1.,1.25]
var suffix:=""
var examined:=0
var reading_units:={}

func capture(label:String):
	if label in ["00-title","01-site","02-descent"]:return
	await super.capture(label)

func _size(value:float)->void:
	w.book.interface_scale=value
	w.visor.interface_scale=value
	suffix="-%03d"%roundi(value*100.)

func _plate(label:String,page:="")->void:
	await wait(8)
	var name:=label+suffix
	if not verify(page==w.book.page if w.book.visible else page=="","Open "+page+" for "+label+" on "+w.book.page):return
	var r:Dictionary=await sample_panel(name)
	if not verify(r.coverage.texts=="copy_calls" and r.texts.size()>=3,"Measure actual "+name):return
	var instrument=w.book
	# A minimum width once silently flattened the entire upper half of
	# Interface size on 4:3. Check the actual type in the rendered window.
	if page in ["desk","build","craft","inventory","life","district"] and r.window[1]>=540:
		var hints:Array=r.texts.filter(func(t):return t.s in ["WASD","Ctrl A","Enter","Select","Q E","Filter","Esc"])
		verify(not hints.is_empty() and hints.all(func(t):return t.px>=11.99),"Readable keys in "+name)
		if label=="06-equipment":
			for cap in ["Q","E"]:
				verify(r.texts.any(func(t):return t.s==cap and t.px>=11.99),"Read the "+cap+" tab at "+name)
		if label=="03-build":
			for slot in 10:
				verify(r.texts.any(func(t):return t.s==str(slot) and t.px>=11.99),"Read hotbar slot "+str(slot)+" in "+name)
		if label=="05-pack":
			for key in ["WASD","Filter","Sort","Ctrl A"]:
				verify(r.texts.any(func(t):return t.s==key),"Pack shortcut "+key+" in "+name)
		if label in ["02-orders","03-build","04-craft","05-pack"]:
			for t in r.texts:
				if "…" in t.s:verify(false,"Clipped opening label "+t.s+" in "+name)
		if label in ["03-build","04-craft"]:verify(hints.any(func(t):return t.s=="Enter"),"Visible primary key in "+name)
		if r.window[0]>=960:
			for a in r.areas:
				verify(minf(a.w,a.h)>=29.99,"At least 30 px for "+a.id+" in "+name)
		if r.window[0]*3==r.window[1]*4:
			if suffix=="-100":reading_units[label]=r.units
			elif suffix=="-125":verify(r.units>reading_units.get(label,INF)*1.08,"Larger 4:3 page in "+name)
	if page in ["station","grid"] or (page=="orders" and instrument.compact_instrument()):
		var spare:=maxf(0,instrument.span.x-1920.)
		var back:=find_box("back")
		var edge:float=instrument.span.x-back.end.x
		if spare>2.:
			verify(edge>=spare*.5+20. and edge<=spare*.5+75.,"Back at the right edge of the centred instrument · "+name+" · "+str(edge))
			verify(instrument.hit(Vector2(4.,instrument.span.y*.5)).is_empty() and instrument.hit(Vector2(instrument.span.x-4.,instrument.span.y*.5)).is_empty(),"No interaction on the side masks")
			verify(r.texts.all(func(t):return t.x+t.w>=spare*.5*r.units-1.),"Capture text inside the instrument · "+name)
		verify(back.has_area() and instrument.hit(back.get_center()).get("id")=="back","Return target in place · "+name)
	if label in ["02-orders","10-services"]:
		var chosen:Dictionary=instrument.current()
		var caption:String=chosen.verb
		if caption in ["Select","Open"]:caption+=" "+chosen.name
		verify(r.texts.any(func(t):return t.s=="Enter") and r.texts.any(func(t):return t.s==caption),"Name the focused action on the keyboard strip · "+name+" · "+caption)
		# Headless probes use a 64px display. Check physical size on the real window.
		for key in ["↑ ↓","Select","← →","Tools","Enter"]:
			var minimum:=26 if key in ["Select","Tools"] else 24
			verify(r.texts.any(func(t):return t.s==key and t.size>=minimum and (r.window[1]<540 or t.px>=12.)),"Legible keyboard strip · "+name+" · "+key)
	if label=="04-craft":
		var right_edge:=0.
		for id in ["ten_less","prev","amount","next","ten_more"]:
			var control:=find_box(id)
			verify(control.has_area() and control.position.x>right_edge,"Quantity ordered from minus ten to plus ten · "+id+" · "+name)
			right_edge=control.end.x
		verify(r.texts.any(func(t):return t.s=="↑ ↓") and r.texts.any(func(t):return t.s=="← →"),"Recipe and run bindings · "+name)
	if label=="06-equipment":
		verify(instrument.current().id=="gas" and r.texts.any(func(t):return t.s=="No reserve"),"Complete suit reserve status · "+name)
	if label=="03-build":
		var wording:=PackedStringArray()
		for item in r.texts:wording.append(item.s)
		var names:=" ".join(wording)
		for key in w.book.current().details.bill:
			verify(names.contains(w.item(key)),"Read the complete "+w.item(key)+" label in "+name)
		for key in ["Z","Rotate","R"]:
			verify(key in wording,"Complete turn control "+key+" in "+name)
			verify(r.texts.any(func(t):return t.s==key and t.size>=24),"Readable turn control "+key+" in "+name)
	if label=="08-station":
		verify(r.texts.any(func(t):return t.s.contains("Connect") and t.s.contains("s to full by hand")),"Hand generator shows time remaining · "+name)
	if label=="11-array":
		var visor=w.visor
		var sight:=Rect2(visor.center-Vector2(44.,34.),Vector2(88.,68.))
		for panel in visor._windows:
			verify(not panel.intersects(sight),"Clear alignment guides near reticle · "+name+" "+str(panel))
		for text in ["Structural frame","Fused glass","Aluminium wire","Rotate","Lock","Height","Precision"]:
			verify(r.texts.any(func(t):return t.s.contains(text)),"Projection shows "+text+" · "+name)
	if label=="15-programme":
		var goal:Dictionary=w.book.current()
		if goal.id in ["flight/mars","flight/trial","orbital"] and goal.readout!="DONE":
			var pad:=int(goal.details.get("subject",0))
			if pad>0 and (goal.id!="flight/mars" or w.port.flights>=2):
				var hold:String=w.port._launch_hold(pad)
				if hold!="":
					verify(r.texts.any(func(t):return t.s.contains(hold)),"Opening objective names the launch hold "+hold+" · "+name)
	if label=="10-services":
		verify(r.texts.any(func(t):return t.s.contains("1 harness / 24 m")),"Hose cost stays legible · "+name)
	if page!="":
		verify(r.areas.size()>0 and r.targets_offscreen==0,"Clickable, on-screen controls · "+name+" · "+str(r.targets_offscreen))
		var overlaps:=[]
		for i in w.book.areas.size():
			var a:Dictionary=w.book.areas[i]
			for j in i:
				var b:Dictionary=w.book.areas[j]
				if a.id=="scroll-thumb" and b.id=="scroll-track":
					verify(b.rect.grow(.1).encloses(a.rect) and w.book.hit(a.rect.get_center()).get("id")==a.id,"Drag thumb wins inside its own rail")
					continue
				var box:Rect2=a.rect if page=="desk" else a.rect.grow(-.05)
				if box.intersects(b.rect):overlaps.append([a.id,b.id,a.rect.intersection(b.rect)])
		verify(overlaps.is_empty(),"Separate hit areas · "+name+" · "+str(overlaps.slice(0,5)))
	verify(r.texts_past_right==0,"Right edge clear · "+name)
	examined+=1
	print("VIEW ",name,"  ",r.window,"  ",r.page,"  ",r.ui_scale,"  quality ",w.quality,"  targets ",r.areas.size())
	await capture(name)
	if images and frames!="":
		# Canvas stretching can expose a logical texture size. Read
		# the captured bitmap, the same pixels seen by the reviewer.
		var saved:=Image.load_from_file(frames.path_join(name+".png"))
		verify(saved and saved.get_size()==DisplayServer.window_get_size(),"Physical PNG size "+name)

func _opening()->void:
	seed(48211)
	if not await fresh():return
	w=shell.world
	for s in scales:
		_size(s)
		await _plate("01-visor")
		for entry in [[KEY_TAB,"02-orders","desk"],[KEY_B,"03-build","build"],[KEY_C,"04-craft","craft"],[KEY_I,"05-pack","inventory"]]:
			await tap(entry[0])
			await _plate(entry[1],entry[2])
			if entry[0]==KEY_I:
				await tap(KEY_E)
				await tap(KEY_DOWN)
				await _plate("06-equipment","inventory")
			await tap(KEY_ESCAPE)
	# Install the two utilities on their real terrain, with supplied parts.
	var frost:Dictionary=w.geo.nearest("frost",w.actor.position,1,"frost")[0]
	var sources:=[]
	for item in [["oxy_station",frost.pos],["hearth",w.geo.ground(Vector2(0,-34))]]:
		var part:Dictionary=w.works.snap(item[0],item[1],0,false,0)
		w.pilot.cargo=w.works.proposal([part]).cost.duplicate()
		sources.append(w.next_id)
		var err:String=w.works.place([part])
		if not verify(err=="","Mount "+item[0]+" "+err):return
	var valve:Vector3=w.net_view.valve_at(sources[0])
	if not valve.is_finite():valve=frost.pos+Vector3.UP
	w.actor.warp(w.geo.ground(Vector2(valve.x,valve.z-2.))+Vector3.UP*.1)
	await wait(40)
	await face(valve)
	w.pilot.reserve=180.
	w.pilot.health=42.
	w.visor.duration=0.
	for s in scales:
		_size(s)
		await _plate("07-valve")
		w.book.open("life",{"id":sources[0]})
		await _plate("08-station","life")
		w.book.close()
		w.book.open("life",{"id":sources[1]})
		await _plate("09-home","life")
		w.book.close()
		await tap(KEY_TAB)
		await _plate("10-services","desk")
		await tap(KEY_ESCAPE)
		w.work.select("place","solar")
		await look(0.,-.19)
		await wait(30)
		await _plate("11-array")
		w.work.cancel()
		await face(valve)
	verify(examined==11*scales.size(),"Complete opening sample · "+str(examined))

func _probe_plot()->void:
	var b=w.book
	if b.compact_instrument():
		if not await click("p/sw/1"):return
		await wait(7)
	var plot:=find_box("p/plot")
	if not verify(plot.has_area(),"Timeline covers the active instrument"):return
	var hi:int=b.powerinst._series.generation.size()-1
	if not verify(hi>=1,"Timeline populated"):return
	if not await click("p/plot"):return
	verify(absi(b.powerinst._cursor-roundi(.5*hi))<=1,"Click the centre of the timeline")
	var down:=InputEventMouseButton.new()
	down.button_index=MOUSE_BUTTON_LEFT
	down.button_mask=MOUSE_BUTTON_MASK_LEFT
	down.position=root.get_final_transform()*(plot.get_center()*b.units)
	down.global_position=down.position
	down.pressed=true
	event(down)
	await wait(2)
	for part in [.14,.86]:
		var move:=InputEventMouseMotion.new()
		move.button_mask=MOUSE_BUTTON_MASK_LEFT
		move.position=root.get_final_transform()*(Vector2(plot.position.x+plot.size.x*part,plot.get_center().y)*b.units)
		move.global_position=move.position
		move.relative=move.position-down.position
		move.screen_relative=move.relative
		event(move)
		await wait(2)
		verify(absi(b.powerinst._cursor-roundi(part*hi))<=1,"Scrub to %.0f%% of the timeline · %s / %s"%[part*100.,b.powerinst._cursor,hi])
	down.pressed=false
	down.button_mask=0
	event(down)
	await wait(3)
	verify(not b._grid_drag,"Release timeline drag")

func _late()->void:
	await shell._load("quick")
	if not await settle():return
	w=shell.world
	w.set_physics_process(false)
	var id:int=w.works.nearest("press",w.actor.position)
	home=w.works.nearest("hearth",w.actor.position)
	if not verify(id and home and w.career.era>=3,"Genuine populated colony"):return
	verify(w.survival.converted and w.survival.grace>0.,"Legacy safety clock")
	print("COLONY ",w.career.name_for()," ",w.works.sites.size()," sites · ",w.career.crew," crew")
	var at:Vector3=w.works.sites[id].pos
	var found:=false
	for d in [Vector3.BACK,Vector3.FORWARD,Vector3.RIGHT,Vector3.LEFT]:
		w.actor.warp(surface(at+d*5.)+Vector3.UP*.12)
		w.set_physics_process(true)
		await wait(22)
		await face(at+Vector3.UP*1.3)
		await wait(14)
		w.set_physics_process(false)
		if w._target==id:found=true;break
	if not verify(found,"Observe a real press in the settlement"):return
	for s in scales:
		_size(s)
		await _plate("12-press-world")
		for row in [["station",id,"13-press"],["grid",0,"14-power"],["orders",0,"15-programme"],["life",home,"16-service"],["district",home,"17-watch"]]:
			w.book.open(row[0],{"id":row[1]})
			await _plate(row[2],row[0])
			if row[0]=="grid":await _probe_plot()
			if row[0]=="district":
				w.book.change_tab(1)
				await _plate("18-territory","district")
			w.book.close()
	verify(examined==7*scales.size(),"Complete late sample · "+str(examined))

func exercise():
	RenderingServer.render_loop_enabled=false
	await cold()
	var special:=OS.get_environment("LF_UI_SCALE")
	if special!="":scales=[float(special)]
	if "--late" in OS.get_cmdline_user_args():await _late()
	else:await _opening()
	finish()
