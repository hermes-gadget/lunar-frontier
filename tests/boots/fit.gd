extends SceneTree
## Motion, deck contact, pose continuity and visibility regression.
const Lower := preload("res://scripts/crew/field_lower.gd")
const Engineer := preload("res://scripts/actors/eva.gd")
const Lander := preload("res://scripts/structures/lander.gd")
const House := preload("res://scripts/structures/hearth.gd")
const Solid := preload("res://scripts/structures/solid.gd")
const DT := 1./60.
var actor := Engineer.new()
var eye := Camera3D.new()
var lower := Lower.new()
var lander := Lander.new()
var house := House.new()
var checks := 0
var failed := 0
var steps := 0
var marker := Vector3.ZERO
var left := false
var pulse := false
var worst := 0.
var heel := 0.
var slip := 0.
var largest := 0.
var lowest := INF
var peak_probes := 0
const SLOPE := .826
var slope_knee := 0.
var floor_root := Node3D.new()


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		if failed < 12: push_error(note)


func _observe(enabled := true, room := false) -> void:
	eye.global_transform = actor.eye_transform()
	var location := actor.global_transform
	var state := actor.velocity
	var cadence := actor.stride
	lower.sample(DT,enabled,room)
	check(actor.global_transform == location and actor.velocity == state and actor.stride == cadence,"Lower suit is presentation only")
	check(eye.global_transform.is_equal_approx(actor.eye_transform()),"No camera override")
	if lower.visible:
		peak_probes = maxi(peak_probes,lower.probes)
		check(lower.probes<=6,"Bound probes")
		for leg in lower.legs:
			var pose := lower.rig.get_bone_global_pose(leg.foot)
			check(pose.origin.distance_to(leg.ankle)<.00002,"Foot bone follows solved ankle")
			check(absf(leg.hip.distance_to(leg.knee)-leg.a)<.00002,"Thigh stretch")
			check(absf(leg.ankle.distance_to(leg.knee)-leg.b)<.00002,"Shin stretch")
			check(leg.sole.is_finite() and leg.sole_frame.is_finite(),"Finite pose")
			check(absf(leg.sole_frame.determinant()-1.)<.00002,"Rigid boot")
			var guard := lower.rig.get_bone_global_pose(leg.cap).basis * lower.rig.get_bone_global_rest(leg.cap).basis.inverse()
			var point := leg.knee+guard*Vector3.FORWARD*.136
			var edge := leg.knee+guard*Vector3(.052*leg.side,0.,-.123)
			if Vector2(edge.x,edge.z).length()>Vector2(point.x,point.z).length():
				point=edge
			if actor.position.x>28.:
				slope_knee=maxf(slope_knee,Vector2(point.x,point.z).length())
			largest=maxf(largest,Vector2(point.x,point.z).length())
			if pulse and left==(leg.side<0.):
				var pos := lower.to_global(leg.sole)
				var delta := Vector2(pos.x-marker.x,pos.z-marker.z).length()
				worst = maxf(worst,delta)
				check(delta < .001,"Step origin and tread disagree by %.4f m"%delta)
				check(leg.lift<.001,"Airborne footstep")
				check(leg.contact.visible,"Contact shade on the actual planted boot")
			if leg.lock and leg.phase<=.055 and actor.velocity.length_squared()>.1:
				var stance := lower.to_global(leg.sole)
				var delta := Vector2(stance.x-leg.imprint.x,stance.z-leg.imprint.z).length()
				slip=maxf(slip,delta)
	pulse = false


func _mark(pos: Vector3,_normal: Vector3,is_left: bool,_metal: bool,_intensity: float) -> void:
	left = is_left
	marker = pos
	steps += 1
	pulse = true


func _surface(p: Vector3) -> float:
	if absf(p.x)<1.: return clampf((p.z+12.6)/3.,0.,2.4)
	if absf(p.x-23.)<1.: return .9
	if p.x>28.: return 3.+(p.z+5.)*SLOPE
	return 0.


func _floor_check() -> void:
	for leg in lower.legs:
		for z in [-.158,0.,.158]:
			var p: Vector3 = lower.to_global(leg.sole+leg.sole_frame*Vector3(0.,0.,z))
			var gap := p.y-_surface(p)
			lowest = minf(lowest,gap)
			check(gap>=-.006,"Boot cuts floor at "+str(p)+" / %.4f"%gap)
			if leg.phase<.015:
				heel = maxf(heel,gap)


