extends "res://scripts/frontier/ui/atlas_console.gd"
const CHART:=preload("res://shaders/survey_chart.gdshader")
var sheet:=ColorRect.new()
var shader:=ShaderMaterial.new()
var panning:=false
var marks:=[]
var _next_refresh:=0.
var _gallery_pin:=false
var _grip:=MOUSE_BUTTON_NONE
var _press:=Vector2.ZERO
var _dragged:=false
var _labels:Array[Rect2]=[]
var _pending:=[]
var _focus:={}
var _pulse_seen:Dictionary={}
var _spacing:=100.
var _interval:=5.
var _fit_on_draw:=false
var _readout_hits:=[]
var journal:=preload("res://scripts/frontier/ui/atlas_journal.gd").new()
var searching:=false # Letterboard shares its input surface with the field desk.
var _lead_notice:=""

func setup(owner:Node)->void:
	w=owner
	attach(w.controls,w.audio)
	w.channel.started.connect(_received)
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
	journal.reset(self)
	show()
	w.visor.read_survey()
	clear_page()
	panning=false
	_grip=MOUSE_BUTTON_NONE
	_bounds()
	origin=_xz(w.actor.position)
	level=w.actor.position.y
	metres=1.25
	var fresh:bool=w.pulse>0. and not is_same(_pulse_seen,w.readings) and not w.readings.is_empty()
	if fresh:
		_pulse_seen=w.readings
		layer=0
	_refresh_sidebar(true)
	_fit_on_draw=fresh
	if fresh:_fit(true)
	elif layer==6:_fit()
	w.set_pointer(true)

func _received(call_id:String)->void:
	if w.pilot.journal.receive(w,call_id):
		_lead_notice=w.pilot.journal.ATTACHMENTS[call_id][0]

func open_journal()->void:
	if not visible:open()
	journal.open(self)

func rebuild()->void:queue_redraw()

func move_focus(dir:Vector2i)->void:
	if journal.editor.active:journal.editor.move(dir)

func back()->void:
	if journal.back(self):return
	hide()
	w.set_pointer(false)

func resume_survey()->void:
	_refresh_sidebar()
	show()
	w.set_pointer(true)
	queue_redraw()

func _kit()->void:
	if layer==5:
		# The register can contain hundreds of constructions. Switch
		# directly to the first lost pack or the nearest relief case.
		var target:=case_slot()
		if target<0:
			tip("No marked cases in the region")
			return
		cursor=0 if target>0 and cursor>=target else target
		first=cursor/3*3
		_show_cursor()
		effect("select")
		queue_redraw()
		return
	var key:=survey_item()
	if key=="":
		tip("Select a permanent seam or shallow ice")
		return
	hide()
	w.book.open("seam",{"item":key,"atlas":true})

func _screen(p:Vector3)->Vector2:return area_map.get_center()+(_xz(p)-origin)/metres

func _fit(pulse_only:=false)->void:
	var footprint:=Rect2(_xz(w.actor.position),Vector2.ZERO)
	if journal.placing:
		for marker in w.pilot.journal.markers.values():footprint=footprint.expand(_xz(marker.pos))
	else:
		# An initial ice pulse usually has two lenses within walking
		# distance and one at a distant gallery. Keep the local choices
		# and the relief case readable. Manual Fit still includes all hits.
		var local_ice:bool=pulse_only and layer==0 and rows.size()>=2 and rows[0].get("pin",{}).get("kind")=="frost" and rows[1].pos.distance_to(w.actor.position)<=180.
		if local_ice:
			for box in w.caches.values():
				if (box.get("rescue_cache",false) or box.get("rescue",false)) and box.pos.distance_to(w.actor.position)<=210.:
					footprint=footprint.expand(_xz(box.pos))
		for row in rows:
			if local_ice and row.pos.distance_to(w.actor.position)>280.:continue
			if layer==5 and row.has("symbol") and row.pos.distance_squared_to(w.actor.position)>1.e6:continue
			footprint=footprint.expand(_xz(row.pos))
	if not w.pilot.pin.is_empty() and (not pulse_only or rows.is_empty()):
		footprint=footprint.expand(_xz(w.pilot.pin.pos))
	origin=footprint.get_center()
	metres=clampf(maxf(footprint.size.x/(area_map.size.x-172.),footprint.size.y/(area_map.size.y-252.)),.18,32.)
	if footprint.size==Vector2.ZERO:metres=1.25
	cursor=-1

