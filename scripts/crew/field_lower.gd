extends Node3D
## First-person Traverse boots. Presentation follows the engineer's gait
## and footprint markers. The controller never alters the player or ground.

const Engineer := preload("res://scripts/actors/eva.gd")
const Hands := preload("res://scripts/crew/field_hands.gd")
const ASSET := "res://assets/hands/boots.glb"
const ANKLE := Vector3(0.,.124,.066)
const PROBE := .147
const SHOE_GAP := .002

class Leg:
	var side := 0.
	var upper := -1
	var lower := -1
	var cap := -1
	var foot := -1
	var toe := -1
	var femur := Vector3.ZERO
	var tibia := Vector3.ZERO
	var hip_delta := Vector3.ZERO
	var a := 0.
	var b := 0.
	var hip := Vector3.ZERO
	var knee := Vector3.ZERO
	var ankle := Vector3.ZERO
	var sole := Vector3.ZERO
	var sole_frame := Basis.IDENTITY
	var contact := MeshInstance3D.new()
	var ink := StandardMaterial3D.new()
	var phase := 0.
	var imprint := Vector3.ZERO
	var lock := false
	var lift := 0.
	var toe_roll := 0.

var rig: Skeleton3D
var legs: Array[Leg] = []
var probes := 0
var _actor: Engineer
var _eye: Camera3D
var _shell: MeshInstance3D
var _trim: MeshInstance3D
var _uniform: MeshInstance3D
var _shadow: Node3D
var _outline: Skeleton3D
var _arms: Skeleton3D
var _leg_bones := PackedInt32Array()
var _arm_bones := PackedInt32Array()
var _indoors := false
var _pelvis := -1
var _rest: Array[Transform3D] = []
var _ray := PhysicsRayQueryParameters3D.new()
var _lander := false
var _grade := 0.
var _space: PhysicsDirectSpaceState3D
var _posing:=false
var _projection:=false
var fold:=Vector2.ZERO
var _facing := Transform3D.IDENTITY


func setup(actor: Engineer, camera: Camera3D, quality := 2) -> void:
	if _actor and _actor != actor and _actor.step.is_connected(_planted):
		_actor.step.disconnect(_planted)
	_actor = actor
	if not actor.step.is_connected(_planted):
		actor.step.connect(_planted)
	_eye = camera
	if not get_parent():
		actor.add_child(self)
	elif get_parent() != actor:
		reparent(actor,false)
	if not rig:
		var packed := load(ASSET) as PackedScene
		var suit := packed.instantiate() as Node3D
		add_child(suit)
		rig = suit.find_child("Skeleton3D",true,false) as Skeleton3D
		_shell = suit.find_child("Pressure",true,false) as MeshInstance3D
		_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_shell.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_shell.ignore_occlusion_culling = true
		_shell.extra_cull_margin = .62
		# Camera arms are compressed to fit the capsule. A separate real-size
		# silhouette follows both rigs and never occludes the interior camera.
		_shadow=(load(Hands.DAYWEAR) as PackedScene).instantiate()
		_shadow.hide()
		actor.add_child(_shadow)
		_outline=_shadow.find_child("Skeleton3D",true,false) as Skeleton3D
		for mesh:MeshInstance3D in _outline.find_children("*","MeshInstance3D",true,false):
			mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			mesh.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
			mesh.layers=1 | 8
			mesh.extra_cull_margin=.67
		Hands.Deck.player(_outline.get_node("WorkHands") as MeshInstance3D)
		_uniform=Hands.day_layer(_shadow,"DayShift",rig)
		_uniform.hide()
		_leg_bones=_mapping(rig)
		_pelvis = rig.find_bone(&"Pelvis")
		for i in rig.get_bone_count():
			_rest.append(rig.get_bone_global_rest(i))
		var shade := _occlusion()
		for side in [-1.,1.]:
			var leg := Leg.new()
			var prefix := "Left" if side < 0. else "Right"
			leg.side = side
			leg.upper = rig.find_bone(prefix+"Thigh")
			leg.lower = rig.find_bone(prefix+"Shin")
			leg.cap = rig.find_bone(prefix+"Kneecap")
			leg.foot = rig.find_bone(prefix+"Foot")
			leg.toe = rig.find_bone(prefix+"Toe")
			leg.hip_delta = _rest[leg.upper].origin-_rest[_pelvis].origin
			leg.femur = _rest[leg.lower].origin-_rest[leg.upper].origin
			leg.tibia = _rest[leg.foot].origin-_rest[leg.lower].origin
			leg.a = leg.femur.length()
			leg.b = leg.tibia.length()
			leg.ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			leg.ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			leg.ink.vertex_color_use_as_albedo = true
			leg.ink.cull_mode = BaseMaterial3D.CULL_DISABLED
			leg.contact.mesh = shade
			leg.contact.name = prefix+"Contact"
			leg.contact.material_override = leg.ink
			leg.contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			leg.contact.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			add_child(leg.contact)
			legs.append(leg)
		hide()
	if _shadow.get_parent()!=actor:_shadow.reparent(actor,false)
	for child in _eye.get_children():
		if child is Hands and child.skeleton:
			_arms=child.skeleton
			_arm_bones=_mapping(_arms,true)
			break
	_ray.exclude = [actor.get_rid()]
	set_detail(quality)


