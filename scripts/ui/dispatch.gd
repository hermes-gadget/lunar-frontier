extends "res://scripts/ui/instrument.gd"
## Route selection and manifest control. Every pin is rated against the
## actual driven track. Buttons and the controller use the same actions.
const Fleet:=preload("res://scripts/routes/fleet.gd")
const History:=preload("res://scripts/routes/survey.gd")
const PinMap:=preload("res://scripts/ui/pin_map.gd")
const CHOICES:=[1,3,6,9]
const ROUTE:=0
const MANIFEST:=1
const SERVICE:=2
var source:Control
var origin:=0
var endpoint:=0
var serial:=0
var task:Dictionary={}
var survey:Dictionary={}
var manifest:=["","*"]
var least:=3
var charge:=1
var fleet:Fleet
var _filter:=-1
var _names:=[]
var _confirm:=0.
var _edit:=-1
var _pins:PackedVector3Array
var _map:=PinMap.new()
var _drag_offset:=Vector2.ZERO
var _draft_road:=PackedVector2Array()
var _undo:={}
var _step:=1
var _at_station:=0
var _rated:={}
var _profile:=PackedVector2Array()
var _stops:=PackedInt32Array()
var _road_dots:=PackedVector2Array()
var _bounds:=Rect2()
var _drawing:=Rect2()
var _zoom:=1.
var _focus:=Vector2.ZERO
var _dragging:=false
var _arm:=false


func open(home:int) -> void:
	source=game.panel
	fleet=yard.fleet
	_at_station=home
	origin=home
	endpoint=0
	serial=fleet.berths.get(home,0)
	survey={}
	task={}
	_edit=-1
	_filter=-1
	_confirm=0.
	least=3
	charge=1
	_arm=fleet.history.armed(fleet.planner.dock(origin))
	manifest=["","*"]
	heading="Road freight"
	tabs=["Survey","Manifest","Service"]
	if serial:
		task=fleet.lines[serial]
		origin=task.a
		endpoint=task.b
		manifest=task.sending.duplicate()
		charge=task.rate
		least=task.minimum
		survey=task.road
	_prepare_view()
	begin(SERVICE if serial else ROUTE)


func _connected() -> bool:
	if _at_station and game.can_reach(_at_station):return true
	if serial and fleet.lines.has(serial):
		if game.can_reach(task.a) or game.can_reach(task.b):return true
		if fleet.pose(task).origin.distance_to(game.actor.position)<13.:return true
	return false


func _tag(id:int) -> String:
	if not yard.units.has(id):return "No stop"
	var u:Dictionary=yard.units[id]
	var site:="Landing Bench"
	var d:=INF
	for label:String in game.chart.SITES:
		var radius:float=yard.field.site(label).distance_squared_to(u.position)
		if radius<d:
			site=label
			d=radius
	return game.fabricator.tag(id)+"   ·   "+site


func _item(item:String) -> String:
	if item=="":return "Run empty"
	if item==Fleet.ANY:return "Mixed cargo"
	return Catalog.noun(item)


func _hint(id:int) -> String:
	var nearby:int=yard.closest("digger",yard.units[id].position,90.)
	if nearby:return yard.units[nearby].mineral
	var stock:Dictionary=yard.units[id].stock
	return stock.keys()[0] if not stock.is_empty() else Fleet.ANY


func _filter_menu(leg:int) -> void:
	_filter=leg
	var site:Dictionary=yard.units[endpoint if leg else origin]
	_names=["",Fleet.ANY]
	var special:=[_hint(site.id)]
	special.append_array(site.stock.keys())
	special.append_array(Catalog.SEAMS.keys())
	special.append_array(orders.stage().goods.keys())
	for item:String in special:
		if item not in _names:_names.append(item)
	var rest:=Catalog.CARGO.keys()
	rest.sort_custom(func(a:String,b:String):return Catalog.noun(a)<Catalog.noun(b))
	for item:String in rest:
		if item not in _names:_names.append(item)
	clear_page(maxi(0,_names.find(manifest[leg])))


func _cargo_rows() -> void:
	var location:Dictionary=yard.units[endpoint if _filter else origin]
	for item:String in _names:
		var active:bool=manifest[_filter]==item
		var n:int=location.stock.get(item,0)
		var note:="Carry any stock available at this stop, subject to the workshop’s claim on ingredients."
		if item=="":note="Travel without picking up anything on this leg."
		elif item!=Fleet.ANY:note="Take this product only. Up to nine pallets ride in three retractable bays."
		var label:="Selected" if active else ("%d stored"%n if item not in ["",Fleet.ANY] else "")
		entry("select:"+item,_item(item),label,COPPER if active else (OKAY if n>0 else SUB),note)


