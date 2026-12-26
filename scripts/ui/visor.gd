class_name SurveyVisor
extends "res://scripts/ui/drawing.gd"
const InputDeck := preload("res://scripts/input/bindings.gd")

var controls: InputDeck
var field: Node3D
var guidance := {}
var offer := ""
var show_steps:=false
var active_key := "use"
var status := ""
var hint := ""
var order := "FIRST LIGHT"
var location := "SHEARWATER 07"
var nav := true
var exposure := 0.
var pulse := 0.
var messages: Array[Dictionary] = []
var keep_clear: Array[Rect2]=[]
var show_meters := true
var compact := false
var contrast := false
var subsystem := ""
var subtitle := ""
var speaker := ""
var captions := true
var caption_scale := 1.
var guidance_enabled := true
var pulses := true
var color_ok := OKAY
var color_warn := COPPER
var aft:=TextureRect.new()


func setup(world: Node3D, input: InputDeck) -> void:
	field = world
	controls = input
	name = "Visor"
	aft.name="AftCamera"
	aft.hide()
	add_child(aft)


func notify(title: String, note := "", duration := 4.8) -> void:
	if not messages.is_empty() and messages[-1].title==title:
		messages[-1].t = duration
		messages[-1].note = note
		return
	messages.append({"title":title,"note":note,"t":duration})
	if messages.size()>2: messages.pop_front()


func refresh(dt: float) -> void:
	pulse = maxf(0.,pulse-dt)
	exposure += dt
	for m in messages:
		m.t -= dt
	if not messages.is_empty() and messages[0].t<=0: messages.pop_front()
	queue_redraw()


func _draw() -> void:
	if not field: return
	layout()
	keep_clear.clear()
	if field.scope_view>.66:
		aft.hide()
		_scope()
	elif not compact:
		if guidance_enabled: _draw_mission()
		if _inset():
			_show_inset()
		elif nav:
			_navigation()
			_draw_markers()
		_readouts()
		_draw_messages()
	else:aft.hide()
	if field.scope_view<=.66:_center()
	if captions and not subtitle.is_empty():
		var size_px := roundi(25*caption_scale)
		var leading := ceilf(1.34*size_px)
		var width := minf(970.,span.x*.71)
		var wrap_lines := wrap_text(subtitle,size_px,width-66.,strong)
		var pos := Vector2(center.x,span.y-165.-leading*wrap_lines.size())
		var panel := Rect2(pos.x-width*.5,pos.y-24,width,56+leading*wrap_lines.size())
		keep_clear.append(panel)
		draw_rect(panel,DARK)
		copy(pos,speaker,19,color_ok,SMALL,.5)
		for phrase in wrap_lines:
			pos.y += leading
			copy(pos,phrase,size_px,PAPER,strong,.5)
	if exposure<.75:
		draw_rect(Rect2(Vector2.ZERO,span),Color(.005,.009,.015,1.-smoothstep(.0,.75,exposure)))


func _inset() -> bool:
	if field.instruments.rear_active:
		# A normal 16:9 view can read the in-cab display directly. Expose
		# the shared texture if the display is cropped, or on a manual hold.
		var fov_limit:=clampf(94.-(span.x/span.y-1.)*38.,62.,89.)
		if controls.held("back") or field.camera.fov<fov_limit or absf(field.pilot.yaw)>.19 or field.pilot.pitch>-.09:
			return true
	aft.hide()
	return false


func _show_inset() -> void:
	var w:=minf(482.,span.x*.25)
	var size_px:=Vector2(w,w*.5)
	var box:=Rect2(Vector2(center.x-w*.5,margin*.48),size_px)
	draw_rect(box.grow(6.),DARK)
	draw_rect(box.grow(2.),color_ok,false,2.)
	aft.position=(box.position*units).round()
	aft.size=(size_px*units).round()
	aft.show()


