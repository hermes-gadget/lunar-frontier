class_name SiteOverlay
extends "res://scripts/ui/drawing.gd"
## Visor registration for survey projections, power circuits and sled sockets.
## Render positions come from actual camera transforms and installation ports.
const Catalog := preload("res://scripts/sim/catalog.gd")
const Fabricator := preload("res://scripts/session/fabricator.gd")
const Book := preload("res://scripts/ui/construction.gd")
const Line := preload("res://scripts/sim/production.gd")
const Yard := preload("res://scripts/sim/yard.gd")
var field: Node
var tool: Fabricator
var yard: Yard
var camera: Camera3D
var time := 0.
var scan := 0.
var titles: Array[Rect2]=[]


func setup(game: Node) -> void:
	field=game
	name="Site telemetry"
	# Leave the visor and its captions above surveyed lines and outlines.
	z_index=-1
	tool=game.fabricator
	yard=game.yard
	camera=game.camera


func refresh(dt: float) -> void:
	time+=dt
	scan=maxf(0.,scan-dt)
	if field.free_look and (tool.operating() or scan>0.):
		show()
		queue_redraw()
	elif visible: hide()


func _project(p: Vector3) -> Vector2:
	return camera.unproject_position(p)/units


func _segment(a: Vector3, b: Vector3, tint: Color, width := 2.) -> void:
	var za:=(-camera.global_basis.z).dot(a-camera.position)
	var zb:=(-camera.global_basis.z).dot(b-camera.position)
	var near:=camera.near+.1
	if za<=near and zb<=near: return
	if za<=near: a=a.lerp(b,(near-za)/(zb-za))
	elif zb<=near: b=b.lerp(a,(near-zb)/(za-zb))
	var p:=_project(a)
	var q:=_project(b)
	line(p,q,Color(INK,.66),width+2.)
	line(p,q,tint,width)


func _outline(plan: Dictionary, tint: Color, future := false) -> void:
	var half: Vector2=plan.size*.5
	var corners: Array[Vector3]=[]
	for side in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		var p: Vector3=plan.center+Vector3(half.x*side.x,.09,half.y*side.y).rotated(Vector3.UP,plan.yaw)
		corners.append(p)
	for i in 4:
		var a:=corners[i]
		var b:=corners[(i+1)%4]
		if future:
			_segment(a,a.lerp(b,.29),tint)
			_segment(b,b.lerp(a,.29),tint)
		else:
			_segment(a,b,tint)
			_segment(a,a+Vector3.UP*.55,tint,3.)
			_segment(a,a.lerp(b,.15),tint,4.)
			_segment(b,b.lerp(a,.15),tint,4.)


func _arrows(points: PackedVector3Array, tint: Color, directed := true) -> void:
	if points.size()<2: return
	var d:=fmod(time*51.,98.)
	for i in range(1,points.size()):
		var a:=points[i-1]
		var b:=points[i]
		_segment(a,b,tint)
		if camera.is_position_behind(a) or camera.is_position_behind(b) or not directed: continue
		var left:=_project(a)
		var right:=_project(b)
		var run:=left.distance_to(right)
		if run>12000.: continue
		while d<=run:
			var point:=left.lerp(right,d/maxf(.00001,run))
			if Rect2(Vector2.ZERO,span).has_point(point):
				chevron(point,left.direction_to(right),9.,INK,5.)
				chevron(point,left.direction_to(right),9.,tint,3.)
			d+=98.
		d-=run


static func masks_text(r:Rect2,panels:Array[Rect2]) -> bool:
	for block in panels:
		if r.grow(7.).intersects(block):return true
	return false


