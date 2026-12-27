extends "res://scripts/ui/navigator.gd"
const CHART:=preload("res://shaders/survey_chart.gdshader")
const MODES:=["Survey","Caves","Power","Freight","Pressure","Sites"]
var w:Node
var origin:=Vector2.ZERO
var metres:=1.
var layer:=0
var level:=0.
var area_map:=Rect2()
var sheet:=ColorRect.new()
var shader:=ShaderMaterial.new()
var panning:=false
var marks:=[]
var _pad:=Vector2.ZERO

func setup(owner:Node)->void:
	w=owner
	attach(w.controls,w.audio)
	process_mode=Node.PROCESS_MODE_PAUSABLE
	shader.shader=CHART
	shader.set_shader_parameter("height_field",w.geo.texture())
	sheet.material=shader
	sheet.mouse_filter=Control.MOUSE_FILTER_IGNORE
	sheet.show_behind_parent=true
	add_child(sheet)
	hide()

func _xz(p:Vector3)->Vector2:return Vector2(p.x,p.z)

func open()->void:
	show()
	clear_page()
	panning=false
	_pad=Vector2.ZERO
	origin=_xz(w.actor.position)
	level=w.actor.position.y
	metres=1.25
	w.set_pointer(true)

func back()->void:
	hide()
	w.set_pointer(false)

func _screen(p:Vector3)->Vector2:return area_map.get_center()+(_xz(p)-origin)/metres

func _zoom(by:float)->void:
	metres=clampf(metres*by,.088,23.)

func _pan(by:Vector2)->void:
	origin=(origin+by*metres).clamp(Vector2.ONE*-8000,Vector2.ONE*8000)

func _process(dt:float)->void:
	if not visible:return
	super._process(dt)
	var axes:Vector2=w.controls.walk()
	_pan(axes*dt*568.)
	if inputs.pad:
		var a:=inputs.aim()
		if absf(a.y)>.2:_zoom(exp(dt*1.8*a.y))
		if layer==1:level+=a.x*dt*50.

func change_tab(dir:int)->void:layer=posmod(layer+dir,MODES.size())

func scroll_list(step:int)->void:_zoom(pow(1.45,step))

func _pin(point:Vector2)->void:
	var p:=origin+(point-area_map.get_center())*metres
	var pin:={"name":"Waypoint","pos":w.geo.ground(p)}
	var distance:=33.
	for m in marks:
		var d:=point.distance_to(_screen(m.pos))
		if d<distance:
			pin=m
			distance=d
	w.pilot.pin=pin.duplicate()
	effect("submit")
	tip(pin.name+"   •   Tracking on visor")

func accept(id:="",point:=Vector2.ZERO)->void:
	match id:
		"back":back()
		"clear":w.pilot.pin={}
		"center":origin=_xz(w.actor.position)
		"in":_zoom(.67)
		"out":_zoom(1.5)
		"chart":_pin(point)
		"":_pin(area_map.get_center())
		_:
			if id.begins_with("tab/"):layer=int(id.substr(4))
			if id.begins_with("return/"):
				var item:Dictionary=w.returns[int(id.substr(7))]
				w.pilot.pin=item.duplicate()
				origin=_xz(item.pos)

func secondary()->void:w.pilot.pin={}

func intercept(event:InputEvent)->bool:
	if close_shortcut(event,"map"):
		back()
		return true
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_MIDDLE:
		panning=event.pressed
		return true
	if panning and event is InputEventMouseMotion:
		_pan(-event.relative/units)
		return true
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_MINUS:_zoom(1.4)
			KEY_EQUAL:_zoom(.72)
			KEY_C:origin=_xz(w.actor.position)
			KEY_PAGEUP:level+=5.
			KEY_PAGEDOWN:level-=5.
			_:return false
		return true
	if event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_Y:
		origin=_xz(w.actor.position)
		return true
	return false

func _spot(point:Vector3,label:String,ink:Color,r:=6.,draw_label:=true)->void:
	var p:=_screen(point)
	if not area_map.grow(-14).has_point(p):return
	marks.append({"pos":point,"name":label})
	draw_circle(p,r+2,INK)
	draw_circle(p,r,ink)
	if draw_label and p.x<area_map.end.x-110:clipped(p+Vector2(r+7,0),label,17,minf(area_map.end.x-p.x-15,208),ink,strong)

func _line(a:Vector3,b:Vector3,ink:Color)->void:
	var p:=_screen(a)
	var q:=_screen(b)
	if area_map.has_point(p) and area_map.has_point(q):line(p,q,ink,2.)

