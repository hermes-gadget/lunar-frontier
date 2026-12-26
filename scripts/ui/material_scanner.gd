extends "res://scripts/ui/navigator.gd"
## Handheld prospecting receiver. A fix uses the same seam coordinates as
## mining. It never marks a site visited and never grants its survey reward.
const Catalog:=preload("res://scripts/sim/catalog.gd")
const KEYS:=["ore","ice","basalt","silica","ilmenite"]
const LABELS:=["Quarry feed","Water ice","Basalt","Silica sand","Ilmenite"]
const USES:=["Frames and metals","Water, air and fuel","Fibre and insulation","Glass and electronics","Titanium and alloys"]
const TONES:=[Color("ffb370"),Color("86deff"),Color("c7ced9"),Color("f1d39e"),Color("cfb2ff")]
const HOLD:=.25
const PERSIST:=16.
const SAMPLES:=96
const STEP:=TAU/5.
const INNER:=120.
const OUTER:=343.
var game:Node
var resource_id:=""
var echo:=0.
var delay:=0.
var span_time:=1.
var outline:=PackedVector3Array()
var hits:Array[Dictionary]=[]
var channels:Array[String]=[]
var compare:=false
var age:=0.
var _site:=""
var _previous:=""
var _pin_after:=false
var _release:=false
var _steered:=false
var _mouse_start:=Vector2.ZERO
var _sticks:=[Vector2.ZERO,Vector2.ZERO]


func setup(world:Node) -> void:
	game=world
	attach(game.inputs,game.audio)
	process_mode=Node.PROCESS_MODE_PAUSABLE
	hide()


func restore(key:Variant,recorded:Variant=[]) -> void:
	channels.clear()
	compare=false
	if recorded is Array:
		for k in recorded:
			if k is String and k in KEYS and k not in channels:channels.append(k)
	resource_id=key if key is String and key in KEYS else ""
	_site=""
	outline.clear()
	hits.clear()
	delay=0.
	echo=0.
	_pin_after=false
	if resource_id!="":
		_locate()
		if resource_id not in channels:channels.push_front(resource_id)
		if game.chart.waypoint!="":follow(resource_id,game.chart.waypoint)


## A player can choose the second or third strike on the map. Keep the
## deposit outline tied to that marker even as the nearest deposit changes.
func follow(key:String,site:String) -> void:
	if key not in channels:return
	var match_point:=Vector3.INF
	for p:Vector3 in Catalog.deposits(game.field,key):
		if Catalog.outcrop_name(game.field,key,p)==site:
			match_point=p
			break
	if not match_point.is_finite():return
	resource_id=key
	_locate()
	for i in hits.size():
		if hits[i].point==match_point:
			hits.push_front(hits.pop_at(i))
			break
	_site=site
	game.visor.dismiss_notice(&"mineral")
	delay=0.
	echo=0.
	age=5.
	_pin_after=false
	for contact in hits:contact.pinged=true


func open(held:=false) -> void:
	game.show_panel(self)
	interface_scale=game.visor.interface_scale
	clear_page(maxi(0,KEYS.find(resource_id)))
	_release=held
	_steered=false
	_sticks=[Vector2.ZERO,Vector2.ZERO]
	_mouse_start=get_viewport().get_mouse_position()
	show()
	effect("submit")


func move_focus(d:Vector2i) -> void:
	choose(posmod(selected+(d.y if d.y else d.x),KEYS.size()))
	_steered=true


func change_tab(by:int) -> void:
	move_focus(Vector2i(0,by))


func back() -> void:
	_release=false
	game.close_panel()
	effect("back")


func aim_spoke(v:Vector2) -> void:
	if v.length()<.4:return
	choose(posmod(roundi(atan2(v.x,-v.y)/STEP),KEYS.size()))
	_steered=true


