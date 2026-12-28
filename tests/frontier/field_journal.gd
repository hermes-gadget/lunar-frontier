extends "res://tests/frontier/settler.gd"
## Isolated atlas inputs. Seed radio calls and positions to test navigation
## and deposits without recording any personal route through the region.
const J:=preload("res://scripts/frontier/sim/field_journal.gd")
const Manifest:=preload("res://scripts/frontier/sim/manifest.gd")
var pin:={"name":"My route","pos":Vector3(140,3,-299)}
var work_order:={"design":"battery","n":2}
var chart:Control
var reader:RefCounted

func _kept(why:String)->void:
	verify(w.pilot.pin==pin and w.pilot.checklist==work_order,why+" keeps the pin and work order")

func _call(id:String)->void:
	w.channel.priority(id)
	w.channel.tick(20.,true)
	verify(w.channel.played.has(id) and w.pilot.journal.heard.has(id),"File heard call "+id)

func _trigger(axis:JoyAxis):
	for pressure in [1.,0.]:
		var ev:=InputEventJoypadMotion.new()
		ev.axis=axis
		ev.axis_value=pressure
		event(ev)
		await wait(2)

func _click(point:Vector2):
	var motion:=InputEventMouseMotion.new()
	motion.position=root.get_final_transform()*(point*chart.units)
	motion.global_position=motion.position
	event(motion)
	await wait(2)
	for down in [true,false]:
		var ev:=InputEventMouseButton.new()
		ev.position=motion.position
		ev.global_position=motion.position
		ev.button_index=MOUSE_BUTTON_LEFT
		ev.pressed=down
		event(ev)
		await wait(2)

func _button(id:String)->bool:
	for zone in chart.areas:
		if zone.id==id:
			await _click(zone.rect.get_center())
			return true
	return verify(false,"Visible control "+id)

func _layout(label:String):
	# Measure the real canvas layout through the headless drawing path.
	var old_size:Vector2=chart.size
	var old_scale:float=chart.interface_scale
	chart.capturing=true
	for resolution:Vector2 in [Vector2(960,540),Vector2(1280,720),Vector2(1280,960),Vector2(1920,1080),Vector2(2560,1440),Vector2(3440,1440)]:
		for scale:float in [1.,1.25]:
			chart.size=resolution
			chart.interface_scale=scale
			chart.cap_texts.clear()
			chart.queue_redraw()
			await wait(3)
			var frame:=Rect2(Vector2.ZERO,chart.span).grow(1.)
			var controls:=[]
			var note:=""
			for entry in chart.areas:
				if entry.id=="chart":continue
				if not frame.encloses(entry.rect):note=entry.id
				for other in controls:
					if other.rect.intersects(entry.rect):note=entry.id+" overlaps "+other.id
				controls.append(entry)
			for text in chart.cap_texts:
				if text.x< -1. or text.x+text.w>frame.end.x or text.y>frame.end.y or text.y<0.:
					note=text.s
					break
			verify(not chart.cap_texts.is_empty() and not note,"%s %s scale %.2f controls and text · %s"%[label,resolution,scale,note])
	chart.capturing=false
	chart.size=old_size
	chart.interface_scale=old_scale
	await wait(3)
	print("LAYOUT ",label,"   6 canvas sizes × 2 UI scales")

func _find(row:Dictionary)->void:
	var d:Dictionary=w.geo.survey.catalog[w.pilot.journal.heard[row.key]]
	var count:int=w.pilot.cargo.get(d.item,0)
	w.actor.warp(d.pos+Vector3.UP*.1,0.,0.)
	var result:String=w.ops.collect(d)
	verify(d.amount==0 and w.pilot.cargo.get(d.item,0)==count+1,"Clue leads to one real field find · "+result)
	verify(w.ops.collect(d)=="Sample depleted","No second reward")

