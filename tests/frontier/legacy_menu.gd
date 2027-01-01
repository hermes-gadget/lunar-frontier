extends "res://tests/frontier/interface.gd"
## A disposable unlimited colony exercises the actual book, live grid,
## star-finding controls, articulated mount and site placement. Paid play
## and cold accounting are checked separately in legacy_projects.gd.
const Record:=preload("res://scripts/frontier/legacy/record.gd")
var relay:=0

func _choose(key:String)->bool:
	var b=w.book
	var slot:int=b.rows.find_custom(func(row):return row.id==key)
	if not verify(slot>=0,"Locate "+key+" in the works book"):return false
	b.choose(slot)
	b._reveal()
	return true

func _fixture(kind:String,nearby:Vector3,range_m:float,offset:float)->int:
	var issue:=""
	for i in 24:
		var p:=surface(nearby+Vector3.FORWARD.rotated(Vector3.UP,offset+i*TAU/24.)*range_m)
		var site:Dictionary=w.works.snap(kind,p,0,false,0)
		var id:int=w.next_id
		issue=w.works.place([site])
		if not issue:return id
	verify(false,"Fit "+kind+"   "+issue)
	return 0

func _power(a:int,b:int)->bool:
	var issue:String=w.works.connect_line({"kind":"power","a":a,"b":b,"filter":"","via":[],"tier":1})
	return verify(issue=="","Cable   "+issue)

func _station_at(p:Vector3)->int:
	var dish:=_fixture("mast",p,12.,PI*.25)
	if not dish:return 0
	var reactor:=_fixture("fission",w.works.sites[dish].pos,12.,0.)
	if not reactor or not _power(reactor,dish):return 0
	var cooling:=_fixture("radiator",w.works.sites[dish].pos,12.,PI*.5)
	if not cooling or not _power(reactor,cooling):return 0
	return dish

func _site_network()->bool:
	var p:Vector3=w.actor.position
	relay=_station_at(p)
	if not relay:return false
	var reference:=_station_at(p+Vector3.RIGHT*1760.)
	if not reference:return false
	var third:=_station_at(p+Vector3.BACK*800.)
	if not third:return false
	for i in 72:w._simulate(.5)
	await wait(6)
	for id in [relay,reference,third]:
		if not verify(w.works.power(id),"Powered relay %d   ·   %s"%[id,w.works.site_state(id)]):return false
	return verify(w.legacy.suggest("array")==relay,"Use the nearest commissioned relay as the primary")

