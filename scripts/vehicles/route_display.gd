extends SubViewport
## Kestrel's forward systems screen. The slope chart uses the same height
## texture as the field atlas. A read-only overlay projects nearby chassis
## obstructions and the next section of the selected advisory route.
const Chart:=preload("res://scripts/session/cartography.gd")
const Yard:=preload("res://scripts/sim/yard.gd")
const Vehicle:=preload("res://scripts/vehicles/kestrel.gd")
const Clearance:=preload("res://scripts/routes/clearance.gd")
const SLOPES:=preload("res://shaders/region_chart.gdshader")
const FONT:=preload("res://assets/identity/transit.ttf")
const FACE:=preload("res://assets/identity/meridian.ttf")
const WIDTH:=[416,512,640,768]
const HZ:=[6,8,12,15]
const ORIGIN:=Vector2(160.,197.)
const METRES_PER_PIXEL:=.47
const RANGE:=156.
const DARK:=Color("05141e")
const INK:=Color("03111b")
const RULE:=Color("315565")
const ICE:=Color("65f9ff")
const TYPE:=Color("e8f8f9")
const AMBER:=Color("ffae49")
var heading:=0
var grade:=0
var payload:=0
var energy:=0.
var contacts:=0
var bearings:=PackedByteArray([0,0,0,0,0,0])
var path:=PackedVector2Array()
var obstacle_count:=0
var refreshes:=0
var _chart:Chart
var _plot:Node2D
var _map:=ShaderMaterial.new()
var _clearance:=Clearance.new()
var _nearby:Array[Clearance.Box]=[]
var _checked_at:=Vector2.INF
var _revision:=-1
var _zoom:=0
var _delay:=0.
var _at:=Vector2.ZERO
var _nose:=Vector2.UP
var _right:=Vector2.RIGHT
var _lamp:=false
var _routed:=false
var _fix:=Vector2.INF
var _remaining:=0.
var _title:=""
var _cell_limit:=1.


func build(survey:Chart,quality:int) -> void:
	_chart=survey
	_clearance.setup(survey.game.yard.rocks)
	survey.game.yard.rocks.cuts_changed.connect(_rocks_changed)
	_map.shader=SLOPES
	_map.set_shader_parameter("elevation",survey.field.texture())
	_map.set_shader_parameter("extent",Vector2(320.,320.)*METRES_PER_PIXEL)
	_map.set_shader_parameter("metres_per_pixel",METRES_PER_PIXEL)
	_map.set_shader_parameter("interval",2.)
	_map.set_shader_parameter("overlay",1)
	_screen(quality)


func _screen(quality:int) -> void:
	name="SurfacePlot"
	disable_3d=true
	gui_disable_input=true
	render_target_update_mode=SubViewport.UPDATE_DISABLED
	size_2d_override=Vector2i(640,320)
	size_2d_override_stretch=true
	var ground:=ColorRect.new()
	ground.name="Relief"
	ground.size=Vector2(320.,320.)
	ground.material=_map
	add_child(ground)
	_plot=Node2D.new()
	_plot.name="Course"
	_plot.draw.connect(_paint)
	add_child(_plot)
	detail(quality)


func _rocks_changed() -> void:
	_checked_at=Vector2.INF


func detail(quality:int) -> void:
	_zoom=clampi(quality,0,3)
	var width:int=WIDTH[_zoom]
	size=Vector2i(width,width/2)
	_delay=0.


func in_cabin() -> bool:
	var pilot=_chart.game.pilot
	return pilot.driving and not pilot.chase and not _chart.game.fabricator.operating()


func _due(delta:float,enabled:bool) -> bool:
	if not enabled:
		render_target_update_mode=SubViewport.UPDATE_DISABLED
		_delay=0.
		return false
	_delay-=delta
	if _delay>1e-6:return false
	_delay=maxf(0.,_delay+1./HZ[_zoom])
	refreshes+=1
	return true


