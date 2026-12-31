extends RefCounted
## The collision hull turns in station space. Integrate in deck coordinates
## so neither free drift nor the motion of a walking foot sees the same
## rotation twice. Coordinates change continuously across the hub bearing.
const Spin:=preload("res://scripts/frontier/orbit/spin.gd")
const PLAN:=preload("res://scripts/frontier/orbit/plans.gd")
const RAD:=39.68
const HUB:=1.85
const RATE:=5.8
var active:=false
var local:=Vector3.ZERO
var v:=Vector3.ZERO
var old_speed:=0.
var supported:=false
var jump_held:=false
var rail:=0
var direction:=1
var weight:=0.
var radius:=0.
var floor_up:=Vector3.UP
var roll:=0.
var handoff:=0.

func snapshot()->Dictionary:
	if not active:return {}
	return {"local":local,"v":v,"old_speed":old_speed,"supported":supported,"rail":rail,
		"direction":direction,"roll":roll}

func restore(saved:Dictionary)->void:
	if not saved:return
	active=true
	local=saved.local
	v=saved.v
	old_speed=saved.old_speed
	supported=saved.supported
	rail=saved.rail
	direction=saved.direction
	roll=saved.roll
	radius=Vector2(local.x,local.y).length()
	floor_up=Spin.floor_basis(local).y

static func valid(p:Variant)->bool:
	if not p is Dictionary:return false
	if not p:return true
	for k in ["local","v"]:
		if not p.get(k) is Vector3 or not p[k].is_finite() or p[k].length()>50.:return false
	if absf(p.local.z)>6.25 or Vector2(p.local.x,p.local.y).length()>41.:return false
	if not p.get("supported") is bool or not p.get("rail") is int or p.rail not in [-1,0,1]:return false
	if not p.get("direction") is int or p.direction not in [0,1,2,3]:return false
	for k in ["roll","old_speed"]:
		if not p.get(k) is float or not is_finite(p[k]) or absf(p[k])>TAU+.1:return false
	return p.old_speed>=0. and p.old_speed<.203

static func centre(station)->Vector3:
	var id:int=station.first("wheel")
	if not id:return Vector3.ZERO
	return Vector3(station.modules[id].cell)*PLAN.STEP

func clear()->void:
	active=false
	rail=0
	supported=false
	weight=0.
	roll=0.
	v=Vector3.ZERO
	radius=0.

func enter(c)->void:
	var hub:=centre(c.o.station)
	var p:Vector3=c.at-hub
	if p.z>5.84 or p.z< -6. or Vector2(p.x,p.y).length()>1.86:return
	var phase:float=c.spin_angle()
	old_speed=c.o.station.life.speed
	local=Basis(Spin.AXIS,-phase)*p
	radius=Vector2(local.x,local.y).length()
	v=Spin.from_world_velocity(local,c.velocity,phase,old_speed)
	active=true
	handoff=.6
	roll=0.

func _spoke()->int:
	if radius<2.4:return direction
	return posmod(roundi(atan2(local.x,-local.y)*2./PI),4)

func _normal(i:int)->Vector3:return Vector3.DOWN.rotated(Spin.AXIS,i*PI*.5)

func near_spoke()->bool:
	return radius<2.4 or absf(local.dot(_normal(_spoke()).cross(Spin.AXIS)))<=1.46

func prompt()->String:
	if rail:return "Release grab rail"
	if absf(local.z)>1.57 or not near_spoke():return ""
	if radius<2.4:return "Ride to "+district()
	return "Ride to the hub"

func district()->String:
	return ["Workshop","Garden","Commons","Observatory"][direction]

func next_spoke(delta:int)->bool:
	if not active or rail or radius>=2.4 or absf(local.z)>1.57:return false
	direction=posmod(direction+delta,4)
	return true

func grab()->bool:
	if not prompt():return false
	if rail:rail=0
	else:
		direction=_spoke()
		rail=1 if radius<2.4 else -1
		v=Vector3.ZERO
		supported=false
	return true

func _camera(c,dt:float,phase:float)->void:
	var vertical:=Vector3.UP
	if radius>1.45 or rail:
		vertical=Basis(Spin.AXIS,phase)*Spin.floor_basis(local).y
	var desired:=atan2(-vertical.x,vertical.y)
	if not rail and radius<2.5:desired*=smoothstep(.88,2.5,radius)
	roll=wrapf(rotate_toward(roll,desired,dt*1.78),-PI,PI)
	var seat:=Basis(Spin.AXIS,roll)
	# The traveller's collision point is at the boot capsule on the deck.
	# Near the hub it is the centre of a free-floating suit.
	c.eye.position=c.at+vertical*1.26*smoothstep(36.,39.6,radius)
	c.eye.basis=seat*Basis(Vector3.UP,c.yaw)*Basis(Vector3.RIGHT,c.pitch)

func _carry(c,dt:float,point:Vector3,frame:Basis)->void:
	var axis:=_normal(direction)
	var target:=(axis*RAD) if rail>0 else Vector3.ZERO
	var centred:=axis*clampf(local.dot(axis),0.,RAD)
	if local.distance_to(centred)>.034:
		local=local.move_toward(centred,dt*2.8)
	else:
		local=local.move_toward(target,dt*RATE)
	v=Vector3.ZERO
	c.person.position=point+frame*local
	if local.distance_to(target)>.012:return
	local=target
	if rail>0:
		supported=true
		floor_up=-axis
		if absf(c.yaw)<.06:c.yaw=-PI*.5
	else:
		# Face the illuminated, stationary collar on return to centre.
		c.yaw=PI
		c.pitch=0.
		roll=0.
	rail=0
	c.o.w.audio.one("latch","Vehicles",-9.,.92)