func _home()->void:
	origin=_xz(w.actor.position)
	level=w.actor.position.y
	cursor=-1

func _zoom(by:float,anchor:=Vector2.INF)->void:
	var previous:=metres
	metres=clampf(metres*by,.088,32.)
	if area_map.has_point(anchor):
		origin=(origin+(anchor-area_map.get_center())*(previous-metres)).clamp(Vector2.ONE*-8000,Vector2.ONE*8000)
		cursor=-1

func _pan(by:Vector2)->void:
	if by.length_squared()<.000001:return
	cursor=-1
	origin=(origin+by*metres).clamp(Vector2.ONE*-8000,Vector2.ONE*8000)

func _process(dt:float)->void:
	if not visible:
		# Don't overwrite a completed order or the spoken call itself.
		if _lead_notice and not w.book.visible and w.visor.duration<=0. and w.visor.radio_t<=0.:
			w.report("New lead   ·   "+_lead_notice,w.controls.hint("map")+"   Map   /   Journal")
			_lead_notice=""
		return
	super._process(dt)
	if journal.active:_lead_notice=""
	if journal.editor.active or journal.confirm:return
	if not journal.active and not journal.placing:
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
	if first>=rows.size():first=maxi(0,rows.size()-1)/3*3
	_next_refresh=.5

func _layer(id:int)->void:
	_fit_on_draw=false
	var was_region:=layer==6
	layer=posmod(id,MODES.size())
	_refresh_sidebar(true)
	if layer==6:_fit()
	elif was_region:
		_home()
		metres=1.25

func change_tab(dir:int)->void:_layer(layer+dir)

func _show_cursor()->void:
	if cursor<0 or cursor>=rows.size() or layer not in [0,5,6]:return
	var at:Vector3=rows[cursor].pos
	if not area_map.grow(-46.).has_point(_screen(at)):origin=_xz(at)

func _select(dir:int)->void:
	if rows.is_empty():return
	if cursor<0:cursor=first if dir>0 else mini(first+2,rows.size()-1)
	else:cursor=posmod(cursor+dir,rows.size())
	first=cursor/3*3
	_show_cursor()
	effect("select")
	queue_redraw()

func _page(dir:int)->void:
	if rows.size()<=3:return
	var pages:=ceili(float(rows.size())/3.)
	first=posmod(first/3+dir,pages)*3
	cursor=first
	_show_cursor()

func _track(i:int)->void:
	if i<0 or i>=rows.size():return
	_fit_on_draw=false
	cursor=i
	var row:Dictionary=rows[i]
	w.pilot.pin=row.get("pin",{"pos":row.pos,"name":row.name}).duplicate()
	# Match clicking the numbered symbol itself. The visor's survey
	# selection belongs to the scanner, even when tracking another hit.
	origin=_xz(row.pos)
	if layer==1:
		origin=_xz(row.center)
		level=row.center.y
		metres=clampf(2.65*row.radius/maxf(500.,minf(area_map.size.x,area_map.size.y)),.088,2.)
	if layer==6:
		metres=clampf(metres,1.9,6.)
		tip(row.hint)
	elif layer>=2:metres=minf(metres,.23)
	if w.pilot.pin.has("trace"):
		var bounds:Rect2=w.freight.trace.bounds
		origin=bounds.get_center()
		metres=clampf(1.2*maxf(bounds.size.x/area_map.size.x,bounds.size.y/area_map.size.y),.15,32.)
	effect("submit")

func scroll_list(step:int)->void:
	if journal.active and not journal.placing:
		if area_map.has_point(pointer):_zoom(pow(1.35,step),pointer)
		else:journal.page(self,step)
		return
	if journal.placing:
		_zoom(pow(1.35,step),pointer)
		return
	if pointer.x>area_map.end.x and pointer.y>108.:
		_page(step)
	else:_zoom(pow(1.35,step),pointer)