func _scope() -> void:
	var site=field.camp.rigs[field.camp.cabin]
	var label:="G01    /    RANGE"
	var right:="%03d  m     %+.1f°"%[roundi(site.sight_distance),rad_to_deg(site.sight_angle)]
	var left:=Vector2(margin+18.,margin+18.)
	var side:=Vector2(span.x-left.x,left.y)
	draw_rect(Rect2(left-Vector2(18,27),Vector2(269,54)),DARK)
	draw_rect(Rect2(side-Vector2(260,27),Vector2(278,54)),DARK)
	copy(left,label,22,color_warn,SMALL)
	copy(side,right,22,PAPER,SMALL,1.)
	var r:=Vector2(span.y*.28,span.y*.38)
	for x:float in [-1.,1.]:
		for y:float in [-1.,1.]:
			var corner:=center+r*Vector2(x,y)
			for d:Vector2 in [Vector2(x,0.),Vector2(0.,y)]:
				line(corner+d,corner-d*32.,Color(INK,.64),5.)
				line(corner,corner-d*31.,PAPER,2.)
		for i in range(-8,9):
			var a:=center+Vector2(x*(r.x+30.),float(i)*r.y/10.)
			line(a,a+Vector2(x*(23. if i%4==0 else 9.),0),Color(INK,.75),4.)
			line(a,a+Vector2(x*(23. if i%4==0 else 9.),0),color_warn if i==0 else PAPER,2.)
	var note:=controls.hint("action")+"    Release focus"
	copy(Vector2(center.x,span.y-margin-10.),note,21,PAPER,strong,.5,true)


func _draw_mission() -> void:
	if guidance.is_empty(): return
	var left := Vector2(margin,margin+13.)
	var w := minf(span.x*.347,536.)
	var title: String = guidance.title
	var title_size := 33 if measure(title,33,strong)<w else 28
	var lines := wrap_text(guidance.note,22,w-18.)
	var h := 87.+lines.size()*29.
	keep_clear.append(Rect2(left-Vector2(24,24),Vector2(w+50.,h+30.)))
	if contrast: draw_rect(Rect2(left-Vector2(24,24),Vector2(w+50.,h+30.)),DARK)
	elif field.camp.cabin or field.pilot.driving:
		draw_rect(Rect2(left-Vector2(27,22),Vector2(w+36.,h+8.)),Color(.004,.012,.019,.74))
	else:
		veil(Rect2(0,0,w*1.40+margin,margin+h*1.94),Vector2.ZERO,.79)
	line(left+Vector2(-16,-10),left+Vector2(-16,12),color_warn,5.)
	copy(left,order,22,color_warn,SMALL,0.,true)
	copy(left+Vector2(0,41),title,title_size,PAPER,strong,0.,true)
	for i in lines.size():
		copy(left+Vector2(0,82+29*i),lines[i],22,TEXT,null,0.,true)


func _navigation() -> void:
	var cam: Camera3D = field.camera
	var dir := -cam.global_basis.z
	var yaw := rad_to_deg(atan2(dir.x,-dir.z))
	var tape := Vector2(center.x,margin+13.)
	var radius := minf(205.,span.x*.129)
	if field.camp.cabin:
		veil(Rect2(tape-Vector2(radius+22.,35.),Vector2(radius+22.,70.)),Vector2(1.,.5),.72)
		veil(Rect2(tape-Vector2(0.,35.),Vector2(radius+22.,70.)),Vector2(0.,.5),.72)
	var heads := ["N","NE","E","SE","S","SW","W","NW"]
	for tick in range(roundi(yaw/5.)-9,roundi(yaw/5.)+10):
		var bearing := tick*5
		var side := float(bearing-yaw)*radius/40.
		if absf(side)>radius: continue
		var p := tape+Vector2(side,0)
		var fade_alpha := 1.-smoothstep(.62,1.,absf(side)/radius)
		var color := Color(PAPER,fade_alpha*.80)
		if bearing%45==0: copy(p,heads[posmod(roundi(bearing/45.),8)],20,color,DISPLAY,.5,true)
		else:
			var ht := 7 if bearing%15==0 else 3
			line(p+Vector2.UP*ht,p+Vector2.DOWN*ht,Color(INK,fade_alpha*.8),4.)
			line(p+Vector2.UP*ht,p+Vector2.DOWN*ht,color,2.)
	chevron(tape+Vector2.DOWN*26,Vector2.UP,5.,color_warn,3.)
	if not status.is_empty(): copy(tape+Vector2.DOWN*59,status,18,PAPER,SMALL,.5,true)