func _route_rows() -> void:
	if serial:
		entry("service","Tern %02d"%serial,task.status,COPPER,"Review this vehicle, pause the schedule or advance to the next delivery.")
		entry("manifest","Active manifest","Edit loads",OKAY)
		entry("station:"+str(origin),_tag(origin),"Find home",TEXT)
		entry("station:"+str(endpoint),_tag(endpoint),"Find second stop",TEXT)
		entry("map","See road on map","Freight",OKAY)
		return
	if yard.units[origin].kind!="dispatch":
		empty="Start a schedule at an A04 road exchange. Return here to operate the paired Tern."
		return
	if endpoint:
		entry("manifest","Choose loads","Next" if survey.ok else "Route blocked",COPPER if survey.ok else WARN,
			"Set an export from each stop. For an ice shuttle, leave home empty and bring frozen feed back.")
		entry("retry","Fit road to latest drive","Recalculate",TEXT,"Use your latest completed drive. Allow gentle bends around nearby obstructions.")
		if not survey.ok and survey.has("at"):
			entry("problem","Mark obstruction" if survey.code!="history" else "Mark missing stop","Waypoint",WARN,
				"Place a marker on the rock. On foot, aim the reclaim tool and hold to split it." if survey.code=="rock" else "Mark the conflict on your visor. Adjust this section or drive a different approach.")
		if survey.get("waypoints",PackedVector3Array()).size()>2:
			entry("pins","Adjust waypoints","Edit road",OKAY,"Move intermediate pins inside the driven corridor. The loading stops stay fixed.")
		if fleet.history.draft_stop(origin)==endpoint:
			entry("resume","Resume saved draft","Recheck",OKAY,
				"Test the stored waypoint edits and original drive against the current obstructions and ground.")
		entry("change","Choose another stop","Back",TEXT)
		return
	var saved:=fleet.history.draft_stop(origin)
	if saved and yard.units.has(saved):
		entry("resume","Resume saved draft",game.fabricator.tag(saved),COPPER,
			"Check the original drive and your saved edits. Select a destination below to use the latest drive instead.")
	for u:Dictionary in yard.units.values():
		if u.id==origin or u.kind not in ["depot","dispatch"]:continue
		var d:float=u.position.distance_to(yard.units[origin].position)
		var status:="Assigned" if fleet.berths.has(u.id) else distance_text(d)
		entry("plan:"+str(u.id),_tag(u.id),status,SUB if fleet.berths.has(u.id) else OKAY,
			"Rate the latest Kestrel crossing for grade, bends and loading clearance. Pass within 30 m of both stops.")
	entry("arm","Record the next journey" if not _arm else "Use all recent journeys","Survey",TEXT,
		"Normally the first supply trip is enough. Use this to choose a new drive from home after several trips.")
	entry("map","Review wheel tracks","Freight",OKAY,"Teal lines show where you drove. Route planning only accepts a connected drive.")


func _manifest_rows() -> void:
	if not endpoint:
		entry("route","Select two freight stops","Survey",OKAY)
		return
	for leg in 2:
		var id:=endpoint if leg else origin
		entry("choose:"+str(leg),"Load at "+game.fabricator.tag(id),_item(manifest[leg]),OKAY,
			"Choose what to collect at "+_tag(id)+". Existing loads remain on board.")
	entry("minimum","Minimum for loaded trips","%d of 9"%least,TEXT,"Wait for this many pallets before a loaded trip. Empty legs leave as soon as the route is clear.")
	entry("rate","Charging limit","%.2f kW"%Fleet.CHARGERS[charge],TEXT,"Set charging power at the road exchange. A lower cap leaves more power for machines and lengthens waits.")
	if serial:
		entry("service","View vehicle","Service",COPPER)
	else:
		entry("sign","Commission Tern","Drive kit ready" if fleet.kit(origin) else "Need drive kit",COPPER if survey.ok else WARN,
			"Use one Tern drive kit at the home exchange. The two berths stay assigned until you retire the vehicle.")
		entry("route","Review road","Survey",TEXT)
	if selected in [2,3]:footer="Change"


func _service_rows() -> void:
	if game.shift.remaining>0.:
		entry("wait","Stop clock","%.0f s left"%(game.shift.remaining/game.shift.SPEED),COPPER,
			"Returns to normal speed at delivery, if a new problem appears or if you stop the clock.")
		return
	if serial:
		entry("wait","Wait for delivery","24×",COPPER,"Advance up to fifteen minutes. A delivery, new outage, blocked vehicle or crew alert interrupts the wait.")
		entry("pause","Pause at stop" if task.enabled else "Resume route",task.status,OKAY if task.enabled else WARN,
			"A moving Tern finishes its current leg before parking. A stopped truck secures its load exactly where it is.")
		entry("manifest","Change loads and charge","Manifest",TEXT)
		entry("map","Locate on map","Freight",TEXT)
		for id in [task.a,task.b]:
			entry("open:"+str(id),_tag(id),"Inspect" if game.can_reach(id) else "No signal",TEXT,
				"Access this station's cargo and power controls. A remote panel cannot put stored goods in your pack.")
		entry("retire","Confirm recovery" if clock<_confirm else "Retire vehicle","Recover in place",WARN,
			"End this service. The drive kit and all cargo stay in a case at the truck’s current location.")
	elif endpoint:entry("manifest","Commission vehicle","Manifest",COPPER)
	else:entry("route","Select a stop","Survey",COPPER)
	for line_data:Dictionary in fleet.lines.values():
		if line_data.id==serial:continue
		entry("look:"+str(line_data.id),"Tern %02d"%line_data.id,line_data.status,TEXT,"Inspect this route if either loading stop has a relay link.")


