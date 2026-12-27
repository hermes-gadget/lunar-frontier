extends "res://tests/frontier/settler.gd"
## Confirm data, sight lines, pointer targeting and pad navigation on the
## real map against both a new district and a working colony.
const Sounding:=preload("res://scripts/frontier/geo/sounding.gd")
const Chart:=preload("res://scripts/frontier/ui/chart.gd")

func geography()->void:
	for i in 4:
		verify(Sounding.bearing(Vector3.FORWARD.rotated(Vector3.UP,-i*PI*.5))==90*i,"Clockwise bearing "+str(i))
	var rect:=Rect2(100,100,300,220)
	verify(Chart._clip(Vector2(0,200),Vector2(600,200),rect)==PackedVector2Array([Vector2(100,200),Vector2(400,200)]),"Crossing without visible endpoints")
	verify(Chart._clip(Vector2(80,400),Vector2(80,40),rect).is_empty(),"Line entirely beyond edge")
	var cave:Dictionary=w.geo.caves[3]
	var point:Vector3=Chart.Readouts.Cavern.station(cave,w.geo.bed)
	var record:={"id":"target","pos":point,"kind":"rare"}
	var direct:Dictionary=Sounding.observe(w.geo,point+Vector3.UP*1.45,[record]).target
	var distant:Dictionary=Sounding.observe(w.geo,point+Vector3.UP*1400.,[record]).target
	verify(direct.depth>1. and direct.confidence==3,"Open passage underground")
	verify(distant.confidence==1 and distant.blocked and distant.far,"Overburden and range reduce confidence")
	verify(not record.has("confidence") and not record.has("depth"),"Observed properties never alter a deposit")

func button(point:Vector2,down:bool,key:=MOUSE_BUTTON_LEFT)->void:
	var e:=InputEventMouseButton.new()
	e.button_index=key
	e.position=root.get_final_transform()*(point*w.map.units)
	e.global_position=e.position
	e.pressed=down
	e.factor=1.
	event(e)
	await wait(2)

func drag(from:Vector2,to:Vector2)->void:
	await button(from,true)
	var e:=InputEventMouseMotion.new()
	e.position=root.get_final_transform()*(to*w.map.units)
	e.global_position=e.position
	e.relative=(to-from)*w.map.units
	e.screen_relative=e.relative
	event(e)
	await wait(2)
	await button(to,false)

func exercise_map()->bool:
	var m=w.map
	await tap(KEY_G)
	await wait(21)
	if not verify(not w.returns.is_empty() and w.readings.size()==w.returns.size(),"One sounding per return"):return false
	var batch:Dictionary=w.readings
	var bodies:Array=w.returns
	await capture("01-pulse")
	await tap(KEY_M)
	if not verify(m.visible and m.rows.size()==bodies.size(),"All live returns in survey layer"):return false
	await capture("02-receive")
	for i in m.rows.size():
		var row:Dictionary=m.rows[i]
		if not verify(row.number==i+1 and row.pin.id==bodies[i].id and row.echo==batch[row.pin.id],"Scanner identifiers match"):return false
		if not verify(m.area_map.has_point(m._screen(row.pos)),"Initial framing includes return "+str(i)):return false
	if images:
		if not verify(m._readout_hits.size()==m.rows.size(),"One marker per reading"):return false
		for spot in m._readout_hits:
			var point:Vector2=spot.rect.get_center()
			if not verify(m.hit(point).get("id","")=="chart","Marker clear of buttons"):return false
			await button(point,true)
			await button(point,false)
			if not verify(w.pilot.pin.get("id")==spot.pin.id,"Pick individual signal"):return false
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	if not verify(w.pilot.pin.get("id")==bodies[0].id and m.cursor==0,"Controller tracks first contact"):return false
	await capture("03-track")
	if images:
		var point:Vector2=m.area_map.get_center()+Vector2(120,85)
		var world:Vector2=m.origin+(point-m.area_map.get_center())*m.metres
		await button(point,true,MOUSE_BUTTON_WHEEL_UP)
		await button(point,false,MOUSE_BUTTON_WHEEL_UP)
		var target:Vector2=m.origin+(point-m.area_map.get_center())*m.metres
		if not verify(target.distance_to(world)<.5,"Mouse zoom anchored to ground"):return false
		var before:Vector2=m.origin
		await drag(point,point+Vector2(130.,25.))
		if not verify(m.origin.distance_to(before)>10. and m.cursor==-1 and w.pilot.pin.get("id")==bodies[0].id,"Drag never moves the active pin"):return false
		await button(point,true)
		await button(point,false)
		if not verify(not w.pilot.pin.is_empty() and w.pilot.pin.get("id")!=bodies[0].id,"Click tracks the new point"):return false
	await pad(JOY_BUTTON_X)
	await pad(JOY_BUTTON_RIGHT_STICK)
	if not verify(w.pilot.pin.is_empty() and m.cursor==-1 and m.area_map.has_point(m._screen(bodies.back().pos)),"Clear and fit by controller"):return false
	await pad(JOY_BUTTON_Y)
	if not verify(m.origin.distance_to(m._xz(w.actor.position))<1.,"Recenter by controller"):return false
	for i in range(1,6):
		await pad(JOY_BUTTON_RIGHT_SHOULDER)
		if not verify(m.layer==i,"Controller switches to "+m.MODES[i]):return false
		if not m.rows.is_empty():
			await pad(JOY_BUTTON_DPAD_DOWN)
			if i>1:await pad(JOY_BUTTON_A)
		m.interface_scale=1.5 if i in [2,4] else 1.
		await capture("0%d-"%(i+3)+m.MODES[i])
		if images:
			for box in m.areas:verify(Rect2(Vector2.ZERO,m.span).encloses(box.rect),"Visible control "+box.id)
		if m.rows.size()>3:
			await tap(KEY_RIGHT)
			if not verify(m.cursor==3 and m.first==3,"Page to next three contacts"):return false
			await pad(JOY_BUTTON_DPAD_LEFT)
			if not verify(m.cursor==0,"Page back by controller"):return false
	await tap(KEY_ESCAPE)
	return verify(not m.visible and is_same(batch,w.readings),"No repeated terrain probes between pulses")

func exercise()->void:
	if "--resume" not in OS.get_cmdline_user_args():
		await cold()
		seed(48211)
		if not await fresh(0):finish();return
		w=shell.world
		w.map.interface_scale=1.5
		w.visor.interface_scale=1.5
	elif not await join_campaign():finish();return
	geography()
	if not failures:await exercise_map()
	finish()
