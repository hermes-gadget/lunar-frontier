class_name FieldEngineer
extends CharacterBody3D
## Suited motion in metres and seconds. Feet are the world-space origin.
## Ground impulses, launch and braking are separate from ballistic flight.
signal step(foot: Vector3, normal: Vector3, left: bool, metal: bool, intensity: float)
signal impact(speed: float)
signal push_off
signal rail_miss

const GRAVITY := 1.62
# Ankle-height loose cargo is a foot placement surface and interaction
# target. It cannot catch the full-height capsule in narrow service aisles.
const STEP_CARGO := 8
const WALK := 2.42
const RUN := 4.72
const PRECISE := 1.24
const JUMP := 1.72
const BOUND := 2.12
const RAIL_PUSH := 2.04
const RAIL_REACH := 1.50
const EYE := 1.59
const HEADROOM := 1.9
const DUCK_HEIGHT := 1.25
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
var crouched:=false
var pipe_contact:=0.
var overhead_cable:=false
var _overhead:=PhysicsShapeQueryParameters3D.new()
var _hold := false
var _floor_grace := 0.
var _jump_in_progress := false
# XZ is the committed impulse off a low rail. Y is the height of its lip.
var rail_step := Vector3.ZERO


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
	# Sweep just the part above the shoulders when getting up. Including
	# the boots here would detect the ground on an incline.
	var clearance:=CapsuleShape3D.new()
	clearance.radius=RADIUS
	clearance.height=HEADROOM-DUCK_HEIGHT+2.*RADIUS
	_overhead.shape=clearance
	_overhead.collision_mask=collision_mask
	_overhead.exclude=[get_rid()]

func _posture(low:bool)->void:
	if crouched==low:return
	crouched=low
	if low:pipe_contact=0.
	var height:=DUCK_HEIGHT if low else HEADROOM
	shape.shape.height=height
	shape.position.y=height*.5

func resume_crouch(low:bool)->void:
	_posture(low)
	_dip=HEADROOM-DUCK_HEIGHT if low else 0.
	pipe_contact=0.
	overhead_cable=false

func _line_overhead()->void:
	# A rounded helmet wedged against a pipe as the ground rises can
	# touch both deck and ceiling in a single slide. Check all contacts,
	# including any that come after the terrain normal in that slide.
	for i in get_slide_collision_count():
		var slide:=get_slide_collision(i)
		for j in slide.get_collision_count():
			var body:=slide.get_collider(j) as StaticBody3D
			if not body or body.name!=&"Line":continue
			if slide.get_position(j).y<=global_position.y+DUCK_HEIGHT:continue
			overhead_cable=body.get_meta(&"power_line",false)
			pipe_contact=1.5
			return

func _can_stand()->bool:
	_overhead.transform=Transform3D(Basis.IDENTITY,global_position+Vector3.UP*(HEADROOM-_overhead.shape.height*.5))
	return get_world_3d().direct_space_state.intersect_shape(_overhead,1).is_empty()


func seat(riding: bool) -> void:
	if riding:resume_crouch(false)
	rail_step = Vector3.ZERO
	_jump_in_progress = false
	_hold = riding
	collision_layer = 0 if riding else 2
	collision_mask = 0 if riding else 5
	velocity = Vector3.ZERO
	_jump_window = 0.
	_moving = 0.


func warp(at: Vector3, heading := 0., tilt := -.063) -> void:
	resume_crouch(false)
	rail_step = Vector3.ZERO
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


## Leave enough time above a lip to push a full suit across the track.
## A raised guide offers purchase for a slightly stronger push at takeoff.
static func _vault_speed(height:float)->float:
	return maxf(BOUND,sqrt(2.*GRAVITY*(height+.19)))

