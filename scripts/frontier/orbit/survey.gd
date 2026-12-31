extends RefCounted
## Inspection feed from a free-flying service camera. One native viewport,
## one station. Picking a framing point cannot move the pilot or the cargo.
const P:=preload("res://scripts/frontier/orbit/plans.gd")
var active:=false
var _focus:=[]
var _index:=0
var _angle:=.7
var _elevation:=.37
var _zoom:=1.
var _radius:=0.
var _centre:=Vector3.ZERO

func begin(c)->String:
	var s=c.o.station
	if c.eva or c.rim.active or s.project:return "Use a stationary cabin after the lift"
	if c.o.where!="orbit" or c.o.boarding():return "Available in an unreserved cabin"
	var limits:=AABB(Vector3.ZERO,Vector3.ZERO)
	_focus=[0]
	for id:int in s.modules:
		var m:Dictionary=s.modules[id]
		var origin:=P.location(m).origin
		var size:=Vector3(43.,43.,7.) if m.kind=="wheel" else Vector3.ONE*7.
		limits=limits.expand(origin-size).expand(origin+size)
		if m.kind=="gantry":
			limits=limits.expand(P.location(m)*Vector3(0.,0.,-90.))
		if m.kind in ["wheel","gantry","dock","core"]:_focus.append(id)
	_centre=limits.get_center()
	_radius=maxf(15.,limits.size.length()*.51)
	_index=0
	_angle=.81
	_elevation=.36
	_zoom=1.
	active=true
	tick(c,0.,false)
	c.eye.reset_physics_interpolation()
	return ""

func stop(c)->bool:
	if not active:return false
	active=false
	c._camera()
	c._resize()
	c.eye.reset_physics_interpolation()
	return true

func subject(c)->String:
	var id:int=_focus[_index]
	return c.o.station.node_name(id) if id else "Cairn   /   %d modules"%c.o.station.modules.size()

func handle(c,e:InputEvent)->void:
	var keys=c.o.w.controls
	if keys.pressed(e,"back") or keys.pressed(e,"use"):
		stop(c)
		return
	var step:=int(keys.pressed(e,"right"))-int(keys.pressed(e,"left"))
	if step:
		_index=posmod(_index+step,_focus.size())
		_zoom=1.
	if e is InputEventMouseButton and e.pressed:
		if e.button_index==MOUSE_BUTTON_WHEEL_UP:_zoom*=.9
		elif e.button_index==MOUSE_BUTTON_WHEEL_DOWN:_zoom/=.9
	if keys.pressed(e,"camera"):_angle+=PI*.5

func tick(c,dt:float,enabled:bool)->void:
	var controls=c.o.w.controls
	if enabled:
		var look:Vector2=controls.look(dt)
		var move:Vector2=controls.walk()
		_angle=wrapf(_angle-look.x+move.x*dt,-PI,PI)
		_elevation=clampf(_elevation+look.y,-1.41,1.41)
		_zoom*=exp(move.y*dt)
	_zoom=clampf(_zoom,.27,2.4)
	var id:int=_focus[_index]
	var centre:=_centre
	var radius:=_radius
	if id and c.o.station.modules.has(id):
		var m:Dictionary=c.o.station.modules[id]
		centre=P.location(m).origin
		radius=46. if m.kind=="wheel" else 12.
		if m.kind=="gantry":
			centre=P.location(m)*Vector3(0.,0.,-40.)
			radius=52.
	var axis:=Vector3(sin(_angle)*cos(_elevation),sin(_elevation),cos(_angle)*cos(_elevation))
	c.eye.fov=56.
	c.eye.transform=Transform3D(Basis.looking_at(-axis),centre+axis*(radius*2.26*_zoom))