func _label(at: Vector3, text: String, tint: Color, force := false) -> void:
	if camera.is_position_behind(at): return
	var point:=_project(at)
	if point.x<10. or point.y<56. or point.x>span.x-10. or point.y>span.y-127.: return
	var w:=measure(text,18,strong)+38.
	point.x=clampf(point.x,w*.5+8.,span.x-w*.5-8.)
	if field.visor.nav and not field.visor.compact and absf(point.x-center.x)<w*.5+minf(205.,span.x*.129):
		var gap:=119. if not field.visor.status.is_empty() else 79.
		point.y=maxf(point.y,(field.visor.margin+gap)*field.visor.units/units+18.)
	var r:=Rect2(point.x-w*.5,point.y-18,w,36)
	if field.visor.visible and masks_text(r,field.visor.keep_clear):return
	if not force:
		for used in titles:
			if r.intersects(used): return
	titles.append(r.grow(5.))
	draw_rect(r,DARK)
	line(r.position+Vector2(1,0),r.position+Vector2(1,r.size.y),tint,3.)
	copy(r.get_center(),text,18,tint,strong,.5)


func _ports(info: Dictionary) -> void:
	if not Catalog.CARDS[info.kind].get("rail",false): return
	var ports:=["A","B"]
	if info.kind=="junction": ports.append("C")
	for letter in ports:
		var inlet: bool=letter=="A"
		if info.kind=="digger" and inlet: continue
		var port:=Catalog.port(info,letter)
		var ink:=Color("85caff") if inlet else COPPER
		if camera.is_position_behind(port): continue
		var p:=_project(port)
		draw_circle(p,13.,INK)
		pip(p,10.,ink,true)
		_segment(port,port+Vector3.UP*.7,ink)
		_label(port+Vector3.UP*.72,"C / AUX" if letter=="C" else ("IN" if inlet else "OUT"),ink)


func _freight() -> void:
	for service:Dictionary in yard.fleet.lines.values():
		var hue:=COPPER if service.enabled and not service.warned else WARN
		var path:PackedVector3Array=service.road.points
		var stride:=7
		for i in range(0,path.size()-1,stride):
			if path[i].distance_squared_to(camera.position)>44521.:continue
			_segment(path[i]+Vector3.UP*.32,path[mini(path.size()-1,i+stride)]+Vector3.UP*.32,Color(hue,.65),2.8)
		var p:Vector3=yard.fleet.pose(service).origin
		if p.distance_squared_to(camera.position)<44521.:
			_label(p+Vector3.UP*5.26,"Tern %02d    %s"%[service.id,service.status],hue)


# The actual receiving limit is a 3D distance. Show the horizontal
# section through the projected foundation so the rim agrees on slopes.
func _dock_range(dock:Dictionary) -> void:
	var facing:=tool.mode in ["depot","dispatch"]
	var p:Vector3=tool.plan.position if facing else tool.plan.receiving
	var center_point:Vector3=dock.at
	var radial:=Yard.DOCK_RADIUS*Yard.DOCK_RADIUS-pow(p.y-center_point.y,2.)
	if radial<=0.:return
	var tint:=Color(field.visor.color_ok if dock.direct else WARN,.72)
	var start:=center_point
	start.y=p.y+.23
	var radius:=sqrt(radial)
	var step:=TAU/64.
	for i in range(0,64,2):
		var a:=start+Vector3.RIGHT.rotated(Vector3.UP,step*i)*radius
		var b:=start+Vector3.RIGHT.rotated(Vector3.UP,step*(i+1.3))*radius
		_segment(a,b,tint,2.6)


func _inspection_stand() -> void:
	# The L01 apron has two ramps but only one cargo receiver.
	var at:Vector3=tool.plan.receiving
	var tint:Color=field.visor.color_ok if yard.in_reach(at) or yard.unlimited else WARN
	var label:="Inspection stand"
	if camera.is_position_behind(at) or not Rect2(Vector2(35,100),span-Vector2(70,355)).has_point(_project(at)):
		field_marker(at,label,tint)
		return
	var p:=_project(at)
	var width:=measure(label,19,strong)+40.
	var x:=clampf(p.x,width*.5+margin,span.x-width*.5-margin)
	var y:=p.y+79. if p.y<219. else p.y-79.
	var end:=Vector2(x,y)
	var box:=Rect2(x-width*.5,y-21.,width,42.)
	line(p,end,INK,5.)
	line(p,end,tint,2.)
	pip(p,12.,tint)
	draw_rect(box,DARK)
	line(box.position,box.position+Vector2.DOWN*42.,tint,3.)
	copy(end,label,19,tint,strong,.5)
	titles.append(box.grow(6.))


