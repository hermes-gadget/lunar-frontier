class_name RegionAtlas
extends "res://scripts/ui/navigator.gd"
## North-up, metric map. The GPU reads the same heightfield as the chassis,
## the survey overlay draws actual readings and drives from the expedition.
const Map:=preload("res://scripts/session/cartography.gd")
const Catalog:=preload("res://scripts/sim/catalog.gd")
const Line:=preload("res://scripts/sim/production.gd")
const Grid:=preload("res://scripts/sim/grid.gd")
const FlightRange:=preload("res://scripts/sim/flight_range.gd")
const MAP_SHADER:=preload("res://shaders/region_chart.gdshader")
const TABS:=["Topography","Slopes","Sunlight","Power","Freight","Deposits"]
const DEPOSITS:=5
const MIN_SPAN:=60.
const MAX_SPAN:=6610.
const LABEL_DELTA:={
	"Landing Bench":Vector2(0,0),"Kiln Quarry":Vector2(-1,-1),"Sun Saddle":Vector2(1,1),
	"Cold Cut":Vector2(1,-1),"Switchback Pass":Vector2(-1,1),
	"Glass Flats":Vector2(1,-1),"Far Spur":Vector2(1,-1),"Departure Terrace":Vector2(1,-1)}
var game: Node
var chart: Map
var ink:=ColorRect.new()
var terrain:=ShaderMaterial.new()
var cards:=Rect2()
var grid:=Rect2()
var area_scale:=1.
var focus:=Vector2.ZERO
var height:=4460.
var labels: Array=[]
var tab:=0
var _key_pan:=Vector2.ZERO
var _stick_pan:=Vector2.ZERO
var _pan_keys:Dictionary={}
var _zoom:=Vector2.ZERO
var _start:=Vector2.ZERO
var _drag:=false
var _dragged:=false
var _cursor_free:=false
var _list: Array[Dictionary]=[]
var _screen_lines:Array[PackedVector2Array]=[]
var _span_generation:=""
var _frame:=Rect2()
var _first:=0
var _history:Array[PackedVector2Array]=[]


func setup(world:Node) -> void:
	game=world
	chart=game.chart
	attach(game.inputs,game.audio)
	process_mode=Node.PROCESS_MODE_PAUSABLE
	var shade:=ColorRect.new()
	shade.name="Screen"
	shade.color=Color(.002,.007,.011,.88)
	shade.show_behind_parent=true
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	terrain.shader=MAP_SHADER
	terrain.set_shader_parameter("elevation",chart.field.texture())
	ink.material=terrain
	ink.show_behind_parent=true
	ink.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(ink)
	hide()


static func flat(p:Vector3) -> Vector2:
	return Vector2(p.x,p.z)


func _point(position_xz:Vector2) -> Vector2:
	return grid.get_center()+(position_xz-focus)*area_scale


func _world(p:Vector2) -> Vector2:
	return focus+(p-grid.get_center())/area_scale


func _limit(p:Vector2) -> Vector2:
	return p.clamp(Vector2(-3000,-3000),Vector2(3000,3000))


func reset_navigation() -> void:
	super.reset_navigation()
	_key_pan=Vector2.ZERO
	_stick_pan=Vector2.ZERO
	_pan_keys.clear()
	_zoom=Vector2.ZERO
	_drag=false


func _marked(item:Dictionary) -> bool:
	# The field desk and freight dispatch use shorter labels for the
	# same installation. Their station ID survives a save and reload.
	if chart.unit_id>0:return item.id==chart.unit_id
	return chart.waypoint!="" and chart.waypoint==item.label


static func _freight_site(kind:String) -> bool:
	return kind=="launch" or Catalog.CARDS[kind].get("rail",false)


func open() -> void:
	game.show_panel(self)
	show()
	_cursor_free=false
	_history=chart.history.paths()
	_span_generation=""
	var comparing:bool=game.scanner.echo>0. and game.scanner.compare
	game.scanner.compare=false
	if comparing:
		tab=DEPOSITS
		focus=Vector2.ZERO
		height=4920.
		selected=0
	_rebuild()
	var pick:=clampi(selected,0,maxi(0,_list.size()-1))
	if chart.waypoint and not comparing:
		for i in _list.size():
			if _marked(_list[i]): pick=i
	clear_page(pick)
	_reveal_focus()
	if height<1500. and (pick>=_list.size() or not _marked(_list[pick])):
		focus=flat(game.actor.position)
		_cursor_free=true
	elif height<1500. and pick<_list.size():focus=flat(_list[pick].position)
	effect("submit")