func _run() -> void:
	root.add_child(floor_root)
	Solid.box(Solid.fixed(floor_root,"Ground"),Vector3(0.,-.1,0.),Vector3(160.,.2,160.))
	var tilt := -atan(SLOPE)
	var slope := Vector3(32.,3.,-5.)-Vector3.UP.rotated(Vector3.RIGHT,tilt)*.1
	Solid.box(Solid.fixed(floor_root,"Slope"),slope,Vector3(9.,.2,8.),tilt)
	root.add_child(lander)
	lander.make()
	lander.set_hatch(1.)
	lander.fit_physics()
	root.add_child(house)
	house.position = Vector3(23.,0.,0.)
	house.make()
	house.set_power(true)
	house.fit_physics()
	root.add_child(actor)
	actor.make()
	actor.step.connect(_mark)
	root.add_child(eye)
	eye.fov = 71.
	lower.setup(actor,eye,0)
	check(not lower.visible,"Inactive on mount")
	var rig := lower.rig
	check(rig.get_bone_count()==11,"Independent pressure pelvis and leg chains")
	check(rig.get_bone_global_rest(rig.find_bone("RightFoot")).origin.is_equal_approx(Vector3(.133,.124,.011)),"Rest datums")
	check(lower.get_parent()==actor,"Follow the actor at full scale")
	var maps: Dictionary = {}
	var mesh := lower._shell.mesh
	check(mesh.get_surface_count()==17,"Single shared pressure layer")
	for i in mesh.get_surface_count():
		var material := mesh.surface_get_material(i) as BaseMaterial3D
		check(material!=null,"Imported PBR material")
		for texture: Texture2D in [material.albedo_texture,material.normal_texture,material.roughness_texture]:
			if texture:
				check(texture.resource_path.begins_with("res://assets/hands/echo_"),"Share Echo texture resources")
				maps[texture.resource_path] = true
	check(maps.size()==9,"Nine original sibling texture maps")
	check(lower.find_children("*","CollisionObject3D",true,false).is_empty(),"No player collisions added")
	await physics_frame
	await physics_frame
	actor.warp(Vector3(0.,2.406,-1.2),0.,-1.5)
	_observe()
	check(lower.visible and lower.probes==4,"Full downward look")
	check(lower._shell.layers&2,"Real lander cabin light layer")
	for q in 4:
		lower.setup(actor,eye,q)
		check(rig==lower.rig,"Keep one suit through detail changes")
		for f: float in [48.,71.,98.]:
			eye.fov=f
			actor.pitch=-1.49
			_observe()
			check(lower.visible,"Look down at boots")
			_floor_check()
			for angle in [-.063,0.,.2,1.49]:
				actor.pitch=angle
				_observe()
				check(not lower.visible and lower.probes==0,"No hidden leg probes")
	actor.pitch=-1.5
	eye.fov=16.
	_observe()
	check(not lower.visible and lower.probes==0,"No boots in optics")
	eye.fov=71.
	_observe(false)
	check(not lower.visible,"Hand setting also covers lower suit")
	actor.seat(true)
	_observe()
	check(not lower.visible and lower.probes==0,"Rover seat occludes EVA suit")
	actor.seat(false)
	_observe()
	check(lower.visible,"Exit the rover")
	var at_ramp := false
	for i in 410:
		await physics_frame
		actor.travel(DT,Vector2.UP,false,false)
		_observe()
		_floor_check()
		if actor.position.z< -7.3 and actor.position.z> -9.:
			at_ramp=true
			for leg in lower.legs:
				if leg.phase<.01:
					check(leg.sole_frame.y.dot(Vector3(0.,3.,-1.).normalized())>.999,"Ramp normal under boot")
	check(at_ramp and actor.position.z< -14.,"Walk the opened hatch and full ramp")
	actor.warp(Vector3(23.,.903,2.6),0.,-1.5)
	for i in 196:
		await physics_frame
		actor.travel(DT,Vector2.UP,false,false,true)
		_observe(true,true)
		_floor_check()
		check(lower._shell.layers&8,"Inside Hearth")
	check(actor.position.y>.89 and actor.position.z<0. and eye.global_position.y<2.37,"Crouch and walk through a real cabin")
	actor.warp(Vector3(-26.,.01,7.),0.,-1.5)
	var flight := false
	for i in 280:
		await physics_frame
		actor.travel(DT,Vector2.UP,true,i==74)
		_observe()
		_floor_check()
		if actor.airborne>.12:
			flight=true
			check(lower.probes==0 and lower.legs[0].lift>.005,"Tuck while ballistic")
			check(not lower.legs[0].contact.visible and not lower.legs[1].contact.visible,"No airborne contact stamp")
	check(flight and actor.airborne==0. and actor.is_on_floor(),"Launch and return")
	for direction in [Vector2.RIGHT,Vector2.LEFT,Vector2.DOWN]:
		for i in 131:
			await physics_frame
			actor.travel(DT,direction,false,false)
			_observe()
			_floor_check()
	check(steps>=30,"Representative test route")
	check(largest<Engineer.RADIUS,"Guard leading edge stays within player on the normal route")
	check(slip<.006,"Grounded shoe remains planted")
	for heading: float in [0.,PI,PI*.5,-PI*.5,PI*.25,-PI*.25,PI*.75,-PI*.75]:
		var origin := Vector3(32.,3.,-5.)
		origin.y += Engineer.RADIUS*(sqrt(1.+SLOPE*SLOPE)-1.)+.004
		actor.warp(origin,heading,-1.5)
		for i in 74:
			await physics_frame
			actor.travel(DT,Vector2.UP,false,false,i>40)
			_observe()
			_floor_check()
			check(actor.is_on_floor() or i<15,"Traverse a steep natural surface")
		if actor.is_on_floor():
			# A projected contact on a plane has the same height as the
			# actual ground. Account for the controller's small margin.
			lower.sample(DT,false,false,true)
			check(not lower.visible and lower.probes==0,"No hidden probe cost for a moving shadow")
			for leg in lower.legs:
				var p:=lower.to_global(leg.sole)
				var gap:=p.y-_surface(p)-leg.lift
				check(gap>=-.002 and gap<.021,"Projected boot height %.4f m"%gap)
	check(largest<Engineer.RADIUS,"Guard clears the steep traverse in all headings")
	check(steps>=35,"Exercise real footfall markers")
	print("Boots   ",checks," checks   ",failed," failures    ",steps," steps    worst strike ",worst," m     slip ",slip," m   minimum clearance ",lowest," m     knee radius ",largest,"   probes ",peak_probes,"  slope radius ",slope_knee)
	actor.free()
	eye.free()
	lander.free()
	house.free()
	floor_root.free()
	quit(int(failed!=0))
