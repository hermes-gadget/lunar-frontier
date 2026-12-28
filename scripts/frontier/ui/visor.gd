extends "res://scripts/frontier/ui/headset.gd"
const Sounding:=preload("res://scripts/frontier/geo/sounding.gd")
## All numbers here are sampled from the live pilot and settlement.
const SiteReadout:=preload("res://scripts/frontier/ui/site_readout.gd")
const RailBoard:=preload("res://scripts/frontier/ui/rail_board.gd")
const Scope:=preload("res://scripts/frontier/ui/relay_scope.gd")
var scope:=Scope.new()
const MissionPlate:=preload("res://scripts/frontier/ui/mission_plate.gd")
var order:=""
var receipt_left:=0.

func on_milestone(id:String)->void:
	if not id.begins_with("era_") or w.sandbox:return
	receipt_left=14. if w.career.era in MissionPlate.FLOW else 0.

func showing_receipt()->bool:
	return receipt_left>0. and guidance!=0 and not minimal and w.live and not w.port.in_flight() and not w.book.visible and not w.map.visible and not w.wheel.visible and not w.freight.riding and not w.work.mast and w.work.tool=="" and not w.fast

func dismiss_receipt()->bool:
	if not showing_receipt():return false
	receipt_left=0.
	return true

var headline:=""
var sub:=""
var duration:=0.
var _scan_notice:=false
var caption:=""
var radio_t:=0.
var guidance:=1
var subtitles:=true
var caption_scale:=1.
var flashes:=true
var minimal:=false
var _az:=0.
var _used_markers:Array[Rect2]=[]
var _windows:Array[Rect2]=[]
var _bubble_top:=0.
var _bubble_bottom:=0.
var _dock:=0.
var _cap_h:=0.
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

var _notice_queue:=[]
const URGENT:=["Cannot place","Too low","Blocked"]

func _urgent(label:String)->bool:
	if label in URGENT:return true
	return w!=null and w.work.problem!="" and label==headline

func notify(label:String,detail:String,hold:=4.,scan:=false)->void:
	# A routine notice never replaces a warning; it waits its turn.
	if duration>0. and _urgent(headline) and not _urgent(label):
		if _notice_queue.size()<3:_notice_queue.append([label,detail,hold,scan])
		return
	headline=label
	sub=detail
	duration=hold
	_scan_notice=scan

func read_survey()->void:
	# The atlas has just shown these returns. Never revive its shortcut
	# on close, or dismiss an unrelated warning that replaced the scan.
	if _scan_notice:duration=0.

func radio(text:String,seconds:=5.)->void:
	caption=text
	radio_t=seconds

func _process(dt:float)->void:
	if receipt_left>0. and showing_receipt():receipt_left=maxf(0.,receipt_left-dt)
	# Tool readouts retain the immediate verdict. Show any separate notice
	# after the radio finishes rather than counting down an invisible label.
	if not (w and radio_t>0. and subtitles and w.work.tool!=""):
		duration=maxf(0.,duration-dt)
	radio_t=maxf(0.,radio_t-dt)
	if duration<=0. and not _notice_queue.is_empty():
		var next:Array=_notice_queue.pop_front()
		notify(next[0],next[1],next[2],next[3])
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
	elif w.freight.stall_direction:
		_lane={}
		var tilt:=rad_to_deg(acos(clampf(car.basis.y.y,-1.,1.)))
		label="%d° tilt · %d/6 tyres"%[roundi(tilt),car.grounded_wheels]
		var reverse:bool=w.freight.stall_direction>0
		# Sticks steer. Only triggers and the rebindable movement keys drive.
		var binding:="south" if reverse else "north"
		if w.controls.pad:binding="slow" if reverse else "action"
		var key:String=w.controls.hint(binding)
		advice=key+("  Reverse straight" if reverse else "  Pull forward")
		if measure(advice,18)>216.:advice=key+("  Reverse" if reverse else "  Forward")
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
	_road_hold=0. if w.freight.stall_direction else .55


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