func intercept(event:InputEvent) -> bool:
	if inputs.released(event,"survey"):
		if _release and _steered:accept()
		_release=false
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		var code:Key=event.physical_keycode if event.physical_keycode else event.keycode
		if code>=KEY_1 and code<=KEY_5:
			choose(code-KEY_1)
			accept()
			return true
	if event is InputEventMouseMotion:
		if not _steered and _mouse_start.distance_to(event.position)<8.:return true
		var v:Vector2=event.position/units-center
		if v.length()>=INNER*.8:aim_spoke(v)
		else:_steered=false
		return true
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var p:Vector2=event.position/units
		var box:=hit(p)
		if box.get("id","")=="pin":secondary()
		elif p.distance_to(center)<INNER:back()
		elif p.distance_to(center)<=OUTER+32.:
			aim_spoke(p-center)
			accept()
		else:back()
		return true
	if event is InputEventJoypadMotion:
		match event.axis:
			JOY_AXIS_LEFT_X:_sticks[0].x=event.axis_value
			JOY_AXIS_LEFT_Y:_sticks[0].y=event.axis_value
			JOY_AXIS_RIGHT_X:_sticks[1].x=event.axis_value
			JOY_AXIS_RIGHT_Y:_sticks[1].y=event.axis_value
			_:return true
		aim_spoke(_sticks[0] if _sticks[0].length_squared()>_sticks[1].length_squared() else _sticks[1])
		return true
	if inputs.pressed(event,"survey") and not _release:
		accept()
		return true
	return false


func secondary() -> void:
	activate(true)


func accept(_id:="",_p:=Vector2.ZERO) -> void:
	activate(false)


func activate(pin:bool) -> void:
	_release=false
	resource_id=KEYS[selected]
	game.close_panel()
	sound_out(pin)


func origin() -> Vector3:
	return game.pilot.rover.position if game.pilot.driving else game.actor.position


func position_of_seam() -> Vector3:
	return hits[0].point if not hits.is_empty() else origin()


func label() -> String:
	return LABELS[KEYS.find(resource_id)] if resource_id!="" else LABELS[0]


func tone() -> Color:
	return TONES[maxi(0,KEYS.find(resource_id))]


func range_m() -> float:
	return (position_of_seam()-origin()).slide(Vector3.UP).length()


func bearing() -> int:
	var delta:=position_of_seam()-origin()
	return posmod(roundi(rad_to_deg(atan2(delta.x,-delta.z))),360)


func _locate() -> void:
	hits.clear()
	outline.clear()
	for point in Catalog.deposits(game.field,resource_id):
		var distance:float=(point-origin()).slide(Vector3.UP).length()
		hits.append({"point":point,"range":distance,"pinged":false,"due":0.})
	hits.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return a.range<b.range)
	var last:=0.
	for hit_data in hits:
		last=maxf(.32+hit_data.range/1630.,last+.21)
		hit_data.due=last
	_site=Catalog.outcrop_name(game.field,resource_id,position_of_seam())


func sound_out(pin:bool,play:=true) -> void:
	# A tap is also the local utility scanner. Only a deliberate material
	# choice should offer a new map layer over the player's current work.
	game.visor.dismiss_notice(&"mineral")
	game.visor.dismiss_notice(&"visor_mode")
	compare=play and not pin
	if resource_id=="":resource_id=KEYS[0]
	_locate()
	_previous=game.chart.waypoint
	_pin_after=pin
	span_time=hits[0].due
	delay=span_time
	echo=0.
	age=0.
	if play:
		game.hands.event(&"survey")
		game.visor.pulse=1.2
		inputs.rumble(.17,.06,.13)
		game.audio.one("scan","Interface",-2.,1.12)


func tick(dt:float) -> void:
	if hits.is_empty() or (delay<=0. and echo<=0.):return
	echo=maxf(0.,echo-dt)
	age+=dt
	delay=maxf(0.,span_time-age)
	for i in hits.size():
		var result:=hits[i]
		if result.pinged or age<result.due:continue
		result.pinged=true
		game.audio.one("scan","Interface",-5.-i*4.,1.23-i*.17)
		inputs.rumble(.14,.25-i*.08,.12)
		if i!=0:continue
		echo=PERSIST
		channels.erase(resource_id)
		channels.push_front(resource_id)
		var d:=range_m()
		if _pin_after and game.chart.waypoint==_previous:
			game.chart.set_marker(_site,position_of_seam(),0,false)
		_pin_after=false
		var required:int=Catalog.Book.RULES[resource_id][1]
		var detail:="Nearest of %d    /    %+.0f m elevation"%[hits.size(),position_of_seam().y-origin().y]
		if d<=Catalog.SEAM_RADIUS:detail="Inside deposit    /    %.0f m to edge"%(Catalog.SEAM_RADIUS-d)
		if not game.creative and game.yard.phase<required:detail+="    /    Mining tier %d"%required
		game.visor.notify(label()+"   /   "+_site,detail,4.8,&"mineral")


func tracking() -> bool:
	return not hits.is_empty() and delay<=0. and (echo>0. or game.chart.waypoint==_site)


