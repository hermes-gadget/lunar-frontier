extends "res://scripts/ui/drawing.gd"
## All numbers here are sampled from the live pilot and settlement.
var w:Node
var order:=""
var headline:=""
var sub:=""
var duration:=0.
var caption:=""
var radio_t:=0.
var warn:=COPPER
var ok:=OKAY
var contrast:=false
var guidance:=1
var subtitles:=true
var caption_scale:=1.
var flashes:=true
var minimal:=false
var _az:=0.
var _used_markers:Array[Rect2]=[]
var _text_lines:={}
var _list_refresh:=0.
var _cargo_refresh:=0.
var _cargo_labels:=[]
var _case_count:=-1
var _case_pin:Variant
var _shown:=[]
var _tracked:={}
var _goals:={}
var _available:={}
var road_warning:=""
var road_offset:=0.
var _lane:Dictionary={}
var _road_advice:=""
var _road_hold:=0.

func notify(label:String,detail:String,hold:=4.)->void:
	headline=label
	sub=detail
	duration=hold

func radio(text:String,seconds:=5.)->void:
	caption=text
	radio_t=seconds

func _process(dt:float)->void:
	duration=maxf(0.,duration-dt)
	radio_t=maxf(0.,radio_t-dt)
	if w and w.live and w.freight.driving:
		_monitor_road(dt)
	else:
		road_warning=""
		road_offset=0.
		_lane={}
		_road_hold=0.
	_list_refresh-=dt
	_cargo_refresh-=dt
	if w and w.live and not w.pilot.checklist.is_empty():
		if _list_refresh<=0. or _tracked!=w.pilot.checklist:
			_tracked=w.pilot.checklist.duplicate()
			_goals=w.works.target_items(_tracked)
			_available=w.works.available(w.actor.position)
			_shown=_goals.keys()
			if _shown.size()>7:
				# Keep shortages visible without covering the tool controls.
				var ready:=_shown.filter(func(key):return _available.get(key,0)>=_goals[key])
				_shown=_shown.filter(func(key):return _available.get(key,0)<_goals[key])
				_shown.append_array(ready)
				_shown.resize(6)
			_list_refresh=.5
	queue_redraw()

func _monitor_road(dt:float)->void:
	var car=w.freight.rover
	var preview=car.terrain_preview
	var lean:=absf(rad_to_deg(car.roll_angle()))
	var label:=""
	var advice:=""
	_lane=preview.contact
	road_offset=0.
	if car.high_centered and car.keel_on_rock:
		_lane={}
		label="Keel on rock"
		if not car.jacked:advice=w.controls.hint("use")+"  Exit · deploy jacks"
		elif car.jack_stroke<car.JACK_LIFT:advice="Lifting chassis"
		else:advice="Exit · use jack port"
	elif car.jacked:
		_lane={}
		label="Raised suspension"
		advice="Crawl straight clear"
	elif car.obstacle_stop:
		label="Boulder stop"
		advice="Reverse to turn"
	elif car.blocked_by_rock!=0.:
		if is_instance_valid(car.blocking_clast) and _lane.get("id")!=car.blocking_clast.get_meta(&"clast"):
			_lane={}
		label="Boulder ahead" if car.blocked_by_rock>0. else "Boulder behind"
		advice="Back clear or cut" if car.blocked_by_rock>0. else "Pull forward or cut"
	elif lean>=13.:
		label="Lean  %d°"%roundi(lean)
		advice="Slow and level out"
	elif preview.obstacle_distance>=0.:
		var backing:bool=car.forward_mps<-.1 if _lane.is_empty() else _lane.heading.dot(car.global_basis.z)>0.
		var where:="Rock behind" if backing else "Boulder"
		var distance:float=_lane.get("nose",preview.obstacle_distance)
		label="%s   %d m"%[where,ceili(distance)]
		if distance<.4 and car.speed_mps<.35:
			advice="Pull forward or cut" if backing else "Back clear or cut"
	elif car.bank_warning():
		label="Bank %d°   %d m"%[roundi(preview.bank_degrees),ceili(preview.bank_distance)]
	elif preview.lip_distance>=0.:
		label="Sharp crest   %d m"%ceili(preview.lip_distance)
	elif car.assist_active:
		label="Rough ground"
	if not _lane.is_empty():
		# Project port/starboard into the driver's frame even while backing.
		road_offset=_lane.shift*signf(_lane.port.dot(car.global_basis.x))
	if label=="":
		_road_hold-=dt
		if _road_hold<=0. or (car.forward_mps<-.1 and road_warning=="Boulder stop"):road_warning=""
		return
	if advice=="":
		if not car.assist_enabled:advice="Manual braking"
		elif car.assist_active:advice="Braking   %d km/h"%roundi(car.terrain_limit_mps*3.6)
		elif not _lane.is_empty() and _lane.nose<4.:advice="Reverse to turn"
		else:advice="Check your line"
	road_warning=label
	_road_advice=advice
	_road_hold=.55