func _ground(point:Vector2) -> Vector3:
	return yard.field.ground(point)+Vector3.UP*.18


func _truck_lane(approach:Dictionary) -> void:
	if approach.is_empty():return
	var at:Vector2=approach.at
	var body:float=approach.body
	var reach:float=approach.reach
	for arm:Dictionary in approach.sides:
		var axis:Vector2=arm.axis
		var side:=Vector2(-axis.y,axis.x)
		var clear:bool=arm.label.is_empty()
		var ink:Color=field.visor.color_ok if clear else WARN
		# On a steep mast view the near chevron can sit underneath
		# the construction bar. Keep the measured rails in world
		# space and walk just the direction cue towards the berth.
		var cue:=reach-2.1
		while tool.aerial and cue>6.45:
			var point:=_ground(at+axis*(cue+1.5))
			if not camera.is_position_behind(point) and _project(point).y<span.y-284.:break
			cue-=.65
		for sign_x:float in [-1.,1.]:
			var edge:Vector2=at+side*sign_x*approach.jack
			_segment(_ground(edge),_ground(edge+axis*body),Color(ink,.77),2.3)
			_segment(_ground(edge+axis*body),_ground(at+axis*body),Color(ink,.77))
			var margin:Vector2=at+side*sign_x*approach.width
			for i in 5:
				var a:=lerpf(body+.4,reach,i*.2)
				var b:=lerpf(body+.4,reach,i*.2+.12)
				_segment(_ground(margin+axis*a),_ground(margin+axis*b),Color(ink,.8))
			if clear:
				var nose:=at+axis*cue
				_segment(_ground(nose+axis*1.36+side*sign_x*1.14),_ground(nose),ink,3.)
			else:
				var mid:=at+axis*clampf(arm.distance+approach.body,body+1.7,reach-1.5)
				var crossline:=axis+side*sign_x
				_segment(_ground(mid-crossline),_ground(mid+crossline),ink,3.)
		if not approach.park:continue
		var end:=_ground(at+axis*(cue+2.6))+Vector3.UP*.42
		var title:String="Tern" if clear else arm.label
		if title.length()>26:title=title.get_slice(" from ",0)
		_label(end,title,ink)
	if not approach.park:
		var blocker:String=approach.sides[0].label
		_label(_ground(at)+Vector3.UP*1.43,"Jacks   /   "+blocker.get_slice(" from ",0),WARN)


func _rock_guide() -> void:
	# Reclaim replaces the normal visor. Keep the marked obstruction
	# registered to its own hull even when most of it lies below the soil.
	var rock=field.chart.road_rock
	if not rock or rock.key==tool.boulder.get("id",Vector3i.MAX):return
	if camera.position.distance_squared_to(field.chart.point)>38.*38.:return
	var footprint:=PackedVector3Array()
	for side:Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		var p:Vector2=rock.center+rock.right*side.x*(rock.half.x+.1)+rock.back*side.y*(rock.half.y+.1)
		footprint.append(field.field.ground(p)+Vector3.UP*.047)
	for i in 4:
		_segment(footprint[i],footprint[(i+1)%4],WARN,2.2)
		_segment(footprint[i],footprint[i]+Vector3.UP*.19,WARN,2.)
	var top:Vector3=rock.summit
	top.y=maxf(top.y,field.chart.point.y+.04)
	var stem:=top+Vector3.UP*.68
	_segment(top,stem,WARN,2.)
	field_marker(stem,"Road boulder",WARN)