func _axles(hub:Vector2)->void:
	# From above, nose up. A roll pointer alone looks level on a steep
	# climb. Filled tyres touch the ground, hollow ones hang free.
	line(hub-Vector2(0,13),hub+Vector2(0,18),SUB,2.)
	chevron(hub-Vector2(0,20),Vector2.UP,7.,PAPER,2.5)
	for axle in 3:
		var mid:=hub+Vector2.DOWN*(axle*18.-16.)
		line(mid-Vector2(12,0),mid+Vector2(12,0),SUB,2.)
		for side in 2:
			var on:bool=w.freight.rover.wheel_grounded[axle*2+side]
			var tyre:=Rect2(mid+Vector2(34.*side-22.,-6.),Vector2(10,12))
			if on:draw_rect(tyre,ok)
			else:draw_rect(tyre,warn,false,2.)


func _inclinometer(at:Vector2)->void:
	if road_warning=="":return
	if not _lane.is_empty():_clearance(at-Vector2(0.,72.))
	draw_rect(Rect2(at,Vector2(307,71)),Color("07121aef"))
	draw_rect(Rect2(at,Vector2(4,71)),warn)
	var hub:=at+Vector2(43,36)
	if w.freight.stall_direction:_axles(hub)
	else:_roll(hub)
	clipped(at+Vector2(83,29),road_warning,22,216,warn,strong)
	clipped(at+Vector2(83,54),_road_advice,18,216,TEXT)


func _roll(hub:Vector2)->void:
	var arm:=Vector2.RIGHT.rotated(w.freight.rover.roll_angle())*21.
	draw_arc(hub,25.,PI,TAU,24,Color(SUB,.9),1.6,true)
	for side in [-1.,1.]:
		draw_line(hub+Vector2(22*side,0),hub+Vector2(30*side,0),TEXT,2.,true)
		draw_circle(hub+arm*side,3.4,warn)
	draw_line(hub-arm,hub+arm,warn,3.,true)
	draw_circle(hub,4.,PAPER)

func _parts_list()->void:
	if w.pilot.checklist.is_empty() or w.freight.riding or w.work.tool!="":return
	if _goals.is_empty() or _tracked!=w.pilot.checklist:return
	var extra:=_goals.size()-_shown.size()
	var panel:=Rect2(35,163,365,56+44*_shown.size()+(31 if extra else 0))
	_windows.append(panel)
	_plaque(panel,GLASS,10.)
	var p:=panel.position+Vector2(13,25)
	_mark("pinned",p+Vector2(16,0),25.,warn)
	clipped(p+Vector2(40,0),w.works.target_name(_tracked),21,292,CERAMIC,strong)
	line(p+Vector2(4,20),p+Vector2(335,20),EDGE,1.)
	for k in _shown:
		p.y+=44
		var need:int=_goals[k]
		var have:int=mini(need,_available.get(k,0))
		var tint:=ok if have==need else warn
		Swatches.draw(self,k,Rect2(p+Vector2(-1,-18),Vector2(36,36)))
		var number:="%d/%d"%[have,need]
		var available:=289.-measure(number,18,SMALL)
		clipped(p+Vector2(45,-3),w.item(k),19,available,CERAMIC)
		copy(p+Vector2(338,-3),number,18,tint,SMALL,1.)
		draw_rect(Rect2(p.x+45,p.y+13,293.,3.),SLATE)
		draw_rect(Rect2(p.x+45,p.y+13,293.*have/maxi(1,need),3.),tint)
	if extra:clipped(p+Vector2(45,37),"+ %d more    /    Orders"%extra,18,284,MUTED)