func _browse()->bool:
	var b=w.book
	b.open("legacy")
	await wait(6)
	if not verify(b.current().get("id")=="project" and b.current().name=="Lantern Deep","Open the free play ledger"):return false
	await capture("10-town")
	await pad(JOY_BUTTON_A)
	if not verify(b.page=="plan" and b.context.get("design")=="hearth","Open a real Hearth bill from the town proposal"):return false
	await pad(JOY_BUTTON_B)
	if not verify(b.page=="legacy" and b.tab==0,"Return to the same work"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(b.tab==1 and b.current().name=="Meridian Line","Rail tab"):return false
	await capture("11-line")
	b.change_tab(2)
	if not verify(b.tab==3 and b.current().id=="tender","Orbital contract tab"):return false
	if not verify(b.current().details.ticket.is_empty(),"A closed berth does not issue cargo"):return false
	await capture("12-exchange")
	if not _choose("need/panel"):return false
	await tap(KEY_ENTER)
	if not verify(b.page=="plan" and b.context.item=="panel" and b.quantity()==12,"Plan a real contract input at its parcel count"):return false
	await tap(KEY_ESCAPE)
	if not verify(b.page=="legacy" and b.current().id=="need/panel","Back restores the contract row"):return false
	b.close()
	return true

func _commission()->bool:
	var b=w.book
	b.open("legacy")
	b.change_tab(2)
	await wait(8)
	if not verify(b.current().get("id")=="project" and b.current().details.site==relay and b.current().verb=="Review cargo","Review the real relay receipt"):return false
	await capture("20-primary")
	var old:Dictionary=w.pilot.cargo.duplicate()
	await tap(KEY_ENTER)
	if not verify(b.current().id=="approve" and w.legacy.state.jobs.array.site==0,"A review cannot order installation"):return false
	await capture("21-approval")
	await pad(JOY_BUTTON_X)
	if not verify(b.page=="legacy" and b.tab==2 and b.current().id=="project" and w.legacy.state.jobs.array.site==0,"Cancel restores the selected tab"):return false
	for level in 3:
		b.rebuild()
		if not verify(b.current().id=="project" and b.current().details.ticket.get("op")=="install","Fresh phase %d review"%(level+1)):return false
		if images and level==0:
			await capture("22-ready")
			if not await click("apply"):return false
		else:await tap(KEY_ENTER)
		if not verify(b.current().id=="approve","Confirm separately for each installation"):return false
		await pad(JOY_BUTTON_A)
		var project:Dictionary=w.legacy.state.jobs.array
		if not verify(b.current().id=="project" and project.site==relay and project.paid and project.level==level,"Hold for this stage’s physical service conditions"):return false
		if not _choose("conditions"):return false
		if not verify(b.current().details.readings.all(func(row):return row[2]),"All measured baseline and power conditions pass"):return false
		await capture("23-watch-"+str(level))
		await tap(KEY_ENTER)
		# Sample the project clock against a frozen, powered installation.
		# This is a component test of the watch, not an endurance replay.
		w.legacy.step(float(w.legacy.C.stage("array",level)[2])+1.)
		if not verify(project.level==level+1 and not project.paid,"Exactly one phase commissions"):return false
		b.rebuild()
	if not verify(w.pilot.cargo==old,"An explicitly unlimited sandbox does not debit normal stocks"):return false
	var snapshot:Dictionary=w.snapshot()
	if not verify(Record.valid(snapshot),"Actual world snapshot validates the completed project"):return false
	var serial:Dictionary=bytes_to_var(var_to_bytes(snapshot.legacy))
	w.legacy.restore(serial)
	w.legacy.step(1.)
	b.rebuild()
	if not verify(w.legacy.state.jobs.array.level==3 and b.current().readout=="Online","Operational after loading the recorded installation"):return false
	await capture("30-online")
	var hits:Dictionary=w.legacy.chart()
	if not verify(not hits.is_empty(),"Display the actual open seams"):return false
	var material:String=hits.keys()[0]
	if not _choose("beam/"+material):return false
	var chosen:String=w.pilot.preferred
	await capture("31-survey")
	await tap(KEY_ENTER)
	if not verify(not b.visible and w.pilot.pin.get("id")==hits[material].id and w.pilot.preferred==chosen,"Explicit new bearing leaves the current geological scanner alone"):return false
	var failed:Dictionary=w.net.machines[relay]
	var former:bool=failed.powered
	failed.powered=false
	verify(w.legacy.chart().is_empty(),"An unpowered relay cannot serve old readings")
	failed.powered=former
	return true

func _optics()->void:
	if not images:return
	await wait(8)
	var scope=w.legacy._dish
	if not verify(is_instance_valid(scope) and scope.visible,"The commissioned telescope is mounted at the physical site"):return
	var mirror:Node=scope.find_child("CoatedOptics",true,false)
	if not verify(mirror!=null and mirror.multimesh.instance_count==60,"Sixty independent tilted optical cells"):return
	var before:Transform3D=scope._tilt.global_transform
	await wait(11)
	verify(not scope._tilt.global_transform.is_equal_approx(before),"Paid drives track a changing orientation")
	for layer in [w.visor,w.hands,w.lower]:
		if layer is CanvasItem or layer is Node3D:layer.hide()
	var lens:=Camera3D.new()
	w.add_child(lens)
	lens.make_current()
	lens.near=.08
	var base:Vector3=w.works.sites[relay].pos
	lens.position=base+Vector3(23.,6.,26.)
	lens.look_at(base+Vector3.UP*10.)
	lens.fov=43.
	await capture("40-azimuth")
	var normal:Vector3=scope._tilt.global_transform.basis.y
	lens.position=base+Vector3.UP*15.+normal*22.+Vector3.RIGHT*8.
	lens.look_at(base+Vector3.UP*16.)
	lens.fov=55.
	await capture("41-primary")
	w.camera.make_current()
	lens.queue_free()

func exercise()->void:
	RenderingServer.render_loop_enabled=false
	await cold()
	seed(602286)
	if not await fresh(2):finish();return
	w=shell.world
	w.book.interface_scale=1.25
	await wait(10)
	if not await _browse():finish();return
	if not await _site_network():finish();return
	if not await _commission():finish();return
	await _optics()
	finish()
