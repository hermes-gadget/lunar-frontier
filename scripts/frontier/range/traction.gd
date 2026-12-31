extends CharacterBody3D
## Wayfarer has four independently suspended axles. Each tyre samples
## the traversable surface, including a bridge or the floor of a cut.
## Eight contact springs carry the pressure shell. A cabin is walkable
## with the parking pawls engaged. It is never a moving floor under EVA.
const G:=1.62
const R:=.752
const GAUGE:=2.335
const AXLES:=[-4.23,-1.72,1.72,4.23]
const EMPTY:=5400.
const SPEED:=11.5
const ROLL:=.084
const CHAIR:=Vector3(0.,1.54,-3.41)
const EYE:=Vector3(0.,2.95,-3.48)
const ENTRY:=Vector3(0.,1.59,4.07)
const OUT:=Vector3(0.,0.,6.82)
const ART:=preload("res://scripts/frontier/range/cabin.gd")
var r
var cabin:ART
var seat_look:=Vector2.ZERO
var spin:=0.
var chase:=false
var throttle:=0.
var steer:=0.
var grounds:=8
var load_kw:=0.
var sag:=PackedFloat32Array()
var glancing:=0.
var _query:=PhysicsRayQueryParameters3D.new()
var _idle:=0.

func setup(controller)->void:
	r=controller
	var car:Dictionary=r.car
	name="Wayfarer"
	set_meta("piece_id",car.id)
	motion_mode=MOTION_MODE_FLOATING
	collision_mask=5
	collision_layer=0
	var shell:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(5.36,3.5,11.4)
	shell.shape=box
	shell.position.y=2.79
	add_child(shell)
	transform=Transform3D(_basis(car),car.p)
	_query.collision_mask=1
	_query.hit_back_faces=false
	for j in 8:sag.append(.0)
	cabin=ART.new()
	add_child(cabin)
	cabin.assemble(car,false)
	engage(r.driving)
	reset_physics_interpolation()

static func _basis(c:Dictionary)->Basis:
	return Basis(Vector3.UP,c.yaw)*Basis(Vector3.RIGHT,c.pitch)*Basis(Vector3.BACK,c.roll)

func engage(active:bool)->void:
	collision_layer=4 if active else 0
	cabin.shell.collision_layer=0 if active else 4
	seat_look=Vector2.ZERO
	chase=false
	cabin.driving=active
	cabin.folded=active
	if not active:
		r.car.speed=0.
		r.car.fall=0.
		load_kw=0.
		steer=0.

func get_height(x:float,z:float)->float:
	var p:=global_transform*Vector3(x,0.,z)
	_query.from=p+Vector3.UP*1.13
	_query.to=p-Vector3.UP*3.8
	var h:=get_world_3d().direct_space_state.intersect_ray(_query)
	if not h.is_empty() and h.normal.y>.51:return h.position.y
	return minf(p.y+1.15,r.w.geo.floor_at(p+Vector3.UP*.97))

func _springs(car:Dictionary,dt:float)->void:
	var left:=0.
	var front:=0.
	var right:=0.
	var back:=0.
	var plane:=0.
	var force:=0.
	grounds=0
	for i in 8:
		var x:float=GAUGE if i%2 else -GAUGE
		var z:float=AXLES[i/2]
		var h:=get_height(x,z)
		var clearance:float=h-(transform*Vector3(x,0.,z)).y
		sag[i]=lerpf(sag[i],clampf(clearance,-.33,.4),1.-exp(-dt*19.))
		if clearance>-.32:
			grounds+=1
			force+=maxf(0.,G+clampf(clearance,-.32,.35)*41.-car.fall*8.5)
		if i%2:right+=h
		else:left+=h
		if i<4:front+=h
		else:back+=h
		plane+=h
	car.fall+=(force*.125-G)*dt
	var contact:=clampf(grounds*.25,0.,1.)
	if contact>0.:
		var spring:=1.-exp(-dt*4.5*contact)
		car.pitch=lerpf(car.pitch,clampf(atan2(front-back,4.*5.95),-.44,.44),spring)
		car.roll=lerpf(car.roll,clampf(atan2(right-left,8.*GAUGE),-.4,.4),spring)
		# A gentle compression stop. The wheels lose contact over a lip
		# and the complete vehicle follows a lunar ballistic arc.
		if plane*.125>position.y+.31:car.fall=maxf(car.fall,minf(1.1,(plane*.125-position.y)*1.6))

