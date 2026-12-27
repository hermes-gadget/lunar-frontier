extends "res://scripts/ui/navigator.gd"
const CHART:=preload("res://shaders/survey_chart.gdshader")
const Readouts:=preload("res://scripts/frontier/ui/readouts.gd")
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
var rows:=[]
var cursor:=-1
var first:=0
var _next_refresh:=0.
var _gallery_pin:=false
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
	_refresh_sidebar(true)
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
	_next_refresh-=dt
	if _next_refresh<=0.:_refresh_sidebar()
	var axes:Vector2=w.controls.walk()
	_pan(axes*dt*568.)
	if inputs.pad:
		var a:=inputs.aim()
		if absf(a.y)>.2:_zoom(exp(dt*1.8*a.y))
		if layer==1:level+=a.x*dt*50.

func _refresh_sidebar(reset:=false)->void:
	if reset:
		cursor=-1
		first=0
	rows=Readouts.status(w,layer)
	cursor=mini(cursor,rows.size()-1)
	if first>=rows.size():first=maxi(0,rows.size()-3)
	_next_refresh=.5

func _layer(id:int)->void:
	layer=posmod(id,MODES.size())
	_refresh_sidebar(true)

func change_tab(dir:int)->void:_layer(layer+dir)

func _select(dir:int)->void:
	if rows.is_empty():return
	if cursor<0:cursor=first if dir>0 else mini(first+2,rows.size()-1)
	else:cursor=posmod(cursor+dir,rows.size())
	first=cursor/3*3
	effect("select")
	queue_redraw()

func _page(dir:int)->void:
	if rows.is_empty():return
	var pages:=ceili(float(rows.size())/3.)
	first=posmod(first/3+dir,pages)*3
	cursor=first

func _track(i:int)->void:
	if i<0 or i>=rows.size():return
	cursor=i
	var row:Dictionary=rows[i]
	w.pilot.pin=row.get("pin",{"pos":row.pos,"name":row.name}).duplicate()
	origin=_xz(row.pos)
	if layer==1:
		origin=_xz(row.center)
		level=row.center.y
		metres=clampf(2.65*row.radius/maxf(500.,minf(area_map.size.x,area_map.size.y)),.088,2.)
	if layer>=2:metres=minf(metres,.23)
	if w.pilot.pin.has("trace"):
		var bounds:Rect2=w.freight.trace.bounds
		origin=bounds.get_center()
		metres=clampf(1.2*maxf(bounds.size.x/area_map.size.x,bounds.size.y/area_map.size.y),.15,32.)
	tip("Tracking   /   "+str(row.name))
	effect("submit")

func _sidebar(x:float)->void:
	var title:String=Readouts.HEADINGS[layer]
	if layer==0:title+="     /     "+w.item(w.pilot.preferred).to_upper()
	elif layer==2:title+="    /    GEN · LOAD"
	if rows.size()>3:
		action_button(Rect2(x+309,90,45,42),"‹","prev")
		action_button(Rect2(x+365,90,45,42),"›","next")
		copy(Vector2(x+249,111),"%d/%d"%[1+first/3,ceili(float(rows.size())/3.)],17,SUB,SMALL)
	clipped(Vector2(x,111),title,19,238 if rows.size()>3 else 403,COPPER,SMALL)
	for i in range(first,mini(rows.size(),first+3)):
		var row:Dictionary=rows[i]
		var card:=Rect2(x,153+88*(i-first),410,78)
		var key:="readout/"+str(i)
		draw_rect(card,Color("24404d") if hovered==key or cursor==i else NAVY)
		area(card,key)
		var tint:=WARN if row.alarm else OKAY
		if cursor==i or row.alarm:line(card.position,card.position+Vector2(0,card.size.y),tint,3.)
		clipped(card.position+Vector2(15,24),row.name,23,380,PAPER,strong)
		clipped(card.position+Vector2(15,55),row.detail,18,380,WARN if row.alarm else TEXT,SMALL)
	if rows.is_empty():paragraph(Vector2(x,172),Readouts.EMPTY[layer],22,404,TEXT)
	else:copy(Vector2(x,429),"D-pad  ↑ ↓    Select     A    Track" if inputs.pad else "↑ ↓    Select     Enter    Track",16,SUB,SMALL)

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
		"next":_page(1)
		"prev":_page(-1)
		"":
			if cursor>=0:_track(cursor)
			else:_pin(area_map.get_center())
		_:
			if id.begins_with("tab/"):_layer(int(id.substr(4)))
			if id.begins_with("readout/"):_track(int(id.substr(8)))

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
			KEY_UP:_select(-1)
			KEY_DOWN:_select(1)
			KEY_MINUS:_zoom(1.4)
			KEY_EQUAL:_zoom(.72)
			KEY_C:origin=_xz(w.actor.position)
			KEY_PAGEUP:level+=5.
			KEY_PAGEDOWN:level-=5.
			_:return false
		return true
	if event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN]:
		_select(1 if event.button_index==JOY_BUTTON_DPAD_DOWN else -1)
		return true
	if event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_Y:
		origin=_xz(w.actor.position)
		return true
	return false