func road_overview(serial:int,origin:int) -> void:
	tab=4
	open()
	var initial:=flat(game.yard.units[origin].position)
	var bounds:=Rect2(initial,Vector2.ZERO)
	if serial and game.yard.fleet.lines.has(serial):
		height=215.
		for i in _list.size():
			if _list[i].id!=serial:continue
			choose(i)
			focus=flat(_list[i].position)
			return
	else:
		for path in _history:
			for p:Vector2 in path:bounds=bounds.expand(p)
	focus=bounds.get_center()
	height=clampf(maxf(bounds.size.y,bounds.size.x*.86)*1.32+21.,MIN_SPAN,MAX_SPAN)
	_cursor_free=true
	_span_generation=""


func _signals() -> void:
	var scanner=game.scanner
	var origin:Vector3=scanner.origin()
	for channel:String in scanner.channels:
		var group:=[]
		var i:int=scanner.KEYS.find(channel)
		var name_text:String=scanner.LABELS[i]
		var tier:int=Catalog.Book.RULES[channel][1]
		for point:Vector3 in Catalog.deposits(game.field,channel):
			var title:=Catalog.outcrop_name(game.field,channel,point)
			var metres:float=origin.distance_to(point)
			var info:="%s   /   %+.0f m from here"%[name_text,point.y-origin.y]
			var detail:="Mine within %.0f m. "%Catalog.SEAM_RADIUS
			if not game.creative and game.yard.phase<tier:detail="Extraction opens at tier %d. "%tier
			detail+=scanner.USES[i]+". Each load weighs %.0f kg."%Catalog.CARGO[channel].kg
			group.append({"label":title,"name":title,"position":point,"id":0,"tone":scanner.TONES[i],
				"channel":channel,"distance":metres,"detail":info,"guide":detail})
		group.sort_custom(func(a,b):return a.distance<b.distance)
		_list.append_array(group)


func _rebuild() -> void:
	_list.clear()
	if tab==DEPOSITS:_signals()
	if tab==4:
		for t:Dictionary in game.yard.fleet.lines.values():
			var name_tag:="Tern %02d"%t.id
			var target:int=game.yard.fleet.destination(t) if t.stage=="moving" else game.yard.fleet.where(t)
			var label:="Bound for" if t.stage=="moving" else "At"
			var note:="%s %s. %d / 9 pallets aboard. %.1f kWh remaining."%[
				label,game.fabricator.tag(target),Line.count(t.cargo),t.energy]
			_list.append({"label":name_tag,"name":name_tag,"id":t.id,"vehicle":true,
				"detail":t.status,"guide":note,"position":game.yard.fleet.pose(t).origin,
				"tone":COPPER if t.enabled and not t.warned else ERROR})
	if tab<3:
		for label:String in Map.SITES:
			var details:Array=Map.SITES[label]
			var tone:Color=Catalog.CARGO[details[2]].tone if details[2]!="" else PAPER
			_list.append({"label":label,"name":label,"detail":details[0],"guide":details[1],"position":chart.field.site(label),"id":0,"tone":tone})
	if tab==0:
		_list.append({"label":Map.ROVER,"name":Map.ROVER,"detail":"Crew rover","guide":"Find the driver’s door on the left of the cockpit.",
			"position":game.pilot.rover.position,"id":0,"tone":OKAY})
		var apron:int=game.yard.closest("launch",Vector3.ZERO)
		if apron and not game.yard.closest("gallery",Vector3.ZERO):
			var options:=FlightRange.hints(game.yard,apron)
			options.sort_custom(func(a,b):return a.distance<b.distance if a.behind==b.behind else not a.behind)
			for v:Dictionary in options:
				_list.append({"label":v.label,"name":v.label,"position":v.position,"id":0,"tone":WARN if v.behind else OKAY,
					"detail":"G01   /   %s   ·   %.0f m to L01"%["Tower side" if v.behind else "Clear view",v.distance],
					"guide":"The service tower will hide part of Harrier until liftoff. Select another shelf for a clear view." if v.behind else
					"Site for the observation gallery. Bring seven frames, a gallery kit and 2.4 kW. Select G01 near the marker."})
	# Preserve a signal across all three terrain layers. Power and freight
	# remain dedicated to the visible networks.
	if tab<3:
		for key:String in game.yard.archives.logbook:
			var relics=game.relics
			var recovered:bool=game.yard.archives.ready(key)
			var label:String=relics.label(key)
			var details:Dictionary=relics.Archive.SITES[key]
			var point:Vector3=chart.field.ground(relics.Archive.site(key).stand)
			_list.append({"label":label,"name":label,"id":0,"recovered":recovered,"position":point,
				"detail":details.process if recovered else "Survey recorder","guide":relics.guide(key),
				"tone":OKAY if recovered else COPPER})
	if tab==3 or tab==4:
		for u:Dictionary in game.yard.units.values():
			var info:Dictionary=Catalog.CARDS[u.kind]
			if tab==4 and not _freight_site(u.kind):continue
			# Kestrel must dock at the ramp of a rotated L01, well away
			# from the footprint centre used for the foundation and grid.
			var stop:=Catalog.receiving(u.kind,u.position,u.yaw)
			var title:String=info.name+"  ·  %02d"%u.id
			var text:String=Line.STATUS.get(u.duty,u.duty)
			if tab==3: text+="    /    %+.2f kW"%u.flow
			_list.append({"label":title,"name":"%02d    /    "%u.id+info.name,"id":u.id,
				"detail":text,"guide":info.note,"position":stop,"tone":OKAY if u.powered else WARN})
	selected=clampi(selected,0,maxi(0,_list.size()-1))
	_first=clampi(_first,0,maxi(0,_list.size()-9))