func _pin_rows() -> void:
	footer="Adjust"
	var at:=_pins[_edit]
	entry("index","Waypoint","%d of %d"%[_edit,_pins.size()-2],COPPER,"Use left and right to select a pin. Move with the two coordinate rows or drag the pin on the diagram.")
	entry("east","East","%.1f m"%at.x,TEXT)
	entry("north","North","%.1f m"%-at.z,TEXT)
	entry("precision","Nudge step","%.1f m"%[.5,2.,5.][_step],TEXT)
	entry("test","Test revised curve","Apply",OKAY,"Validate every bend, obstacle, loading arm, bank and gradient against the measured route.")
	entry("scale","Map scale",PinMap.SCALES[_map.scale],OKAY,"Rust shading indicates steep slopes. Use left and right here or the mouse wheel over the map to zoom.")
	if not survey.ok and survey.has("at") and not _map.changed:
		entry("keep_mark","Save draft and mark","Visor",WARN,
			"Keep these edits at this exchange and leave the desk with the conflict marked. Replaces its previous draft.")
	entry("keep","Save draft","Exchange",OKAY,
		"Keep these pins and the drive at this exchange until you sign a route or dismantle a stop. Replaces its previous draft.")
	entry("undo","Discard edits","Cancel",TEXT)


func populate() -> void:
	kicker="TERN   /   %02d"%serial if serial else "A04   /   %02d"%origin
	if not yard.units.has(origin) or (endpoint and not yard.units.has(endpoint)):
		empty="A loading station has been removed."
		return
	if not _connected():
		empty="No local control. Move closer to the truck or restore a station relay."
		if serial:entry("map","Locate on map","Freight",OKAY)
		return
	if _edit>=0:_pin_rows()
	elif _filter>=0:_cargo_rows()
	elif tab==ROUTE:_route_rows()
	elif tab==MANIFEST:_manifest_rows()
	else:_service_rows()


func jump(index:int) -> void:
	game.shift.stop()
	_filter=-1
	_edit=-1
	_dragging=false
	_confirm=0.
	super.jump(index)


func back() -> void:
	if game.shift.remaining>0.:
		game.shift.stop("Returned to normal speed.")
		return
	if _edit>=0:
		_cancel_edit()
	elif _filter>=0:
		var leg:=_filter
		_filter=-1
		clear_page(leg)
	elif endpoint and tab==ROUTE and not serial:
		_change_stop()
	elif source in [game.desk,game.terminal]:
		game.show_panel(source)
		source.show()
		source.refill()
		source=null
		effect("back")
	else:super.back()


func _change_stop() -> void:
	endpoint=0
	manifest=["",Fleet.ANY]
	survey={}
	_prepare_view()
	jump(ROUTE)


func _update_task() -> void:
	if not serial:return
	task.minimum=least
	task.rate=charge
	task.queue_at=-1.


func _move_pin(step:Vector2) -> void:
	var p:=History._xz(_pins[_edit])+step
	_pins[_edit]=yard.field.ground(p.clamp(Vector2.ONE*-2990.,Vector2.ONE*2990.))
	_map.changed=true
	_map.follow(History._xz(_pins[_edit]))
	_prepare_view()


func shift(by:int) -> void:
	if not _connected():return
	if _edit>=0:
		var distance:float=[.5,2.,5.][_step]
		match selected:
			0:
				_edit=1+posmod(_edit-1+by,_pins.size()-2)
				_map.look(_pins,_edit,survey)
			1:_move_pin(Vector2.RIGHT*by*distance)
			2:_move_pin(Vector2.UP*by*distance)
			3:_step=posmod(_step+by,3)
			5:_map.next(by,_pins,_edit)
			_:return
		effect()
		return
	if _filter<0 and tab==MANIFEST and endpoint and selected in [2,3]:
		if selected==2:least=CHOICES[posmod(CHOICES.find(least)+by,CHOICES.size())]
		else:charge=posmod(charge+by,Fleet.CHARGERS.size())
		_update_task()
		effect()
		return
	change_tab(by)


func _cancel_edit() -> void:
	survey=_undo
	_edit=-1
	_dragging=false
	_prepare_view()
	clear_page()
	effect("back")


func _keep_pins() -> bool:
	if not fleet.history.save_draft(origin,endpoint,_pins,_map.proof):
		say("Could not keep the line. Check both stops and the surveyed track.")
		return false
	tip("Draft saved at A04 / %02d. Resume it here after clearing the route."%origin)
	return true