func _marker(pos:Vector3,label:String,tint:Color,number:int,selected:=false,contact:Dictionary={})->void:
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
	var metric:=Sounding.distance(dist)
	if absf(offset.y)>8:metric+="  %+.0f m"%offset.y
	var s:=label+"   "+metric if selected or number==0 else metric
	var strata:=""
	var echo:Dictionary={}
	var wid:=measure(s,24,SMALL)+26.
	if not contact.is_empty():
		var to_ore:Vector3=contact.pos-w.actor.position
		echo=w.readings.get(contact.id,{})
		s="%03d°   %s"%[Sounding.bearing(to_ore),Sounding.distance(to_ore.length())]
		var kind:String=Sounding.NAMES.get(contact.kind,"Find")
		if contact.kind in ["seam","sample"]:
			var method:String=w.book.Seam.method(w,contact.item,true)
			if method!="":s+="   ·   "+method
		strata=w.item(contact.item)+"  ·  "+kind
		if contact.has("turn"):strata+="  ·  "+contact["turn"]
		if echo.get("depth",0.)>=.5:strata+="  ↓%.0f m"%echo.depth
		wid=maxf(measure(strata,27,strong),measure(s,24,SMALL)+36.)+74.
	var box:=Rect2(clampf(pt.x-wid*.5,30.,span.x-wid-30.),pt.y+23,wid,74 if strata else 44)
	var origin:=pt
	# A pin takes precedence over cargo and scanner echoes. Reserve the
	# whole label and symbol so points on the same bearing stay distinct.
	var found:=false
	for row in [0,1,-1,2,-2,3,-3,4,-4]:
		pt.y=origin.y+row*(110. if strata else 84.)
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
	if strata:copy(pt,str(number+1),17,tint,strong,.5)
	else:draw_circle(pt,3,tint)
	_plaque(box,GLASS,6.,false)
	if strata:
		Swatches.draw(self,contact.item,Rect2(box.position+Vector2(5,10),Vector2(54,54)))
		copy(box.position+Vector2(66,12),strata,27,tint,strong)
		copy(box.position+Vector2(66,44),s,24,CERAMIC,SMALL)
		for bar in 3:
			var height:=7.+bar*5.
			draw_rect(Rect2(box.end-Vector2(32.-bar*8.,9.+height),Vector2(5.,height)),tint if bar<echo.get("confidence",0) else LIP.darkened(.55))
	else:copy(box.get_center(),s,24,tint,SMALL,.5)

func _markers()->void:
	_used_markers.clear()
	_used_markers.append_array(_windows)
	# Keep the cut progress ring and projection cursor clear of labels.
	_used_markers.append(Rect2(center.x-.2*span.x,center.y-.18*span.y,.4*span.x,.36*span.y))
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
			clipped(p+Vector2(20.,3.),pin.name,24,220,PAPER,strong)
			copy(p+Vector2(300.,3.),"%03d°"%posmod(roundi(bearing),360),24,warn,SMALL,1.)
		else:_marker(pin.pos,pin.name,warn,0,true)
	if not w.home_site.is_empty() and w.work.tool=="":
		_marker(w.home_site.pos,"Hearth site",warn,0,true)
	if w.pulse>0. or not w.focus.is_empty():
		# One focused contact, with its turn; the rest stay in the survey list.
		var f:Dictionary=w.focus
		if not f.is_empty() and f.get("amount",1)!=0 and f.pos.distance_to(w.actor.position)>=6. and not is_same(f.id,w.pilot.pin.get("id")) and f.id!=w._held:
			var fd:Vector3=f.pos-w.actor.position
			var fdeg:=fposmod(rad_to_deg(atan2(fd.x,-fd.z)),360.)
			var foff:=wrapf(fdeg-_az,-180.,180.)
			var c:Dictionary=f.duplicate()
			c["turn"]=("Turn left %d°" if foff<0. else "Turn right %d°")%absi(roundi(foff))
			if absf(foff)<=12.:c["turn"]="Straight ahead"
			_marker(f.pos+Vector3.UP*.55,f.name,ok,0,false,c)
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
	_plaque(panel)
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
	_heading(_az)