func _pin(point:Vector2)->void:
	if journal.placing:
		journal.mark_at(self,point)
		return
	if journal.active:return
	for hit_area in _readout_hits:
		if hit_area.rect.has_point(point):
			if hit_area.has("remote"):
				_track(hit_area.remote)
				return
			cursor=-1
			w.pilot.pin=hit_area.pin.duplicate()
			effect("submit")
			return
	var p:=origin+(point-area_map.get_center())*metres
	if absf(p.x)>8000 or absf(p.y)>8000:
		tip("Outside the survey area")
		return
	var pin:={"name":"Waypoint","pos":w.geo.ground(p)}
	var distance:=33.
	for m in marks:
		var d:=point.distance_to(_screen(m.pos))
		if d<distance:
			pin=m
			distance=d
	cursor=-1
	w.pilot.pin=w.works.site_pin(pin.site) if pin.get("site",0) in w.works.sites else pin.duplicate()
	effect("submit")

func accept(id:="",point:=Vector2.ZERO)->void:
	if journal.active or journal.placing or id in ["journal","marker"]:
		journal.accept(self,id)
		return
	match id:
		"back":back()
		"clear":w.pilot.pin={}
		"center":_home()
		"fit":_fit()
		"mining","cases":_kit()
		"layer-prev":change_tab(-1)
		"layer-next":change_tab(1)
		"slice-up":level+=5.
		"slice-down":level-=5.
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
	if journal.editor.active:return journal.intercept(self,event)
	if close_shortcut(event,"map",[KEY_J,KEY_G,KEY_F]):
		back()
		return true
	if journal.intercept(self,event):return true
	if (event is InputEventKey or event is InputEventJoypadButton) and event.pressed:_clear_pointer()
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE]:
		var point:Vector2=event.position/units
		if event.pressed and hit(point).get("id","")=="chart":
			_grip=event.button_index
			_press=point
			_dragged=false
			panning=true
			cursor=-1
			return true
		if not event.pressed and _grip==event.button_index:
			panning=false
			_grip=MOUSE_BUTTON_NONE
			if event.button_index==MOUSE_BUTTON_LEFT and not _dragged and point.distance_to(_press)<6. and area_map.has_point(point):
				_pin(point)
			return true
	if panning and event is InputEventMouseMotion:
		pointer=event.position/units
		if not _dragged and pointer.distance_to(_press)>5.:
			_dragged=true
			_pan(_press-pointer)
		elif _dragged:_pan(-event.relative/units)
		return true
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_UP:_select(-1)
			KEY_DOWN:_select(1)
			KEY_MINUS:_zoom(1.4)
			KEY_EQUAL:_zoom(.72)
			KEY_C:_home()
			KEY_F:_fit()
			KEY_K:_kit()
			KEY_LEFT:_page(-1)
			KEY_RIGHT:_page(1)
			KEY_PAGEUP:level+=5.
			KEY_PAGEDOWN:level-=5.
			_:return false
		return true
	if event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN]:
		_select(1 if event.button_index==JOY_BUTTON_DPAD_DOWN else -1)
		return true
	if event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_Y:_home()
			JOY_BUTTON_RIGHT_STICK:_fit()
			JOY_BUTTON_LEFT_STICK:_kit()
			JOY_BUTTON_DPAD_LEFT:_page(-1)
			JOY_BUTTON_DPAD_RIGHT:_page(1)
			_:return false
		return true
	return false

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

func _gallery_stop(point:Vector3,label:String,tint:Color,_centre:Vector3,caption:bool)->void:
	var pixel:=_screen(point)
	if not area_map.grow(-14.).has_point(pixel):return
	var pinned:bool=w.pilot.pin.get("pos")==point
	_gallery_pin=_gallery_pin or pinned
	_spot(point,label,tint,6.,false)
	if pinned:draw_circle(pixel,10.,PAPER,false,2.,true)
	if not (pinned or caption):return
	_caption(pixel,label,PAPER if pinned else tint,pinned,15.)

func _spot(point:Vector3,label:String,ink:Color,r:=6.,draw_label:=true,pin:Dictionary={})->void:
	var p:=_screen(point)
	if not area_map.grow(-14).has_point(p):return
	marks.append({"pos":point,"name":label} if pin.is_empty() else pin)
	draw_circle(p,r+2,RECESS,true,-1.,true)
	draw_circle(p,r,ink,true,-1.,true)
	if draw_label and point!=w.pilot.pin.get("pos"):_caption(p,label,ink)