func _resume_draft() -> void:
	var id:int=fleet.history.draft_stop(origin)
	var saved:Dictionary=fleet.history.draft(origin,id)
	if saved.is_empty():
		say("This exchange has no saved draft.")
		return
	var reason:=fleet.can_assign(origin,id)
	if reason!="":
		say(reason)
		return
	# Reload the handles and their drive only. Never revive an earlier
	# clearance or bypass the station checks on commissioning.
	var fit:=fleet.planner.plan(origin,id,true,saved.waypoints,saved)
	if not fit.has("waypoints"):
		say(fit.message)
		return
	fit.evidence=saved.evidence
	manifest=["",_hint(id)]
	endpoint=id
	survey=fit
	_prepare_view()
	clear_page()
	if survey.ok:tip("Draft rechecked. Review the manifest before commissioning.")
	else:
		message=""
		effect("select")


func _apply() -> void:
	# Retain the original drive even if the last check failed.
	var next:=fleet.planner.plan(origin,endpoint,true,_pins,{"evidence":_map.proof})
	next.evidence=_map.proof
	if next.ok:
		survey=next
		_edit=-1
		_dragging=false
		tip("Road validated. Review the manifest to commission a Tern.")
		clear_page()
	else:
		survey=next
		_map.scale=0
		_map.fit(survey)
		_edit=PinMap.nearest(_pins,survey)
		_map.look(_pins,_edit,survey)
		message=""
		effect("select")
	_prepare_view()


func _check(target:int) -> void:
	var problem:=fleet.can_assign(origin,target)
	if problem!="":
		say(problem)
		return
	if target!=endpoint:manifest=["",_hint(target)]
	endpoint=target
	survey=fleet.planned(origin,target)
	if _arm and survey.ok:
		fleet.history.clear_start()
		_arm=false
	_prepare_view()
	clear_page()
	if not survey.ok:
		message=""
		effect("select")


func _commit() -> void:
	if serial or not endpoint or not survey.get("ok",false):
		say("Select a valid route before committing.")
		return
	var id:=fleet.sign_route(origin,endpoint,survey,manifest[0],manifest[1],least)
	if id<=0:
		say(fleet.error)
		return
	serial=id
	task=fleet.lines[id]
	_update_task()
	survey=task.road
	_prepare_view()
	jump(SERVICE)
	tip("Tern %02d assigned. The home exchange handles charging."%id)


func activate(key:String) -> void:
	var action:=key.get_slice(":",0)
	var arg:=key.get_slice(":",1)
	var id:=arg.to_int()
	if action=="map":
		game.atlas.road_overview(serial,origin)
		return
	if not _connected():
		say("No signal. Move closer to either loading stop.")
		return
	match action:
		"route":jump(ROUTE)
		"manifest":
			if serial or survey.get("ok",false):jump(MANIFEST)
			else:say(survey.get("message","No active route."))
		"service":jump(SERVICE)
		"change":_change_stop()
		"plan":_check(id)
		"resume":_resume_draft()
		"keep":
			if _keep_pins():effect("select")
		"keep_mark":
			if _keep_pins():
				game.chart.set_marker(game.chart.ROCK if survey.code=="rock" else "Survey stop",survey.at)
				game.close_panel()
		"retry":_check(endpoint)
		"sign":_commit()
		"index","precision","east","north","rate","minimum","scale":shift(1)
		"arm":
			_arm=not _arm
			if _arm:
				fleet.history.select_start(fleet.planner.dock(origin))
				tip("Drive through the home lane, then pass the second stop.")
			else:
				fleet.history.clear_start()
				tip("Restored earlier journeys.")
		"problem":
			game.chart.set_marker(game.chart.ROCK if survey.code=="rock" else "Survey stop",survey.at)
			game.close_panel()
		"pins":
			_undo=survey
			_pins=survey.waypoints.duplicate()
			_edit=_map.start(_pins,survey,fleet.history)
			_dragging=false
			clear_page()
			_prepare_view()
		"test":_apply()
		"undo":_cancel_edit()
		"choose":_filter_menu(id)
		"select":
			var leg:=_filter
			if arg=="" and manifest[1-leg]=="":
				say("Set a load on the other leg first.")
				return
			if serial and not fleet.set_filter(serial,leg,arg):
				say("This service needs one loaded leg.")
				return
			manifest[leg]=arg
			_filter=-1
			clear_page(leg)
		"station":
			game.chart.set_marker(_tag(id),yard.units[id].position,id)
			game.close_panel()
		"open":
			if game.can_reach(id):game.terminal.open(id)
			else:say("Move within reach or install a powered relay.")
		"look":
			var other:Dictionary=fleet.lines[id]
			if game.can_reach(other.a) or game.can_reach(other.b):open(other.a)
			else:say("Neither stop has a relay link.")
		"wait":
			if game.shift.start(900.):game.shift.until_truck=serial
			clear_page()
		"pause":
			fleet.pause(serial)
			tip("Service resumed." if task.enabled else ("Truck will stop at the next safe berth." if task.stage=="moving" else "Load secured. Resume to continue."))
		"retire":
			if _confirm<clock:
				_confirm=clock+5.
				say("Confirm to secure the drive kit and cargo where Tern stands.")
				return
			var p:=fleet.pose(task).origin
			var mark:bool=task.paid or not task.cargo.is_empty() or task.parcel!=""
			fleet.retire(serial)
			game.close_panel()
			if mark:game.chart.set_marker("Tern recovery",p)
			else:game.report("Route cleared","Both stops are available.")
		_:return
	effect("submit")


