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
const TUCK_HEIGHT := 1.12
const RADIUS := .341
const MAX_GRADE := 40.
const STEP_HEIGHT := .22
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
var tucked:=false
var pipe_contact:=0.
var vault_available:=false
var _rail_stall:=0.
var line_blocked:=0.
var overhead_cable:=false
var _tuck_for:=0.
var _line_stall:=0.
var _overhead:PhysicsShapeQueryParameters3D
var _shoulders:PhysicsShapeQueryParameters3D
var _pack:=PhysicsShapeQueryParameters3D.new()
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
	floor_snap_length = STEP_HEIGHT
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
	_overhead=_clearance(HEADROOM)
	_shoulders=_clearance(DUCK_HEIGHT)
	# The rectangular service pack rotates up behind the shoulders.
	# Its outer corners clear a diagonal pipe later than the helmet.
	var bag:=BoxShape3D.new()
	bag.size=Vector3(.50,1.08,.50)
	_pack.shape=bag
	_pack.margin=safe_margin
	_pack.collision_mask=collision_mask
	_pack.exclude=[get_rid()]

func _clearance(height:float)->PhysicsShapeQueryParameters3D:
	var query:=PhysicsShapeQueryParameters3D.new()
	var clearance:=CapsuleShape3D.new()
	clearance.radius=RADIUS
	clearance.height=height-TUCK_HEIGHT+2.*RADIUS
	query.shape=clearance
	query.margin=safe_margin
	query.collision_mask=collision_mask
	query.exclude=[get_rid()]
	return query

func _posture(low:bool,tuck:=false)->void:
	if crouched==low and tucked==tuck:return
	crouched=low
	tucked=low and tuck
	pipe_contact=0.
	line_blocked=0.
	_line_stall=0.
	if not low:_tuck_for=0.
	var height:=TUCK_HEIGHT if tucked else DUCK_HEIGHT if low else HEADROOM
	shape.shape.height=height
	shape.position.y=height*.5

func resume_crouch(low:bool,tuck:=false)->void:
	_posture(low,tuck)
	_dip=HEADROOM-(TUCK_HEIGHT if tucked else DUCK_HEIGHT if crouched else HEADROOM)
	_tuck_for=0.
	_line_stall=0.
	_rail_stall=0.
	vault_available=false
	pipe_contact=0.
	line_blocked=0.
	overhead_cable=false

func suit_fold()->Vector2:
	# Use the exact same bend for the sight, the boots and the sun
	# silhouette. Do not feed camera bob back into the knee joints.
	return Vector2(smoothstep(.18,HEADROOM-DUCK_HEIGHT-.045,_dip),
			smoothstep(HEADROOM-DUCK_HEIGHT,HEADROOM-TUCK_HEIGHT-.025,_dip))

func _service_span(body:StaticBody3D,index:int)->bool:
	# Cable drops and their support columns share the same Line body.
	# A vertical pole cannot be cleared by lowering the helmet.
	if not body or body.name!=&"Line":return false
	var part:=body.shape_owner_get_owner(body.shape_find_owner(index)) as CollisionShape3D
	if not part or not part.shape is CapsuleShape3D:return false
	var axis:=part.global_basis.y
	if absf(axis.y)>=.9:return false
	# Aim for the local height of this span. Don't fold the suit for
	# a shin-high tube or the far end of an ascending route.
	var offset:Vector3=global_position-part.global_position
	var half:float=part.shape.height*.5-part.shape.radius
	var along:=clampf(offset.slide(Vector3.UP).dot(axis)/(1.-axis.y*axis.y),-half,half)
	return axis.y*along-offset.y>TUCK_HEIGHT-RADIUS

func _line_overhead(wish:Vector3)->bool:
	# A rounded helmet wedged against a pipe as the ground rises can
	# touch both deck and ceiling in a single slide. Check all contacts,
	# including any that come after the terrain normal in that slide.
	for i in get_slide_collision_count():
		var slide:=get_slide_collision(i)
		for j in slide.get_collision_count():
			var body:=slide.get_collider(j) as StaticBody3D
			if not _service_span(body,slide.get_collider_shape_index(j)):continue
			var height:=slide.get_position(j).y-global_position.y
			if height<=TUCK_HEIGHT-RADIUS:continue
			overhead_cable=body.get_meta(&"power_line",false)
			if not crouched:
				pipe_contact=1.5
				return false
			if wish.normalized().dot(slide.get_normal(j))>=-.015:continue
			# Lower only for a real obstruction. The shoulders and pack
			# retain their full width and both boots stay on the ground.
			_tuck_for=.55
			return tucked
	return false