func _overlay(dock:Dictionary) -> void:
	if tool.mode=="reclaim":_rock_guide()
	if not tool.boulder.is_empty():
		var p:=_project(tool.boulder.contact)
		var r:=41.-7.*clampf(tool.hold/tool.hold_duration,0.,1.)
		for i in 4:
			var axis:=Vector2.RIGHT.rotated(PI*.5*i)
			var t:=p+axis*r
			draw_line(t-axis.orthogonal()*5.,t,INK,5.)
			draw_line(t-axis.orthogonal()*5.,t,COPPER if tool.valid else ERROR,3.)
			draw_line(t,t+axis*11.,COPPER if tool.valid else ERROR,3.)
		return
	if scan>0. or tool.aerial or tool.mode=="rail":_freight()
	for line_data: Dictionary in yard.lines.values():
		if tool.mode not in ["reclaim","rail"] and not scan>0. and not tool.aerial: continue
		if camera.position.distance_squared_to(yard.units[line_data.a].position)>80000.: continue
		var working: bool=line_data.duty in ["making","idle"]
		_arrows(line_data.path.points,OKAY if working else WARN,line_data.running)
	for wire: Dictionary in yard.leads.values():
		if tool.mode!="wire" and scan<=0.: continue
		var a: Dictionary=yard.units[wire.a]
		var b: Dictionary=yard.units[wire.b]
		if minf(camera.position.distance_to(a.position),camera.position.distance_to(b.position))>211.: continue
		var start: Vector3=a.position+Vector3.UP*1.78
		var end: Vector3=b.position+Vector3.UP*1.78
		_segment(start,end,Color(OKAY if wire.closed else ERROR,.61),2.)
	if tool.ghost and not tool.plan.is_empty():
		var color: Color=field.visor.color_ok if tool.valid else ERROR
		_outline(tool.plan,color)
		if not dock.is_empty():_dock_range(dock)
		if tool.mode=="launch":_inspection_stand()
		for future in tool.next_hints:
			_outline(future,Color(OKAY if future.ok else WARN,.76),true)
			_label(future.center+Vector3.UP*1.37,Catalog.noun(future.kind),OKAY if future.ok else WARN)
		if not tool.next_rail.is_empty() and tool.next_rail.has("points"):
			_arrows(tool.next_rail.points,Color(OKAY,.64) if tool.next_rail.ok else Color(WARN,.86))
		if tool.nearest:
			var p: Vector3=yard.units[tool.nearest].position
			_segment(p+Vector3.UP*1.48,tool.plan.position+Vector3.UP*1.48,OKAY)
			_label(p+Vector3.UP*2.05,"Link  "+tool.tag(tool.nearest),OKAY)
		_ports(tool.plan)
		_truck_lane(tool.approach)
		# The atlas lists all remote sources. At the work site, put a single
		# bearing on the nearest valid seam or collar. Several sites behind
		# the camera would otherwise collapse onto the same edge chevron.
		var site:=nearest_site(tool.site_hints,field.actor.position)
		if not site.is_empty():
			var d:float=field.actor.position.distance_to(site.position)
			if d>4. and (tool.mode!="solar" or d<350.):
				field_marker(site.position,site.name+"   "+distance_text(d),WARN)
	if tool.link_path.size()>1:
		_arrows(tool.link_path,(OKAY if tool.valid else (ERROR if tool.target>0 and tool.target!=tool.selected else WARN)),true)
	if not tool.next_rail.is_empty() and tool.next_rail.has("at"):
		_label(tool.next_rail.at+Vector3.UP*.64,"ROUTE BLOCKED",WARN)
	if scan<=0. and tool.mode not in ["wire","rail","reclaim"] and tool.aerial==0: return
	for u: Dictionary in yard.units.values():
		if tool.mode=="reclaim" and tool.target>0 and tool.target!=u.id: continue
		var key: bool=u.id in [tool.target,tool.selected]
		var distance:=camera.position.distance_to(u.position)
		if not key and distance>214.: continue
		if tool.mode=="rail" and not Catalog.CARDS[u.kind].get("rail",false): continue
		if tool.mode=="rail" and (key or distance<22.): _ports(u)
		var ink:=OKAY if u.powered else WARN
		if key: ink=COPPER
		var world: Vector3=u.position+Vector3.UP*(Catalog.CARDS[u.kind].height+.6)
		var nameplate:=tool.tag(u.id)
		if key or scan>0.:
			if u.duty=="ready" or u.duty=="making": nameplate+="    %+.2f kW"%u.flow
			else: nameplate+="    "+Line.STATUS.get(u.duty,"")
		_label(world,nameplate,ink,key)
	if scan>0.:
		# A local equipment pulse never reveals the entire mineral map.
		# The selected resource has its own delayed echoes on the visor.
		for c: Dictionary in yard.caches.values():
			_label(c.position+Vector3.UP*1.62,"Returned stock",OKAY)