func set_detail(quality: int) -> void:
	if _shell:
		_shell.lod_bias = 1.15+.44*clampi(quality,0,3)
		_uniform.lod_bias=_shell.lod_bias
		Hands.Coatings.dress(_shell,quality)
		_trim=Hands.Trim.apply(_shell,quality,true)
		Hands.Coatings.dress(_uniform,quality)


func _mapping(source:Skeleton3D,exclude_hips:=false)->PackedInt32Array:
	var mapping:=PackedInt32Array()
	for i in source.get_bone_count():
		var key:=source.get_bone_name(i)
		if exclude_hips and key==&"Pelvis":continue
		var target:=_outline.find_bone(key)
		if target>=0:mapping.append_array([i,target])
	return mapping


func _shadow_pose(source:Skeleton3D,mapping:PackedInt32Array)->void:
	for i in range(0,mapping.size(),2):
		_outline.set_bone_pose(mapping[i+1],source.get_bone_pose(mapping[i]))


static func _occlusion() -> ArrayMesh:
	# Sole-shaped ambient occlusion. A very small soft edge makes the
	# tread read as loaded even on Low with ambient occlusion disabled.
	var points := PackedVector3Array()
	var colours := PackedColorArray()
	var indices := PackedInt32Array()
	const SEGMENTS := 28
	var bands := [0.,.42,.61,.74,.86,1.]
	var depth := [.9,.86,.69,.34,.10,0.]
	for i in bands.size():
		for j in SEGMENTS:
			var a := TAU*j/SEGMENTS
			var x := signf(cos(a))*pow(absf(cos(a)),.73)
			var z := signf(sin(a))*pow(absf(sin(a)),.73)
			var w := .125-.017*smoothstep(.0,.6,z)
			points.append(Vector3(x*w,0.,z*.227)*bands[i])
			colours.append(Color(.024,.027,.032,depth[i]))
			if i > 0:
				var first := j+SEGMENTS*i
				var second := (j+1)%SEGMENTS+SEGMENTS*i
				indices.append_array([first-SEGMENTS,first,second])
				if i>1: indices.append_array([first-SEGMENTS,second,second-SEGMENTS])
	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh


func _planted(foot: Vector3, _normal: Vector3, left: bool, _metal: bool, _intensity: float) -> void:
	if not _posing: return
	var leg := legs[0 if left else 1]
	leg.imprint = foot
	leg.lock = true