func _spot(point:Vector3,label:String,ink:Color,r:=6.,draw_label:=true,pin:Dictionary={})->void:
	var p:=_screen(point)
	if not area_map.grow(-14).has_point(p):return
	marks.append({"pos":point,"name":label} if pin.is_empty() else pin)
	draw_circle(p,r+2,INK)
	draw_circle(p,r,ink)
	if draw_label and p.x<area_map.end.x-110:clipped(p+Vector2(r+7,0),label,17,minf(area_map.end.x-p.x-15,208),ink,strong)

func _line(a:Vector3,b:Vector3,ink:Color)->void:
	var p:=_screen(a)
	var q:=_screen(b)
	if area_map.has_point(p) and area_map.has_point(q):line(p,q,ink,2.)

func _gallery(c:Dictionary)->void:
	var seen:bool=w.pilot.visited.has(c.name)
	var in_slice:bool=absf(c.center.y-level)<30.
	if not area_map.grow(c.length/metres+60.).has_point(_screen(c.center)):return
	if not seen or not in_slice or c.length/metres<18.:
		_spot(c.pos,c.name,WARN,5.,metres<3.)
		return
	var plot:=Readouts.Cavern.chart(c)
	for trace in plot.branches:
		for i in range(1,trace.size()):_line(trace[i-1],trace[i],COPPER)
	for i in range(1,plot.main.size()):_line(plot.main[i-1],plot.main[i],OKAY)
	_gallery_stop(c.pos,c.name,WARN,c.center,metres<.9)
	_gallery_stop(c.exit,c.name+"   /   Exit",OKAY,c.center,metres<.65)
	_gallery_stop(Readouts.Cavern.station(c,w.geo.bed),c.formation,COPPER,c.center,metres<.55)

func _gallery_stop(point:Vector3,label:String,tint:Color,center:Vector3,caption:bool)->void:
	var pixel:=_screen(point)
	if not area_map.grow(-14.).has_point(pixel):return
	var pinned:bool=w.pilot.pin.get("pos")==point
	_gallery_pin=_gallery_pin or pinned
	_spot(point,label,tint,6.,false)
	if pinned:draw_circle(pixel,10.,PAPER,false,2.,true)
	if not (pinned or caption):return
	var width:=minf(238.,measure(label,18,strong)+22.)
	var delta:=pixel-_screen(center)
	var outward:=delta.normalized()
	var pos:=pixel+outward*16.-Vector2(width,.0)*(.5-.5*outward.x)-Vector2(0.,16.)*(1.-outward.y)
	pos=pos.clamp(area_map.position+Vector2(3,3),area_map.end-Vector2(width+3,35))
	draw_rect(Rect2(pos,Vector2(width,32)),Color(INK,.94))
	clipped(pos+Vector2(11,16),label,18,width-20.,PAPER if pinned else tint,strong)

func _draw()->void:
	layout(Vector2(1450,950))
	areas.clear()
	marks.clear()
	_gallery_pin=false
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
		for cave in Readouts.galleries(w):_gallery(cave)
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
	if not _gallery_pin and not w.pilot.pin.is_empty():
		var highlighted:Dictionary=w.pilot.pin
		var caption:=true
		for m in marks:
			if not m.has("trace") and m.name==highlighted.name and _screen(m.pos).distance_to(_screen(highlighted.pos))<90.:
				caption=false
				break
		_spot(highlighted.pos,highlighted.name,COPPER,9,caption,highlighted)
	var player:=_screen(w.actor.position)
	if area_map.has_point(player):chevron(player,Vector2.UP.rotated(-w.actor.yaw),12.,PAPER,6.)
	var cross:=area_map.get_center()
	for i in 4:
		var v:=Vector2.UP.rotated(i*PI*.5)
		line(cross+v*6.,cross+v*19.,PAPER,1.5)
	var x:=area_map.end.x+34
	action_button(Rect2(span.x-194,25,150,52),"Back","back")
	_sidebar(x)
	copy(Vector2(x,464),"TRACKING",19,COPPER,SMALL)
	clipped(Vector2(x,497),w.pilot.pin.get("name","No active pin"),25,403,PAPER,strong)
	action_button(Rect2(x,547,194,54),"Clear pin","clear")
	action_button(Rect2(x+210,547,200,54),"Recenter","center")
	action_button(Rect2(x,625,194,54),"Zoom in","in")
	action_button(Rect2(x+210,625,200,54),"Zoom out","out")
	copy(Vector2(x,741),"%+.0f E   %+.0f N   %.1f m/px"%[origin.x,-origin.y,metres],18,SUB,SMALL)
	if layer==1:
		copy(Vector2(x,786),"Slice  %+.0f m    /    "%level+("RS left · right" if inputs.pad else "PgUp · PgDn"),19,OKAY)
		copy(Vector2(x,821),"Main gallery",17,OKAY,SMALL)
		copy(Vector2(x+175,821),"Side passages",17,COPPER,SMALL)
	var help:="LS Pan    RS Zoom / depth    LB RB Layer    A Track    X Clear    Y Recenter" if inputs.pad else "WASD or middle drag   Pan       Wheel   Zoom       Q / E   Layer       Click   Track       C   Recenter"
	copy(Vector2(48,span.y-45),help,21,TEXT)
	draw_note()