func back() -> void:
	game.close_panel()
	effect("back")


func change_tab(by:int) -> void:
	var previous:=tab
	var old_label:String=_list[selected].label if selected>=0 and selected<_list.size() else ""
	tab=posmod(tab+by,TABS.size())
	_rebuild()
	var choice:=0
	if previous<3 and tab<3:
		choice=clampi(selected,0,maxi(0,_list.size()-1))
		if not old_label.is_empty():
			for i in _list.size():
				if _list[i].label==old_label:
					choice=i
					break
	clear_page(choice)
	_cursor_free=false
	_first=0
	_reveal_focus()
	if tab==DEPOSITS:
		focus=Vector2.ZERO
		height=4920.
	elif tab>=3 and height>800.:
		height=255.
		focus=flat(game.actor.position)
		if not _list.is_empty():focus=flat(_list[0].position)
	elif tab==0 and height<800.:
		focus=Vector2.ZERO
		height=4460.
	effect()


func choose(i:int) -> void:
	super.choose(i)
	if selected<0 or selected>=_list.size(): return
	_cursor_free=false
	var p:=flat(_list[selected].position)
	if hovered=="" and (height<1650. or not grid.grow(-68.).has_point(_point(p))): focus=p
	_reveal_focus()


func _reveal_focus() -> void:
	if selected<_first: _first=selected
	elif selected>=_first+9: _first=selected-8


func scroll_list(step:int) -> void:
	if _list.is_empty():return
	if _list.size()<=9:choose(clampi(selected+step,0,_list.size()-1))
	else:pan_to(_first+step,selected-_first)


func pan_to(start:int,anchor:int) -> void:
	if _list.is_empty():return
	_first=clampi(start,0,maxi(0,_list.size()-9))
	choose(clampi(_first+anchor,0,_list.size()-1))


func page_button(direction:int) -> void:
	pan_to(_first+9*direction,selected-_first)


func move_focus(step:Vector2i) -> void:
	if step.y and not _list.is_empty(): choose(posmod(selected+step.y,_list.size()))
	elif step.x: zoom_at(grid.get_center(),.68 if step.x>0 else 1.47)


func zoom_at(at:Vector2, factor:float) -> void:
	var before:=_world(at)
	var old:=height
	height=clampf(height*factor,MIN_SPAN,MAX_SPAN)
	focus=_limit(before+(focus-before)*height/old)
	if at!=grid.get_center(): _cursor_free=true


func secondary() -> void:
	focus=flat(game.actor.position)
	height=310.
	_cursor_free=true
	effect()


func accept(id:String="", where:=Vector2.ZERO) -> void:
	if id.begins_with("tab:"):
		change_tab(id.get_slice(":",1).to_int()-tab)
		return
	match id:
		"back": back()
		"home": secondary()
		"plus": zoom_at(grid.get_center(),.58)
		"minus": zoom_at(grid.get_center(),1.72)
		"overview":
			focus=Vector2.ZERO
			height=MAX_SPAN
			_cursor_free=false
		"remove":
			chart.clear()
			effect()
		"next","prev":
			if not _list.is_empty():choose(clampi(selected+(9 if id=="next" else -9),0,_list.size()-1))
		_:
			if id=="point" and where.is_finite(): _pin(_world(where))
			elif id.is_empty() and (_cursor_free or _list.is_empty()): _pin(focus)
			elif selected>=0 and selected<_list.size():
				var target:Dictionary=_list[selected]
				if _marked(target):
					chart.clear()
					tip("Marker removed.")
					effect()
					return
				chart.set_marker(target.label,target.position,target.id)
				if target.has("channel"):game.scanner.follow(target.channel,target.label)
				game.close_panel()
				effect("submit")


func _pin(at:Vector2) -> void:
	if _limit(at)!=at:
		tip("Choose a point inside the survey boundary.")
		return
	chart.set_marker(Map.WAYPOINT,chart.field.ground(at))
	game.close_panel()
	effect("submit")