func _terminals()->void:
	# Screen-space leaders stay legible in the translucent model, even at
	# oblique angles where an intake and outlet overlap in projection.
	var camera:Camera3D=w.camera
	var visible_area:=Rect2(38,185,span.x-76,minf(span.y-458.,_bubble_top-202.))
	var used:Array[Rect2]=[]
	for port in w.work.terminals:
		if camera.is_position_behind(port.pos):continue
		var pin:=camera.unproject_position(port.pos)/units
		if not visible_area.grow(90.).has_point(pin):continue
		var power:bool=port.kind=="power"
		var tint:=Color("ffe090") if power else Color("ffad6c") if port.out else Color("8ce4ff")
		var label:="POWER" if power else "OUT" if port.out else "IN"
		if port.kind=="pipe":label="PIPE  "+label
		if port.get("suggested",false):
			label="NEXT  "+label
			tint=ok
		if w.work.tool=="link" and port.has("id"):
			label+="   "+w.work.port_label(port.id)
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

func _prompt(label:String,detail:String,ink:Color,y:float,corner:=false)->void:
	var top:=y<center.y
	var compact:bool=span.x<1920.
	var gutter:=minf(472. if top else 423.,span.x*.22)
	var lead:=""
	var icon:=""
	var section:=""
	if not top and w.work.tool=="":
		var button:String=w.controls.hint("use")
		if label.begins_with(button+"   "):
			lead=button
			label=label.substr(button.length()).strip_edges()
		if w._target in w.works.sites:
			icon=w.works.sites[w._target].kind
			section="design"
		elif w._target in w.caches:
			icon="inventory"
		elif w._resource.get("kind")=="clast":
			icon="tools"
		elif w._resource.has("item"):
			icon=w._resource.item
			section="item"
	elif not top and w.work.tool=="place":
		icon=w.work.kind
		section="design"
	elif not top and w.work.tool=="link":
		icon=w.work.kind
	if compact and _cap_h>0. and not corner and not top:
		if lead!="":label=lead+"   "+label
		lead=""
		icon=""
	var keywidth:=maxf(54.,measure(lead,25,strong)+24.)+16. if lead!="" else 0.
	var symbol:=65. if icon!="" else 0.
	var strip:=symbol+keywidth+44.
	var maxw:float=span.x-2.*gutter
	var from_x:=34.
	if top:
		for window in _windows:
			if window.position.y<120. and window.position.x<100. and window.has_area():
				from_x=maxf(from_x,window.end.x+18.)
		maxw=minf(maxw,span.x-from_x-34.)
	if compact and _cap_h>0. and not corner and not top:maxw=span.x-34.-423.
	var width:=minf(maxw,maxf(360,maxf(measure(label,27,strong),measure(detail,24))+strip))
	var lines:=PackedStringArray()
	if detail!="":
		if measure(detail,24)<=width-strip:lines.append(detail)
		else:
			var key:=str(roundi(width-strip))+"|"+detail
			if not _text_lines.has(key):
				if _text_lines.size()>64:_text_lines.clear()
				_text_lines[key]=wrap_text(detail,24,width-strip)
			lines=_text_lines[key]
	var step:float=26.0 if compact else 29.0
	var gap:float=6.0 if compact else 14.0
	var extra:=maxi(0,mini(lines.size(),5)-1)*step
	if compact and _cap_h>0. and not corner and not top:
		var band:float=_dock-4.-(center.y+span.y*.18)
		if detail!="" and (92.0+extra)+gap+_cap_h>band and 68.0+gap+_cap_h<=band:
			detail=""
			lines=PackedStringArray()
			extra=0
		if (92.0 if detail!="" else 68.0)+extra+gap+_cap_h>band:return
	var boxh:float=((92.0 if compact else 98.0)+extra) if detail!="" else 68
	if not top and not corner:
		y=minf(y,_dock-4.-gap-_cap_h-boxh)
		y=maxf(y,center.y+span.y*.18)
	var box:=Rect2(center.x-width*.5,y,width,boxh)
	if not top and not corner and box.position.x<423. and box.end.y>span.y-187.:
		box.position.x=minf(423.,span.x-34.-width)
	# Urgent notices take the upper-right corner instead of the aim.
	if top:box.position.x=maxf(from_x,box.position.x)
	if corner:
		box.position=Vector2(span.x-34.-width,30.)
		if box.position.x<center.x+320.:box.position.y=102.
	_windows.append(box)
	if not top:_bubble_top=minf(_bubble_top,box.position.y)
	if not top and not corner:_bubble_bottom=maxf(_bubble_bottom,box.end.y)
	_plaque(box,Color("10191ff5"))
	var p:=box.position+Vector2(22,27)
	if lead!="":
		var keybox:=Rect2(p.x-7,box.get_center().y-23,keywidth-16.,46)
		_plaque(keybox,CERAMIC,6.,false)
		copy(keybox.get_center(),lead,25,ENAMEL,strong,.5)
		p.x+=keywidth
	if icon!="":
		var tile:=Rect2(p.x-4,box.get_center().y-27,54,54)
		if section=="design":Prints.draw(self,icon,tile)
		elif section=="item":Swatches.draw(self,icon,tile)
		else:_mark(icon,tile.get_center(),38.,ink)
		p.x+=symbol
	if not lead and not icon:
		draw_rect(Rect2(box.position.x+6,box.position.y+10,4,box.size.y-26),ink)
		draw_rect(Rect2(box.position.x+6,box.end.y-12,4,4),ink)
	var title_size:=27
	while title_size>20 and measure(label,title_size,strong)>width-strip:title_size-=1
	clipped(p,label,title_size,width-strip,ink,strong)
	for i in mini(lines.size(),5):
		clipped(p+Vector2(0,38+step*i),lines[i],24,width-strip,TEXT)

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