func perimeter() -> PackedVector3Array:
	if outline.is_empty():
		var at:=position_of_seam()
		for i in SAMPLES:
			var xz:=Vector2(at.x,at.z)+Vector2.UP.rotated(TAU*i/SAMPLES)*Catalog.SEAM_RADIUS
			outline.append(game.field.ground(xz)+Vector3.UP*.17)
	return outline


func _stone(p:Vector2,index:int) -> void:
	var colour:Color=TONES[index]
	var n:int=[6,6,4,5,7][index]
	var hull:=PackedVector2Array()
	for j in n:
		var dir:=Vector2.UP.rotated(TAU*j/n+.18*index)
		hull.append(p+dir*Vector2(22.,23.)*(.84 if (index!=1 and j%2) else 1.))
	var gem:=p+Vector2(4,-5)
	for j in n:
		var b:=hull[(j+1)%n]
		var shade:=colour.darkened(.09+.52*(float(j)/n))
		draw_colored_polygon(PackedVector2Array([gem,hull[j],b]),shade)
		line(hull[j],b,colour,1.6)
		if j%2==0:line(gem,b,Color(PAPER,.7),1.1)


func _draw() -> void:
	if not game:return
	layout(Vector2(1110.,934.))
	areas.clear()
	draw_rect(Rect2(Vector2.ZERO,span),Color(.004,.012,.021,.57))
	var accent:Color=TONES[selected]
	copy(center+Vector2.UP*417.,"MATERIAL SCANNER",23,PAPER,SMALL,.5,true)
	copy(center+Vector2.UP*381.,"Choose a deposit",31,PAPER,strong,.5,true)
	for i in KEYS.size():
		var colour:Color=TONES[i]
		var shape:=PackedVector2Array()
		var angle:=STEP*i
		for r:float in [INNER+7,OUTER]:
			for j in 35:
				var a:=angle+(STEP-.029)*(j/34.-.5)*(1. if r==OUTER else -1.)
				shape.append(center+Vector2.UP.rotated(a)*r)
		var active:=i==selected
		draw_colored_polygon(shape,Color("224259") if active else Color(.026,.065,.096,.94))
		shape.append(shape[0])
		draw_polyline(shape,colour if active else Color(BORDER,.6),3. if active else 1.6,true)
		if active:
			draw_arc(center,OUTER+3,angle-PI*.5-STEP*.42,angle-PI*.5+STEP*.42,48,colour,7.,true)
		var p:=center+Vector2.UP.rotated(angle)*235.
		_stone(p-Vector2.DOWN*28.,i)
		copy(p+Vector2.DOWN*18.,LABELS[i],26,PAPER,strong,.5)
		var num:="0%d"%(i+1)
		if resource_id==KEYS[i]:num="TUNED"
		copy(p+Vector2.DOWN*49.,num,18,colour,SMALL,.5)
	draw_circle(center,INNER,Color("08141d"),true,-1.,true)
	draw_arc(center,INNER,0,TAU,108,accent,2.,true)
	var arrow:=Vector2.UP.rotated(selected*STEP)
	chevron(center+arrow*(INNER-8.),arrow,10.,accent,3.)
	copy(center+Vector2.UP*46.,"SOURCE FOR",17,SUB,SMALL,.5)
	var lines:=wrap_text(USES[selected],22,170.)
	for i in lines.size():
		copy(center+Vector2.DOWN*(i*25.+2.-(lines.size()-1)*12.5),lines[i],22,PAPER,strong,.5)
	copy(center+Vector2.DOWN*57.,"Release" if _release and _steered else ("A   Pulse" if inputs.pad else "Enter   Pulse"),19,accent,SMALL,.5)
	var foot:=center+Vector2.DOWN*402.
	var help:="Aim and release "+inputs.hint("survey")+" to pulse" if _release else "Tap "+inputs.hint("survey")+" to repeat a pulse"
	copy(foot-Vector2(178,0),help,23,PAPER,strong,.5,true)
	var pin:=Rect2(foot+Vector2(13,-28),Vector2(254,56))
	area(pin,"pin")
	draw_rect(pin,NAVY)
	draw_rect(pin,accent,false,1.5)
	copy(pin.get_center(),"X    Pin nearest",22,PAPER,strong,.5)
	copy(foot+Vector2(355,0),"B   Back" if inputs.pad else "Esc   Back",22,PAPER,strong,.5,true)