func intercept(event:InputEvent) -> bool:
	if not event is InputEventJoypadButton and close_shortcut(event,"map",[KEY_HOME,KEY_H,
		KEY_EQUAL,KEY_KP_ADD,KEY_MINUS,KEY_KP_SUBTRACT,KEY_END,KEY_DELETE,KEY_C]):
		back()
		return true
	if event is InputEventKey:
		var key:Key=event.physical_keycode
		if key in [KEY_W,KEY_A,KEY_S,KEY_D]:
			_pan_keys[key]=event.pressed
			_key_pan=Vector2(float(_pan_keys.get(KEY_D,false))-float(_pan_keys.get(KEY_A,false)),
				float(_pan_keys.get(KEY_S,false))-float(_pan_keys.get(KEY_W,false)))
			return true
		if event.pressed:
			match key:
				KEY_HOME,KEY_H: secondary();return true
				KEY_EQUAL,KEY_KP_ADD: move_focus(Vector2i.RIGHT);return true
				KEY_MINUS,KEY_KP_SUBTRACT: move_focus(Vector2i.LEFT);return true
				KEY_END: accept("overview");return true
				KEY_DELETE,KEY_C: accept("remove");return true
	elif event is InputEventJoypadMotion:
		if event.axis==JOY_AXIS_RIGHT_X:
			_stick_pan.x=event.axis_value
			return true
		if event.axis==JOY_AXIS_RIGHT_Y:
			_stick_pan.y=event.axis_value
			return true
		if event.axis==JOY_AXIS_TRIGGER_LEFT:
			_zoom.x=maxf(0.,event.axis_value)
			return true
		if event.axis==JOY_AXIS_TRIGGER_RIGHT:
			_zoom.y=maxf(0.,event.axis_value)
			return true
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index==JOY_BUTTON_Y: accept("remove");return true
		if event.button_index==JOY_BUTTON_RIGHT_STICK: accept("overview");return true
	elif event is InputEventMouseMotion and _drag:
		if event.position.distance_to(_start)>4.: _dragged=true
		if _dragged:
			focus=_limit(focus-event.relative/(units*area_scale))
			_cursor_free=true
		return true
	elif event is InputEventMouseButton:
		var p:Vector2=event.position/units
		if _drag and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
			_drag=false
			if not _dragged and grid.has_point(p):accept("point",p)
			return true
		if grid.has_point(p) and event.pressed:
			if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				zoom_at(p,.76 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1./.76)
				return true
			if event.button_index==MOUSE_BUTTON_LEFT and hit(p).is_empty():
				_start=event.position
				_drag=true
				_dragged=false
				return true
	return false


func _process(dt:float) -> void:
	if not visible: return
	var shift:=_key_pan+(_stick_pan if _stick_pan.length()>.2 else Vector2.ZERO)
	if shift.length_squared()>.001:
		focus=_limit(focus+shift.limit_length()*height*.64*dt)
		_cursor_free=true
	if absf(_zoom.x-_zoom.y)>.08: zoom_at(grid.get_center(),exp((_zoom.x-_zoom.y)*1.7*dt))
	if tab==3 or tab==4:_rebuild()
	if tab==4 and not _cursor_free and selected<_list.size() and _list[selected].get("vehicle",false):
		focus=flat(_list[selected].position)
	update_nav(dt)


func _draw() -> void:
	if not visible: return
	interface_scale=game.visor.interface_scale
	layout(Vector2(1490,944))
	areas.clear()
	labels.clear()
	var window:=Vector2(minf(span.x-82.,1950.),minf(span.y-60.,1120.))
	_frame=Rect2(center-.5*window,window)
	var origin:=_frame.position
	var w:=window.x
	title_bar("Rook Highlands","DIRECT DISTANCES     /     %.2f KM DRIVEN"%chart.kilometres,origin,w)
	tab_bar(Rect2(origin+Vector2.DOWN*79.,Vector2(w,53)),TABS,tab)
	var map_height:=window.y-251.
	var list_width:=clampf(w*.297,436.,510.)
	grid=Rect2(origin+Vector2.DOWN*157.,Vector2(w-list_width-27.,map_height))
	cards=Rect2(Vector2(grid.end.x+27.,grid.position.y),Vector2(list_width,map_height))
	area_scale=grid.size.y/height
	ink.position=(grid.position*units).round()
	ink.size=(grid.size*units).round()
	terrain.set_shader_parameter("center_xz",focus)
	terrain.set_shader_parameter("extent",grid.size/area_scale)
	terrain.set_shader_parameter("interval",20. if height>2250. else (5. if height>600. else 1.))
	terrain.set_shader_parameter("metres_per_pixel",1./(area_scale*units))
	terrain.set_shader_parameter("sunlight",Grid.sun(game.yard.time))
	terrain.set_shader_parameter("overlay",0 if tab==DEPOSITS else tab)
	draw_rect(grid,Color(BORDER,.84),false,1.4)
	_map()
	_list_view()
	var bottom:=Vector2(origin.x,_frame.end.y-28.)
	line(bottom-Vector2.DOWN*42.,bottom+Vector2(w,-42))
	var x:=bottom.x
	x+=hint_key(Vector2(x,bottom.y),"LB / RB","Q / E","Layer")
	x+=hint_key(Vector2(x,bottom.y),"D-pad","Up / Down","Site")
	x+=hint_key(Vector2(x,bottom.y),"RS","WASD","Pan")
	x+=hint_key(Vector2(x,bottom.y),"LT / RT","Wheel","Zoom")
	var button:=Rect2(_frame.end.x-463.,bottom.y-25.,292.,50.)
	var cap:="Place pin" if _cursor_free or _list.is_empty() else ("Clear marker" if _marked(_list[selected]) else "Track site")
	action_button(button,("A   " if inputs.pad else "Enter   ")+cap,"pin",true)
	if cap=="Place pin": areas[-1].id=""
	action_button(Rect2(_frame.end.x-151.,bottom.y-25.,151.,50.),"Back","back")
	if message!="": draw_note()