func sample(delta:float,enabled:bool) -> void:
	if not _due(delta,enabled):return
	read(_chart)
	if _checked_at.distance_squared_to(_at)>196. or _revision!=_chart.game.yard.revision:
		if _revision!=_chart.game.yard.revision or _clearance.cache_full():
			_revision=_chart.game.yard.revision
			_clearance.buildings(_chart.game.yard.obstacles())
		_checked_at=_at
		_nearby=_clearance.inspect(Rect2(_at-Vector2.ONE*RANGE,Vector2.ONE*RANGE*2.))
	_map.set_shader_parameter("center_xz",_at+_nose*((ORIGIN.y-160.)*METRES_PER_PIXEL))
	_map.set_shader_parameter("map_right",_right)
	_plot.queue_redraw()
	render_target_update_mode=SubViewport.UPDATE_ONCE


static func flat(point:Vector3) -> Vector2:
	return Vector2(point.x,point.z)


func project(point:Vector2) -> Vector2:
	var v:=point-_at
	return ORIGIN+Vector2(v.dot(_right),-v.dot(_nose))/METRES_PER_PIXEL


func read(survey:Chart) -> void:
	var pilot=survey.game.pilot
	var car:Vehicle=pilot.rover
	_at=flat(car.global_position)
	var direction:=flat(-car.global_basis.z)
	if direction.length_squared()>.01:_nose=direction.normalized()
	_right=Vector2(-_nose.y,_nose.x)
	heading=posmod(roundi(rad_to_deg(Vector2.UP.angle_to(_nose))),360)
	var ahead:=_at+_nose*4.
	var behind:=_at-_nose*4.
	grade=roundi(12.5*(survey.field.height(ahead.x,ahead.y)-survey.field.height(behind.x,behind.y)))
	payload=roundi(car.load_kg)
	energy=pilot.charge
	_cell_limit=pilot.BATTERY
	contacts=car.grounded_wheels
	for i in 6:
		bearings[i]=0 if not car.wheel_grounded[i] else (2 if car.wheel_slip[i]>.45 else 1)
	_lamp=pilot.headlamps
	_routed=survey.guided
	_title=survey.waypoint if survey.waypoint!=Chart.ROVER else ""
	_fix=Vector2.INF if _title.is_empty() else project(flat(survey.point))
	_remaining=survey.remaining if _routed else _at.distance_to(flat(survey.point))
	path.clear()
	if _routed:
		var points:=survey.guide.path
		for i in range(maxi(0,survey.progress-18),mini(points.size(),survey.progress+72)):
			path.append(project(flat(points[i])))


func _line(a:Vector2,b:Vector2,tint:Color,width:=2.) -> void:
	_plot.draw_line(a,b,tint,width,true)


func _text(at:Vector2,label:String,px:int,tint:=TYPE,align:=0.,font:Font=FONT) -> void:
	var w:=font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	_plot.draw_string(font,at-Vector2.RIGHT*w*align,label,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)


func _meter(y:float,label:String,amount:String,ratio:float,alert:bool) -> void:
	var tint:=AMBER if alert else ICE
	_text(Vector2(341.,y),label,28,tint)
	_text(Vector2(622.,y),amount,33,TYPE,1.)
	var bars:=0 if ratio<=0. else (14 if ratio>=1. else clampi(roundi(14.*ratio),1,13))
	for j in 14:
		var box:=Rect2(Vector2(342.+20.*j,y+11.),Vector2(16.,11.))
		_plot.draw_rect(box,tint if j<bars else RULE)


