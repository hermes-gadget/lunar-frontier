extends SceneTree
## Exercise the real field book, habitat, stock and research transactions.
## The room is a fixture. No 3D world, saves or live player profile are needed.
const Book:=preload("res://scripts/frontier/ui/book.gd")
const View:=preload("res://scripts/frontier/ui/research_view.gd")

class Region:
	var survey:={"catalog":{}}
	func texture():return null

class Lab:
	extends Node
	var career:=preload("res://scripts/frontier/sim/career.gd").new()
	var pilot:=preload("res://scripts/frontier/sim/pilot_record.gd").new()
	var net:=preload("res://scripts/frontier/industry/network.gd").new()
	var hab:=preload("res://scripts/frontier/hab/habitat.gd").new()
	var works:=preload("res://scripts/frontier/sim/works.gd").new()
	var ops:=preload("res://scripts/frontier/sim/field_ops.gd").new()
	var controls:=preload("res://scripts/input/bindings.gd").new()
	var freight:=preload("res://scripts/frontier/play/freight.gd").new()
	var port:={"cards":preload("res://scripts/frontier/port/spaceport.gd").AIRSIDE}
	var actor:={"position":Vector3.ZERO}
	var caches:={}
	var geo:=Region.new()
	var sandbox:=false
	var unlimited:=false
	var audio=null
	func set_pointer(_on:bool)->void:pass
	func item(key:String)->String:return net.items[key].name
	func era()->int:return 8 if sandbox else mini(8,career.era)
	func goods(stock:Dictionary)->String:
		var names:=PackedStringArray()
		for key in stock:names.append("%d × "%stock[key]+item(key))
		return "   ·   ".join(names)
	func place(id:int,kind:String,pos:Vector3)->void:
		var piece:={"id":id,"kind":kind,"pos":pos,"yaw":0,"color":0}
		works.sites[id]=piece
		hab.place(piece)
	func setup()->void:
		controls.configure()
		freight.cards.merge(preload("res://scripts/frontier/transit/dispatch.gd").CARDS)
		works.setup(self)
		ops.w=self
		pilot.items=net.items
		hab.height_at=func(_p):return 0.
		place(5,"hearth",Vector3.ZERO)
		place(6,"room",Vector3.BACK*9.)
		place(7,"lab",Vector3(2,0,11))
		place(8,"clinic",Vector3(-2,0,11))
		hab.tick(15.,{5:true})
		hab.supply(5,"cartridge",2)
		hab.tick(60.,{5:true})
		career.era=2
		pilot.cargo={"frame":4,"bracket":2,"glass":3,"wire":2}
		pilot.checklist={"design":"press","n":1}

var w:=Lab.new()
var b:=Book.new()
var frames:=""
var checks:=0
var failures:=0

func _initialize()->void:exercise.call_deferred()

func verify(ok:bool,what:String)->bool:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",what)
	return ok

func area(id:String)->Rect2:
	for a in b.areas:
		if a.id==id:return a.rect
	return Rect2()

func text(s:String)->bool:
	return b.cap_texts.any(func(t):return t.s==s)

func key(code:Key)->void:
	w.controls.pad=false
	var ev:=InputEventKey.new()
	ev.keycode=code
	ev.physical_keycode=code
	ev.pressed=true
	b.feed(ev)

func pad(code:JoyButton)->void:
	w.controls.pad=true
	var ev:=InputEventJoypadButton.new()
	ev.button_index=code
	ev.pressed=true
	b.feed(ev)

func mouse(id:String,click:=true)->void:
	w.controls.pad=false
	var box:=area(id)
	if not verify(box.has_area(),"Rendered control "+id):return
	var target:String=b.current().get("id","")
	var hover:=InputEventMouseMotion.new()
	hover.position=box.get_center()*b.units
	b.feed(hover)
	verify(b.hovered==id and b.current().get("id","")==target,"Hover never selects "+id)
	if click:
		var ev:=InputEventMouseButton.new()
		ev.position=hover.position
		ev.button_index=MOUSE_BUTTON_LEFT
		ev.pressed=true
		b.feed(ev)
		ev.pressed=false
		b.feed(ev)