func _prepare_view() -> void:
	_road_dots.clear()
	_draft_road.clear()
	_stops.clear()
	_profile.clear()
	_rated={}
	_bounds=Rect2()
	if not origin or not yard.units.has(origin):return
	var p:=fleet.planner.dock(origin)
	var points:=PackedVector3Array([p])
	if endpoint:
		points.append(fleet.planner.dock(endpoint))
		if _edit>=0:points=_pins
		elif survey.get("ok",false):points=survey.points
		elif survey.has("waypoints"):points=survey.waypoints
	else:
		_stops.append(origin)
		for u:Dictionary in yard.units.values():
			if u.id!=origin and u.kind in Fleet.Road.KINDS:
				_stops.append(u.id)
				points.append(fleet.planner.dock(u.id))
	if survey.get("ok",false) and _edit<0:
		_rated=Fleet.Road.limits(survey)
		var high:float=points[0].y
		var low:=high
		for point in points:
			high=maxf(high,point.y)
			low=minf(low,point.y)
		for i in range(0,points.size(),maxi(1,ceili(points.size()/160.))):
			_profile.append(Vector2(survey.metres[i]/survey.distance,(high-points[i].y)/maxf(1.,high-low)))
		if _profile[-1].x<1.:_profile.append(Vector2(1.,(high-points[-1].y)/maxf(1.,high-low)))
	var step:=maxi(1,floori(points.size()/240.)) if endpoint and _edit<0 else 1
	for i in range(0,points.size(),step):
		var at:=History._xz(points[i])
		if _road_dots.is_empty():_bounds=Rect2(at,Vector2.ZERO)
		else:_bounds=_bounds.expand(at)
		_road_dots.append(at)
	if _road_dots[-1]!=History._xz(points[-1]):
		_bounds=_bounds.expand(History._xz(points[-1]))
		_road_dots.append(History._xz(points[-1]))
	if not endpoint and fleet.history.draft_stop(origin):
		var stored:=fleet.history.draft(origin,fleet.history.draft_stop(origin))
		for point:Vector3 in stored.waypoints:
			_draft_road.append(History._xz(point))
			_bounds=_bounds.expand(History._xz(point))
	if survey.has("at") and not survey.ok:_bounds=_bounds.expand(History._xz(survey.at))
	_bounds=_bounds.grow(maxf(4.,_bounds.size.length()*.043))


func _plot(xz:Vector2) -> Vector2:
	return _drawing.get_center()+(xz-_focus)*_zoom


func intercept(event:InputEvent) -> bool:
	if _edit<0:return false
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
		if not _drawing.has_point(event.position/units):return false
		if event.pressed and not _dragging:
			var by:=1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
			if _map.scale+by in range(PinMap.SCALES.size()):_map.next(by,_pins,_edit)
		return true
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if not event.pressed:
			if not _dragging:return false
			_dragging=false
			_map.follow(History._xz(_pins[_edit]))
			_prepare_view()
			return true
		var p:Vector2=event.position/units
		if not _drawing.has_point(p):return false
		var best:=22.
		for i in range(1,_pins.size()-1):
			var dot:=_plot(History._xz(_pins[i]))
			var d:=p.distance_to(dot)
			if d<best and _drawing.has_point(dot):
				best=d
				_edit=i
				_drag_offset=dot-p
				_dragging=true
		return true
	if _dragging and event is InputEventMouseMotion:
		var drag:Vector2=(event.position/units+_drag_offset).clamp(_drawing.position,_drawing.end)
		var at:Vector2=(drag-_drawing.get_center())/_zoom+_focus
		_pins[_edit]=yard.field.ground(at.clamp(Vector2.ONE*-2990.,Vector2.ONE*2990.))
		_road_dots[_edit]=History._xz(_pins[_edit])
		_map.changed=true
		return true
	return false