func _can_rise(test:PhysicsShapeQueryParameters3D,height:float)->bool:
	var space:=get_world_3d().direct_space_state
	test.transform=Transform3D(Basis.IDENTITY,global_position+Vector3.UP*(height-test.shape.height*.5))
	if not space.intersect_shape(test,1).is_empty():return false
	if height<HEADROOM or comfortable:return true
	var facing:=Basis(Vector3.UP,yaw)
	_pack.transform=Transform3D(facing,global_position+facing*Vector3(0.,1.27,.375))
	return space.intersect_shape(_pack,1).is_empty()

func _next_step(planar:Vector3)->void:
	# Bend ahead of a low service run, without steering away from the
	# player's heading on an oblique crossing. The actual movement and
	# both rises still use the solid suit, even if this preview misses.
	var lead:=planar*.22
	var normal:=get_floor_normal()
	if normal.y>.5:lead.y=-normal.dot(lead)/normal.y
	_shoulders.transform=Transform3D(Basis.IDENTITY,global_position+lead+Vector3.UP*(DUCK_HEIGHT-_shoulders.shape.height*.5))
	for hit in get_world_3d().direct_space_state.intersect_shape(_shoulders,4):
		if _service_span(hit.collider as StaticBody3D,hit.shape):
			_tuck_for=.55
			return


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
func _brace(heading: Vector3,probe_only:=false) -> bool:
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
	if crouched:
		# A dropped-in pilot can fold between a machine and a pipe, with
		# no room to swing the pack upright. Check the folded suit on
		# both sides of the lip before committing to a real rail jump.
		var rise:=Vector3.UP*(height+.19)
		if test_move(global_transform,rise):return false
		var step_in:Vector3=across*((side.position-knee).dot(across)+RADIUS)
		if test_move(global_transform.translated(rise),step_in):return false
	if probe_only:return true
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


func _pack_step_clear(lift:Vector3,stride_forward:Vector3)->bool:
	var space:=get_world_3d().direct_space_state
	var facing:=Basis(Vector3.UP,yaw)
	var at:=global_position+facing*Vector3(0.,1.27,.375)
	for motion:Vector3 in [lift,stride_forward,-lift]:
		_pack.transform=Transform3D(facing,at)
		if not space.intersect_shape(_pack,1).is_empty():return false
		_pack.motion=motion
		var fraction:=space.cast_motion(_pack)
		_pack.motion=Vector3.ZERO
		if fraction.is_empty() or fraction[0]<1.:return false
		at+=motion
	return true


func _step_stone(direction:Vector3)->bool:
	# A rounded boot can strike a twelve-centimetre stone at a steeper
	# angle than its top. Only consider the specific streamed clast.
	var rock:CollisionShape3D
	var index:=-1
	var walkable:=cos(floor_max_angle)
	var reach:=0.
	for i in get_slide_collision_count():
		var hit:=get_slide_collision(i)
		for j in hit.get_collision_count():
			var normal:=hit.get_normal(j)
			if normal.y>=walkable:continue
			if not hit.get_collider(j) is StaticBody3D:return false
			var part:=hit.get_collider_shape(j) as CollisionShape3D
			if not part or not part.has_meta(&"clast") or not part.shape is ConvexPolygonShape3D:return false
			if normal.dot(direction)<-.25:
				rock=part
				index=hit.get_collider_shape_index(j)
				# Advance only as far around the boot's lower hemisphere as
				# is needed for a walkable contact, plus a little clearance.
				var radial:=(hit.get_position(j)-global_position).slide(Vector3.UP)
				var gap:=radial.length()-RADIUS*sin(floor_max_angle)
				reach=clampf((gap+.018)/maxf(.25,radial.normalized().dot(direction)),.03,.12)
	if not rock:return false
	var pose:=rock.global_transform
	var highest:=-INF
	for point in rock.shape.points:highest=maxf(highest,(pose*point).y)
	var height:=highest-global_position.y
	if height<=0. or height>STEP_HEIGHT or highest-pose.origin.y>STEP_HEIGHT:return false
	var cap:=Vector3(pose.origin.x,highest+.02,pose.origin.z)
	var ray:=PhysicsRayQueryParameters3D.create(cap,cap-Vector3.UP*(STEP_HEIGHT+.04),collision_mask)
	var top:=get_world_3d().direct_space_state.intersect_ray(ray)
	if not top or top.normal.y<walkable or top.collider!=rock.get_parent() or top.shape!=index:return false
	# Test the entire lift, toe movement and landing before committing any
	# part. The landing must be on this stone, with a walkable normal.
	var lift:=Vector3.UP*(height+safe_margin*2.)
	var toe:=direction*reach
	var raised:=global_transform.translated(lift)
	if test_move(global_transform,lift,null,safe_margin) or test_move(raised,toe,null,safe_margin,true):return false
	var contact:=KinematicCollision3D.new()
	if not test_move(raised.translated(toe),-lift,contact,safe_margin):return false
	if contact.get_collider_shape()!=rock or contact.get_normal().y<walkable:return false
	var shift:=lift+toe+contact.get_travel()
	if shift.y<=0. or shift.y>STEP_HEIGHT or not _pack_step_clear(lift,toe):return false
	global_position+=shift
	_settle-=shift.y*.8
	return true


