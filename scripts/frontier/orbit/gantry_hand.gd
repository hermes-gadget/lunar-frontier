extends RefCounted
## Assembly stays in the station ledger. These instruments can be rebuilt
## after loading a paid lift or changing renderer detail, without billing it.
const Tools:=preload("res://scripts/frontier/orbit/yard_tools.gd")
const Hull:=preload("res://scripts/frontier/orbit/hull.gd")
const P:=Hull.P
var rig:Node3D
var model:Node3D
var ring:Node3D
var options:=[]
var cursor:=0
var kind:=""
var lift:=false
var side:=1.
var mount:={}
var price:={}
var lamp:StandardMaterial3D
var _stamp:=-1

func active()->bool:return not kind.is_empty()

func reset()->void:
	if is_instance_valid(model):model.free()
	if is_instance_valid(rig):rig.free()
	if is_instance_valid(ring):ring.free()
	rig=null
	model=null
	ring=null
	lamp=null

func stop()->void:
	kind=""
	lift=false
	options.clear()
	price={}
	mount={}
	if rig:Tools.stow(rig)
	if ring:ring.hide()
	if model:
		model.free()
		model=null

func cancel(c)->bool:
	if not active() and not c.o.station.project:return false
	if c.o.station.project:
		c.o.station.cancel()
		c.o.station.signal_event("Lift cancelled","Parts returned to orbital racks")
	stop()
	c._camera()
	c.eye.reset_physics_interpolation()
	return true

func _fit(c)->void:
	var s=c.o.station
	_stamp=s.revision
	options=s.sockets()
	cursor=0
	var best:=INF
	for i:int in options.size():
		var a:Dictionary=options[i]
		var cost:float=c.at.distance_squared_to(a.point)
		var p:=P.offer(a.id,s.modules[a.id],a.face,kind)
		if P.issue(s.modules,p,s._occupied):cost+=2000000.
		if c.eva and s.encloses(p,c.at):cost+=200000.
		if cost<best:
			best=cost
			cursor=i

func choose(c,design:String)->String:
	var o=c.o
	if o.where!="orbit":return "Ride an Oriole to Cairn first"
	if o.station.project:return "A lift is already in progress"
	if design not in P.PROJECTS:return "Pick a module"
	if o.boarding():return "Release your seat reservation first"
	if c.rim.rail:return "Step off the spoke rail first"
	stop()
	kind=design
	_fit(c)
	if options.is_empty():
		stop()
		return "No free sockets"
	_offer(c)
	o._time=0.
	return ""

func _offer(c)->void:
	var s=c.o.station
	if s.project:
		lift=true
		mount=s.project.piece
		kind=mount.kind
		return
	if lift or not active():
		if lift:stop()
		return
	if _stamp!=s.revision:_fit(c)
	if not options:
		stop()
		return
	var a:Dictionary=options[cursor]
	price=s.quote(kind,a.id,a.face,"eva" if c.eva else "crane")
	mount=price.piece

func handle(c,e:InputEvent)->bool:
	var w=c.o.w
	var b=w.controls
	if not active():return false
	if b.pressed(e,"back"):return cancel(c)
	if b.pressed(e,"camera"):side*=-1.
	if lift:return true
	var change:=int(b.pressed(e,"right"))-int(b.pressed(e,"left"))
	if e is InputEventMouseButton and e.pressed:
		change+=int(e.button_index==MOUSE_BUTTON_WHEEL_DOWN)-int(e.button_index==MOUSE_BUTTON_WHEEL_UP)
	if change and options:
		cursor=posmod(cursor+change,options.size())
		_offer(c)
	elif b.pressed(e,"use") or b.pressed(e,"action") and not c.eva:
		_offer(c)
		if not active() or lift:return true
		var reason:String=c.o.station.begin(kind,mount.parent,mount.face,"eva" if c.eva else "crane")
		if reason:
			c.o.station.signal_event("Lift held",reason)
		else:
			lift=true
			c.o._time=0.
			w.audio.one("latch","Vehicles",-7.,.88)
	return true

func _equipment(c)->void:
	if not rig:
		rig=Tools.make(c._level)
		c.scene.add_child(rig)
		if c.dome:c.dome.isolate(rig)
		Tools.stow(rig)
	if not active() or ring:return
	ring=Node3D.new()
	c.scene.add_child(ring)
	lamp=StandardMaterial3D.new()
	lamp.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var shape:=BoxMesh.new()
	shape.size=Vector3(1.14,.075,.085)
	shape.material=lamp
	for n in 12:
		var edge:=MeshInstance3D.new()
		edge.mesh=shape
		edge.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.add_child(edge)
		edge.rotation.z=TAU*n/12.
		edge.position=edge.basis.y*2.44+Vector3.BACK*.46
	if c.dome:c.dome.isolate(ring)

func view(c,enabled:bool)->void:
	_offer(c)
	if not active() and not c.eva and not rig:return
	_equipment(c)
	var anchor:Vector3=c.scene.global_transform*c.ANCHOR
	Tools.eva(rig,c.eye,anchor,c.velocity,c._time,enabled and c.o.w.controls.walk()!=Vector2.ZERO,c.eva)
	if not active():return
	var s=c.o.station
	var socket:Transform3D=c.scene.global_transform*P.socket(s.modules[mount.parent],mount.face)
	ring.global_transform=socket
	ring.show()
	lamp.albedo_color=Color("72f4c5") if lift or not price.issue else Color("ff8b4b")
	if not c.eva:
		c.eye.fov=67.
		var view_pose:=Tools.lens(socket,side)
		if kind=="wheel":
			var target:=socket*Vector3(0.,0.,9.)
			view_pose.origin=socket*Vector3(side*53.,23.,100.)
			view_pose=view_pose.looking_at(target)
		c.eye.global_transform=view_pose
	var progress:=0.
	if lift:progress=clampf((float(s.project.elapsed)+c.o._clock)/s.project.duration,0.,1.)
	if c.eva and not lift:
		Tools.stow(rig)
		if model:model.hide()
		return
	if not model:
		model=Hull.build(kind,c._level,false)
		c.scene.add_child(model)
		if c.dome:c.dome.isolate(model)
	var assembly:=Tools.crane(rig,socket,progress)
	if kind=="dock":assembly.basis*=Basis(Vector3.UP,PI)
	model.show()
	model.global_transform=assembly

func marker(c)->Vector3:
	if not mount:return c.ANCHOR
	return P.socket(c.o.station.modules[mount.parent],mount.face).origin