func _draw_markers() -> void:
	var from: Vector3 = field.actor.position
	if field.chart.guided:
		_rover_guide()
		return
	if field.overlay.scan>0. and not field.relics.nearby.is_empty():
		var signal_at:Vector3=field.relics.target()
		if signal_at.is_finite() and from.distance_to(signal_at)>2.:
			marker(signal_at,field.relics.label(field.relics.nearby)+"    "+distance_text(signal_at.distance_to(from)),color_ok,true)
			return
	if field.chart.waypoint!="":
		var guide:Vector3=field.chart.point+Vector3.UP*1.7
		if field.chart.road_rock and guide.distance_to(from)<38.:
			guide=field.chart.road_rock.summit+Vector3.UP*.18
		var distance:=guide.distance_to(from)
		if distance>2.:
			marker(guide,field.chart.waypoint+"    "+distance_text(distance),OKAY,true)
		if not guidance.has("at") or guide.distance_to(guidance.at)<12.: return
	if not guidance.has("at"): return
	var target: Vector3 = guidance.at
	var d := target.distance_to(from)
	if d<2.0: return
	marker(target,distance_text(d),color_warn,field.chart.waypoint=="")


static func course_prompt(chassis:Node3D,target:Vector3,speed:float) -> String:
	var nose:=Vector2(-chassis.basis.z.x,-chassis.basis.z.z).normalized()
	var heading:=Vector2(target.x-chassis.position.x,target.z-chassis.position.z).normalized()
	var facing:=nose.dot(heading)
	if speed<-.35:
		if facing<-.20:return "Backing along route"
		if facing>.20:return "Change to forward"
	elif facing<-.20:return "Turn around when clear"
	return ""


func _rover_guide() -> void:
	var trip=field.chart
	var destination:String=trip.waypoint
	var camera:Camera3D=field.camera
	var p:=Vector2(center.x,margin+69.)
	var w:=clampf(span.x*.275,294.,425.)
	var card:=Rect2(p-Vector2(w*.5,19),Vector2(w,70))
	draw_rect(card,Color(.005,.011,.016,.84))
	draw_rect(Rect2(card.position,Vector2(3.,card.size.y)),OKAY)
	var left:=Vector2(card.position.x+16.,p.y)
	var right:=Vector2(card.end.x-16.,p.y)
	var km:=distance_text(trip.remaining)
	clipped(left,destination,21,w-49.-measure(km,20,SMALL),PAPER,strong)
	copy(right,km,20,OKAY,SMALL,1.)
	var target:Vector3=trip.toward
	var ahead:Vector3=camera.to_local(target)
	var heading:=atan2(ahead.x,-ahead.z)
	var chassis:Node3D=field.pilot.rover
	var instruction:=course_prompt(chassis,target,chassis.forward_mps)
	var upcoming:String="Follow the markers"
	var bearing:=Vector2.UP.rotated(heading)
	var tint:=Color(OKAY,.91)
	if trip.offset>10.:
		upcoming="Rejoin track    /    "+distance_text(trip.offset)
		tint=color_warn
	elif not instruction.is_empty() and instruction!="Backing along route":
		upcoming=instruction
		tint=color_warn
	elif trip.guide.pace[trip.progress]+.25<chassis.speed_mps:
		var speed:float=trip.guide.pace[trip.progress]
		var action:="Brake"
		if trip.turn_distance>0. and trip.turn_distance<44. and instruction.is_empty():
			action="Right" if trip.turn>0. else "Left"
		upcoming="%s   /   %.1f m/s"%[action,speed]
		tint=color_warn
	elif not instruction.is_empty():upcoming=instruction
	elif trip.turn_distance>0.:
		upcoming=("Bend right" if trip.turn>0. else "Bend left")+"    /    "+distance_text(trip.turn_distance)
		tint=color_warn if trip.turn_distance<31. else PAPER
	elif trip.remaining<60.:upcoming="Approaching site"
	chevron(left+Vector2(7,30),bearing,8.,OKAY,3.5)
	clipped(left+Vector2(32,30),upcoming,19,w-68.,tint,SMALL)
	# The centre tape keeps its bearing over a crest. Project at most four
	# windscreen marks, stopping at the first patch of obscuring relief.
	var track:PackedVector3Array=trip.guide.path
	var showing:=0
	for i in range(trip.progress+3,mini(track.size()-1,trip.progress+28)):
		if i%5!=0:continue
		var at:=track[i]+Vector3.UP*.93
		if camera.is_position_behind(at):continue
		if field.field.covers_ray(camera.position,at,3.):break
		var mark:=camera.unproject_position(at)/units
		if not Rect2(65.,p.y+97.,span.x-130.,span.y-p.y-284.).has_point(mark):continue
		var heading_to:=Vector2.UP
		var tangent:=camera.unproject_position(track[i+1]+Vector3.UP*.93)/units-mark
		if tangent.length()>1.:heading_to=Vector2.UP.lerp(tangent.normalized(),.38).normalized()
		var r:=clampf(19.-camera.position.distance_to(at)*.14,7.,16.)
		var bend:bool=trip.turn_distance>0. and absf(trip.guide.metres[i]-trip.guide.metres[trip.progress]-trip.turn_distance)<7.8
		if bend:heading_to=Vector2.RIGHT*signf(trip.turn)
		chevron(mark,heading_to,r,Color(INK,.95),7.5)
		chevron(mark,heading_to,r,Color(color_warn if bend else OKAY,1.-.11*showing),3.9)
		showing+=1
		if showing>=4:break