func sample(label:String,picture:=true)->void:
	b.queue_redraw()
	await process_frame
	await process_frame
	var bounds:=Rect2(Vector2.ZERO,b.span)
	for a in b.areas:
		verify(bounds.encloses(a.rect),label+" within screen "+a.id)
		if a.id not in ["scroll-track","search"]:
			verify(b.hit(a.rect.get_center()).get("id")==a.id,label+" reachable "+a.id)
	if b.page=="research" or (b.page=="orders" and b.tab==2):
		var e:=b.current()
		verify(not b.cap_texts.is_empty(),label+" captured labels")
		if not e.is_empty():
			verify(text(e.name),label+" visible selection")
			verify(area("apply").has_area()==(e.verb!="") and area("aux").has_area()==(e.aux!=""),label+" visible actions")
		# Check the actual fitted strings and the central glyph band using
		# the canvas's font measurements, including the compressed 4:3 UI.
		var boxes:=[]
		for t in b.cap_texts:
			if b.tab<=1 or (b.page=="orders" and t.x>b.span.x*.43):verify(not t.s.ends_with("…"),label+" complete text "+t.s)
			var line:=Rect2(t.x,t.y-t.px*.74,t.w,t.px*.83)
			verify(bounds.encloses(line),label+" visible text "+t.s)
			for other in boxes:
				if other.rect.intersection(line).get_area()>6.:
					verify(false,label+" overlap "+t.s+" / "+other.s)
			boxes.append({"rect":line,"s":t.s})
	if frames and picture:
		await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		verify(image.get_size()==root.size,label+" physical image bounds")
		verify(image.save_png(frames.path_join(label+".png"))==OK,label+" saved")
	if picture:print(label,"  ",b.current().get("id"),"  ",b.current().get("verb"),"  ",b.span,"  ",b.cap_texts.size()," texts")

func technologies()->void:
	b.open("research")
	for i in b.rows.size():
		if i:pad(JOY_BUTTON_DPAD_DOWN)
		var tech:String=b.current().id.get_slice("/",1)
		var terms:Dictionary=b.current().details.terms
		var t:Array=w.career.TECH[tech]
		var change:Array=View.Figures.comparison(w,tech)
		await sample("%02d-"%i+tech)
		verify(change.size()==4 and change[0]!=change[1] and text(change[0]) and text(change[1]) and text(change[2]),"Visible before and after for "+tech)
		verify(text(w.works.cards[t[2]].name) and text(w.career.ERAS[t[0]]),tech+" station and era")
		for item in t[3]:verify(text(w.item(item)),tech+" named cost "+item)
		verify(text("Ready to install" if terms.ready else "Available · Need parts" if terms.available else "Locked"),tech+" status")
	mouse("row/tech/construction")
	await sample("08-selected")
	mouse("row/tech/geology",false)
	if not verify(b.current().id=="tech/construction" and b.current().verb=="Plan parts","Select Construction during shortage"):return
	var tracked:=w.pilot.checklist.duplicate()
	w.pilot.cargo.bracket=4
	# The pending redraw has new rows, but Plan parts is still on screen.
	b.rebuild()
	key(KEY_ENTER)
	if not verify(b.page=="plan" and b.context.tech=="construction" and not w.career.has("construction") and w.pilot.cargo.bracket==4,"Arrival never changes Plan parts into Install"):return
	pad(JOY_BUTTON_B)
	await sample("09-ready")
	pad(JOY_BUTTON_X)
	if not verify(b.page=="plan" and b.context.tech=="construction","Secondary plan from ready technology"):return
	key(KEY_ESCAPE)
	await sample("10-back")
	var pos:=Vector3(0,0,-7)
	w.net.add(9,"depot",pos,0.)
	w.works.sites[9]={"id":9,"kind":"depot","pos":pos}
	w.pilot.cargo.erase("bracket")
	w.net.machines[9].stock.bracket=4
	mouse("apply")
	verify(not w.career.has("construction") and w.net.machines[9].stock.bracket==4 and w.pilot.cargo.frame==4,"Changed source cannot pay")
	await sample("11-sources")
	verify(text("Install from pack + depot 009."),"Show the sources before installing")
	pad(JOY_BUTTON_A)
	if not verify(w.career.has("construction") and w.net.machines[9].stock.is_empty() and not w.pilot.cargo.has("frame"),"Reviewed installation paid once"):return
	await sample("12-installed")
	key(KEY_ENTER)
	verify(not area("apply").has_area() and text("Installed") and w.pilot.checklist==tracked,"Installed disables repayment, preserves another job")
	var saved:Dictionary=w.career.snapshot().duplicate(true)
	w.career.tech.clear()
	w.career.restore(saved)
	verify(w.career.has("construction"),"Installed status comes from restored career")
	key(KEY_DOWN)
	await sample("13-geology")
	w.hab._circuit(5).active=false
	pad(JOY_BUTTON_A)
	verify(not w.career.has("geology") and w.pilot.cargo.glass==3,"Power lost before installation")
	await sample("14-offline")
	verify(text("Available · Visit station"),"Stock cannot substitute for an operational station")
	w.hab._circuit(5).active=true
	b.rebuild()