func _case_marker(box:Dictionary)->void:
	var p:=_screen(box.pos)
	if not area_map.grow(-15.).has_point(p):return
	var pin:=Readouts.case_pin(box)
	var supply:bool=box.get("rescue_cache",false)
	var recovery:bool=box.get("rescue",false)
	if not (supply or recovery):
		_spot(box.pos,"Cargo",WARN,5.,metres<1.25,pin)
		return
	marks.append(pin)
	var ink:=SEAGLASS if supply else SIGNAL
	var area:=Rect2(p-Vector2.ONE*12.,Vector2.ONE*24.)
	draw_circle(p,14.,RECESS,true,-1.,true)
	draw_circle(p,12.,ink,false,2.,true)
	Marks.draw(self,"clinic" if supply else "pack",area.grow(-3.),ink)
	_labels.append(area)
	if w.pilot.pin.get("pos")!=box.pos:_caption(p,pin.name,ink,recovery,18.)

func _caption(p:Vector2,label:String,tint:Color,priority:=false,reach:=13.)->void:
	if not priority and _pending.size()>100:return
	var entry:=[p,label,tint,reach]
	if priority:_pending.push_front(entry)
	else:_pending.append(entry)

func _typeset()->void:
	# Reserve complete text rectangles, including the four corners of the
	# instrument. Losing a low-priority label is preferable to losing a pin.
	for entry in _pending:
		var p:Vector2=entry[0]
		var label:String=entry[1]
		var width:=minf(275.,measure(label,18,strong)+24.)
		var reach:float=entry[3]
		var locations:=[Vector2(reach,-16),Vector2(-reach-width,-16),
			Vector2(-.5*width,reach),Vector2(-.5*width,-reach-32)]
		for offset in locations:
			var rect:=Rect2(p+offset,Vector2(width,32))
			if not area_map.grow(-6).encloses(rect):continue
			var available:=true
			for occupied in _labels:
				if occupied.intersects(rect.grow(3.)):available=false;break
			if not available:continue
			_labels.append(rect)
			draw_rect(rect,Color("0d1418e8"))
			clipped(rect.position+Vector2(11,16),label,18,width-22.,entry[2],strong)
			break

static func _clip(a:Vector2,b:Vector2,frame:Rect2)->PackedVector2Array:
	# Clip both endpoints. Long routes often cross a highly zoomed map
	# without either station being visible.
	var delta:=b-a
	var lo:=0.
	var hi:=1.
	for axis in 2:
		if absf(delta[axis])<.00001:
			if a[axis]<frame.position[axis] or a[axis]>frame.end[axis]:return PackedVector2Array()
			continue
		var s:float=(frame.position[axis]-a[axis])/delta[axis]
		var t:float=(frame.end[axis]-a[axis])/delta[axis]
		lo=maxf(lo,minf(s,t))
		hi=minf(hi,maxf(s,t))
		if hi<lo:return PackedVector2Array()
	return PackedVector2Array([a+delta*lo,a+delta*hi])

func _line(a:Vector3,b:Vector3,ink:Color)->void:
	var clipped_line:=_clip(_screen(a),_screen(b),area_map.grow(-3))
	if clipped_line.size()<2:return
	var width:=4. if layer==1 else 2.
	line(clipped_line[0],clipped_line[1],Color(RECESS,.62),width+3.)
	line(clipped_line[0],clipped_line[1],ink,width)

func _reading(row:Dictionary)->void:
	var pos:=_screen(row.pos)
	if not area_map.grow(-23.).has_point(pos):return
	var pinned:bool=w.pilot.pin.get("pos")==row.pos
	var focused:bool=_focus.get("pos")==row.pos
	var tint:=SIGNAL if pinned else SEAGLASS
	marks.append(row.pin)
	var anchor:=pos
	var offsets:=[Vector2.ZERO]
	for i in 8:offsets.append(Vector2.RIGHT.rotated(i*PI*.25)*47.)
	for offset in offsets:
		var box:=Rect2(anchor+offset-Vector2.ONE*20,Vector2.ONE*40)
		if not area_map.grow(-3.).encloses(box):continue
		var free:=true
		for zone in _labels:
			if zone.intersects(box):free=false;break
		if not free:continue
		pos=anchor+offset
		break
	if pos!=anchor:
		line(anchor,pos,GRAPHITE,4.)
		line(anchor,pos,tint,2.)
		draw_circle(anchor,4.,tint)
	_readout_hits.append({"rect":Rect2(pos-Vector2.ONE*20,Vector2.ONE*40),"pin":row.pin})
	draw_circle(pos,18.,RECESS,true,-1.,true)
	draw_circle(pos,14.,tint,true,-1.,true)
	copy(pos,str(row.number),20,GRAPHITE,strong,.5)
	if focused or pinned:draw_circle(pos,21.,CERAMIC,false,2.,true)
	_labels.append(Rect2(pos-Vector2.ONE*16.,Vector2.ONE*32.))
	var text:=Sounding.distance(row.pos.distance_to(w.actor.position))
	_caption(pos,text,tint,true,24.)