func _list_view() -> void:
	var card_h:=(cards.size.y-234.)/9.
	var arrow_width:=49. if _list.size()>9 else 0.
	if _list.is_empty() and tab==DEPOSITS:
		paragraph(cards.position+Vector2.DOWN*22.,"No returns logged. Close the map, hold "+inputs.hint("survey")+" and choose a material. Each pulse adds three deposits here.",24,cards.size.x,SUB)
	elif _list.is_empty():
		paragraph(cards.position+Vector2.DOWN*22.,"No installations to show on this layer. Power and freight lines appear here as the colony grows.",24,cards.size.x,SUB)
	for i in range(_first,mini(_first+9,_list.size())):
		var item:Dictionary=_list[i]
		var box:=Rect2(cards.position+Vector2.DOWN*(i-_first)*card_h,Vector2(cards.size.x-arrow_width,card_h-4.))
		var active:=i==selected and not _cursor_free
		area(box.grow_individual(0,2.,0,2.),"place:"+str(i),i)
		draw_rect(box,Color("243f4d") if active else Color(.035,.088,.125,.94))
		if active: line(box.position,box.position+Vector2.DOWN*box.size.y,COPPER,3.)
		var c:=Vector2(box.position.x+24.,box.get_center().y)
		var pinned:=_marked(item)
		var visited:bool=item.get("recovered",false) or chart.surveyed.has(item.label) or item.id!=0 or item.label==Map.ROVER
		var tint:Color=COPPER if pinned else item.tone
		pip(c,8.,tint,pinned or visited)
		var metres:float=game.actor.position.distance_to(item.position)
		var value:=distance_text(metres)
		var col:Color=PAPER if active else (TEXT if chart.open_label(item.label) else SUB)
		clipped(c+Vector2.RIGHT*23.,item.name,22,box.size.x-measure(value,20,SMALL)-90.,col,strong)
		copy(Vector2(box.end.x-17.,c.y),value,20,SUB,SMALL,1.)
	if arrow_width:
		scrollbar(Rect2(cards.end.x-44.,cards.position.y,44.,card_h*9.-4.),_first,9,_list.size())
	var p:=Vector2(cards.position.x,cards.end.y-218.)
	line(p,p+Vector2.RIGHT*cards.size.x,BORDER)
	var at:=focus
	var guide:="Move the crosshair and place a marker. Track sites from the list, or click a point on the surface."
	var title:="FIELD PIN"
	if not _cursor_free and not _list.is_empty() and selected<_list.size():
		var row:Dictionary=_list[selected]
		at=flat(row.position)
		guide=row.guide
		title=row.detail.to_upper()
		if tab!=DEPOSITS and not chart.open_label(row.label): title+="   /   PHASE %d"%Map.SITES[row.label][3]
	var near_archive:=not _cursor_free and selected<_list.size() and _list[selected].has("recovered") and at.distance_to(flat(game.actor.position))<=235.
	if not near_archive and not chart.waypoint.is_empty() and at.distance_to(flat(chart.point))<2.:
		var trip:=chart.drive_note()
		if not trip.is_empty():guide=trip
	var offset:=at-flat(game.actor.position)
	var bearing:=posmod(roundi(rad_to_deg(atan2(offset.x,-offset.y))),360)
	var level:=chart.field.height(at.x,at.y)
	var slope:=100.*tan(chart.field.up(at.x,at.y).angle_to(Vector3.UP))
	clipped(p+Vector2.DOWN*31.,title,20,cards.size.x,OKAY,SMALL)
	copy(p+Vector2.DOWN*68.,"%03d°    /    %+.1f m    /    Site %.0f%%"%[bearing,level,slope],21,PAPER,strong)
	paragraph(p+Vector2.DOWN*108.,guide,21,cards.size.x-1.,TEXT,null,1.22)
	if not chart.waypoint.is_empty():
		action_button(Rect2(p+Vector2.DOWN*176.,Vector2(cards.size.x,42.)),("Y    " if inputs.pad else "C    ")+"Clear    ·    "+chart.waypoint,"remove")