static func nearest_site(sites:Array,feet:Vector3) -> Dictionary:
	var hint:Dictionary={}
	var best:=INF
	for option:Dictionary in sites:
		var distance:=feet.distance_squared_to(option.position)
		if distance<best:
			best=distance
			hint=option
	return hint


func field_marker(at: Vector3, title: String, tint: Color) -> void:
	var loc:=camera.to_local(at)
	var p:=center+Vector2(signf(loc.x)*span.x,0.) if loc.z>=-.01 else _project(at)
	var offset:=p-center
	var bound:=center-Vector2(220,246)
	var ratio:=maxf(absf(offset.x)/bound.x,absf(offset.y)/bound.y)
	if ratio>1.:
		p=center+offset/ratio
		chevron(p+offset.normalized()*23.,offset.normalized(),9.,tint,3.)
	if p.distance_to(center)<62.: return
	pip(p,11.,tint)
	copy(p+Vector2.DOWN*35,title,20,tint,strong,.5,true)


func hint_groups() -> Array:
	var controls=field.inputs
	var height_keys: Array=[[controls.hint("jump"),"Raise"],
		[controls.hint("slow")+" + "+controls.hint("jump"),"Lower"]]
	if tool.mode=="":
		return [[[controls.hint("build"),"Build"],[controls.hint("use"),"Inspect"]] + height_keys + [[controls.hint("back"),"Exit"]]]
	var operation:="Build" if tool.ghost else ("Hold" if tool.mode=="reclaim" else "Select")
	var keys: Array=[[controls.hint("action"),operation]]
	if tool.ghost:
		keys.append([controls.hint("left")+" / "+controls.hint("right"),"Rotate"])
		keys.append([controls.hint("slow"),"Fine"])
	if tool.can_repeat():
		keys.append([controls.hint("run"),"Repeat on" if controls.held("run") else "Hold to repeat"])
	keys.append([controls.hint("back"),"Cancel"])
	var assistance: Array=[]
	if tool.ghost and not tool.plan.get("parent",0):
		assistance.append([controls.hint("survey"),"Auto link "+("on" if tool.auto_wire else "off")])
	if tool.aerial!=0:
		assistance.append_array(height_keys)
	elif tool.ghost:
		var change:="Wheel"
		if controls.pad:
			var modifier:String=controls.hint("slow")+" + "
			change=modifier+controls.hint("map")+" / "+modifier+controls.hint("camera")
		assistance.append([change,"Reach %+.1f m"%tool.reach_offset if not is_zero_approx(tool.reach_offset) else "Reach"])
	assistance.append([controls.hint("camera"),"Suit view" if tool.aerial else "Relay view"])
	return [keys,assistance] if tool.ghost else [keys+assistance]


func hint_rows(room: float) -> Array:
	# Rebound keys vary considerably in width. Wrap whole actions rather
	# than clipping a control at the edge of a narrow window.
	var rows: Array=[]
	for group: Array in hint_groups():
		rows.append([])
		var used:=0.
		for entry: Array in group:
			var width:=tag_width(entry[0],18)+measure(entry[1],19,strong)+11.
			if used>0. and used+width>room:
				rows.append([])
				used=0.
			rows[-1].append([entry[0],entry[1],width])
			used+=width+30.
	return rows


func _legends(rows: Array, bottom_y: float) -> void:
	for i in rows.size():
		var width: float=30.*(rows[i].size()-1)
		for item: Array in rows[i]: width+=item[2]
		var index:=Vector2(center.x-width*.5,bottom_y-(rows.size()-1-i)*44.)
		for entry: Array in rows[i]:
			var w:=keycap(index,entry[0],18,TEXT,NAVY)
			copy(index+Vector2(w+11,0),entry[1],19,TEXT,strong)
			index.x+=entry[2]+30.