func _road_plot(r:Rect2) -> void:
	draw_rect(r,INK)
	_drawing=r.grow(-26.)
	_focus=_bounds.get_center()
	_zoom=minf(_drawing.size.x/_bounds.size.x,_drawing.size.y/_bounds.size.y)
	var inspect:=_edit>=0 and _map.local()
	if inspect:
		_focus=_map.focus
		_zoom=_map.zoom(_drawing)
	# Use a measured grid and a scale key even for the smallest route.
	var pitch:=1.
	while pitch*_zoom<43.:pitch*=2.
	var scale_px:=pitch*_zoom
	var offset:Vector2=(_plot(Vector2.ZERO)-r.position).posmod(scale_px)
	for n in ceili(r.size.x/scale_px):
		var a:=r.position+Vector2(offset.x+n*scale_px,0.)
		if a.x<r.end.x:line(a,Vector2(a.x,r.end.y),Color(BORDER,.24),1.)
	for n in ceili(r.size.y/scale_px):
		var a:=r.position+Vector2(0.,offset.y+n*scale_px)
		if a.y<r.end.y:line(a,Vector2(r.end.x,a.y),Color(BORDER,.24),1.)
	if inspect:
		var local:=PackedVector2Array()
		for p in _road_dots:local.append(_plot(p))
		_map.ground(self,r.grow(-3.),_zoom,survey)
		_map.handles(self,r,local,_edit,survey,_zoom)
	var compass:=Vector2(r.end.x-24,r.position.y+27.)
	chevron(compass,Vector2.UP,7.,SUB,2.)
	line(compass,compass+Vector2.DOWN*10.,SUB,2.)
	var baseline:=Vector2(r.position.x+16.,r.end.y-17.)
	line(baseline,baseline+Vector2.RIGHT*scale_px,SUB,2.)
	copy(baseline+Vector2(scale_px+9.,0.),"%.0f m"%pitch,16,SUB,SMALL)
	if inspect:return
	var poly:=PackedVector2Array()
	for p:Vector2 in _road_dots:poly.append(_plot(p))
	var valid:bool=survey.get("ok",false)
	if endpoint:
		if _edit>=0 or valid:
			draw_polyline(poly,Color(INK,.93),9.,true)
			draw_polyline(poly,COPPER if _edit>=0 else OKAY,3.,true)
		else:
			for i in range(1,poly.size()):draw_dashed_line(poly[i-1],poly[i],Color(WARN,.7),2.,7.)
		if _edit>=0:
			for i in range(1,poly.size()-1):pip(poly[i],5.,PAPER,true)
			pip(poly[_edit],10.,COPPER)
			pip(poly[_edit],6.,COPPER,true)
		elif not valid and survey.has("at"):
			var mark:=_plot(History._xz(survey.at))
			pip(mark,19.,ERROR)
			for d in [Vector2(8.,8.),Vector2(-8.,8.)]:line(mark-d,mark+d,ERROR,3.)
		_label_stop(poly[-1],"B",OKAY)
	else:
		var focus_id:int=rows[selected].id.get_slice(":",1).to_int() if selected<rows.size() else 0
		if selected<rows.size() and rows[selected].id=="resume" and _draft_road.size()>=2:
			focus_id=fleet.history.draft_stop(origin)
			for i in range(1,_draft_road.size()):
				draw_dashed_line(_plot(_draft_road[i-1]),_plot(_draft_road[i]),COPPER,2.5,6.)
		elif focus_id and focus_id in _stops:
			var here:=poly[_stops.find(focus_id)]
			draw_dashed_line(poly[0],here,FAINT,2.,7.)
		for i in range(1,poly.size()):
			if _stops[i]!=focus_id:pip(poly[i],6.,FAINT if fleet.berths.has(_stops[i]) else OKAY,true)
		if focus_id and focus_id in _stops:_label_stop(poly[_stops.find(focus_id)],"B",OKAY)
	_label_stop(poly[0],"A",COPPER)
	if serial and valid and task.stage=="moving":
		var live:=_plot(History._xz(fleet.pose(task).origin))
		pip(live,9.,INK,true)
		pip(live,6.,PAPER,true)


func _label_stop(at:Vector2,name_tag:String,tint:Color) -> void:
	pip(at,15.,tint,true)
	copy(at,name_tag,19,INK,strong,.5)


func _duration(seconds:float) -> String:
	return "%d m %02d s"%[floori(ceilf(seconds)/60.),ceili(seconds)%60]


