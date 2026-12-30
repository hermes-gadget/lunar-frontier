extends "res://tests/frontier/render_survey.gd"
## Fixed-tick High or Ultra, --route=home --warm=5. Use both lock controls
## and walk in under power. Only the outside starting mark is staged.

func _readback(label:String)->void:
	super._readback(label)
	var fixture=w._lock_air
	print("L01 ",label," charge ",fixture._display.y," flow ",fixture._flow,
		" film ",fixture._wet," coatings ",fixture._glass.size())


func _home()->void:
	var id:int=w.works.nearest("hearth",w.actor.position)
	var home:Dictionary=w.hab.pieces[id]
	var forward:Vector3=w.hab.turn(Vector3.FORWARD,home.yaw)
	var centre:Vector3=w.hab.lock_center(id)
	var approach:Vector3=home.pos+forward*10.42
	approach.y=home.pos.y-.225*(10.42-8.6)+.08
	await _place(approach,centre+Vector3.UP*1.42,48)
	var state:Dictionary=w.hab.state[id]
	if not verify(w.quality>=2 and w.particles>=2 and w._dock==id,"Use High or Ultra at the outer interlock"):return
	await tap(KEY_E)
	for i in 250:
		if state.outer>.99:break
		await physics_frame
	if not verify(state.outer>.99,"Open the outer hatch"):return
	key(KEY_W,true)
	for i in 200:
		if forward.dot(w.actor.position-centre)<.15:break
		await physics_frame
	key(KEY_W,false)
	await wait(14)
	var distance:=forward.dot(w.actor.position-centre)
	if not verify(absf(distance)<.92 and w._dock==id,"Walk into chamber, offset "+str(distance)):return
	var look:Vector3=centre+forward*1.7+Vector3.UP*2.05-w.camera.position
	var turn:=InputEventMouseMotion.new()
	turn.relative=Vector2(wrapf(w.actor.yaw-atan2(-look.x,-look.z),-PI,PI),
		w.actor.pitch-atan2(look.y,Vector2(look.x,look.z).length()))/w.controls.mouse_gain
	turn.screen_relative=turn.relative
	event(turn)
	w.visor.hide()
	await wait(8)
	await _take("empty")
	await tap(KEY_E)
	for i in 180:
		if state.outer<=.001:break
		await physics_frame
	if not verify(state.outer<=.001 and state.target==1,"Latch before filling"):return
	await _take("charge",6,9)
	var fixture=w._lock_air
	verify(fixture._plenum and fixture._plenum.visible and fixture._glass.size()==2 and fixture._wet>.25,
		"Moving air and two cold panes at partial pressure")
	for i in 150:
		if state.inner>.99:break
		await physics_frame
	if not verify(state.inner>.99 and not fixture._plenum.visible,"Intake stops on equalisation"):return
	await _take("equal")
	await wait(215)
	verify(fixture._glass.is_empty() and fixture._wet==0.,"Circulation clears the windows")
	await _take("clear")
