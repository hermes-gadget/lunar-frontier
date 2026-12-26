class_name FieldEngineer
extends CharacterBody3D
## Suited motion in metres and seconds. Feet are the world-space origin.
## Ground impulses, launch and braking are separate from ballistic flight.
signal step(foot: Vector3, normal: Vector3, left: bool, metal: bool, intensity: float)
signal impact(speed: float)
signal push_off
signal rail_miss

const GRAVITY := 1.62
const WALK := 2.42
const RUN := 4.72
const PRECISE := 1.24
const JUMP := 1.72
const BOUND := 2.12
const EYE := 1.59
const HEADROOM := 1.9
const RADIUS := .341
const MAX_GRADE := 40.
const LOOK_LIMIT := 1.50
const COYOTE := .12

var shape := CollisionShape3D.new()
var yaw := 0.0
var pitch := -.063
var view_motion := 1.0
var fatigue := 0.
var floor_is_deck := false
var comfortable := false
var leg := -1.
var stride := 0.
var airborne := 0.
var _jump_window := 0.
var _settle := 0.
var _spring := 0.
var _weight_shift := 0.
var _moving := 0.
var _dip := 0.
var _hold := false
var _floor_grace := 0.
var _jump_in_progress := false


func make() -> void:
	name = "Engineer"
	collision_layer = 2
	collision_mask = 5
	wall_min_slide_angle = .1
	floor_max_angle = deg_to_rad(MAX_GRADE)
	floor_constant_speed = true
	floor_snap_length = .22
	floor_stop_on_slope = true
	safe_margin = .0035
	max_slides = 6
	var suit := CapsuleShape3D.new()
	suit.radius = RADIUS
	suit.height = HEADROOM
	shape.shape = suit
	shape.position.y = HEADROOM*.5
	add_child(shape)


func seat(riding: bool) -> void:
	_jump_in_progress = false
	_hold = riding
	collision_layer = 0 if riding else 2
	collision_mask = 0 if riding else 5
	velocity = Vector3.ZERO
	_jump_window = 0.
	_moving = 0.


func warp(at: Vector3, heading := 0., tilt := -.063) -> void:
	_jump_in_progress = false
	position = at
	yaw = heading
	pitch = tilt
	velocity = Vector3.ZERO
	stride = 0.
	_settle = 0.
	_spring = 0.
	_weight_shift = 0.
	_jump_window = 0.
	_moving = 0.
	_floor_grace = 0.
	airborne = 0.
	reset_physics_interpolation()


func look(amount: Vector2) -> void:
	yaw = wrapf(yaw-amount.x,-PI,PI)
	pitch = clampf(pitch-amount.y,-LOOK_LIMIT,LOOK_LIMIT)


func sight() -> Basis:
	return Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)


func eye_transform() -> Transform3D:
	var turn := Basis(Vector3.UP,yaw)
	var drift := .016*sin(stride*PI)*_moving
	var lift := .021*(.32-cos(stride*TAU))*_moving
	var eye := Vector3(0,EYE-_dip,0)+Vector3(drift,lift+_settle,0)*view_motion
	var roll := (_weight_shift + .0043*leg*_moving*cos(stride*PI))*view_motion
	return Transform3D(sight() * Basis(Vector3.BACK,roll),position+turn*eye)


func travel(dt: float, axes: Vector2, run: bool, jump: bool, slow := false) -> void:
	if _hold: return
	var grounded := is_on_floor()
	var amount := axes.limit_length()
	var desired := Vector3(amount.x,0,amount.y).rotated(Vector3.UP,yaw)
	var pace := WALK
	if slow:
		pace = PRECISE
	elif run:
		pace = RUN if not comfortable else 3.2
	pace *= lerpf(1.,.68,clampf(fatigue,0,1))
	var planar := Vector3(velocity.x,0,velocity.z)
	var rate := 6.4 if amount.is_zero_approx() else 5.3
	if grounded:
		_floor_grace = COYOTE
		if floor_is_deck: rate *= 1.3
		planar = planar.move_toward(desired*pace,rate*dt)
	else:
		_floor_grace -= dt
		# Turning the suit in flight cannot redirect its centre of mass.
	velocity.x = planar.x
	velocity.z = planar.z
	_jump_window = .15 if jump else maxf(_jump_window-dt,0.)
	if _jump_window>0. and _floor_grace>0.:
		_jump_window = 0.
		_floor_grace = 0.
		# A full EVA stride permits a long push to clear low rails. Once
		# airborne, the impulse is spent. Speed and direction are ballistic.
		var long_step:=run and not comfortable and not slow and planar.length()>3.5
		velocity.y = (BOUND if long_step else JUMP) - .5*GRAVITY*dt
		_spring += .224
		_jump_in_progress = true
		push_off.emit()
	elif grounded:
		velocity.y = 0.
	else:
		velocity.y -= GRAVITY*dt
	floor_snap_length = .22 if grounded else .008
	var fall := -velocity.y
	var before := position
	move_and_slide()
	if _jump_in_progress and is_on_wall():
		for i in get_slide_collision_count():
			var collision:=get_slide_collision(i)
			var surface:=collision.get_collider() as StaticBody3D
			if surface and surface.name==&"Track" and absf(collision.get_normal().y)<.5:
				_jump_in_progress=false
				rail_miss.emit()
				break
	if is_on_floor():_jump_in_progress=false
	var covered := position.distance_to(before)
	var step_taken := false
	if is_on_floor():
		var body: Object
		for n in get_slide_collision_count():
			var hit := get_slide_collision(n)
			if hit.get_normal().dot(Vector3.UP)>.62:
				body = hit.get_collider()
				break
		if body: floor_is_deck = body.name in [&"SealedWalls",&"LandingGear",&"Causeway",&"Deck"]
		if airborne>.13 and fall>.61:
			impact.emit(fall)
			_footfall(clampf(fall*.65,.56,1.75))
			step_taken = true
			_spring -= minf(fall*.58,2.15)
			stride = 0.
		airborne = 0.
		if covered>dt*.1:
			var prev := floori(stride)
			stride += covered / lerpf(.91,2.06,smoothstep(1.,RUN,planar.length()))
			if prev != floori(stride) and not step_taken:
				_footfall(clampf(planar.length()/WALK,.49,1.32))
	else:
		airborne += dt
	var mix_rate := 1.0-exp(-12.*dt)
	_spring -= (235.*_settle+19.*_spring)*dt
	_settle += _spring*dt
	_weight_shift = lerpf(_weight_shift,-.013*amount.x,mix_rate)
	_moving = lerpf(_moving,clampf(covered/(dt*WALK),0,1) if is_on_floor() else 0.,mix_rate)
	_dip = lerpf(_dip,.18 if slow else 0.,mix_rate)


func _footfall(force: float) -> void:
	leg = -leg
	var p := position+Vector3(leg*.126,0,-.065).rotated(Vector3.UP,yaw)
	step.emit(p,get_floor_normal(),leg<0.,floor_is_deck,force)