func _distant_readings()->void:
	# Keep far-off contacts numbered without fitting the entire region
	# into the map. After a deliberate pan away from the pilot, stay quiet.
	var here:=_screen(w.actor.position)
	var frame:=area_map.grow(-46.)
	if layer!=0 or not frame.has_point(here):return
	for i in rows.size():
		var row:Dictionary=rows[i]
		var goal:=_screen(row.pos)
		if area_map.grow(-23.).has_point(goal):continue
		var clipped_ray:=_clip(here,goal,frame)
		if clipped_ray.size()<2:continue
		var edge:=clipped_ray[1]
		var tangent:=Vector2.UP if minf(absf(edge.x-frame.position.x),absf(edge.x-frame.end.x))<.1 else Vector2.RIGHT
		for offset in [0.,-58.,58.,-116.,116.,-174.,174.]:
			var point:Vector2=edge+tangent*offset
			var bounds:=Rect2(point-Vector2.ONE*33.,Vector2.ONE*66.)
			if not area_map.grow(-9.).encloses(bounds):continue
			if _labels.any(func(r):return r.intersects(bounds)):continue
			var tint:=SIGNAL if w.pilot.pin.get("pos")==row.pos else SEAGLASS
			var heading:=(goal-here).normalized()
			draw_circle(point,19.,RECESS,true,-1.,true)
			draw_circle(point,17.,tint,false,2.,true)
			copy(point,str(row.number),20,tint,strong,.5)
			chevron(point+heading*26.,heading,7.,RECESS,7.)
			chevron(point+heading*26.,heading,7.,tint,3.)
			_labels.append(bounds)
			_readout_hits.append({"rect":bounds,"pin":row.pin,"remote":i})
			_caption(point,Sounding.distance(row.pos.distance_to(w.actor.position)),tint,false,38.)
			break

func _guide(from:Vector2,to:Vector2,tint:Color)->void:
	var route:=_clip(from,to,area_map.grow(-6))
	if route.size()<2:return
	draw_dashed_line(route[0],route[1],Color(RECESS,.75),5.,10.,true,true)
	draw_dashed_line(route[0],route[1],tint,2.,10.,true,true)

func _terrain()->void:
	_spacing=10.
	for spacing in [10.,20.,50.,100.,200.,500.,1000.,2000.,5000.]:
		_spacing=spacing
		if _spacing/metres>=90.:break
	_interval=.5 if metres<.25 else (2. if metres<.8 else (5. if metres<2. else (10. if metres<5. else (20. if metres<10. else 40.))))
	sheet.position=area_map.position*units
	sheet.size=area_map.size*units
	shader.set_shader_parameter("origin",origin)
	shader.set_shader_parameter("extent",area_map.size*metres)
	shader.set_shader_parameter("interval",_interval)
	shader.set_shader_parameter("grid",_spacing)
	shader.set_shader_parameter("slice",layer==1)
	shader.set_shader_parameter("slice_level",level)