func _ground() -> void:
	obstacle_count=0
	for hull in _nearby:
		var p:=project(hull.center)
		var margin:=hull.half.length()/METRES_PER_PIXEL
		if p.x< -margin or p.x>320.+margin or p.y<55.-margin or p.y>320.+margin:continue
		obstacle_count+=1
		if hull.rock:
			_plot.draw_circle(p,clampf(margin*.67,2.8,18.),Color("cf945c"))
		else:
			var x:=project(hull.center+hull.right*hull.half.x)-p
			var z:=project(hull.center+hull.back*hull.half.y)-p
			var bounds:=PackedVector2Array([p-x-z,p+x-z,p+x+z,p-x+z])
			_plot.draw_colored_polygon(bounds,INK)
			bounds.append(bounds[0])
			_plot.draw_polyline(bounds,Color("a7cbd6"),2.,true)
	for radius in [25.,50.]:
		_plot.draw_arc(ORIGIN,radius/METRES_PER_PIXEL,0.,TAU,72,Color(ICE,.35),1.6,true)
	var north:=ORIGIN+Vector2(-_right.y,_nose.y)*108.
	_plot.draw_circle(north,15.,DARK)
	_text(north+Vector2.DOWN*8.,"N",23,TYPE,.5)
	if path.size()>=2:
		_plot.draw_polyline(path,INK,12.,true)
		_plot.draw_polyline(path,ICE,6.,true)
	if _fix.is_finite():
		var target:=ORIGIN+(_fix-ORIGIN).limit_length(120.)
		if not _routed:_plot.draw_dashed_line(ORIGIN,target,AMBER,4.,10.,true,true)
		_plot.draw_circle(target,12.,DARK)
		_plot.draw_circle(target,10.,ICE if _routed else AMBER,false,4.,true)
	var chevron:=PackedVector2Array([ORIGIN+Vector2(0.,-22.),ORIGIN+Vector2(-15.,14.),
		ORIGIN+Vector2(0.,8.),ORIGIN+Vector2(15.,14.)])
	_plot.draw_colored_polygon(chevron,TYPE)
	chevron.append(chevron[0])
	_plot.draw_polyline(chevron,INK,3.,true)


func _paint() -> void:
	_ground()
	_plot.draw_rect(Rect2(320.,0.,320.,320.),DARK)
	_plot.draw_rect(Rect2(0.,0.,320.,55.),DARK)
	_line(Vector2(320.,0.),Vector2(320.,320.),RULE,3.)
	_line(Vector2(0.,55.),Vector2(640.,55.),RULE,2.)
	var fix:=_fix.is_finite()
	var title:=_title.to_upper().trim_suffix(" PASS") if fix else "K6  /  SURFACE"
	var w:=FACE.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,32).x
	if w>287.:title=title.left(floori(title.length()*247./w)).strip_edges()+"…"
	_text(Vector2(15.,39.),title,32,ICE if not fix or _routed else AMBER,0.,FACE)
	var d:="%.1f KM"%(_remaining*.001) if _remaining>=1000. else "%d M"%roundi(_remaining)
	_text(Vector2(340.,39.),d if fix else "COURSE",28,ICE)
	_text(Vector2(622.,39.),"%03d°"%heading,34,TYPE,1.)
	_meter(100.,"CELL","%.1f kWh"%energy,energy/_cell_limit,energy<6.)
	_meter(174.,"LOAD","%d kg"%payload,float(payload)/Yard.TRUCK_LIMIT,payload>=Yard.TRUCK_LIMIT*.85)
	_line(Vector2(342.,215.),Vector2(622.,215.),RULE,2.)
	_text(Vector2(342.,255.),"GRADE",26,ICE)
	_text(Vector2(533.,255.),"%+d%%"%grade,33,AMBER if abs(grade)>30 else TYPE,1.)
	_text(Vector2(342.,299.),"BEAM",25,ICE if _lamp else RULE)
	_text(Vector2(533.,299.),"ON" if _lamp else "OFF",25,TYPE if _lamp else RULE,1.)
	# Axles in physical order. Dark wheels have left the ground, amber indicates slip.
	_line(Vector2(581.,240.),Vector2(581.,293.),RULE,5.)
	for i in 6:
		var p:=Vector2(551.+38.*(i%2),231.+27.*floori(i*.5))
		if i%2==0:_line(p+Vector2(4.,9.),p+Vector2(56.,9.),RULE,4.)
		_plot.draw_rect(Rect2(p,Vector2(22.,19.)),[RULE,ICE,AMBER][bearings[i]])
	_plot.draw_rect(Rect2(3.,285.,83.,32.),INK)
	_text(Vector2(45.,308.),"50 M",21,TYPE,.5)