func _approach()->void:
	# The landing strip is a radar altimeter and a four-valve witness.
	# Both readings follow the same braking curve as the capsule.
	var altitude:float=w.Arrival.height(w.descent)
	var rate:float=w.Arrival.velocity(w.descent)
	var contact:bool=w.descent<=w.Arrival.HOLD
	var accent:=ok if contact else warn
	var edge:=maxf(48.,center.x-892.)
	var far:=span.x-edge
	draw_rect(Rect2(0,0,span.x,76),INK)
	_mark("polar",Vector2(edge+18,38),43.,warn)
	copy(Vector2(edge+55,38),"NADIR",29,PAPER,strong)
	draw_rect(Rect2(edge+172,23,2,30),LIP)
	copy(Vector2(edge+203,38),w.sector(),28,TEXT)
	var action:="Skip descent"
	var key:String=w.controls.hint("use")
	var key_width:=maxf(44.,measure(key,24,strong)+22.)
	var pad:=far-measure(action,24)-17.-key_width
	draw_rect(Rect2(pad,18,key_width,40),CERAMIC)
	copy(Vector2(pad+key_width*.5,38),key,24,INK,strong,.5)
	copy(Vector2(far,38),action,24,CERAMIC,null,1.)
	var y:=span.y-55.
	draw_rect(Rect2(0,y-55,span.x,110),INK)
	var status:="Surface contact" if contact else ("Final approach" if altitude<25. else "Powered descent")
	for i in 4:
		var at:=Vector2(edge+10+24*(i%2),y-12+24*(i/2))
		draw_circle(at,9.,accent,false,2.4,true)
		var jet:Node3D=w.arrival.outlets[w.Arrival.BELLS[i]].field
		if jet.visible:draw_circle(at,5.,accent,true,-1.,true)
	copy(Vector2(edge+70,y-19),"ONE-WAY LANDER",20,MUTED,SMALL)
	copy(Vector2(edge+69,y+13),status,31,accent,strong)
	var left:=edge+411.
	var right:=far-459.
	var ratio:=1.-clampf(rate/w.Arrival.velocity(w.TOUCHDOWN),0.,1.)
	var cursor:=lerpf(left,right,ratio)
	draw_rect(Rect2(left,y+3,right-left,2),SLATE)
	draw_rect(Rect2(left,y+3,cursor-left,2),accent)
	for i in 41:
		var x:=lerpf(left,right,i/40.)
		var high:=15. if i%5==0 else 5.
		draw_rect(Rect2(x-1,y-high-3,2,high),accent if x<=cursor else LIP)
	draw_colored_polygon(PackedVector2Array([Vector2(cursor,y+7),Vector2(cursor-9,y+20),Vector2(cursor+9,y+20)]),accent)
	for i in 2:
		var x:=far-235.+i*235.
		var unit:="m/s" if i else "m"
		var value:="%.1f"%rate if i else ("%.1f"%altitude if altitude>=1. else "%.2f"%altitude)
		copy(Vector2(x,y-21),"DESCENT" if i else "HEIGHT",20,MUTED,SMALL,1.)
		copy(Vector2(x,y+14),unit,24,CERAMIC,null,1.)
		copy(Vector2(x-measure(unit,24)-10,y+14),value,36,PAPER,SMALL,1.)