func _drive(car:Dictionary,dt:float,active:bool)->void:
	var input=r.w.controls
	var brake:bool=not active or input.held("jump") or car.energy<=0. or car.tripped
	var drive:float=0. if brake else input.drive_demand()
	steer=move_toward(steer,input.walk().x if active else 0.,dt*1.6)
	throttle=drive
	var prior:float=car.speed
	var mass:float=EMPTY+r.w.pilot.mass(car.stock)+car.modules.size()*21.
	var grip:=float(grounds)/8.
	var accel:float=drive*1.22*(EMPTY/mass)-G*sin(car.pitch)
	var delta:=clampf(accel,-1.42,1.42)*dt*grip
	var stop:float=(1.59 if brake else ROLL if drive!=0. else .36)*dt*grip
	car.speed=clampf(move_toward(prior+delta,0.,stop),-4.5,SPEED)
	if absf(car.speed)<.016 and (brake or is_zero_approx(drive)):car.speed=0.
	var dist:float=(prior+car.speed)*.5*dt
	var angle:float=clampf(-steer*dist*.092,-1.45*dt/maxf(1.,absf(prior)),1.45*dt/maxf(1.,absf(prior)))*grip
	var old:=transform
	car.yaw=wrapf(car.yaw+angle,-PI,PI)
	var target:=Transform3D(_basis(car),position)
	if not test_move(target,Vector3.UP*.0002):basis=target.basis
	else:
		car.yaw=old.basis.get_euler().y
		car.pitch=old.basis.get_euler().x
		car.roll=old.basis.get_euler().z
	var motion:Vector3=-basis.z.slide(Vector3.UP).normalized()*dist+Vector3.UP*car.fall*dt
	var end:=position+motion
	if maxf(absf(end.x),absf(end.z))>=7976.:
		motion=Vector3.UP*car.fall*dt
		car.speed=0.
	var crash:=move_and_collide(motion,false,.014,true)
	if crash:
		if crash.get_normal().y>.64:
			car.fall=maxf(0.,car.fall)
			move_and_collide(crash.get_remainder().slide(crash.get_normal()),false,.014)
		else:
			if absf(prior)>2.2 and glancing<=0.:
				r.w.survival.hurt(maxf(0.,absf(prior)-4.)*2.7,"Crawler impact")
				r.w.audio.one("latch")
				glancing=1.6
			car.speed=0.
	var moved:=position.distance_to(old.origin)
	car.travel+=moved
	spin=wrapf(spin-moved*signf(dist)/R,-PI,PI)
	var shaft:float=maxf(0.,drive*signf(dist))*1.22*EMPTY*grip
	load_kw=.46+shaft*absf(prior)/850.+absf(drive)*1.6
	car.energy=maxf(0.,car.energy-load_kw*dt/3600.)
	if car.energy<2. and not car.alert:
		car.alert=true
		r.w.report("Wayfarer reserve","Park in sunlight or fit an emergency cell")
	car.p=position
	var site:Dictionary=r.w.works.sites[car.id]
	site.pos=position
	site.yaw=posmod(roundi(car.yaw/(PI*.5)),4)
	glancing=maxf(0.,glancing-dt)

func view(dt:float,active:bool)->void:
	var w=r.w
	if active:
		var axis:Vector2=w.controls.look(dt)
		seat_look.x=clampf(seat_look.x-axis.x,-2.3,2.3)
		seat_look.y=clampf(seat_look.y-axis.y,-1.1,.75)
		if axis.length_squared()<.00001:
			_idle+=dt
			if _idle>1.7:seat_look=seat_look.lerp(Vector2.ZERO,1.-exp(-1.7*dt))
		else:_idle=0.
	w.actor.position=transform*CHAIR
	w.actor.yaw=r.car.yaw+seat_look.x
	w.actor.pitch=seat_look.y
	var head:=Basis(Vector3.UP,seat_look.x)*Basis(Vector3.RIGHT,seat_look.y-.15)
	if chase:
		var middle:=position+Vector3.UP*2.6
		var tail:=middle+(Basis(Vector3.UP,r.car.yaw)*head)*Vector3(0.,4.4,15.5)
		_query.from=middle
		_query.to=tail
		var wall:=get_world_3d().direct_space_state.intersect_ray(_query)
		if wall:tail=wall.position+wall.normal*.42
		if tail.distance_squared_to(middle)<.25:chase=false
		else:w.camera.transform=Transform3D(Basis.looking_at(middle-tail),tail)
	if not chase:w.camera.transform=transform*Transform3D(head,EYE)

func tick(dt:float,active:bool)->void:
	var car:Dictionary=r.car
	_springs(car,dt)
	_drive(car,dt,active)
	if car.p.y<r.w.geo.floor_at(car.p+Vector3.UP*.53)-2.:
		recover_axles()
	view(dt,active)

func recover_axles()->void:
	var c:Dictionary=r.car
	c.speed=0.
	c.fall=0.
	c.pitch=0.
	c.roll=0.
	c.p.y=r.w.geo.floor_at(c.p+Vector3.UP*3.)+.03
	transform=Transform3D(_basis(c),c.p)
	r.w.works.sites[c.id].pos=c.p
	reset_physics_interpolation()

func parked()->bool:
	return absf(r.car.speed)<=.12 and absf(r.car.fall)<.35 and grounds>=4