func sample(_dt: float, enabled: bool, room := false, project_body := false, survey := false) -> void:
	probes = 0
	if not _actor or not _eye or _actor.collision_mask == 0:
		if _shadow:_shadow.visible=false
		_posing=false
		hide()
		return
	var down := rad_to_deg(asin(clampf(_eye.global_basis.z.y,-1.,1.)))
	var draw_feet:=enabled and _eye.fov>=36. and down>=1. and down+.5*_eye.fov>=59.
	var entering := not _posing
	if _indoors!=room:
		_indoors=room
		_shell.visible=not room
		_uniform.visible=room
		_uniform.layers=1 | 8
	var project_cabin:=room and enabled and not project_body
	_shadow.visible=project_cabin
	_posing=draw_feet or project_body or project_cabin
	_projection=not draw_feet and not survey
	if not draw_feet:hide()
	if not _posing:return
	var appeared:=draw_feet and not visible
	basis = Basis(Vector3.UP,_actor.yaw)
	_facing = global_transform
	_ray.collision_mask = _actor.collision_mask | Engineer.STEP_CARGO
	_space = get_world_3d().direct_space_state
	_lander = false
	var velocity := _facing.basis.transposed()*_actor.velocity
	velocity.y = 0.
	var speed := velocity.length()
	var stride := lerpf(.91,2.06,smoothstep(1.,Engineer.RUN,speed))
	var direction := velocity.normalized()
	var dip := Engineer.EYE - (_actor.eye_transform().origin.y-_actor.position.y)
	var crouch := smoothstep(.034,.175,dip)
	fold=_actor.suit_fold()
	var floating := smoothstep(.007,.21,_actor.airborne)
	var motion := clampf(_actor.view_motion,0.,1.)
	var run := smoothstep(Engineer.WALK,Engineer.RUN,speed)
	var weight := smoothstep(.025,.89,speed)
	var u := fposmod(_actor.stride,1.)
	_grade = 1.-smoothstep(.78,.93,_actor.get_floor_normal().y) if _actor.is_on_floor() else 0.
	var hips := Vector3(0.,.979-.081*crouch,.166+.010*crouch-.004*_grade)
	# Settle onto the heels for a service crossing. Both legs still
	# solve to their own planted ankles, including on a cross grade.
	hips.y-=.503*fold.x+.080*fold.y
	hips.z+=.044*fold.x+.027*fold.y
	hips.x = (.008-.004*_grade)*_actor.leg*weight*sin(PI*u)*motion
	hips.y -= (.007+.006*cos(TAU*u))*weight*motion
	for leg in legs:
		var phase := u if _actor.leg == leg.side else u+1.
		leg.phase = phase
		if entering or phase >= .33 or _actor.airborne > 0. or weight < .05:
			leg.lock = false
		_position_foot(leg,stride,direction,weight,run,floating,motion)
		# Lower the hips when the ground falls away under a planted foot.
		# The lengths of both suit segments are preserved on slopes.
		var delta := hips+leg.hip_delta-leg.ankle
		var reach := leg.a+leg.b-.002
		var rise := sqrt(maxf(0.,reach*reach-delta.x*delta.x-delta.z*delta.z))
		hips.y = minf(hips.y,leg.ankle.y+rise-leg.hip_delta.y)
	var root_pose := Transform3D(_rest[_pelvis].basis,hips)
	rig.set_bone_pose(_pelvis,root_pose)
	for leg in legs:
		_pose(leg,root_pose)
	if project_cabin:
		_shadow.basis=basis
		_shadow_pose(rig,_leg_bones)
		if is_instance_valid(_arms):_shadow_pose(_arms,_arm_bones)
	_shell.layers = 1 | Hands.GLOVE_MASK | (8 if room else 0) | (2 if _lander else 0)
	if _trim and _trim.visible and _trim.layers!=_shell.layers:_trim.layers=_shell.layers
	_space = null
	if appeared:
		show()
		reset_physics_interpolation()