func methods()->void:
	mouse("tab/1")
	var total:=0
	var last:=""
	for i in b.rows.size():
		var e:Dictionary=b.rows[i]
		var r:Dictionary=w.net.recipes[e.id.get_slice("/",1)]
		var standard:Dictionary=w.net.recipes[e.details.standard]
		verify(standard.outputs.keys()[0]==r.outputs.keys()[0],"Like-for-like primary output "+e.id)
		var perfor:=View.Science.performance(w,r)
		var machine:={"recipe":r.id,"boost":0,"recovery":0,"pace":100}
		verify(is_equal_approx(perfor.rate,60.*r.outputs.values()[0]/w.net.cycle_seconds(machine)),"Output at whole ticks "+e.id)
		verify(is_equal_approx(perfor.wh,w.net.cycle_seconds(machine)*w.net.process_kw(machine)/(3.6*r.outputs.values()[0])),"Wh per unit "+e.id)
		if r.era>=6:last=r.id
		if i:key(KEY_DOWN)
		await sample("15-"+r.id,i==0 or r.id==last)
		total+=1
	if not verify(total==45 and last!="","Full methods catalogue"):return
	b._filter("reinforced")
	await sample("16-search")
	key(KEY_ENTER)
	if not verify(b.tab==2 and b.current().get("id")=="search" and b.query.is_empty(),"Finds has an independent filter"):return
	await sample("17-no-finds")
	mouse("apply")
	if not verify(b.tab==0 and b.current().id=="tech/geology","Empty finds leads to Geology"):return
	key(KEY_ESCAPE)
	pad(JOY_BUTTON_B)
	verify(b.tab==1 and b.current().id=="method/reinforced" and b.query=="reinforced","Back restores selected method and query")
	key(KEY_ESCAPE)
	w.actor.position=Vector3.BACK*9.
	for serial in ["instrument_008","instrument_009"]:
		w.ops.fragments[serial]="instrument"
		w.pilot.retain("instrument",1)
		w.geo.survey.catalog[serial]={"anchor":Vector3.ZERO,"name":"Lab fixture"}
	if not verify(w.ops.collection.benches(w)==[7],"Accessible lab"):return
	b._filter(last)
	await sample("18-study")
	key(KEY_ENTER)
	key(KEY_ENTER)
	if not verify(w.net.learned.is_empty() and b.context.get("sample")=="instrument_008","Rapid input still requires a displayed confirmation"):return
	await sample("19-review")
	b._filter("zzqq")
	await sample("19-empty")
	b._filter(last)
	verify(not b.context.has("sample") and not w.net.learned.has(last),"Searching away cancels study confirmation")
	await sample("19-found")
	key(KEY_ENTER)
	await sample("19-restaged",false)
	w.ops.collection.store(w,"instrument_008")
	pad(JOY_BUTTON_A)
	if not verify(w.net.learned.is_empty() and not b.context.has("sample") and w.pilot.cargo.instrument==1,"A different instrument needs a new review"):return
	await sample("20-changed")
	pad(JOY_BUTTON_A)
	await sample("21-review")
	mouse("apply")
	if not verify(w.net.learned.has(last) and w.ops.collection.studies.get("instrument_009")==last,"Confirmed study consumes reviewed serial"):return
	await sample("22-future")
	verify(text("Study complete") and b.current().verb!="Plan output","Learning does not unlock an early production route")
	w.career.era=6
	b.rebuild()
	await sample("23-qualified")
	pad(JOY_BUTTON_A)
	if not verify(b.page=="plan" and b.context.preferred.values().has(last),"Uses studied method when its era opens"):return
	key(KEY_ESCAPE)
	await sample("24-return")
	pad(JOY_BUTTON_X)
	await sample("25-repeat")
	pad(JOY_BUTTON_X)
	verify(w.ops.collection.remaining()==1 and w.ops.collection.drawers.is_empty(),"One confirmed repeat for one credit")
	b.query=""
	b.change_tab(3-b.tab)
	await sample("26-records")
	b.change_tab(1)
	await sample("27-surveys")
	b.change_tab(1)
	w.sandbox=true
	for tech in w.career.TECH:w.career.tech[tech]=true
	b.rebuild()
	await sample("28-sandbox")
	verify(text("Included") and not text("Paid") and not area("apply").has_area(),"Sandbox installations have no payment history")