func _clearance(at:Vector2)->void:
	# A compact overhead view remains readable when the tyre, nose or
	# cargo deck hides the contact from the driver's chosen camera.
	var axle:Vector3=w.freight.rover.global_basis.x
	var orientation:=signf(_lane.port.dot(axle))
	var extent:Vector2=_lane.span*orientation
	var left:=clampf(minf(extent.x,extent.y)*9.,-30.,30.)
	var right:=clampf(maxf(extent.x,extent.y)*9.,-30.,30.)
	var hub:=at+Vector2(43,37)
	draw_rect(Rect2(at,Vector2(307,70)),Color("07121aef"))
	draw_rect(Rect2(at,Vector2(4,70)),ok if road_offset!=0. else warn)
	draw_rect(Rect2(hub+Vector2(-29,-26),Vector2(58,52)),INK)
	for signum in [-1.,1.]:
		var x:float=signum*14.
		line(hub+Vector2(x,-24.),hub+Vector2(x,22.),Color(SUB,.6),2.)
		for y in [0.,10.,20.]:
			line(hub+Vector2(x,y-3),hub+Vector2(x,y+3),PAPER,5.)
	line(hub+Vector2(-10.,-3.),hub+Vector2(10.,-3.),SUB,2.)
	var rect:=Rect2(hub+Vector2(left,-24),Vector2(maxf(4.,right-left),13))
	draw_rect(rect,warn)
	draw_rect(rect,INK,false,1.7)
	var lane:="Check both sides"
	var warning:="No clear shoulder"
	if _lane.turn_only:
		lane="Ease the turn"
		warning="Rock inside arc"
	elif road_offset!=0.:
		lane="Pass left" if road_offset<0. else "Pass right"
		warning="%.1f m to clear"%absf(road_offset)
		chevron(at+Vector2(269,36),Vector2.RIGHT*signf(road_offset),13.,ok,4.)
	copy(at+Vector2(83,25),lane,22,ok if road_offset!=0. else warn,strong)
	copy(at+Vector2(83,50),warning,18,TEXT)


func _boulder_marker()->void:
	if _lane.is_empty():return
	var camera:Camera3D=w.camera
	var p:Vector3=_lane.point
	if camera.is_position_behind(p):return
	var clip:=Rect2(64.,185.,span.x-128.,span.y-424.)
	var pt:=camera.unproject_position(p)/units
	if not clip.has_point(pt):return
	if duration>0. and absf(pt.x-center.x)<span.x*.5-450. and pt.y<330.:return
	if pt.x<362. and pt.y>span.y-386.:return
	# The amber reticle is pinned to the measured hull, including when
	# occluded by the cab. The paired chevrons indicate lateral clearance.
	var r:=clampf(25.-camera.position.distance_to(p)*.42,12.,22.)
	for i in 4:
		var a:=Vector2.RIGHT.rotated(i*PI*.5)
		var b:=a.rotated(PI*.5)
		var corner:=pt+(a+b)*r
		for v:Vector2 in [a,b]:
			line(corner,corner-v*r*.66,INK,6.5)
			line(corner,corner-v*r*.66,warn,3.5)
	draw_circle(pt,5.,INK)
	draw_circle(pt,3.,warn)
	if road_offset==0.:return
	var gap:Vector3=_lane.gap+Vector3.UP*.14
	if camera.is_position_behind(gap):return
	var target:=camera.unproject_position(gap)/units
	if not clip.has_point(target) or target.distance_to(pt)<r+34.:return
	if target.x<362. and target.y>span.y-386.:return
	var move:=pt.direction_to(target)
	for slide in [0.,14.]:
		var ink:Vector2=target-move*slide
		chevron(ink,move,12.,INK,7.)
		chevron(ink,move,12.,ok,4.)