func _legend()->void:
	var start:=area_map.position+Vector2(16,16)
	var end:=area_map.end-Vector2(16,16)
	var coords:=Rect2(start,Vector2(300.,70.))
	var scale_line:=Rect2(Vector2(start.x,end.y-75.),Vector2(maxf(282.,_spacing/metres+45.),75.))
	_labels.append(coords)
	_labels.append(scale_line)
	draw_rect(coords,Color(RECESS,.9))
	var north:=start+Vector2(30,42)
	copy(north-Vector2(0,26),"N",17,CERAMIC,SMALL,.5)
	draw_colored_polygon(PackedVector2Array([north+Vector2(0,-16),north+Vector2(11,15),north+Vector2(0,10),north+Vector2(-11,15)]),SIGNAL)
	line(start+Vector2(60,9),start+Vector2(60,61),RIM)
	copy(start+Vector2(79,21),"E %+.0f    N %+.0f"%[origin.x,-origin.y],20,CERAMIC,SMALL)
	var height:float=w.geo.height(origin.x,origin.y)
	copy(start+Vector2(79,49),"Surface   %+.1f m"%height,18,SUB,strong)
	draw_rect(scale_line,Color(RECESS,.9))
	var x:=scale_line.position+Vector2(20,24)
	var step:=_spacing/metres/4.
	for i in 4:
		draw_rect(Rect2(x+Vector2(i*step,0),Vector2(step,6)),CERAMIC if i%2==0 else RIM)
	for at in [x,x+Vector2(4.*step,0)]:
		line(at-Vector2(0,7),at+Vector2(0,7),CERAMIC)
	copy(x+Vector2(0,28),Sounding.distance(_spacing),18,CERAMIC,strong)
	copy(Vector2(scale_line.end.x-17,x.y+28),"Contours %s m"%str(_interval).trim_suffix(".0"),17,SUB,strong,1.)
	var tools:=Rect2(end-Vector2(246.,48.),Vector2(246.,48.))
	_labels.append(tools)
	draw_rect(tools.grow(4.),RECESS)
	_button(Rect2(tools.position,Vector2(51.,48.)),"out","less")
	_button(Rect2(tools.position+Vector2(56.,0),Vector2(51.,48.)),"in","more")
	var preview:bool=journal.active and not journal.placing
	var shortcut:="RS" if inputs.pad else ("C" if preview else "F")
	_button(Rect2(tools.position+Vector2(112.,0),Vector2(134.,48.)),"fit","","Focus" if preview else "Fit",shortcut)
	if layer==1:
		var bar:=Rect2(Vector2(end.x-371,start.y),Vector2(371,83))
		_labels.append(bar)
		draw_rect(bar,Color(RECESS,.94))
		var tag:=bar.position+Vector2(17,24)
		copy(tag,"Slice    %+.0f m"%level,22,CERAMIC,strong)
		copy(tag+Vector2(0,33),"Main gallery",18,OKAY,strong)
		copy(tag+Vector2(136,33),"Branches",18,COPPER,strong)
		_button(Rect2(bar.position+Vector2(248,16),Vector2(48.,50.)),"slice-down","less")
		_button(Rect2(bar.position+Vector2(305,16),Vector2(48.,50.)),"slice-up","more")

func search_ring(center_px:Vector2,radius:float,ink:Color)->void:
	var r:=maxf(17.,radius/metres)
	var frame:=area_map.grow(-3.)
	if frame.grow(-r).has_area() and frame.grow(-r).has_point(center_px):
		draw_circle(center_px,r,Color(ink,.11))
		draw_circle(center_px,r,ink,false,3.,true)
		return
	# Zooming or panning shouldn't lose the edge of the search area or
	# draw over buttons, even if the centre is outside the chart.
	if not frame.grow(r).has_point(center_px):return
	var previous:=center_px+Vector2.RIGHT*r
	for i in range(1,97):
		var next:=center_px+Vector2.RIGHT.rotated(TAU*i/96.)*r
		var segment:=_clip(previous,next,frame)
		if segment.size()==2:line(segment[0],segment[1],ink,3.)
		previous=next