func _probe(at: Vector3) -> Plane:
	_ray.from = _facing*(at+Vector3.UP*.35)
	_ray.to = _facing*(at-Vector3.UP*.44)
	probes += 1
	var hit := _space.intersect_ray(_ray)
	if hit.is_empty(): return Plane()
	var normal: Vector3 = _facing.basis.transposed()*hit.normal
	if normal.y < .62: return Plane()
	var point: Vector3 = _facing.affine_inverse()*hit.position
	if hit.collider is Node3D and hit.collider.name == &"LandingGear":
		_lander = _lander or hit.collider.to_local(hit.position).z > -5.45
	return Plane(normal,point)


func _y_at(plane: Plane, at: Vector3) -> float:
	return (plane.d-plane.normal.x*at.x-plane.normal.z*at.z)/plane.normal.y


func _surface(at: Vector3) -> Plane:
	# A shadow can follow the normal measured by the movement controller.
	# At a grade the bottom of the capsule is above the tangent plane by
	# r * (1/cos(angle) - 1). The helmet and mast use exact probes.
	if _projection:
		if not _actor.is_on_floor():return Plane()
		var plane:=_facing.basis.transposed()*_actor.get_floor_normal()
		return Plane(plane,Engineer.RADIUS*(plane.y-1.))
	# Two probes span the real 321 mm boot. The occasional third sample
	# handles the top of the ramp where one end has crossed onto the deck.
	var toe := at+Vector3.FORWARD*PROBE
	var heel := at+Vector3.BACK*PROBE
	var a := _probe(toe)
	var b := _probe(heel)
	if a.normal.y<=0. and b.normal.y<=0.: return Plane()
	if a.normal.y<=0.: return b
	if b.normal.y<=0.: return a
	var y0 := _y_at(a,toe)
	var y1 := _y_at(b,heel)
	var crossfall := .5*(a.normal.x/a.normal.y+b.normal.x/b.normal.y)
	var slope := clampf((y0-y1)/(2.*PROBE),-.85,.85)
	var n := Vector3(crossfall,1.,slope).normalized()
	var height := (y0+y1)*.5
	if a.normal.dot(b.normal) < .995 or absf(_y_at(a,at)-_y_at(b,at)) > .01:
		var centre := _probe(at)
		if centre.normal.y > 0.:
			height = maxf(height,_y_at(centre,at))
	return Plane(n,at+Vector3.UP*height)