func _inclinometer(at:Vector2)->void:
	if road_warning=="":return
	if not _lane.is_empty():_clearance(at-Vector2(0.,72.))
	draw_rect(Rect2(at,Vector2(307,71)),Color("07121aef"))
	draw_rect(Rect2(at,Vector2(4,71)),warn)
	var hub:=at+Vector2(43,36)
	var arm:=Vector2.RIGHT.rotated(w.freight.rover.roll_angle())*21.
	draw_arc(hub,25.,PI,TAU,24,Color(SUB,.9),1.6,true)
	for side in [-1.,1.]:
		draw_line(hub+Vector2(22*side,0),hub+Vector2(30*side,0),TEXT,2.,true)
		draw_circle(hub+arm*side,3.4,warn)
	draw_line(hub-arm,hub+arm,warn,3.,true)
	draw_circle(hub,4.,PAPER)
	clipped(at+Vector2(83,29),road_warning,22,216,warn,strong)
	clipped(at+Vector2(83,54),_road_advice,18,216,TEXT)

func _parts_list()->void:
	if w.pilot.checklist.is_empty() or w.freight.riding or w.work.tool!="":return
	if _goals.is_empty() or _tracked!=w.pilot.checklist:return
	var extra:=_goals.size()-_shown.size()
	var panel:=Rect2(49,194 if w.daylight.hint!="" else 159,372,60+32*mini(7,_goals.size()))
	draw_rect(panel,Color("07121ae6") if contrast else Color("07121abe"))
	var p:=panel.position+Vector2(15,29)
	clipped(p,w.works.target_name(_tracked),21,340,PAPER,strong)
	for k in _shown:
		p.y+=32
		var need:int=_goals[k]
		var have:int=mini(need,_available.get(k,0))
		clipped(p,w.item(k),19,218,TEXT)
		copy(p+Vector2(341,0),"%d / %d"%[have,need],19,ok if have==need else warn,SMALL,1.)
	if extra:clipped(p+Vector2(0,32),"+ %d more    /    Field desk"%extra,18,340,TEXT)

func _meter(p:Vector2,text:String,note:String,level:float,ink:Color)->void:
	copy(p,text,18,TEXT,SMALL,0.,true)
	copy(p+Vector2(260,0),note,20,ink,SMALL,1.,true)
	var bar:=Rect2(p+Vector2(0,18),Vector2(260,5))
	draw_rect(bar,Color("566973"))
	bar.size.x*=clampf(level,0.,1.)
	draw_rect(bar,ink)

func _title(p:Vector2,tag:String,label:String,limit:float,ink:=COPPER)->void:
	line(p-Vector2(16,10),p+Vector2(-16,48),ink,4.)
	copy(p,tag.to_upper(),17,ink,SMALL,0.,true)
	clipped(p+Vector2(0,36),label,28,limit,PAPER,strong)

func _marker(pos:Vector3,label:String,tint:Color,number:int,selected:=false)->void:
	var camera:Camera3D=w.camera
	var rect:=Rect2(78,221,span.x-156,span.y-498)
	var offset:Vector3=pos-camera.global_position
	var dist:=offset.length()
	if dist<1.:return
	var pt:Vector2
	var tip:Vector2
	if camera.is_position_behind(pos):
		var sign_x:=1 if camera.global_basis.x.dot(offset)>0 else -1
		pt=center+Vector2(sign_x*span.x*.5,0)
	else:
		pt=camera.unproject_position(pos)/units
	var outside:=not rect.has_point(pt)
	if outside:
		tip=(pt-center).normalized()
		pt=pt.clamp(rect.position,rect.end)
	var metric:="%.2f km"%(dist*.001) if dist>1000 else "%d m"%roundi(dist)
	if absf(offset.y)>8:metric+="  %+.0f m"%offset.y
	var s:=label+"   "+metric if selected or number==0 else metric
	var wid:=measure(s,18,SMALL)+22
	var box:=Rect2(clampf(pt.x-wid*.5,30.,span.x-wid-30.),pt.y+23,wid,30)
	var origin:=pt
	# A pin takes precedence over cargo and scanner echoes. Reserve the
	# whole label and symbol so points on the same bearing stay distinct.
	var found:=false
	for row in [0,1,-1,2,-2,3,-3,4,-4]:
		pt.y=origin.y+row*84.
		if pt.y<rect.position.y or pt.y>rect.end.y:continue
		box.position.y=pt.y+23.
		var zone:=box.expand(pt-Vector2(20,20)).expand(pt+Vector2(20,20)).grow(4)
		var crowded:=false
		for used in _used_markers:
			if used.intersects(zone):
				crowded=true
				break
		if crowded:continue
		_used_markers.append(zone)
		found=true
		break
	if not found:return
	if outside:chevron(pt+tip*27,tip,7.,tint,3.)
	elif pt!=origin:
		line(origin,pt,Color(tint,.5),1.5)
		draw_circle(origin,3.,tint)
	var r:=17 if selected else 14
	draw_circle(pt,r+3,INK)
	for i in 4:
		line(pt+Vector2.UP.rotated(i*PI/2)*r,pt+Vector2.RIGHT.rotated(i*PI/2)*r,tint,2.)
	draw_circle(pt,3,tint)
	draw_rect(box,SHADE)
	copy(box.get_center(),s,18,tint,SMALL,.5)