func _connect(from:Vector2,to:Vector2,colour:Color,weight:float) -> void:
	var a:=from
	var b:=to
	var box:=grid.grow(-2.)
	for i in 2:
		if maxf(a[i],b[i])<box.position[i] or minf(a[i],b[i])>box.end[i]: return
		if is_equal_approx(a[i],b[i]): continue
		for side:int in [0,1]:
			var wall:float=box.end[i] if side else box.position[i]
			if (a[i]>wall if side else a[i]<wall):
				a=a.lerp(b,(wall-a[i])/(b[i]-a[i]))
			elif (b[i]>wall if side else b[i]<wall):
				b=b.lerp(a,(wall-b[i])/(a[i]-b[i]))
	if a.distance_squared_to(b)>.02: line(a,b,colour,weight)


func _trail() -> void:
	var signature:="%v/%v/%f/%v"%[focus,grid.size,area_scale,grid.position]
	if signature!=_span_generation:
		_span_generation=signature
		_screen_lines.clear()
		for points in _history:
			var path:=PackedVector2Array()
			for dot in points:
				var p:=_point(dot)
				if path.size() and path[-1].distance_squared_to(p)<3.: continue
				if not grid.grow(-2.).has_point(p):
					if path.size()>=2: _screen_lines.append(path)
					path=PackedVector2Array()
					continue
				path.push_back(p)
			if path.size()>=2: _screen_lines.append(path)
	for path in _screen_lines:
		draw_polyline(path,Color(.006,.033,.044,.87),5.2,true)
		draw_polyline(path,OKAY,2.2,true)


func _freight_routes() -> void:
	for rig:Dictionary in game.yard.fleet.lines.values():
		var hue:=COPPER if rig.enabled and not rig.warned else ERROR
		var points:PackedVector3Array=rig.road.points
		var stride:=maxi(1,floori(points.size()/240.))
		for i in range(0,points.size()-1,stride):
			var a:=_point(flat(points[i]))
			var b:=_point(flat(points[mini(points.size()-1,i+stride)]))
			_connect(a,b,INK,5.5)
			_connect(a,b,hue,3.)


func _freight_markers() -> void:
	for rig:Dictionary in game.yard.fleet.lines.values():
		var hue:=COPPER if rig.enabled and not rig.warned else ERROR
		var pose:Transform3D=game.yard.fleet.pose(rig)
		var p:=_point(flat(pose.origin))
		if not grid.grow(-17.).has_point(p):continue
		var fwd:=flat(pose.basis.z).normalized()*(1. if rig.reverse else -1.)
		var active:bool=tab==4 and not _cursor_free and selected<_list.size() and _list[selected].id==rig.id
		if active:
			pip(p,24.,Color(INK,.81),true)
			pip(p,20.,hue)
		pip(p,14.,INK,true)
		chevron(p,fwd,8.,hue,3.)
		if tab!=4:continue
		var tag:="Tern %02d"%rig.id
		var w:=measure(tag,18,strong)+21.
		for offset:Vector2 in [Vector2(20.,-17.),Vector2(-w-20.,-17.),Vector2(-w*.5,-52.)]:
			var box:=Rect2(p+offset,Vector2(w,34.))
			if not grid.grow(-6.).encloses(box):continue
			if labels.any(func(other:Rect2)->bool:return other.intersects(box)):continue
			labels.append(box)
			draw_rect(box,INK)
			copy(box.get_center(),tag,18,hue,strong,.5)
			break