func unlocks()->void:
	# Use the programme's ordinary Unlocks rows without building a
	# campaign's unrelated objectives, flight simulation or 3D world.
	w.sandbox=false
	w.career.tech={"construction":true,"geology":true}
	w.career.era=2
	b.page="orders"
	b.tab=2
	b.context={}
	b.clear_page()
	b.rebuild(false)
	await sample("30-first")
	var checked:=0
	for era in w.career.ERAS.size():
		mouse("era/"+str(era))
		await sample("31-era-%02d"%(era+1))
		if not verify(b.tab==2 and b.current().id==str(era),"Era strip selects "+str(era)):return
		for tech in w.career.TECH:
			var t:Array=w.career.TECH[tech]
			if t[0]!=era:continue
			var state:="Installed" if w.career.has(tech) else "Locked" if era>w.career.era else "Available"
			var visible:bool=b.cap_texts.any(func(c):return c.s.begins_with(state+"   /   ") and t[1] in c.s)
			verify(visible,tech+" at the right era and state")
			checked+=1
		var pages:=b.note_count
		for page in range(1,pages):
			if page%2:mouse("note_next")
			else:key(KEY_PERIOD)
			await sample("32-era-%02d-page-%d"%[era+1,page+1],page==pages-1)
			verify(b.note_index==page,"Unlock pages stay reachable")
	verify(checked==8,"All upgrades represented")
	w.career.era=6
	w.career.tech.energy=true
	mouse("era/3")
	await sample("33-mixed")
	verify(text("Installed   /   Energy") and text("Available   /   Logistics, Life support"),"Earlier era can have both installed and available projects")
	mouse("era/6")
	await sample("34-current")
	verify(text("Available   /   Orbital engineering"),"Current research linked to Industrial Independence")

func exercise()->void:
	if not OS.get_environment("LF_PROFILE").begins_with("/tmp/lf-"):
		printerr("Use an isolated profile under /tmp/lf-")
		quit(2)
		return
	if DisplayServer.get_name()!="headless":
		frames=OS.get_environment("LF_FRAMES")
		if frames:DirAccess.make_dir_recursive_absolute(frames)
	root.disable_3d=true
	root.add_child(w)
	w.setup()
	w.add_child(b)
	b.setup(w)
	b.capturing=true
	var scale:=float(OS.get_environment("LF_UI_SCALE"))
	if scale>0.:b.interface_scale=scale
	await technologies()
	if not failures:await methods()
	if not failures:await unlocks()
	b.close()
	w.freight.free()
	w.free()
	await process_frame
	print("Research plate   ",checks," checks   ",failures," failures")
	quit(1 if failures else 0)