func travel(dt: float, axes: Vector2, run: bool, jump: bool, slow := false, allow_duck:=false) -> void:
	if _hold: return
	var grounded := is_on_floor()
	pipe_contact=maxf(0.,pipe_contact-dt)
	line_blocked=maxf(0.,line_blocked-dt)
	_tuck_for=maxf(0.,_tuck_for-dt)
	var lowering:=allow_duck and slow and grounded
	# Wait for the visor to lower before committing the smaller volume.
	# A trigger release is a request to straighten, never an override.
	if crouched and grounded:
		if not lowering and _can_rise(_overhead,HEADROOM):_posture(false)
		elif _tuck_for>0. and _dip>HEADROOM-TUCK_HEIGHT-.025:_posture(true,true)
		elif tucked and _tuck_for==0. and _can_rise(_shoulders,DUCK_HEIGHT):_posture(true)
	elif lowering and _dip>HEADROOM-DUCK_HEIGHT-.045:_posture(true)
	if crouched:
		# No buffered jumps under equipment. After releasing Precision
		# the pilot may still push off a checked conveyor with bent knees.
		jump=jump and grounded and allow_duck and not lowering and not comfortable
		slow=true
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
		if crouched and allow_duck and _tuck_for<.10 and planar.length_squared()>.015:
			_next_step(planar)
	else:
		_floor_grace -= dt
		# Turning the suit in flight cannot redirect its centre of mass.
	velocity.x = planar.x
	velocity.z = planar.z
	_jump_window = .15 if jump else maxf(_jump_window-dt,0.)
	var launch:=_jump_window>0. and _floor_grace>0.
	var long_step:=run and not comfortable and not slow and planar.length()>3.5
	if launch and grounded and planar.length()<=WALK+.01:
		var heading:=desired.normalized() if not desired.is_zero_approx() else Vector3.FORWARD.rotated(Vector3.UP,yaw)
		# First spring upward against the guide. The boot pushes
		# across only once it has reached the top of the rail.
		long_step=_brace(heading)
	if crouched and not long_step:_jump_window=0.
	if launch and (not crouched or long_step):
		_jump_window = 0.
		_floor_grace = 0.
		# Once airborne, the impulse is spent. The arc is ballistic.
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
	floor_snap_length = STEP_HEIGHT if grounded else .008
	var fall := -velocity.y
	var before := position
	move_and_slide()
	var check_rail:=false
	if grounded and is_on_floor() and is_on_wall() and not is_on_ceiling():
		var pushing:=desired.length_squared()>.04 and planar.dot(desired)>0. and (position-before).dot(desired)<dt*.45*desired.length_squared()
		if pushing and not comfortable and not crouched and not _jump_in_progress:
			if _step_stone(desired.normalized()):velocity=planar
			elif amount.y<-.25:check_rail=true
		elif pushing and crouched and allow_duck and not comfortable and amount.y<-.25:
			check_rail=true
	# Only offer the actual standing jump when the held direction can
	# clear the lip. Use the same rays as takeoff, without applying a push.
	if check_rail:
		_rail_stall+=dt
		if _rail_stall>=.35:
			_rail_stall=0.
			vault_available=_brace(desired.normalized(),true)
	else:
		_rail_stall=0.
		vault_available=false
	var tight:=false
	if allow_duck and is_on_floor() and (is_on_wall() or is_on_ceiling()):
		tight=_line_overhead(desired)
	var progress:=(position-before).dot(desired)
	var effort:=dt*desired.length_squared()
	_line_stall=_line_stall+dt if tight and progress<effort*.15 else 0.
	if _line_stall>.10:line_blocked=2.
	elif progress>effort*.22:line_blocked=0.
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
	if tucked or _tuck_for>0.:bend=HEADROOM-TUCK_HEIGHT
	_dip = lerpf(_dip,bend,mix_rate)


func _footfall(force: float) -> void:
	leg = -leg
	var p := position+Vector3(leg*.126,0,-.065).rotated(Vector3.UP,yaw)
	step.emit(p,get_floor_normal(),leg<0.,floor_is_deck,force)
