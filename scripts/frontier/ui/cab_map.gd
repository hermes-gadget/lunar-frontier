extends "res://scripts/vehicles/route_display.gd"
## The starboard instrument samples the expedition, never the camera.
## Its relief is the atlas height field, turned beneath a fixed vehicle.
const SURVEY:=preload("res://shaders/survey_chart.gdshader")
const Cavern:=preload("res://scripts/frontier/geo/cavern.gd")
var _w:Node
var _roof:=false
var _bank:=0
var _caves:=[]
var _hazard:Dictionary={}
var _relief:ColorRect
var _height:=INF
var air_seconds:=0
var air_fraction:=1.

func setup(w:Node,quality:int)->void:
	_w=w
	_map.shader=SURVEY
	_map.set_shader_parameter("height_field",w.geo.texture())
	_map.set_shader_parameter("extent",Vector2(320.,320.)*METRES_PER_PIXEL)
	_map.set_shader_parameter("interval",2.)
	_map.set_shader_parameter("grid",50.)
	_screen(quality)
	_relief=get_node("Relief")

func in_cabin()->bool:
	return _w.freight.driving and not _w.freight.chase

func sample(delta:float,enabled:bool)->void:
	if not _due(delta,enabled):return
	var car:Vehicle=_w.freight.rover
	var pose:Transform3D=car.global_transform
	_at=flat(pose.origin)
	var forward:=-pose.basis.z
	var axis:=flat(forward)
	if axis.length_squared()>.01:_nose=axis.normalized()
	_right=Vector2(-_nose.y,_nose.x)
	heading=posmod(roundi(rad_to_deg(Vector2.UP.angle_to(_nose))),360)
	grade=roundi(clampf(forward.y/maxf(.01,axis.length()),-9.99,9.99)*100.)
	_bank=roundi(rad_to_deg(atan2(pose.basis.x.y,pose.basis.y.y)))
	contacts=car.grounded_wheels
	air_seconds=_w.return_walk.reserve_seconds(_w)
	air_fraction=_w.pilot.oxygen_fraction()
	for i in 6:bearings[i]=0 if not car.wheel_grounded[i] else (2 if car.wheel_slip[i]>.45 else 1)
	_hazard=_w.geo.driving_contact()
	var below:bool=_w.geo.height(_at.x,_at.y)>pose.origin.y+3.
	if below!=_roof or _at.distance_squared_to(_checked_at)>24.*24. or absf(_height-pose.origin.y)>5. or _revision!=_w.works.revision:
		_roof=below
		_relief.visible=not below
		_index(pose.origin)
	_course()
	_map.set_shader_parameter("origin",_at+_nose*((ORIGIN.y-160.)*METRES_PER_PIXEL))
	_map.set_shader_parameter("map_right",_right)
	_plot.queue_redraw()
	render_target_update_mode=SubViewport.UPDATE_ONCE

func _index(origin:Vector3)->void:
	_checked_at=_at
	_height=origin.y
	_revision=_w.works.revision
	_nearby.clear()
	_caves.clear()
	if _roof:
		# Contours above a tunnel would give a false impression of clearance.
		# Draw surveyed galleries only, with no undiscovered branches.
		for cave in _w.geo.caves:
			if not _w.pilot.visited.has(cave.name) or absf(cave.center.y-origin.y)>42.:continue
			if flat(cave.center).distance_to(_at)>cave.length+RANGE:continue
			var chart:=Cavern.chart(cave)
			_caves.append(chart.main)
			_caves.append_array(chart.branches)
	for site in _w.works.sites.values():
		if site.id==_w.freight.vehicle or absf(site.pos.y-origin.y)>8.:continue
		var pos:=flat(site.pos)
		if pos.distance_squared_to(_at)>RANGE*RANGE:continue
		var hull:=Clearance.Box.new()
		hull.center=pos
		hull.right=Vector2.RIGHT
		hull.back=Vector2.DOWN
		hull.half=flat(_w.works.dimensions(site))*.5
		_nearby.append(hull)