## Brace against the actual side of a reachable sled rail. A second ray
## finds its top on grades. High spans, posts and walls stay solid.
func _brace(heading: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var knee := global_position + Vector3.UP*.58
	var side := space.intersect_ray(PhysicsRayQueryParameters3D.create(knee,knee+heading*.87,collision_mask))
	# On a ridge the same open guideway can run at shin height or above
	# the waist. Each probe still has to strike a real conveyor side.
	if side.is_empty():
		for height in [.89,1.12,1.36,.32,.11]:
			knee.y=global_position.y+height
			side=space.intersect_ray(PhysicsRayQueryParameters3D.create(knee,knee+heading*.87,collision_mask))
			if not side.is_empty():break
	if side.is_empty() or not side.collider is StaticBody3D or side.collider.name!=&"Track":
		return false
	var normal:Vector3=side.normal
	if absf(normal.y)>.24 or normal.dot(heading)>-.62:return false
	var across := -Vector3(normal.x,0.,normal.z).normalized()
	var inside:Vector3=side.position+across*.12
	var probe:=Vector3(inside.x,global_position.y+RAIL_REACH+.05,inside.z)
	var top:=space.intersect_ray(PhysicsRayQueryParameters3D.create(probe,inside,collision_mask))
	# At a crossing the higher running surface can belong to the other
	# conveyor. Accept its lip only when both hits are real guideways.
	if top.is_empty() or top.normal.y<.86:return false
	if top.collider!=side.collider and not (top.collider is StaticBody3D and top.collider.name==&"Track"):return false
	var lip:float=top.position.y+.025
	var height:=lip-global_position.y
	if height>RAIL_REACH or height<.01:return false
	var kick:=_vault_speed(height)
	var rise:float=(kick-sqrt(kick*kick-2.*GRAVITY*height))/GRAVITY
	var gap:float=(side.position-knee).dot(across)-RADIUS-.01
	# A very low lip takes little time to reach. Keep the initial stride
	# within walking pace even when the boot starts well back from it.
	var approach:=across*clampf(gap/rise,0.,WALK)
	velocity.x=approach.x
	velocity.z=approach.z
	rail_step=Vector3(across.x*RAIL_PUSH,lip,across.z*RAIL_PUSH)
	return true


func resume_step(saved: Variant) -> void:
	rail_step=Vector3.ZERO
	if not saved is Vector3 or not saved.is_finite() or velocity.y<=0.:return
	if not is_equal_approx(Vector2(saved.x,saved.z).length(),RAIL_PUSH):return
	if saved.y-global_position.y<-.05 or saved.y-global_position.y>RAIL_REACH:return
	rail_step=saved


func travel(dt: float, axes: Vector2, run: bool, jump: bool, slow := false, allow_duck:=false) -> void:
	if _hold: return
	var grounded := is_on_floor()
	pipe_contact=maxf(0.,pipe_contact-dt)
	var lowering:=allow_duck and slow and grounded
	if lowering and _dip>.38:_posture(true)
	elif crouched and not lowering and grounded and _can_stand():_posture(false)
	if crouched:
		slow=true
		jump=false
		_jump_window=0.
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
		if grounded and planar.length()<=WALK+.01:
			var heading:=desired.normalized() if not desired.is_zero_approx() else Vector3.FORWARD.rotated(Vector3.UP,yaw)
			# First spring upward against the guide. The boot pushes
			# across only once it has reached the top of the rail.
			long_step=_brace(heading)
		var speed:=BOUND if long_step else JUMP
		if rail_step!=Vector3.ZERO:speed=_vault_speed(rail_step.y-global_position.y)
		velocity.y = speed - .5*GRAVITY*dt
		_spring += .224
		_jump_in_progress = true
		push_off.emit()
	elif grounded:
		velocity.y = 0.
	else:
		velocity.y -= GRAVITY*dt
	if rail_step!=Vector3.ZERO:
		if velocity.y<=0. or is_on_ceiling():
			rail_step=Vector3.ZERO
		elif global_position.y>=rail_step.y:
			velocity.x=rail_step.x
			velocity.z=rail_step.z
			step.emit(global_position+Vector3(velocity.x,0.,velocity.z)*.23,Vector3.UP,leg<0.,true,.85)
			rail_step=Vector3.ZERO
	floor_snap_length = .22 if grounded else .008
	var fall := -velocity.y
	var before := position
	move_and_slide()
	if allow_duck and not crouched and is_on_floor() and (is_on_wall() or is_on_ceiling()):
		_line_overhead()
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
		if body: floor_is_deck = body.name in [&"SealedWalls",&"LandingGear",&"Causeway",&"Deck",&"Track"]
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
	var bend:=HEADROOM-DUCK_HEIGHT if crouched or lowering else .18 if slow else 0.
	_dip = lerpf(_dip,bend,mix_rate)


func _footfall(force: float) -> void:
	leg = -leg
	var p := position+Vector3(leg*.126,0,-.065).rotated(Vector3.UP,yaw)
	step.emit(p,get_floor_normal(),leg<0.,floor_is_deck,force)