func _draw() -> void:
	if not visible or not field: return
	interface_scale=field.visor.interface_scale
	layout()
	titles.clear()
	var dock:Dictionary=field.orders.dock_preview(tool.plan) if tool.ghost else {}
	_overlay(dock)
	if not tool.operating(): return
	draw_circle(center,4.,INK)
	draw_circle(center,2.3,PAPER)
	if tool.hold>0.: ring(center,29.,tool.hold/tool.hold_duration,COPPER,6.)
	var p:=Vector2(margin,margin+10)
	if tool.aerial!=0:
		var label:="SURVEY RELAY    /    %02d    ·    %.0f m"%[tool.aerial,tool.height]
		var width:=measure(label,21,SMALL)
		draw_rect(Rect2(span.x-margin-width-18,p.y-20,width+36,40),DARK)
		copy(Vector2(span.x-margin,p.y),label,21,OKAY,SMALL,1.)
	elif not field.visor.messages.is_empty():
		var last: Dictionary=field.visor.messages[-1]
		if last.title in ["Survey view","Survey signal lost"] and last.t>0.:
			copy(Vector2(span.x-margin,p.y),last.note,20,WARN,strong,1.,true)
	var w:=minf(span.x-2.*margin,1120.)
	var rows:=hint_rows(w-56.)
	var extra: float=(rows.size()-1)*44.
	if tool.mode=="":
		var foot:=Vector2(center.x-w*.5,span.y-72.)
		draw_rect(Rect2(foot-Vector2(0,36+extra),Vector2(w,72+extra)),DARK)
		_legends(rows,foot.y)
		return
	var info:=Book.spec(tool.mode)
	var tint: Color=field.visor.color_ok if tool.valid else WARN
	var r:=Rect2(margin-14.,margin-10.,442.,119. if tool.ghost else 92.)
	if not dock.is_empty():r.size.y+=34.
	var preview:=tool.ghost!=null and not tool.approach.is_empty()
	if preview:r.size.y+=34.
	draw_rect(r,DARK)
	line(r.position,r.position+Vector2(0,r.size.y),COPPER,4.)
	copy(p+Vector2(8,3),info.code+"    /    SITE TOOLS",18,COPPER,SMALL)
	copy(p+Vector2(8,39),info.name,28,PAPER,strong)
	if tool.ghost and not tool.plan.is_empty():
		var angle:=roundi(fposmod(-rad_to_deg(tool.plan.yaw),360.))
		var d: float=tool.plan.position.distance_to(field.actor.position)
		var price: String="FREE" if yard.unlimited else "%d / "%info.cost+Catalog.counted(yard.available_frames(tool.plan.receiving),"frame")
		copy(p+Vector2(8,77),"%03d°     %.1f m     %s"%[angle,d,price],19,SUB,SMALL)
		if not dock.is_empty():
			var method:="Direct" if dock.direct else "Carry"
			var message:="%s   /   %s %02d    %.1f / 12 m"%[method,dock.code,dock.id,dock.metres]
			copy(p+Vector2(8,111),message,19,field.visor.color_ok if dock.direct else WARN,SMALL)
		if preview:
			var open:int=tool.approach.open
			var label:String=["Both ends obstructed","One open approach","Two open approaches"][open]
			if not tool.approach.park:label="Jack position blocked"
			var line_y:=111 if dock.is_empty() else 145
			copy(p+Vector2(8,line_y),"Tern   /   "+label,18,field.visor.color_ok if open else WARN,SMALL)
	var h:=(173. if tool.detail!="" else 139.)+extra
	var box:=Rect2(center.x-w*.5,span.y-h-margin*.63,w,h)
	draw_rect(box,DARK)
	line(box.position,box.position+Vector2(w,0),tint,3.)
	var text:=Vector2(center.x,box.position.y+39.)
	clipped(text-Vector2(minf(w-56.,measure(tool.note,25,strong))*.5,0),tool.note,25,w-56.,tint,strong)
	if tool.detail!="": copy(text+Vector2(0,37),tool.detail,21,PAPER,null,.5)
	var bottom:=Vector2(box.position.x+28.,box.end.y-38.)
	line(bottom-Vector2(0,32+extra),bottom+Vector2(w-56.,-32-extra),Color(BORDER,.63))
	_legends(rows,bottom.y)