func _markers()->void:
	_used_markers.clear()
	# Keep the cut progress ring and projection cursor clear of labels.
	_used_markers.append(Rect2(center-Vector2(42,42),Vector2(84,84)))
	if not w.pilot.pin.is_empty():
		var pin:Dictionary=w.pilot.pin
		var delta:Vector3=pin.pos-w.actor.position
		if w.actor.comfortable and delta.length()>12.:
			# Preserve the heading while keeping labels off crew and fittings.
			var bearing:=fposmod(rad_to_deg(atan2(delta.x,-delta.z)),360.)
			var dir:=Vector2.UP.rotated(deg_to_rad(wrapf(bearing-_az,-180.,180.)))
			var p:=Vector2(center.x-134.,107.)
			draw_rect(Rect2(p-Vector2(28.,22.),Vector2(324.,38.)),SHADE)
			chevron(p-Vector2(0,3)+dir*4.,dir,8.,warn,2.5)
			clipped(p+Vector2(20.,3.),pin.name,18,194,PAPER,strong)
			copy(p+Vector2(279.,3.),"%03d°"%posmod(roundi(bearing),360),18,warn,SMALL,1.)
		else:_marker(pin.pos,pin.name,warn,0,true)
	if w.pulse>0.:
		for i in w.returns.size():
			var p:Dictionary=w.returns[i]
			# Mineral identifiers are strings. A pinned case or airlock has
			# a numeric ID and can share the visor with a survey pulse.
			if p.amount==0 or is_same(p.id,w.pilot.pin.get("id")) or p.id==w._held:continue
			_marker(p.pos+Vector3.UP*.55,p.name,ok,i)
		if flashes and w.pulse>13.9:
			var t:=15.-float(w.pulse)
			draw_arc(center,25+t*400,0,TAU,100,Color(ok,clampf((1.-t)*.6,0.,.6)),2.,true)
	var pinned:Variant=w.pilot.pin.get("id")
	if _cargo_refresh<=0. or _case_count!=w.caches.size() or not is_same(_case_pin,pinned):
		_cargo_labels=cargo_groups()
		_cargo_refresh=.25
		_case_count=w.caches.size()
		_case_pin=pinned
	for group in _cargo_labels:
		var label:="Recovery" if group.rescue else "Cargo"
		if group.count>1:label+=" ×%d"%group.count
		_marker(group.pos+Vector3.UP*.6,label,ok if group.rescue else PAPER,0,true)

func cargo_groups()->Array:
	# A row of dropped stacks used to fill the visor with identical labels.
	# Keep the actual cases separate in the world, inventory and map.
	var nearby:=[]
	for cache in w.caches.values():
		if is_same(cache.id,w.pilot.pin.get("id")):continue
		var dist:float=cache.pos.distance_squared_to(w.actor.position)
		if dist<=250.*250. or cache.rescue:
			nearby.append({"pos":cache.pos,"rescue":cache.rescue,"dist":dist,"count":1})
	nearby.sort_custom(func(a,b):return a.dist<b.dist if a.rescue==b.rescue else a.rescue)
	var groups:=[]
	var ordinary:=0
	for candidate in nearby:
		var merged:=false
		for group in groups:
			if candidate.rescue==group.rescue and candidate.pos.distance_squared_to(group.pos)<=4.5*4.5:
				group.count+=1
				merged=true
				break
		if merged:continue
		if not candidate.rescue:
			if ordinary==3:continue
			ordinary+=1
		groups.append(candidate)
	return groups