func _draw()->void:
	layout(Vector2(1450,950))
	areas.clear()
	marks.clear()
	area_map=Rect2(45,152,span.x-540,span.y-248)
	sheet.position=area_map.position*units
	sheet.size=area_map.size*units
	shader.set_shader_parameter("origin",origin)
	shader.set_shader_parameter("extent",area_map.size*metres)
	shader.set_shader_parameter("interval",5. if metres<.5 else (15. if metres<4. else 50.))
	shader.set_shader_parameter("slice",layer==1)
	shader.set_shader_parameter("slice_level",level)
	draw_rect(Rect2(0,0,span.x,area_map.position.y),INK)
	draw_rect(Rect2(0,0,45,span.y),INK)
	draw_rect(Rect2(0,area_map.end.y,span.x,96),INK)
	draw_rect(Rect2(area_map.end.x,0,495,span.y),INK)
	area(area_map,"chart")
	copy(Vector2(48,51),"Polar atlas",40,PAPER,strong)
	copy(Vector2(316,52),"%s     /     %06d"%[w.sector().to_upper(),w.world_seed],19,SUB,SMALL)
	var tw:=area_map.size.x/MODES.size()
	for i in MODES.size():
		action_button(Rect2(45+tw*i,93,tw-6,48),MODES[i],"tab/"+str(i),i==layer)
	_spot(w.geo.spawn,"Nadir",SUB)
	for p in w.caches.values():_spot(p.pos,"Cache",WARN)
	if layer==0:
		for k in w.pilot.visited:
			if k is String and w.geo.survey.catalog.has(k):
				var d:Dictionary=w.geo.survey.catalog[k]
				if d.amount!=0:_spot(d.pos,d.name,OKAY,4,metres<1.)
		for d in w.returns:
			if d.amount!=0:_spot(d.pos,d.name,OKAY)
	elif layer==1:
		for cave in w.geo.caves:
			if w.pilot.visited.has(cave.name) or cave.pos.distance_to(w.actor.position)<400.:
				_spot(cave.pos,cave.name,WARN)
				if absf(cave.center.y-level)<30:
					_line(cave.pos,cave.center,OKAY)
					_line(cave.exit,cave.center,OKAY)
					_spot(cave.exit,"Outlet",OKAY,4)
		for op in w.geo.snapshot().edits:
			if absf(op.pos.y-level)<8.:_spot(op.pos,op.mode,SUB,4,false)
	elif layer in [2,3]:
		for link in w.net.links.values():
			if (layer==2)!=(link.kind=="power"):continue
			for i in range(1,link.path.size()):_line(link.path[i-1],link.path[i],OKAY if link.enabled else ERROR)
		if layer==3:w.freight.draw_map(self)
	for site in w.works.sites.values():
		var id:int=site.id
		var ink:=PAPER
		match layer:
			0,1:
				if site.kind not in ["hearth","mast","depot","pad","station"]:continue
			2,3:
				if id not in w.net.machines:continue
				ink=OKAY if w.works.power(id) else ERROR
			4:
				if id not in w.hab.pieces:continue
				ink=OKAY if w.hab.inspect(id).get("safe",false) else WARN
		_spot(site.pos,w.works.cards[site.kind].name,ink,5,metres<.35 or site.kind=="hearth")
	if not w.pilot.pin.is_empty():_spot(w.pilot.pin.pos,w.pilot.pin.name,COPPER,9)
	var player:=_screen(w.actor.position)
	if area_map.has_point(player):chevron(player,Vector2.UP.rotated(-w.actor.yaw),12.,PAPER,6.)
	var cross:=area_map.get_center()
	for i in 4:
		var v:=Vector2.UP.rotated(i*PI*.5)
		line(cross+v*6.,cross+v*19.,PAPER,1.5)
	var x:=area_map.end.x+34
	action_button(Rect2(span.x-194,25,150,52),"Back","back")
	copy(Vector2(x,111),"SURVEY     /     "+w.item(w.pilot.preferred).to_upper(),19,COPPER,SMALL)
	for i in w.returns.size():
		var d:Dictionary=w.returns[i]
		var card:=Rect2(x,153+88*i,410,78)
		draw_rect(card,Color("24404d") if hovered=="return/"+str(i) else NAVY)
		area(card,"return/"+str(i))
		clipped(card.position+Vector2(15,24),d.name,23,373,PAPER,strong)
		copy(card.position+Vector2(15,55),"%s    %.0f m    %+.0f m"%[d.kind.to_upper(),d.pos.distance_to(w.actor.position),d.pos.y-w.actor.position.y],18,SUB,SMALL)
	if w.returns.is_empty():paragraph(Vector2(x,172),"Pulse the material scanner to bring three nearby readings onto the map.",22,404,TEXT)
	copy(Vector2(x,451),"TRACKING",19,COPPER,SMALL)
	clipped(Vector2(x,497),w.pilot.pin.get("name","No active pin"),25,403,PAPER,strong)
	action_button(Rect2(x,547,194,54),"Clear pin","clear")
	action_button(Rect2(x+210,547,200,54),"Recenter","center")
	action_button(Rect2(x,625,194,54),"Zoom in","in")
	action_button(Rect2(x+210,625,200,54),"Zoom out","out")
	copy(Vector2(x,741),"%+.0f E   %+.0f N   %.1f m/px"%[origin.x,-origin.y,metres],18,SUB,SMALL)
	if layer==1:copy(Vector2(x,786),"Slice  %+.0f m    /    PgUp · PgDn"%level,19,OKAY)
	var help:="LS Pan    RS Zoom / depth    LB RB Layer    A Track    X Clear    Y Recenter" if inputs.pad else "WASD or middle drag   Pan       Wheel   Zoom       Q / E   Layer       Click   Track       C   Recenter"
	copy(Vector2(48,span.y-45),help,21,TEXT)
	draw_note()