func _leads():
	_call("survey_industry")
	_call("survey_water")
	_call("inez_aboard")
	verify(not w.visor.headline.begins_with("New lead"),"Protect the active call and order announcement")
	var held:Dictionary=w.pilot.journal.snapshot()
	_call("survey_industry")
	verify(held==w.pilot.journal.snapshot(),"Repeated call cannot replace a lead")
	_kept("Incoming radio")
	await tap(KEY_M)
	var start:Vector2=chart.origin
	await tap(KEY_J)
	if not verify(chart.visible and reader.active and reader.tab==J.LEADS,"Map to journal"):return
	var row:Dictionary=reader.current()
	verify(reader.pages[J.LEADS].size()==2 and reader.pages[J.RADIO].size()==3,"Leads separate from all heard calls")
	var pos:Vector3=w.geo.survey.catalog[w.pilot.journal.heard[row.key]].pos
	verify(chart.origin==chart._xz(row.pin.pos) and chart.origin.distance_to(chart._xz(pos))<=row.radius,"Preview contains the real find")
	print("JOURNAL ",row.title,"   ",row.source,"   ",row.text,"    ",chart.areas.size()," controls")
	await _layout("Lead preview")
	await tap(KEY_F)
	await write_text("harmonic")
	await tap(KEY_ENTER)
	verify(reader.query=="harmonic" and reader.pages[J.LEADS].size()==1,"Search title")
	await tap(KEY_X)
	await tap(KEY_DOWN)
	verify(reader.current().key=="survey_industry","Select another entry")
	await tap(KEY_E)
	await tap(KEY_E)
	await tap(KEY_F)
	await write_text("ramp")
	await tap(KEY_ENTER)
	verify(reader.pages[J.RADIO].is_empty(),"No unseen calls or spurious transcripts")
	await tap(KEY_F)
	await write_text("this is inez")
	await tap(KEY_ENTER)
	verify(reader.current().text==J.Radio.LINES.inez_aboard,"Search full verbatim transcript")
	await tap(KEY_ESCAPE)
	verify(not reader.active and chart.visible and chart.origin==start,"Return to the original chart")
	_kept("Preview and search")
	await tap(KEY_J)
	await tap(KEY_ENTER)
	verify(w.pilot.pin.get("lead")=="survey_water" and w.pilot.checklist==work_order,"Explicit track follows only the search area")
	verify(Manifest.valid(w.snapshot()),"A tracked radio lead is valid save data")
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)
	w.pilot.pin=pin.duplicate()
	_find(row)
	chart.open_journal()
	await wait(2)
	verify(reader.current().done,"Recovered lead remains on file")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(reader.current().get("unread",false),"Collected log in journal"):return
	await pad(JOY_BUTTON_A)
	row=reader.current()
	verify(w.ops.collection.notes.has(row.key) and row.text==w.ops.collection.notes[row.key].text,"Transcribe into Research records")
	_kept("Reading a log")
	await pad(JOY_BUTTON_A)
	verify(w.pilot.pin==row.pin,"Explicitly track the expedition signal")
	await pad(JOY_BUTTON_B)
	await pad(JOY_BUTTON_B)