func _draw()->void:
	if not w or not w.live or w.book.visible or w.map.visible:return
	# Protect the secondary type on sub-630-line windows. The player's
	# scale and our ordinary narrow-window fit still apply independently.
	var screen_height:=size.y*get_viewport().get_final_transform().y.length()
	layout(Vector2(1152,648),clampf(720./maxf(1.,screen_height),1.,1.333))
	if w.descent>0.:
		_approach()
		return
	if w.port.in_flight():
		w.port.draw(self)
		return
	if minimal or w.wheel.visible:return
	_windows.clear()
	var seated:bool=w.freight.train!=0
	var on_foot:bool=not w.freight.riding and not w.work.mast
	if seated:
		_windows.append(RailBoard.draw(self))
	else:
		var survey:=scope.read(w) if w.work.mast else {}
		# Goal upper left, thin compass across the top; coordinates, the key
		# directory and the parts list live in Orders/checklist, not here.
		if showing_receipt():_windows.append(MissionPlate.receipt(self,w.career.era))
		elif w.welcome_delay<=0.:_windows.append(_programme(w.career.name_for(),guidance))
		_compass()
		var instruments:=Scope.face(self,survey) if survey.get("remote",false) else _vitals()
		_windows.append(instruments)
		if w.freight.driving:
			_inclinometer(instruments.position-Vector2(0,80))
			if w.freight.carrier:_trailer_image()
			_ride_pin()
			_boulder_marker()
	var bar:=_quickbar()
	if bar.has_area():_windows.append(bar)
	var dock:=bar.position.y-12. if bar.has_area() else span.y-34.
	_bubble_top=dock
	_bubble_bottom=0.
	_dock=dock
	_cap_h=0.
	var cpad:float=8.0 if span.x<1920. else 24.0
	var cgap:float=6.0 if span.x<1920. else 14.0
	if radio_t>0 and subtitles:
		var cpx:=roundi(21*caption_scale)
		_cap_h=wrap_text(caption,cpx,(minf(808.,span.x-34.-423.-28.) if span.x<1920. else minf(808.,span.x*.56))).size()*cpx*1.22+cpad
	if w.fast>0:
		var mode:="Grid watch" if w.daylight.supervision.enabled else "Shift"
		if w._service_shift:mode="Pad %03d"%w._service_watch.pad
		_prompt("%s   ×%d   ·   "%[mode,w.fast]+w.daylight.time_text(w._advance),w.controls.hint("use")+"   Return to real time",warn,dock-90)
	elif not w.work.tool.is_empty() and w.work.tool!="drive":
		var projection:=SiteReadout.draw(self,dock)
		_windows.append(projection)
		_bubble_top=projection.position.y
	elif w.work.tool!="":
		var footer:String=w.work.footer()
		var px:=18 if measure(footer,18,SMALL)<span.x-870. else 16
		var rows:=wrap_text(footer,px,span.x-870.,SMALL)
		var height:=rows.size()*px*1.3+16.
		var width:=minf(span.x-846.,measure(footer,px,SMALL)+38.)
		var box:=Rect2(center.x-width*.5,dock-height,width,height)
		_plaque(box,GLASS,6.,false)
		paragraph(Vector2(center.x,box.position.y+8+px*.65),footer,px,span.x-870.,CERAMIC,SMALL,1.3,.5)
		_prompt(w.work.title,w.work.subtitle,warn if w.work.problem!="" else ok,box.position.y-93.)
	elif w.actor.line_blocked>0. and on_foot:
		var line:="Cable" if w.actor.overhead_cable else "Pipe"
		_prompt(line+" too low","Back up or sidestep to a higher span",warn,dock-90)
	elif w.actor.pipe_contact>0. and not w.actor.crouched and on_foot:
		var line:="cable" if w.actor.overhead_cable else "pipe"
		_prompt(w.controls.hint("slow")+"   Duck under "+line,"Hold Precision and walk forward",warn,dock-90)
	elif w.prompt!="" and not seated:
		# The one contextual action sits just under the aim, not in the dock.
		_prompt(w.prompt,w.detail,PAPER,center.y+215.)
	elif w.actor.tucked and on_foot:
		_prompt("Knees tucked","Move clear before standing",PAPER,dock-90)
	elif w.actor.crouched and on_foot:
		_prompt("Crouched","Move clear and release Precision to stand",PAPER,dock-90)
	var repeated:bool=w.work.tool!="" and ((headline=="Cannot place" and w.work.problem==sub) or headline=="First breath")
	if headline=="Installed" and w.work.installed and w.work.tool=="place":repeated=true
	var field_caption:bool=_cap_h>0. and w.work.tool!=""
	if duration>0 and not repeated and not field_caption:
		var compact_pin:bool=not w.work.remote and not w.pilot.pin.is_empty() and (w.freight.riding or w.actor.comfortable)
		_prompt(headline,sub,warn if w.work.problem!="" else ok,172. if compact_pin or seated else 102.,w.work.problem!="" or headline in ["Cannot place","Too low","Blocked"])
	if radio_t>0 and subtitles:
		var px:=roundi(21*caption_scale)
		var cwide:float=minf(808.,span.x-34.-423.-28.) if span.x<1920. else minf(808.,span.x*.56)
		var width:=cwide
		var height:=wrap_text(caption,px,width).size()*px*1.22+cpad
		var dy:=dock-4.-height
		if field_caption:
			# The live quote and Confirm hint occupy the bottom of the visor.
			# Keep the radio above the crosshair without masking either of them.
			dy=maxf(92.,minf(center.y-64.,_bubble_top-cgap)-height)
		elif _bubble_bottom>0. and _bubble_bottom+cgap+height<=dock-4.:dy=_bubble_bottom+cgap
		var cbox_x:float=423. if span.x<1920. else center.x-width*.5-14.
		var subtitles_box:=Rect2(cbox_x,dy,width+28.,height)
		_windows.append(subtitles_box)
		_plaque(subtitles_box,DARK)
		paragraph(Vector2(subtitles_box.position.x+14.+width*.5,dy+cpad*.5+px*.61),caption,px,width,PAPER,null,1.22,.5)
	if not w.freight.riding:
		if w.work.tool=="":
			if not w.work.remote:_markers()
			draw_circle(center,4.5,INK)
			draw_circle(center,2.3,PAPER)
		else:
			_terminals()
			draw_arc(center,7,0,TAU,20,INK,4.)
			draw_arc(center,7,0,TAU,20,PAPER,2.)
	if w.mining_t>0:
		draw_arc(center,25,-PI*.5,TAU*w.mining_t-PI*.5,48,ok,4.)