func route_target()->Dictionary:
	if not w.freight.riding or w.pilot.pin.is_empty():return {}
	var pin:Dictionary=w.pilot.pin
	# Always measure from the vehicle. The chase camera can move many
	# metres while the rover stays parked at the same set of coordinates.
	var pos:Vector3=w.freight.rover.global_position if w.freight.driving else w.actor.position
	var reading:Dictionary=w.freight.trail_reading()
	var point:Vector3=reading.get("aim",pin.pos)
	var delta:Vector3=point-pos
	var bearing:=fposmod(rad_to_deg(atan2(delta.x,-delta.z)),360.)
	return {"pos":point,"name":pin.name,"range":reading.get("remaining",delta.length()),"bearing":bearing,"trace":reading}

func _trace_marks(guide:Dictionary)->void:
	var camera:Camera3D=w.camera
	var dir:float=w.pilot.pin.trace
	var route=w.freight.trace
	var clip:=Rect2(56,202,span.x-112,span.y-490)
	var silhouette:=Rect2()
	if w.freight.chase:
		var pose:Transform3D=w.freight.rover.global_transform
		silhouette.position=camera.unproject_position(pose.origin)/units
		for x in [-1.8,1.8]:
			for z in [-2.85,2.85]:
				for y in [.1,2.9]:
					silhouette=silhouette.expand(camera.unproject_position(pose*Vector3(x,y,z))/units)
		silhouette=silhouette.grow(12.)
	var last:=Vector2.INF
	for distance in [8.,14.,22.,32.,45.,60.]:
		var at:float=guide.s+distance*dir
		if at<0. or at>route.length:break
		var point:Vector3=route.sample(at)+Vector3.UP*.32
		if camera.is_position_behind(point):continue
		var px:Vector2=camera.unproject_position(point)/units
		if not clip.has_point(px) or silhouette.has_point(px) or px.distance_to(last)<15.:continue
		if duration>0. and absf(px.x-center.x)<span.x*.5-450. and px.y<330.:continue
		last=px
		var radius:float=clampf(11.-distance*.14,3.,10.)
		var ahead:Vector3=route.sample(at+4.*dir)+Vector3.UP*.32
		var arrow:=camera.unproject_position(ahead)/units-px
		var facing:=Vector2.UP.rotated(clampf(atan2(arrow.x,maxf(.25,-arrow.y)),-1.1,1.1))
		chevron(px,facing,radius,INK,6.)
		chevron(px,facing,radius,ok,3.)

func _ride_pin()->void:
	var target:=route_target()
	if target.is_empty():return
	var metres:float=target.range
	var metric:="%.2f km"%(metres*.001) if metres>=1000. else "%d m"%roundi(metres)
	var bearing:="%03d°"%posmod(roundi(target.bearing),360)
	var line2:=bearing+"    /    "+metric
	var guide:Dictionary=target.trace
	var guided:=not guide.is_empty()
	var tint:=warn
	if guided:
		if guide.rejoin:line2="Rejoin   /   %.0f m"%guide.drift
		else:
			tint=ok
			line2="Arrived" if guide.arrived else "Trail   /   "+metric
	var panel:=Rect2(center.x-195.,89.,390.,70.)
	draw_rect(panel,SHADE)
	var diff:=wrapf(target.bearing-_az,-180.,180.)
	var dir:=Vector2.UP.rotated(deg_to_rad(diff))
	var indicator:=panel.position+Vector2(35.,35.)
	draw_circle(indicator,21.,INK)
	if metres>5. and not guide.get("arrived",false):chevron(indicator+dir*7,dir,11.,tint,3.)
	else:draw_circle(indicator,7.,ok)
	clipped(panel.position+Vector2(70,20),target.name,20,305,PAPER,strong)
	copy(panel.position+Vector2(70,49),line2,18,tint,SMALL)
	if guided and not guide.rejoin:
		if not guide.arrived:_trace_marks(guide)
		return
	var camera:Camera3D=w.camera
	if metres<5. or camera.is_position_behind(target.pos):return
	var pt:Vector2=camera.unproject_position(target.pos)/units
	if not Rect2(56,202,span.x-112,span.y-490).has_point(pt):return
	if duration>0. and absf(pt.x-center.x)<span.x*.5-450. and pt.y<330.:return
	draw_circle(pt,15,INK)
	for i in 4:
		line(pt+Vector2.UP.rotated(i*PI/2)*12,pt+Vector2.RIGHT.rotated(i*PI/2)*12,warn,2.)
	draw_circle(pt,3,warn)