func marker(at: Vector3, label: String, tint: Color, offscreen: bool) -> void:
	var cam: Camera3D = field.camera
	var local := cam.to_local(at)
	if field.camp.cabin and local.length_squared()>35.*35.:
		# Leave the cabin signs clear. Keep a discreet bearing on
		# the compass until we cross the outer sill again.
		var yaw:=atan2(local.x,-local.z)
		var x:=clampf(yaw/deg_to_rad(43.),-1.,1.)*minf(205.,span.x*.129)
		var mark:=Vector2(center.x+x,margin+36.)
		if absf(x)<10.:mark.y+=12.
		pip(mark,7.,Color(INK,.8),true)
		pip(mark,5.,Color(tint,.78))
		return
	var side := span*.5-Vector2(106,172)
	var point: Vector2
	if local.z>=-.1:
		if not offscreen: return
		point = center+Vector2(signf(local.x if local.x!=0 else 1.)*span.x, -local.y/maxf(.15,local.z)*center.y)
	else:
		point = cam.unproject_position(at)/units
	var delta := point-center
	var outside := absf(delta.x)>side.x or absf(delta.y)>side.y
	if not offscreen and outside: return
	if outside:
		delta /= maxf(absf(delta.x)/side.x,absf(delta.y)/side.y)
		point = center+delta
		chevron(point+delta.normalized()*21,delta.normalized(),8.,INK,6.)
		chevron(point+delta.normalized()*21,delta.normalized(),8.,tint,3.)
	if delta.length()<62. and not offer.is_empty(): return
	if point.y<margin+144. and point.x<span.x*.375 and not offscreen: return
	pip(point,13,Color(INK,.94),true)
	pip(point,10,tint)
	draw_circle(point,2.8,tint,true,-1.,true)
	copy(point+Vector2.DOWN*33,label,20,PAPER,strong,.5,true)