func _rover_line() -> void:
	var guide:=chart.guide
	var trail:=guide.path
	if chart.progress>=trail.size()-1:return
	var here:=_point(flat(game.pilot.rover.position))
	var first:=_point(flat(trail[chart.progress]))
	_connect(here,first,COPPER,2.5)
	var spacing:=floori(13./maxf(.005,area_scale*2.6))
	var stride:=clampi(spacing,1,6)
	var cursor:=chart.progress
	var trace:=PackedVector2Array()
	var prev:=first
	while cursor<trail.size()-1:
		cursor=mini(cursor+stride,trail.size()-1)
		var next:=_point(flat(trail[cursor]))
		trace.append(next)
		_connect(prev,next,Color("090e13"),7.)
		prev=next
	var next_arrow:=31.
	var stripe:=0.
	for last:Vector2 in trace:
		var d:=first.distance_to(last)
		_connect(first,last,Color("ff993c"),3.6)
		if d<.01:continue
		# Carry the stripe phase between terrain samples. This keeps the
		# route visible over both rust-red slopes and deep shadows.
		var pos:=0.
		while pos<d:
			var end:=minf(d,pos+19.-stripe)
			if stripe<7.:
				_connect(first.lerp(last,pos/d),first.lerp(last,minf(end,pos+7.-stripe)/d),Color("fff3c9"),1.65)
			stripe=fposmod(stripe+end-pos,19.)
			if stripe>18.999:stripe=0.
			pos=end
		if next_arrow<d:
			var sign_at:=first.lerp(last,next_arrow/d)
			if grid.grow(-16.).has_point(sign_at):
				chevron(sign_at,first.direction_to(last),7.,INK,5.)
				chevron(sign_at,first.direction_to(last),7.,PAPER,2.3)
			next_arrow+=76.
		next_arrow-=d
		first=last


func _map() -> void:
	var stations:Dictionary=game.yard.units
	var suit:=_point(flat(game.actor.position))
	_trail()
	if tab==3:
		game.network.refresh(game.actor.position)
		for connection:Dictionary in game.network.pairings:
			var a:=_point(flat(stations[connection.a].position))
			var b:=_point(flat(stations[connection.b].position))
			_connect(a,b,Color(OKAY if connection.clear else ERROR,.52),1.65)
		for lead:Dictionary in game.yard.leads.values():
			var a:=_point(flat(stations[lead.a].position))
			var b:=_point(flat(stations[lead.b].position))
			_connect(a,b,INK,5.5)
			var live:bool=game.yard.grid.conducts(lead)
			_connect(a,b,COPPER if live else ERROR,4.5 if lead.mode=="trunk" else 3.)
	if tab==4 or height<720.:
		for track:Dictionary in game.yard.lines.values():
			var points:PackedVector3Array=track.path.points
			for i in range(1,points.size()):
				var a:=_point(flat(points[i-1]))
				var b:=_point(flat(points[i]))
				_connect(a,b,OKAY if track.enabled else ERROR,3.4)
			var mid:=floori(points.size()*.5)
			var spot:=_point(flat(points[mid]))
			if grid.grow(-15.).has_point(spot):
				chevron(spot,flat(points[mid]-points[mid-1]).normalized(),9.,COPPER,3.)
	if tab in [3,4] or height<800.:
		for u:Dictionary in stations.values():
			var p:=_point(flat(u.position))
			if not grid.grow(-14.).has_point(p):continue
			if tab==4 and not _freight_site(u.kind):continue
			var size_m:Vector2=Catalog.CARDS[u.kind].size
			var bounds:=Rect2(p-(size_m*area_scale)*.5,size_m*area_scale)
			if bounds.size.x>7. and grid.grow(-12.).encloses(bounds):
				draw_rect(bounds,Color(.015,.035,.05,.89))
				draw_rect(bounds,TEXT if u.powered else WARN,false,1.5)
			pip(p,4.2,OKAY if u.powered else WARN,true)
			if tab>=3:labels.append(Rect2(p-Vector2(9,9),Vector2(18,18)))
	if tab>=3:
		labels.append(Rect2(suit-Vector2(18,18),Vector2(36,36)))
		labels.append(Rect2(_point(flat(game.pilot.rover.position))-Vector2(10,10),Vector2(20,20)))
	if tab==4 or height<720.:_freight_routes()
	if chart.waypoint:
		var pin:=_point(flat(chart.point))
		if chart.guide.state==Map.Guidance.READY and chart.guide.nodes.size()>1:
			_rover_line()
		else:_connect(suit,pin,Color(COPPER,.66),1.55)
		if grid.grow(-24.).has_point(pin):
			pip(pin,19.,INK)
			pip(pin,18.,COPPER)
	if not _cursor_free and selected<_list.size(): _tag(selected,true)
	for i in _list.size():
		if not _cursor_free and i==selected:continue
		if tab in [3,4] and height>290.: continue
		if tab!=DEPOSITS and height>1900. and _list[i].label in ["Sun Saddle","Kiln Quarry",Map.ROVER]:continue
		_tag(i,false)
	var vehicle:=_point(flat(game.pilot.rover.position))
	if not game.pilot.driving and grid.grow(-8.).has_point(vehicle):
		pip(vehicle,7.,Color("9fd9ff"),true)
	if grid.grow(-19.).has_point(suit):
		var forward:=flat(-game.camera.basis.z).normalized()
		var path:=PackedVector2Array([suit+forward*18.,suit-forward*12.+forward.orthogonal()*12.,suit-forward*5.,suit-forward*12.-forward.orthogonal()*12.])
		draw_colored_polygon(path,COPPER)
		path.append(path[0])
		draw_polyline(path,INK,2.,true)
	if _cursor_free:
		for i in 4:
			var dir:=Vector2.RIGHT.rotated(PI*.5*i)
			line(grid.get_center()+dir*6.,grid.get_center()+dir*18.,INK,4.)
			line(grid.get_center()+dir*6.,grid.get_center()+dir*18.,PAPER,1.5)
		copy(grid.get_center()+Vector2(0,38),"%+d E    %+d N"%[roundi(focus.x),-roundi(focus.y)],19,PAPER,SMALL,.5,true)
	if tab==4 or height<720.:_freight_markers()
	_scale_and_key()