func _compass()->void:
	var f:Vector3=-w.camera.global_basis.z
	_az=fposmod(rad_to_deg(atan2(f.x,-f.z)),360.)
	var cx:=center.x
	var y:=45.
	for i in range(-6,7):
		var deg:=floori(_az/10.)*10+i*10
		var x:=cx+(deg-_az)*3.4
		line(Vector2(x,y),Vector2(x,y+6),SUB,1.5)
		if deg%90==0:copy(Vector2(x,y-15),["N","E","S","W"][posmod(deg/90,4)],17,PAPER,SMALL,.5,true)
	var face:="%03d°"%posmod(roundi(_az),360)
	draw_rect(Rect2(cx-42,y-9,84,31),INK)
	copy(Vector2(cx,y+7),face,20,PAPER,SMALL,.5)
	chevron(Vector2(cx,y+24),Vector2.DOWN,5.,warn,2.)

func _terminals()->void:
	# Screen-space leaders stay legible in the translucent model, even at
	# oblique angles where an intake and outlet overlap in projection.
	var camera:Camera3D=w.camera
	var visible_area:=Rect2(38,139,span.x-76,span.y-412)
	var used:Array[Rect2]=[]
	for port in w.work.terminals:
		if camera.is_position_behind(port.pos):continue
		var pin:=camera.unproject_position(port.pos)/units
		if not visible_area.grow(90.).has_point(pin):continue
		var power:bool=port.kind=="power"
		var tint:=Color("ffe090") if power else Color("ffad6c") if port.out else Color("8ce4ff")
		var label:="POWER" if power else "OUT" if port.out else "IN"
		if port.kind=="pipe":label="PIPE  "+label
		var dim:=Vector2(42.+measure(label,22,SMALL),39.)
		var side:=1. if pin.x>=center.x else -1.
		var pos:=pin+Vector2(33 if side>0 else -33-dim.x,-66 if port.out else 29)
		var box:=Rect2(pos.clamp(visible_area.position,visible_area.end-dim),dim)
		for other in used:
			if other.grow(5.).intersects(box):box.position.y=other.end.y+7.
		if box.end.y>visible_area.end.y:continue
		used.append(box)
		var tip:=pin.clamp(box.position,box.end)
		line(pin,tip,INK,5.)
		line(pin,tip,tint,2.)
		draw_circle(pin,9.,INK)
		draw_circle(pin,5.,tint)
		draw_rect(box,Color("07121af4"))
		draw_rect(box,tint,false,1.5)
		copy(box.get_center(),label,22,tint,SMALL,.5,true)

func _prompt(label:String,detail:String,ink:Color,y:float)->void:
	var top:=y<center.y
	var gutter:=472. if top else 343.
	var width:=minf(span.x-2.*gutter,maxf(380,maxf(measure(label,24,strong),measure(detail,19))+56))
	var lines:=PackedStringArray()
	if detail!="":
		if measure(detail,19)<=width-44.:lines.append(detail)
		else:
			var key:=str(roundi(width))+"|"+detail
			if not _text_lines.has(key):
				if _text_lines.size()>64:_text_lines.clear()
				_text_lines[key]=wrap_text(detail,19,width-44.)
			lines=_text_lines[key]
	var extra:=maxi(0,mini(lines.size(),3)-1)*24
	var box:=Rect2(center.x-width*.5,y if top else y-extra,width,85+extra if detail!="" else 54)
	draw_rect(box,Color("07121af4") if contrast else DARK)
	line(box.position,box.position+Vector2(0,box.size.y),ink,4.)
	clipped(box.position+Vector2(22,26),label,24,width-40,ink,strong)
	for i in mini(lines.size(),3):
		var row:=lines[i] if i<2 or lines.size()<=3 else " ".join(lines.slice(2))
		clipped(box.position+Vector2(22,60+24*i),row,19,width-44,TEXT)