func _position_foot(leg: Leg, stride: float, direction: Vector3, weight: float, run: float, floating: float, motion: float) -> void:
	var lock := .119/stride
	var arc := clampf((leg.phase-lock)/(2.-lock),0.,1.)
	var travel := -.119
	if leg.phase <= lock:
		# Reverse the distance travelled since this same footprint was made.
		travel = -leg.phase*stride
	elif arc < .28:
		travel -= .085*(1.-pow(1.-arc/.28,2.))
	elif arc < .82:
		travel = lerpf(-.204,.087,smoothstep(.28,.82,arc))
	else:
		travel = .087*(1.-smoothstep(.82,1.,arc))
	travel = lerpf(weight*travel,-.083*leg.side,floating)
	# On a steep traverse keep the leading leg nearer the body's centre.
	# A reduced swing avoids overstretching the downhill leg and forces
	# less bend in the uphill knee while preserving each actual strike.
	var grade := _grade
	if travel>0.: travel *= 1.-grade
	var base := Vector3(leg.side*(.126+.021*fold.x),0.,-.065)+direction*travel
	if leg.lock:
		var anchor := _facing.affine_inverse()*leg.imprint
		anchor.y = 0.
		if anchor.distance_to(base) < .145:
			base = base.lerp(anchor,1.-smoothstep(lock,.33,leg.phase))
		else:
			leg.lock = false
	base.x = leg.side*clampf(base.x*leg.side,.088,.187)
	# Tuck the leading toe behind the capsule near a wall.
	var outer := absf(base.x)+.065
	var limit := sqrt(maxf(0.,.334*.334-outer*outer))-.16
	# A trailing heel sweeps farther backwards when walking uphill.
	var heel_limit := minf(limit,.077-.68*(absf(base.x)-.126)-.023*grade)
	base.z = clampf(base.z,-limit,heel_limit)
	var floor_plane := Plane()
	if _actor.airborne < .07: floor_plane = _surface(base)
	var supported := floor_plane.normal.y>.62
	if not supported: floor_plane = Plane(Vector3.UP,0.)
	var height := _y_at(floor_plane,base)
	var flex := sin(arc*PI)
	var swing := weight*flex*(.058+.047*run)*(.58+.42*motion)*(1.-.78*grade)
	var tilt := -.127*sin(arc*TAU)*weight*motion*(1.-.79*grade)
	leg.lift = lerpf(swing,.071+.044*leg.side*motion,floating)
	# Let the toe hinge unload on push-off. Fade before ground contact
	# and in flight, where the entire boot hangs from the ankle.
	leg.toe_roll=maxf(0.,-tilt)*.81*smoothstep(.009,.041,leg.lift)*(1.-floating)
	tilt = lerpf(tilt,-.19*leg.side*motion,floating)
	var slope := Basis(Quaternion(Vector3.UP,floor_plane.normal))
	var splay := Basis(Vector3.UP,-(.045+.11*fold.x)*leg.side)
	leg.sole_frame = slope*splay*Basis(Vector3.RIGHT,tilt)
	leg.sole = base+Vector3.UP*(height+SHOE_GAP+leg.lift+.16*absf(sin(tilt)))
	leg.ankle = leg.sole+leg.sole_frame*ANKLE
	leg.contact.visible = supported and leg.lift < .058 and _actor.airborne<=.01
	if leg.contact.visible:
		var opacity := .58*(1.-smoothstep(0.,.058,leg.lift))
		leg.ink.albedo_color = Color(1.,1.,1.,opacity)
		var sole_scale:=Vector3(.75,1.,.88) if _indoors else Vector3.ONE
		leg.contact.transform = Transform3D(slope*splay*Basis.from_scale(sole_scale),base+Vector3.UP*(height+.011))


func _pose(leg: Leg, pelvis: Transform3D) -> void:
	leg.hip = pelvis.origin+leg.hip_delta
	var segment := leg.ankle-leg.hip
	var distance := segment.length()
	var axis := segment/distance
	var folded := 1.-smoothstep(.49,.603,leg.hip.y-leg.ankle.y)
	# A deep squat brings both knees outside the chest plate.
	var outside := Vector3(leg.side*(.025-.103*folded-.07*_grade+.27*fold.x),0.,-1.)
	var pole := (outside-axis*outside.dot(axis)).normalized()
	var advance := (leg.a*leg.a-leg.b*leg.b+distance*distance)/(2.*distance)
	leg.knee = leg.hip+axis*advance+pole*sqrt(maxf(0.,leg.a*leg.a-advance*advance))
	var a := Quaternion(leg.femur.normalized(),(leg.knee-leg.hip).normalized())
	var b := Quaternion(leg.tibia.normalized(),(leg.ankle-leg.knee).normalized())
	var thigh := Transform3D(Basis(a)*_rest[leg.upper].basis,leg.hip)
	var shin := Transform3D(Basis(b)*_rest[leg.lower].basis,leg.knee)
	var cap := Transform3D(Basis(a.slerp(b,.5))*_rest[leg.cap].basis,leg.knee)
	var boot := Transform3D(leg.sole_frame*_rest[leg.foot].basis,leg.ankle)
	rig.set_bone_pose(leg.upper,pelvis.affine_inverse()*thigh)
	rig.set_bone_pose(leg.lower,thigh.affine_inverse()*shin)
	rig.set_bone_pose(leg.cap,thigh.affine_inverse()*cap)
	rig.set_bone_pose(leg.foot,shin.affine_inverse()*boot)
	var toe:=rig.get_bone_rest(leg.toe)
	toe.basis=_rest[leg.foot].basis.inverse()*Basis(Vector3.RIGHT,leg.toe_roll)*_rest[leg.toe].basis
	rig.set_bone_pose(leg.toe,toe)