func _sweep(c,dt:float,point:Vector3,frame:Basis,omega:float)->void:
	var body:CharacterBody3D=c.person
	var remaining:=dt
	var was_grounded:=supported
	body.position=point+frame*local
	supported=false
	for _pass in 4:
		if remaining<.00001:break
		var motion:=Spin.free_flight(local,v,omega,remaining)
		var wish:Vector3=frame*(motion.position-local)
		if wish.length_squared()<.000000000001:
			v=motion.velocity
			break
		var hit:=body.move_and_collide(wish,false,.003)
		if not hit:
			local=motion.position
			v=motion.velocity
			break
		var used:=clampf(hit.get_travel().dot(wish)/wish.length_squared(),0.,1.)
		v=Spin.free_flight(local,v,omega,remaining*used).velocity
		local=frame.transposed()*(body.position-point)
		var n:=frame.transposed()*hit.get_normal()
		if v.dot(n)<0.:v=v.slide(n)
		var contact:Vector3=frame.transposed()*(hit.get_position()-c.scene.global_position-point)
		if Spin.is_deck(contact,n):
			supported=true
			floor_up=n
			var extra:=v.slide(n)*remaining*(1.-used)
			if extra.length_squared()>.00000001:
				body.move_and_collide(frame*extra,false,.002)
				local=frame.transposed()*(body.position-point)
			break
		remaining*=1.-used
		if used<.0001 and absf(v.dot(n))<.00001:break

	# At lunar weight one tick moves an idle boot only 0.22 mm. A prior
	# contact can therefore end inside the engine's 2 mm safe margin for
	# several ticks. Probe only the supporting faces, never a rail or a
	# departing jumper. The closest walkable face wins at panel joints.
	if supported or omega*omega*radius<.12 or radius<39.54:return
	var up:=Spin.floor_basis(local).y
	if v.dot(up)>.19:return
	var snap:=.034 if was_grounded else .009
	var probe:=body.move_and_collide(-(frame*up)*snap,true,.002,true,4)
	if not probe:return
	for i:int in probe.get_collision_count():
		var n:=frame.transposed()*probe.get_normal(i)
		var contact:Vector3=frame.transposed()*(probe.get_position(i)-c.scene.global_position-point)
		if not Spin.is_deck(contact,n):continue
		var closing:=v.dot(n)
		if closing>.052:continue
		local+=frame.transposed()*probe.get_travel()
		body.position=point+frame*local
		v=v.slide(n)
		floor_up=n
		supported=true
		break

func tick(c,dt:float,enabled:bool)->void:
	var phase:float=c.spin_angle()
	var hub:=centre(c.o.station)
	var omega:float=c.o.station.life.speed
	var frame:=Basis(Spin.AXIS,phase)
	var controls=c.o.w.controls
	if enabled:
		var look:Vector2=controls.look(dt)
		c.yaw=wrapf(c.yaw-look.x,-PI,PI)
		c.pitch=clampf(c.pitch-look.y,-1.53,1.53)
	if rail:_carry(c,dt,hub,frame)
	else:
		v-=Spin.AXIS.cross(local)*(omega-old_speed)
		var pad:Vector2=controls.walk() if enabled else Vector2.ZERO
		var jump:bool=enabled and controls.held("jump")
		var dash:bool=enabled and controls.held("run")
		var stop:bool=not enabled or controls.held("action")
		var turn:=Basis(Vector3.UP,c.yaw)
		var intent:=Vector3(pad.x,0.,pad.y)
		if supported and weight>.12:
			var horizontal:=Spin.floor_basis(local)*turn*intent
			var press:=jump and not jump_held
			v=Spin.ground_velocity(v,horizontal*(3.76 if dash else 2.12),floor_up,dt,5.4,2.11 if press else 0.)
		else:
			var lift:=float(jump)-float(enabled and controls.held("slow"))
			var want:Vector3=frame.transposed()*(c.eye.basis*intent+Vector3.UP.rotated(Spin.AXIS,roll)*lift)
			if want and not stop:v=(v+want.limit_length()*2.6*dt).limit_length(5.2 if dash else 3.)
			elif stop or (radius<3.2 and c.assisted):v=v.move_toward(Vector3.ZERO,dt*4.8)
		jump_held=jump
		_sweep(c,dt,hub,frame,omega)
	old_speed=omega
	radius=Vector2(local.x,local.y).length()
	weight=omega*omega*radius
	c.at=hub+frame*local
	c.velocity=Spin.to_world_velocity(local,v,phase,omega)
	if local.z>5.98 and radius<2.:
		clear()
		c._camera()
		return
	if radius>40.8 or absf(local.z)>6.21:
		# Fault recovery for a lost contact at a streaming boundary.
		local=Vector3.ZERO
		v=Vector3.ZERO
		rail=0
		c.at=hub
		c.person.position=hub
		c.velocity=Vector3.ZERO
	_camera(c,dt,phase)