func _course()->void:
	var target:Dictionary=_w.visor.route_target()
	path.clear()
	_routed=false
	_fix=Vector2.INF
	_remaining=0.
	if target.is_empty():return
	_fix=project(flat(target.pos))
	_remaining=target.range
	var route:Dictionary=target.trace
	if route.is_empty():return
	_routed=not route.rejoin
	var logbook=_w.freight.trace
	var direction:float=_w.pilot.pin.trace
	for i in range(-8,31):
		var distance:float=route.s+4.*i*direction
		if distance>=0. and distance<=logbook.length:path.append(project(flat(logbook.sample(distance))))

func _paint()->void:
	if _roof:
		_plot.draw_rect(Rect2(0,0,320,320),Color("08161c"))
		for branch in _caves:
			var poly:=PackedVector2Array()
			for point in branch:poly.append(project(flat(point)))
			if poly.size()>1:_plot.draw_polyline(poly,Color("587784"),9.,true)
	_ground()
	if not _hazard.is_empty():
		var hit:=project(flat(_hazard.point))
		var ring:=PackedVector2Array([hit+Vector2.UP*12.,hit+Vector2.RIGHT*12.,hit+Vector2.DOWN*12.,hit+Vector2.LEFT*12.])
		_plot.draw_colored_polygon(ring,AMBER)
		_line(hit-Vector2(7,0),hit+Vector2(7,0),INK,4.)
	_plot.draw_rect(Rect2(320,0,320,320),DARK)
	_plot.draw_rect(Rect2(0,0,320,55),DARK)
	_line(Vector2(320,0),Vector2(320,320),RULE,4.)
	_line(Vector2(0,55),Vector2(640,55),RULE,3.)
	_text(Vector2(14,40),"CAVE" if _roof else "TRAIL" if _routed else "RELIEF",31,ICE)
	_text(Vector2(305,41),"%03d°"%heading,37,TYPE,1.)
	_text(Vector2(343,40),"CONTACT",31,ICE)
	_text(Vector2(620,41),"%d/6"%contacts,36,TYPE if contacts==6 else AMBER,1.)
	_text(Vector2(348,107),"GRADE",29,ICE)
	_text(Vector2(348,152),"%+d%%"%grade,42,TYPE if absi(grade)<29 else AMBER)
	_text(Vector2(348,208),"BANK",29,ICE)
	_text(Vector2(348,253),"%+d°"%_bank,42,TYPE if absi(_bank)<20 else AMBER)
	# One indicator for each physical wheel. An empty outline means airborne.
	_line(Vector2(554.,100.),Vector2(554.,235.),RULE,10.)
	for i in 6:
		var xy:=Vector2(514.+80.*(i%2),100.+67.*floori(i*.5))
		if i%2==0:_line(xy,xy+Vector2(80.,0.),RULE,7.)
		var tyre:=Rect2(xy-Vector2(16.,24.),Vector2(32.,48.))
		if bearings[i]==0:_plot.draw_rect(tyre,RULE,false,5.)
		else:
			_plot.draw_rect(tyre,ICE if bearings[i]==1 else AMBER)
			if bearings[i]==2:_line(tyre.position,tyre.end,INK,5.)
	_plot.draw_rect(Rect2(4.,278.,126.,42.),INK)
	_text(Vector2(14.,310.),"50 M",28,TYPE)
	# The visor uses this space for cargo during normal operation. Keep
	# the slower, seated oxygen clock visible here even with a full tank.
	var air_tint:=AMBER if air_fraction<=.30 else ICE
	_line(Vector2(342.,270.),Vector2(620.,270.),RULE,3.)
	_line(Vector2(342.,270.),Vector2(342.+278.*air_fraction,270.),air_tint,5.)
	_text(Vector2(343.,309.),"RIDING",29,air_tint)
	_text(Vector2(620.,309.),_w.return_walk.duration(air_seconds),35,TYPE if air_fraction>.30 else AMBER,1.)