func _center() -> void:
	if not field.pilot.driving:
		draw_circle(center,3.8,Color(INK,.81),true,-1.,true)
		draw_circle(center,2.3,PAPER,true,-1.,true)
		if not offer.is_empty():
			for i in 4:
				var dir := Vector2.UP.rotated(i*PI*.5)
				line(center+dir*11.,center+dir*16.,PAPER,2.)
		if pulse>0. and pulses:
			var amount := 1.-pulse/1.2
			var radius:=42.+amount*span.y*.58
			var dial:Vector2=field.hands.reader_center()/units-center
			var clearance:=span.y*.153
			var start:=0.
			var gap:=0.
			if dial.is_finite() and absf(dial.length()-radius)<clearance:
				# Cut the expanding circle at the animated reader rim. A
				# fixed HUD cutout would drift when FOV or aspect changes.
				var d:=maxf(1.,dial.length())
				gap=acos(clampf((d*d+radius*radius-clearance*clearance)/(2.*radius*d),-1.,1.))
				start=dial.angle()
			draw_arc(center,radius,start+gap,start+TAU-gap,168,Color(color_ok,(1.-amount)*.53),2.,true)
	if field.camp.cabin and captions and not subtitle.is_empty():return
	if field.colleague:
		var person=field.colleague
		var duty:String=person.call_name+"    /    "+person.activity
		var text_width:=measure(duty,22,strong)+41.
		var badge:=Rect2(margin,span.y-margin-188.,text_width,48.)
		draw_rect(badge,SHADE)
		draw_rect(Rect2(badge.position,Vector2(4,48)),color_ok)
		copy(badge.position+Vector2(18,24),duty,22,PAPER,strong)
	if offer.is_empty():
		if show_steps:
			var steps:="Kestrel    /    Boarding steps on the other side"
			var width:=measure(steps,23,strong)+44.
			var place:=Rect2(center.x-width*.5,center.y+107.,width,57.)
			draw_rect(place,SHADE)
			draw_rect(Rect2(place.position,Vector2(4.,57.)),color_warn)
			copy(place.get_center(),steps,23,PAPER,strong,.5)
		return
	var cap := controls.hint(active_key)
	var text_size := 24
	var w := measure(offer,text_size,strong)+tag_width(cap)+51.
	var prompt_y:=span.y-214. if field.colleague else center.y+106.
	if field.scope_ready:
		prompt_y=span.y-165.
		var guide:="Hold "+controls.hint("action")+" for telescope"
		var extent:=measure(guide,22,strong)
		draw_rect(Rect2(center.x-extent*.5-17.,prompt_y+67.,extent+34.,48.),DARK)
		copy(Vector2(center.x,prompt_y+91.),guide,22,color_ok,strong,.5)
	var rect := Rect2(center.x-w*.5,prompt_y,w,64.)
	draw_rect(rect,SHADE)
	var mid := rect.position+Vector2(14.,32)
	var dx := keycap(mid,cap,20,INK,PAPER)
	copy(mid+Vector2(dx+14,0),offer,text_size,PAPER,strong)


func terrain_notice() -> String:
	var car=field.pilot.rover
	if field.pilot.needs_jacks:return controls.hint("use")+"   /   RIGHT ROVER"
	var roll:=absf(rad_to_deg(car.roll_angle()))
	if roll>=13.:return "LEAN %d°    /    SLOW"%roundi(roll)
	if car.bank_warning():
		return "BANK %d°    /    %d M"%[roundi(car.terrain_preview.bank_degrees),roundi(car.warning_range())]
	if car.warning_range()>=0.:
		return "SHARP CREST    /    %d M"%roundi(car.warning_range())
	return ""


func _attitude(at:Vector2,notice:String) -> void:
	var car=field.pilot.rover
	var width:=measure(notice,21,SMALL)+96.
	var panel:=Rect2(at-Vector2(7.,20.),Vector2(width,40.))
	draw_rect(panel,Color(.028,.018,.011,.92))
	draw_rect(Rect2(panel.position,Vector2(4.,panel.size.y)),color_warn)
	var pos:=at+Vector2(32.,0.)
	var axis:=Vector2.RIGHT.rotated(car.roll_angle())*22.
	line(pos-Vector2(26.,0.),pos+Vector2(26.,0.),Color(PAPER,.5),2.)
	line(pos-axis,pos+axis,color_warn,4.)
	line(pos,pos+axis.orthogonal()*.38,color_warn,3.)
	copy(at+Vector2(72.,0.),notice,21,PAPER,SMALL)