func _tag(index:int, active:bool) -> void:
	var card:Dictionary=_list[index]
	if card.get("vehicle",false):return
	var p:=_point(flat(card.position))
	if not grid.grow(-12.).has_point(p):return
	var tone:Color=COPPER if active or _marked(card) else card.tone
	var ore:bool=tab==DEPOSITS or (tab<=2 and Map.SITES.has(card.label) and Map.SITES[card.label][2]!="")
	if ore and area_scale>.85:
		var span_m:float=Catalog.SEAM_RADIUS*area_scale
		if grid.grow(-span_m-1.).has_point(p):
			draw_circle(p,span_m,Color(tone,.09),true,-1.,true)
			draw_arc(p,span_m,0.,TAU,84,Color(tone,.62),1.6,true)
	pip(p,8.5,INK,true)
	pip(p,6.,tone,true)
	var text:String=card.name if not card.id or active else game.fabricator.tag(card.id)
	var w:=measure(text,21,strong)+32.
	var box_size:=Vector2(w,39.)
	var side:Vector2=LABEL_DELTA.get(card.label,Vector2.RIGHT)
	if card.id:side=Vector2(1,-1)
	if side.x==0: side=Vector2(1,-1)
	var rect:=Rect2()
	var allowed:=grid.grow(-8.)
	for i in 6:
		var x:=side.x*(-1. if i%2 else 1.)
		var y:=side.y*(1. if i<2 else (-1. if i<4 else 0.))
		var delta:=Vector2(x*(24.+w*.5),y*40.)
		var proposed:=Rect2(p+delta-box_size*.5,box_size)
		if not allowed.encloses(proposed):continue
		var clear:=true
		for taken:Rect2 in labels:
			if proposed.grow(4.).intersects(taken):
				clear=false
				break
		if clear:
			rect=proposed
			break
	if rect.size.x<=0.:return
	labels.append(rect)
	var end:=rect.get_center()
	end.x=rect.position.x if end.x>p.x else rect.end.x
	line(p,end,tone,1.45)
	draw_rect(rect,Color(.016,.04,.059,.95))
	if active: draw_rect(rect,COPPER,false,1.35)
	copy(rect.get_center(),text,21,tone if active else PAPER,strong,.5)
	area(rect,"place:"+str(index),index)


func _scale_and_key() -> void:
	var distance:=10.
	for m:float in [1.,2.,5.,10.,20.,50.,100.,200.,500.,1000.,2000.]:
		if m*area_scale>175.:break
		distance=m
	var corner:=Vector2(grid.position.x+23.,grid.end.y-28.)
	var n:=distance*area_scale
	line(corner,corner+Vector2.RIGHT*n,PAPER,2.5)
	for j in 3:
		var p:=corner+Vector2.RIGHT*n*.5*j
		line(p,p+Vector2.UP*8.,PAPER,2.)
	copy(corner+Vector2.UP*25.,distance_text(distance),19,PAPER,SMALL,0.,true)
	var hint:String=["NORTH UP    /    RELIEF","RUST    /    STEEP GROUND","GOLD    /    CURRENT SUN EXPOSURE","ORANGE    /    LIVE CABLE","TEAL    /    DRIVE        ORANGE    /    TERN","LATEST PULSE FIRST    /    DIRECT RANGE"][tab]
	copy(grid.position+Vector2(23.,28.),hint,18,TEXT,SMALL,0.,true)
	var c:=Vector2(grid.end.x-79.,grid.end.y-50.)
	action_button(Rect2(c.x-252.,c.y,116.,40.),"Overview","overview")
	action_button(Rect2(c.x-128.,c.y,70.,40.),"Find","home")
	action_button(Rect2(c.x-49.,c.y,49.,40.),"−","minus")
	action_button(Rect2(c.x+8.,c.y,49.,40.),"+","plus")