func _survey_display(r:Rect2) -> void:
	var p:=r.position
	var w:=r.size.x
	var good:bool=survey.get("ok",false)
	var label:="Select the far stop"
	var code:="Kestrel   /   Recent drives"
	if _arm:code="Kestrel   /   New drive"
	if endpoint:
		code="A  %02d    /    B  %02d"%[origin,endpoint]
		label="Road certified" if good else "Drive needs attention"
	if _edit>=0:label="Adjust waypoints"
	header(p,w,code,label,OKAY if good or not endpoint else WARN)
	var h:=r.size.y-358.
	_road_plot(Rect2(p+Vector2.DOWN*132.,Vector2(w,h)))
	var base:=p+Vector2.DOWN*(163.+h)
	if _edit>=0:
		if _map.local():
			line(base+Vector2.DOWN*2.,base+Vector2(20.,2.),OKAY,3.)
			copy(base+Vector2.RIGHT*28.,"Kestrel tracks",19,OKAY)
			var hue:=COPPER if not _map.changed else SUB
			var curve:="Last test" if _map.changed else "Tern path"
			copy(base+Vector2.RIGHT*w,curve if _map.has_curve() else "No curve",19,hue,strong,1.)
			draw_dashed_line(base+Vector2(w*.39,2.),base+Vector2(w*.39+24.,2.),COPPER if _map.changed else PAPER,2.,5.)
			copy(base+Vector2(w*.39+32.,0.),"Pins",19,COPPER if _map.changed else PAPER)
		else:
			strip(base,w,"Selected pin","%d    /    %d"%[_edit,_pins.size()-2])
		var note:="Test the revised curve to check turns and vehicle clearance."
		if not good and not _map.changed:
			note=survey.message
			if survey.code=="corridor":note+=" Follow the teal drive or survey the turn again."
			elif survey.code in ["grade","bank"]:note+=" Skirt the rust-coloured terrain."
		paragraph(base+Vector2.DOWN*42.,note,20,w,SUB if good else WARN)
		if selected in [0,1,2,3,5]:options(r,["Waypoint","East","North","Nudge step","","Map scale"][selected])
	elif not endpoint:
		strip(base,w,"A    /    "+game.fabricator.tag(origin),_tag(origin).get_slice("·",1).strip_edges(),COPPER)
		var help_text:="Drive between the two loading lanes. The first trip can already count. Keep the stops clear of rocks and buildings."
		if selected<rows.size() and (rows[selected].id.begins_with("plan:") or rows[selected].id=="resume"):
			var id:int=rows[selected].id.get_slice(":",1).to_int()
			if rows[selected].id=="resume":
				id=fleet.history.draft_stop(origin)
				help_text="Saved waypoints   /   %d. Recheck the route before assigning a truck."%maxi(0,_draft_road.size()-2)
			strip(base+Vector2.DOWN*41.,w,"B    /    "+game.fabricator.tag(id),_tag(id).get_slice("·",1).strip_edges(),OKAY)
		paragraph(base+Vector2.DOWN*90.,help_text,21,w,TEXT)
	elif not good:
		paragraph(base,survey.message,24,w,WARN,strong)
		var advice:="Approach the exchange through the open lane. Pass alongside the far depot."
		if survey.code=="corridor":advice="Move pins towards the driven line. If the truck swings wide near a stop, reorient the stop or drive a wider turn."
		elif survey.code=="rock":advice="Mark the obstruction and use the reclaim tool to split it on foot. Or adjust the pins around it."
		elif survey.code=="building":advice="Adjust nearby pins or move the obstruction. A sled crossing carries conveyors above the road."
		paragraph(base+Vector2.DOWN*90.,advice,20,w,SUB)
	else:
		strip(base,w,"One way",distance_text(survey.distance)+"    /    "+_duration(survey.seconds),OKAY)
		strip(base+Vector2.DOWN*43.,w,"Climb out and back","%.0f m    /    %.0f m"%[_rated.climb.x,_rated.climb.y])
		strip(base+Vector2.DOWN*86.,w,"Steepest grade","%.1f%%"%(survey.max_grade*100.))
		var trace:=PackedVector2Array()
		for v in _profile:trace.append(base+Vector2(0.,124.)+v*Vector2(w,52.))
		draw_polyline(trace,OKAY,2.5,true)
		for i in trace.size():
			var point:=trace[i]
			line(point,Vector2(point.x,base.y+181.),Color(OKAY,.17),1.5)


func _manifest_display(r:Rect2) -> void:
	var p:=r.position
	var w:=r.size.x
	header(p,w,"A  %02d    /    B  %02d"%[origin,endpoint],"Two-way manifest")
	for leg in 2:
		var at:=p+Vector2.DOWN*(154.+leg*98.)
		var id:=endpoint if leg else origin
		var selected_item:String=_names[selected] if _filter==leg and selected<_names.size() else manifest[leg]
		var tint:=COPPER if not leg else OKAY
		_label_stop(at+Vector2(17.,15.),"B" if leg else "A",tint)
		clipped(at+Vector2.RIGHT*50.,_tag(id),21,w-50.,SUB)
		clipped(at+Vector2(50.,36.),_item(selected_item),25,w-50.,tint,strong)
	line(p+Vector2(0,325.),p+Vector2(w,325.))
	var info:=p+Vector2.DOWN*362.
	if not survey.get("ok",false):
		paragraph(info,survey.get("message","Check both stops before you commission the vehicle."),23,w,WARN)
		return
	var use:Vector2=_rated.kwh
	if manifest[0]=="":use.x*=.73
	if manifest[1]=="":use.y*=.73
	var kwh:=use.x+use.y
	var seconds:float=kwh*3600./.92/Fleet.CHARGERS[charge]
	var lift:float=Fleet.LIFT_KW[yard.units[origin].kind]
	strip(info,w,"Distance per circuit",distance_text(survey.distance*2.))
	strip(info+Vector2.DOWN*42.,w,"Drive energy per circuit","%.2f kWh"%kwh)
	strip(info+Vector2.DOWN*84.,w,"Replace this charge",_duration(seconds))
	strip(info+Vector2.DOWN*126.,w,"Charger and lift peak","%.2f kW"%(Fleet.CHARGERS[charge]+lift),COPPER)
	if _filter>=0:
		strip(info+Vector2.DOWN*177.,w,"Cargo index","%d    /    %d"%[selected+1,_names.size()],SUB)
	elif selected in [2,3]:
		options(r,(Catalog.counted(least,"pallet")+" minimum") if selected==2 else "%.2f kW limit"%Fleet.CHARGERS[charge])
	else:
		paragraph(info+Vector2.DOWN*170.,"Estimates assume nine pallets on each loaded leg. The exchange can charge during transfers.",20,w,SUB)