func _readouts() -> void:
	var origin := Vector2(margin,span.y-margin-13.)
	veil(Rect2(0.,span.y-297.,581.,297.),Vector2.DOWN,.83)
	veil(Rect2(span.x-741.,span.y-237.,741.,237.),Vector2.ONE,.75)
	var caution:=terrain_notice() if field.pilot.driving else ""
	if caution.is_empty():copy(origin-Vector2(0,77),location,22,PAPER,SMALL,0.,true)
	else:_attitude(origin-Vector2(0,77),caution)
	if show_meters:
		if field.pilot.driving:
			_gauge(origin-Vector2(0,39),"CELL",field.pilot.charge/field.pilot.BATTERY,color_ok)
			var speed: float = field.pilot.rover.forward_mps
			copy(origin,"%.1f M/S" % absf(speed),29,PAPER,DISPLAY,0.,true)
			var assisted: bool = field.pilot.rover.assist_active
			var transmission:String=field.instruments.gear_code
			if field.pilot.rover.low_range:transmission+="   /   LOW"
			copy(origin+Vector2(177,0),("BRAKE ASSIST" if assisted else transmission),
					19,color_warn if assisted else OKAY,SMALL,0.,true)
		else:
			_gauge(origin-Vector2(0,39),"O2",field.oxygen,color_ok)
			_gauge(origin,"PWR",field.energy,PAPER)
	var remote := Vector2(span.x-margin,span.y-margin-13.)
	if not subsystem.is_empty(): copy(remote-Vector2(0,84),subsystem,20,color_ok,SMALL,1.,true)
	if not hint.is_empty(): copy(remote-Vector2(0,43),hint,22,PAPER,strong,1.,true)
	var ctl := {"log":"Field desk","wheel":"Tools"} if field.arrival.visited else {"log":"Field desk"}
	if field.pilot.driving:
		ctl = {"camera":"View","use":field.pilot.seat_action}
		ctl["back"]="Rear view"
		var show_range:bool=not field.pilot.needs_jacks and (field.pilot.rover.speed_mps<.85 or field.pilot.rover.low_range)
		if show_range:ctl["run"]="High range" if field.pilot.rover.low_range else "Low range"
		if not field.pilot.chase:
			remote=Vector2(span.x-margin,span.y-25.)
			var length:=measure("View",21,strong)+measure(ctl.use,21,strong)+tag_width(controls.hint("camera"),18)+tag_width(controls.hint("use"),18)+81.
			length+=measure("Rear view",21,strong)+tag_width(controls.hint("back"),18)+39.
			if show_range:length+=measure(ctl.run,21,strong)+tag_width(controls.hint("run"),18)+39.
			draw_rect(Rect2(remote-Vector2(length,21.),Vector2(length+16.,42.)),SHADE)
	elif field.frames>0 or field.arrival.deployed():
		ctl["build"]="Build"
	for item: String in ctl:
		var label: String = ctl[item]
		copy(remote,label,21,PAPER,strong,1.,true)
		remote.x -= measure(label,21,strong)+12.
		var key := controls.hint(item)
		remote.x -= tag_width(key,18)
		keycap(remote,key,18)
		remote.x -= 27.


func _gauge(origin: Vector2, label: String, amount: float, tint: Color) -> void:
	var c := tint if amount>.22 else ERROR
	copy(origin,label,20,c,SMALL,0.,true)
	var p := origin+Vector2(63.,-4.)
	draw_rect(Rect2(p-Vector2(1,1),Vector2(165.,10.)),DARK)
	for i in 10:
		draw_rect(Rect2(p.x+i*16.4,p.y,14.,8.),Color(c,.24))
		var fill := clampf(amount*10-i,0.,1.)
		if fill>0.: draw_rect(Rect2(p.x+i*16.4,p.y,14.*fill,8.),c)
	copy(origin+Vector2(290,0),"%d%%" % ceili(clampf(amount,0,1)*100),19,c,SMALL,1.,true)


func _draw_messages() -> void:
	var p := Vector2(span.x-margin,margin+15.)
	for m in messages:
		var lines := wrap_text(m.note,21,420.) if m.note else PackedStringArray()
		var h := 54.+lines.size()*28.
		var rect := Rect2(p.x-464.,p.y-24.,464.,h)
		keep_clear.append(rect)
		draw_rect(rect,SHADE)
		line(rect.end-Vector2(0,h),rect.end,color_ok,4.)
		copy(p-Vector2(21,-1),m.title,23,PAPER,strong,1.)
		for i in lines.size():
			copy(p+Vector2(-21,37+i*28),lines[i],21,TEXT,null,1.)
		p.y += h+13.