func _trailer_image()->void:
	# The cab's screen sits below the horizon and can be cropped as pitch
	# or FOV changes. Reuse its existing texture while the rear feed is live.
	var image:Texture2D=w.freight.console.rear_image()
	if not image:return
	var width:=minf(480.,span.x*.27)
	var pos:=Vector2(center.x-width*.5,178. if not w.pilot.pin.is_empty() else 90.)
	if duration>0.:pos.y+=108.
	var box:=Rect2(pos,Vector2(width,width*.5))
	draw_rect(box.grow(5.),DARK)
	draw_rect(box.grow(2.),ok,false,2.)
	draw_set_transform((pos+Vector2(width,0))*units,0.,Vector2(-units,units))
	draw_texture_rect(image,Rect2(Vector2.ZERO,box.size),false)
	draw_set_transform(Vector2.ZERO,0.,Vector2.ONE*units)

func _draw()->void:
	if not w or not w.live or w.book.visible or w.map.visible:return
	layout(Vector2(1450,920))
	if w.descent>0.:
		draw_rect(Rect2(0,0,span.x,74),INK)
		draw_rect(Rect2(0,span.y-115,span.x,115),INK)
		copy(Vector2(54,38),"NADIR     /     DESCENT TELEMETRY      +      "+w.sector().to_upper(),21,TEXT,SMALL)
		copy(Vector2(54,span.y-57),"ONE-WAY LANDING    /    "+("%04d m"%maxi(0,roundi(w.pod.position.y-w.geo.spawn.y))),25,PAPER,SMALL)
		copy(Vector2(span.x-54,span.y-57),w.controls.hint("use")+"    Skip descent",22,SUB,null,1.)
		return
	if w.port.in_flight():
		w.port.draw(self)
		return
	if minimal or w.wheel.visible:return
	fade(Rect2(0,0,span.x,235),Color(INK,.54),CLEAR,true)
	fade(Rect2(0,span.y-260,span.x,260),CLEAR,Color(INK,.83),true)
	var pos:Vector3=w.actor.position
	var p:=Vector2(65,62)
	_title(p,"SOUTH POLE     /     %02d"%(w.district+1),w.sector(),410,ok)
	_parts_list()
	var sun:=rad_to_deg(asin(w.lighting.direction.y))
	copy(p+Vector2(0,74),"E %+.0f    N %+.0f    SUN %.1f°"%[pos.x,-pos.z,sun],17,TEXT,SMALL,0.,true)
	if w.daylight.hint!="":
		copy(p+Vector2(0,106),w.daylight.hint,18,warn,SMALL,0.,true)
	_compass()
	if guidance>0:
		var anchor:=Vector2(span.x-431,62)
		_title(anchor,"SANDBOX" if w.sandbox else "ERA   %02d    /    %s"%[mini(9,w.career.era+1),order],w.career.objective(w),384,warn)
		if guidance==2:paragraph(anchor+Vector2(0,78),w.career.advice(w),19,385,TEXT,null,1.25,0.,true)
	p=Vector2(51,span.y-151)
	if w.freight.riding:
		var info:Dictionary=w.freight.instruments()
		_meter(p,info.name,"%d km/h"%roundi(info.speed*3.6),absf(info.speed)/info.get("limit",16.),PAPER)
		if w.freight.driving:
			_inclinometer(p+Vector2(-10,-146))
			var kw:float=w.freight.indicated_kw
			var flow:="REGEN" if kw<-.1 else "DRAW"
			copy(p-Vector2(0,46),flow,18,ok if kw<-.1 else TEXT,SMALL,0.,true)
			copy(p+Vector2(260,-46),"%.1f kW"%absf(kw),20,ok if kw<-.1 else PAPER,SMALL,1.,true)
			_meter(p+Vector2(0,53),"TRACTION","%.1f%%"%(info.charge*100.),info.charge,ok if info.charge>.15 else warn)
		else:
			_meter(p+Vector2(0,53),"EVA   /   O₂","%d%%"%roundi(w.pilot.reserve/24.),w.pilot.reserve/2400.,ok if w.pilot.reserve>720 else warn)
	elif w.actor.comfortable:
		_meter(p,"ROOM","BREATHABLE",1.,ok)
		_meter(p+Vector2(0,53),"SUIT RACK","CHARGING" if w.pilot.reserve<2399. else "READY",w.pilot.reserve/2400.,PAPER)
	else:
		var time:int=w.return_walk.reserve_seconds(w)
		_meter(p,"EVA   /   O₂",w.return_walk.duration(time),w.pilot.reserve/2400.,ok if w.pilot.reserve>720 and not w.return_walk.urgent else warn)
		_meter(p+Vector2(0,53),"PACK CELL","%d%%"%roundi(w.pilot.charge*100.),w.pilot.charge,PAPER)
		if w.thrust or w.pilot.propellant>0.:
			_meter(p-Vector2(0,55),"FLIGHT","%.0f s"%w.pilot.propellant,w.pilot.propellant/180.,warn)
		if (w.return_walk.safe and w.return_walk.distance>45.) or w.return_walk.urgent:
			var y:=-97 if w.thrust or w.pilot.propellant>0. else -44
			var note:String="LOCK WALK   ~"+w.return_walk.duration(w.return_walk.seconds) if w.return_walk.safe else "NO USABLE LOCK"
			copy(p+Vector2(0,y),note,18,warn if w.return_walk.urgent else TEXT,SMALL,0.,true)
	var load_note:="%.1f / %.0f kg"%[w.pilot.load_kg(),w.pilot.load_limit]
	if w.freight.driving:
		var kg:float=w.freight.rover.load_kg
		if w.freight.carrier:
			kg+=w.freight.carrier.payload
			_trailer_image()
		load_note=("LOAD" if w.freight.carrier else "DECK")+"   %.0f / %.0f kg"%[kg,w.freight.capacity()]
		if w.pilot.reserve<720.:load_note="EVA  ·  %d%% O₂"%roundi(w.pilot.reserve/24.)
	copy(p+Vector2(0,111),load_note,19,warn if w.freight.driving and w.pilot.reserve<720. else TEXT,SMALL,0.,true)
	if w.freight.riding:
		_ride_pin()
		if w.freight.driving:_boulder_marker()
	elif w.work.tool=="":
		_markers()
		draw_circle(center,4.,INK)
		draw_circle(center,2.3,PAPER)
	elif w.work.tool!="":
		_terminals()
		draw_arc(center,7,0,TAU,20,PAPER,2.)
	var actions:Array=w.shortcuts()
	for i in actions.size():
		var pt:=Vector2(span.x-55,span.y-54-(actions.size()-i-1)*44)
		var key:String=w.controls.hint(actions[i][0])
		var tw:=tag_width(key,17)
		copy(pt-Vector2(tw+12,0),actions[i][1],19,PAPER,null,1.,true)
		keycap(pt-Vector2(tw,0),key,17)
	if w.fast>0:
		_prompt("Advancing shift     ×%d"%w.fast,w.controls.hint("use")+"   Return to real time",warn,span.y-145)
	elif w.work.tool!="":
		_prompt(w.work.title,w.work.subtitle,warn if w.work.problem!="" else ok,span.y-186)
		var footer:String=w.work.footer()
		var px:=18 if measure(footer,18,SMALL)<span.x-670. else 16
		paragraph(Vector2(center.x,span.y-69),footer,px,span.x-670.,PAPER,SMALL,1.3,.5,true)
	elif w.actor.pipe_contact>0. and not w.actor.crouched and not w.freight.riding:
		_prompt(w.controls.hint("slow")+"   Duck under pipe","Hold Precision and walk forward",warn,span.y-170)
	elif w.prompt!="":
		_prompt(w.prompt,w.detail,PAPER,span.y-170)
	elif w.actor.crouched and not w.freight.riding:
		_prompt("Crouched","Move clear and release Precision to stand",PAPER,span.y-170)
	if duration>0:
		var compact_pin:bool=not w.pilot.pin.is_empty() and (w.freight.riding or w.actor.comfortable)
		_prompt(headline,sub,ok,172. if compact_pin else 119.)
	if radio_t>0 and subtitles:
		var px:=roundi(21*caption_scale)
		var height:=wrap_text(caption,px,808).size()*px*1.22+24.
		var dy:=span.y-248.-height
		draw_rect(Rect2(center.x-418,dy,836,height),DARK)
		paragraph(Vector2(center.x,dy+12.+px*.61),caption,px,808,PAPER,null,1.22,.5)
	if w.mining_t>0:
		draw_arc(center,25,-PI*.5,TAU*w.mining_t-PI*.5,48,ok,4.)