static func delivery_counter(route:Dictionary) -> String:
	if route.unloading:
		# Include the pallet on the arm in the manifest. Only the
		# receipt counts as landed. The final lift closes the load.
		var landed:=Line.count(route.receipt)
		var total:=landed+Line.count(route.cargo)+int(route.parcel!="")
		return "%d of %d landed"%[landed,total]
	return Catalog.counted(route.journeys,"load")+"    /    "+Catalog.counted(route.pallets,"pallet")


func _service_display(r:Rect2) -> void:
	var p:=r.position
	var w:=r.size.x
	var active:bool=task.stage=="moving"
	var berth:int=Fleet.destination(task) if active else Fleet.where(task)
	var status:String=task.status
	var hue:=WARN if not task.enabled or task.warned else OKAY
	header(p,w,"Tern  %02d    /    %s  %02d"%[serial,"To" if active else "At",berth],status,hue)
	var bays:=p+Vector2.DOWN*144.
	for index in Fleet.CAPACITY:
		var slot:int=Fleet.Art.ORDER[index]
		var spot:=bays+Vector2((slot%3)*55.,floori(slot/3.)*51.)
		var load_item:String=task.loads[index] if index<task.loads.size() else ""
		var moving:bool=task.slot==slot
		var tint:=COPPER if moving else (OKAY if load_item!="" else FAINT)
		var box:=Rect2(spot,Vector2(48.,44.))
		draw_rect(box,Color(tint,.25 if moving or load_item!="" else .05))
		draw_rect(box,tint,false,2.)
		if moving or load_item!="":
			var key:String=task.parcel if moving else load_item
			copy(box.get_center(),Catalog.noun(key).left(2).to_upper(),17,tint,SMALL,.5)
		else:line(box.position+Vector2(19.,22.),box.position+Vector2(29.,22.),FAINT,1.5)
	var top:=bays+Vector2.RIGHT*189.
	var cargo:Dictionary=task.cargo
	strip(top+Vector2.DOWN*10.,w-189.,"Secured","%d of 9"%task.loads.size(),OKAY)
	var details:="No cargo aboard" if cargo.is_empty() else quantities(cargo)
	clipped(top+Vector2.DOWN*50.,details,20,w-190.,TEXT)
	var note:="Loading arm clear"
	if task.parcel!="":note=("Offload   " if task.unloading else "Pickup   ")+Catalog.noun(task.parcel)
	clipped(top+Vector2.DOWN*93.,note,20,w-190.,COPPER if task.parcel!="" else SUB)
	var ratio:float=0.
	if task.parcel!="":ratio=task.timer/Fleet.HANDLING[yard.units[berth].kind]
	bar(top+Vector2.DOWN*127.,w-190.,ratio,COPPER)
	var d:=p+Vector2.DOWN*333.
	strip(d,w,"Traction battery","%.2f   /   %.1f kWh"%[task.energy,Fleet.BATTERY])
	bar(d+Vector2.DOWN*26.,w,task.energy/Fleet.BATTERY,OKAY if task.energy>.8 else WARN)
	strip(d+Vector2.DOWN*70.,w,"Live handling and charge","%.2f kW"%(task.draw if yard.units[berth].powered else 0.),COPPER if task.charging else TEXT)
	if active and survey.ok:
		strip(d+Vector2.DOWN*113.,w,"Arrival estimate",_duration((survey.seconds-task.at)/maxf(.1,task.brake)) if task.advancing else "Stopped")
		bar(d+Vector2.DOWN*141.,w,task.at/survey.seconds)
	else:
		strip(d+Vector2.DOWN*113.,w,"At this stop",_tag(berth).get_slice("·",1).strip_edges())
	strip(d+Vector2.DOWN*180.,w,"This stop" if task.unloading else "Delivered",delivery_counter(task))
	strip(d+Vector2.DOWN*222.,w,"Distance covered","%.2f km"%task.km)
	if game.shift.remaining>0.:bar(Vector2(r.position.x,r.end.y-12.),w,1.-game.shift.remaining/game.shift.period,COPPER)


func describe(r:Rect2) -> void:
	if not yard.units.has(origin) or (endpoint and not yard.units.has(endpoint)):return
	if tab==SERVICE and serial:
		_service_display(r)
	elif tab==MANIFEST and endpoint:
		_manifest_display(r)
	else:
		_survey_display(r)