func _markers():
	var point:Vector3=w.geo.ground(Vector2(42,15))
	w.actor.warp(point+Vector3.UP*.1,0.,0.)
	await wait(20)
	w.pilot.pin=pin.duplicate()
	w.pilot.cargo={"plate":1,"wire":1,"glass":1}
	var journal:RefCounted=w.pilot.journal
	var cargo:Dictionary=w.pilot.cargo.duplicate()
	await tap(KEY_M)
	await tap(KEY_G)
	await tap(KEY_X)
	if not verify(reader.editor.active,"Marker naming at the player"):return
	await write_text("Pass 7")
	await tap(KEY_ENTER)
	if not verify(journal.markers.size()==1 and journal.markers[1].name=="Pass 7","Name the first turn"):return
	var here:Vector3=journal.markers[1].pos
	verify(here.distance_to(w.actor.position)<.2 and cargo==w.pilot.cargo,"Free digital marker at actual feet")
	_kept("Marker placement")
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_Y)
	verify(journal.markers[1].name=="AB","Controller letterboard rename")
	await _layout("Marker actions")
	await tap(KEY_ESCAPE)
	await _trigger(JOY_AXIS_TRIGGER_RIGHT)
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_B)
	await pad(JOY_BUTTON_B)
	verify(journal.markers.size()==1 and not reader.placing,"Cancel both name and marker pick")
	var turn_position:Vector3=w.geo.ground(Vector2(43,19))
	w.actor.warp(turn_position,0.,0.)
	await wait(6)
	verify(journal.markers.size()==1,"Walking and panning never record a trail")
	await _trigger(JOY_AXIS_TRIGGER_LEFT)
	if not verify(reader.active,"Controller opens journal"):return
	await tap(KEY_Q)
	if not verify(reader.tab==J.MARKERS,"Marker tab"):return
	await tap(KEY_RIGHT)
	await tap(KEY_RIGHT)
	await tap(KEY_ENTER)
	if not verify(reader.confirm.get("kind")=="sign","Review a real sign at the marker · "+chart.message):return
	w.pilot.cargo.erase("plate")
	await tap(KEY_RIGHT)
	await tap(KEY_ENTER)
	verify(not w.works.sites and w.pilot.cargo.get("wire")==1,"Reject stale physical bill")
	w.pilot.cargo.plate=1
	await tap(KEY_RIGHT)
	await tap(KEY_RIGHT)
	await tap(KEY_ENTER)
	await tap(KEY_RIGHT)
	await tap(KEY_ENTER)
	if not verify(w.works.sites.size()==1 and not w.pilot.cargo.has("plate"),"Confirm sign once · "+chart.message):return
	var sign_id:int=w.works.sites.keys()[0]
	verify(w.hab.pieces[sign_id].label=="AB" and w.hab.pieces[sign_id].pos==here,"Exact marker name and location")
	var stroke:={"mode":"grade","pos":here-Vector3.UP*.8,"size":Vector3(2,1.5,2),"yaw":0.,"slope":0.}
	var grade:Dictionary=w.ops.terrain(stroke,false)
	verify(not grade.ok,"Cutter protects sign base · "+grade.reason)
	_kept("Installing a physical sign")
	await tap(KEY_ESCAPE)
	if not await _button("marker"):return
	if not verify(reader.placing,"Click New marker · "+chart.hovered):return
	var click:Vector2=chart.area_map.get_center()+Vector2(26.,37.)
	var xy:Vector2=chart.origin+(click-chart.area_map.get_center())*chart.metres
	await _click(click)
	if not verify(reader.editor.active,"Click chart to name a turn"):return
	await write_text("East fork")
	await tap(KEY_ENTER)
	if not verify(journal.markers.has(2) and chart._xz(journal.markers[2].pos).distance_to(xy)<.1,"Exact map cursor position"):return
	_kept("Map click")
	await tap(KEY_ENTER)
	verify(w.pilot.pin.get("marker")==2,"Track saved marker explicitly")
	verify(Manifest.valid(w.snapshot()),"A tracked personal marker is valid save data")
	await tap(KEY_LEFT)
	await tap(KEY_ENTER)
	await tap(KEY_RIGHT)
	await tap(KEY_ENTER)
	verify(journal.markers.size()==1 and w.pilot.pin.is_empty() and w.works.sites.has(sign_id),"Delete chosen point without touching the sign")
	await tap(KEY_ESCAPE)
	await tap(KEY_ESCAPE)
	var lamp_point:Vector3=w.geo.ground(Vector2(47,15))
	verify(journal.mark(lamp_point,"Next bend")=="","Lamp marker")
	var light:Dictionary=journal.fixture(w,3,"lamp")
	verify(light.error=="" and journal.install(w,light)=="" and not w.pilot.cargo,"Paid field light · "+light.error)
	verify(journal.install(w,light)!="" and w.works.count("lamp")==1,"Cannot duplicate a paid light")
	var seat:={"kind":"chair","pos":w.geo.ground(Vector2(52,16)),"yaw":0}
	verify(not w.hab.rooted(seat),"Other furniture still needs a structure")

func _persistence():
	var saved:Dictionary=w.snapshot().duplicate(true)
	verify(Manifest.valid(saved),"Valid archived journal")
	var damaged:Dictionary=saved.duplicate(true)
	damaged.pilot.journal.markers[1].pos=Vector3.INF
	verify(not Manifest.valid(damaged),"Reject invalid marker")
	damaged=saved.duplicate(true)
	damaged.pilot.pin={"marker":999,"name":"Gone","pos":Vector3.ZERO}
	verify(not Manifest.valid(damaged),"Reject a missing personal marker")
	damaged=saved.duplicate(true)
	damaged.pilot.journal.heard.survey_industry="crystal_999"
	verify(not Manifest.valid(damaged),"Reject bad attachment identity")
	damaged=saved.duplicate(true)
	damaged.pilot.erase("journal")
	verify(Manifest.valid(damaged),"Preserve legacy archives")
	var pilot:=Manifest.Pilot.new()
	pilot.restore(saved.pilot)
	pilot.restore(damaged.pilot)
	verify(not pilot.journal.markers and not pilot.journal.heard,"Legacy defaults clear old session")
	pilot.journal.reconcile(w)
	verify(pilot.journal.heard.keys().size()==w.channel.played.size(),"Legacy radio archive reuses heard keys")
	var prior:Dictionary=w.pilot.journal.snapshot()
	if await reload():
		verify(w.pilot.journal.snapshot()==prior,"Real quickload retained markers and attachments")
		verify(w.ops.collection.notes.size()==1,"Log transcript persisted")

func exercise():
	await cold()
	seed(48211)
	if not await fresh(1):finish();return
	w=shell.world
	chart=w.map
	reader=chart.journal
	w.pilot.pin=pin.duplicate()
	w.pilot.checklist=work_order.duplicate()
	await _leads()
	if not failures:await _markers()
	if not failures:await _persistence()
	finish()