func _locations()->void:
	var current:Dictionary=w.pilot.pin
	if not current.is_empty():_guide(_screen(w.actor.position),_screen(current.pos),SIGNAL)
	if current.has("lead"):search_ring(_screen(current.pos),journal.J.RADIUS,SIGNAL)
	if not _focus.is_empty() and current.get("pos")!=_focus.pos:
		_guide(_screen(w.actor.position),_screen(_focus.pos),SEAGLASS)
	if layer==6:
		for row in rows:
			var centre:=_screen(row.pos)
			if area_map.grow(-36).has_point(centre):
				draw_circle(centre,29.,Color(SEAGLASS,.12))
				draw_arc(centre,24.,0.,TAU,48,SEAGLASS,1.8,true)
			_spot(row.pos,row.name,SEAGLASS,8.,false)
			if area_map.has_point(centre) and row.pos!=current.get("pos"):_caption(centre,row.name,SEAGLASS,true,31.)
	else:_spot(w.geo.spawn,"Nadir",SUB)
	for marker in w.pilot.journal.markers.values():
		_spot(marker.pos,marker.name,SEAGLASS,6.,metres<2. or layer==5,marker)
	if layer!=6:
		for box in w.caches.values():_case_marker(box)
	if layer==0:
		for k in w.pilot.visited:
			if k is String and w.geo.survey.catalog.has(k):
				var d:Dictionary=w.geo.survey.catalog[k]
				if d.amount!=0 and k not in w.readings:_spot(d.pos,d.name,OKAY,4,metres<1.,d)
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
		if layer==6 and (metres>3. or site.kind not in ["hearth","station","terminal","pad","mast"]):continue
		var point:=_screen(site.pos)
		if not area_map.grow(-8).has_point(point):continue
		var id:int=site.id
		var ink:=PAPER
		match layer:
			0,1:
				if site.kind not in ["hearth","mast","depot","pad","station","oxy_station"]:continue
				if site.kind=="oxy_station":ink=SEAGLASS
			2,3:
				if id not in w.net.machines:continue
				ink=OKAY if w.works.power(id) else ERROR
			4:
				if id not in w.hab.pieces:continue
				ink=OKAY if w.hab.inspect(id).get("safe",false) else WARN
		if layer in [4,5] and metres<.9:
			var dim:Vector3=w.works.dimensions(site)
			var size:=Vector2(dim.x,dim.z)/metres
			var patch:=area_map.intersection(Rect2(point-size*.5,size))
			if patch.has_area():
				draw_rect(patch,Color(ink,.14))
				draw_rect(patch,Color(ink,.56),false,1.)
		var label:String=w.works.site_name(id)
		_spot(site.pos,label,ink,5,metres<.35 or site.kind in ["hearth","oxy_station"],{"pos":site.pos,"site":id,"name":label})
	if layer==0:
		var pilot:=_screen(w.actor.position)
		_labels.append(Rect2(pilot-Vector2.ONE*18,Vector2.ONE*36))
		for row in rows:_reading(row)
	if not _gallery_pin and not current.is_empty() and not (layer==0 and w.readings.has(current.get("id"))):
		var p:=_screen(current.pos)
		_spot(current.pos,current.name,SIGNAL,8.,false,current)
		if area_map.grow(-17.).has_point(p):
			draw_circle(p,14.,SIGNAL,false,2.,true)
			_caption(p,current.name,SIGNAL,true,19.)
	if not _focus.is_empty() and layer!=0:
		var p:=_screen(_focus.pos)
		if area_map.grow(-23.).has_point(p):draw_circle(p,20.,CERAMIC,false,2.,true)
	var player:=_screen(w.actor.position)
	if area_map.grow(-17.).has_point(player):
		var heading:=Vector2.UP.rotated(-w.actor.yaw)
		draw_circle(player,16.,RECESS,true,-1.,true)
		chevron(player,heading,9.,CERAMIC,4.)
		_labels.append(Rect2(player-Vector2.ONE*14,Vector2.ONE*28))
	var cross:=area_map.get_center()
	for i in 4:
		var v:=Vector2.UP.rotated(i*PI*.5)
		line(cross+v*17.,cross+v*27.,RECESS,4.)
		line(cross+v*17.,cross+v*27.,PAPER,2.)

func _draw()->void:
	layout(Vector2(1450,950))
	_bounds()
	if _fit_on_draw:
		_fit_on_draw=false
		_fit(true)
	areas.clear()
	marks.clear()
	_labels.clear()
	_pending.clear()
	_readout_hits.clear()
	_gallery_pin=false
	_focus={}
	if journal.active or journal.placing:
		journal.draw(self)
		return
	for i in range(first,mini(rows.size(),first+3)):
		if hovered=="readout/"+str(i):_focus=rows[i];break
	if _focus.is_empty() and cursor>=0 and cursor<rows.size():_focus=rows[cursor]
	_terrain()
	_frame()
	area(area_map,"chart")
	_locations()
	_legend()
	_distant_readings()
	_typeset()
	_sidebar()
	_footer()
	draw_note()
