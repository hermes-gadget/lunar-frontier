extends Node3D
## View of the station population. Only build the nearby Traverse rigs.
## These jobs, identities and gait phases never mutate the colony clock.
const Frame := preload("res://scripts/frontier/orbit/wheel_frame.gd")
const Rig := preload("res://scripts/crew/crew_art.gd")
const Sleeves := preload("res://scripts/frontier/crew/sleeves.gd")
const Portrait := preload("res://scripts/frontier/crew/portrait.gd")
const Rest := preload("res://scripts/frontier/crew/rest.gd")
const Livery := preload("res://scripts/frontier/crew/livery.gd")
const TYPES := [&"inez",&"sam",&"noor"]
const TEAMS := [2,3,9,6]
const Y := Vector3.UP
const Z := Vector3.BACK
var _count := 0
var _tier := 0
var _quarters: Array[Node3D] = []
var _active := {}
var _hull: GeometryInstance3D


func place(root: Node3D, quality: int) -> void:
	name = "Residents"
	root.add_child(self)
	_hull = root.get_node("WheelPressureShell") as GeometryInstance3D
	_tier = quality
	for title: String in Frame.NAMES:
		var quarter := Node3D.new()
		quarter.name = title.capitalize()
		add_child(quarter)
		_quarters.append(quarter)
		quarter.hide()


func population(n: int) -> void:
	_count = clampi(n,0,12)
	for i in 4:_quarters[i].visible = _count > 3*i
	for id: int in _active.keys():
		if id>=_count:_remove(id)


func _remove(id: int) -> void:
	var actor: Rig = _active[id].rig
	actor.get_parent().remove_child(actor)
	actor.queue_free()
	_active.erase(id)


func _make(id: int) -> void:
	var team := floori(id/3.)
	var member := id%3
	var slot := (team+member)%3
	var actor := Rig.new()
	actor.name = "Watch"+str(id+1)
	actor.configure(TYPES[slot],true)
	_quarters[team].add_child(actor)
	Sleeves.new().fit(actor,slot)
	var rest := Rest.new()
	actor.skeleton.add_child(rest)
	var head := Portrait.new().install(actor.skeleton,slot)
	rest.setup(slot,head)
	rest.passenger = member == 1
	Livery.fit(actor,head,TEAMS[team],member,false,id+1)
	var state := {"post":{"lounge":member==1},"elapsed":0.,"timer":31.,"seat":1.}
	_active[id] = {"rig":actor,"rest":rest,"state":state,"action":&"","mask":0}


func _walker(start: int, t: float) -> Dictionary:
	# Walk four deck facets, pause to check a watch, then turn and return.
	# Follow the actual flats underfoot, smoothing only the shoulder roll.
	var turn := fposmod(t,36.)
	var returning := turn >= 18.
	var phase := fposmod(turn,18.)
	var steps := clampf((phase-1.)/9.2,0.,1.)*4.
	var offset := 4.-steps if returning else steps
	var i := roundi(offset)
	var span := 2.*Frame.FLOOR*tan(Frame.PITCH*.5)
	var relative := offset-i
	# The torso rolls continuously. Add only the sole clearance needed
	# at a change of deck angle, over a 46 cm half stride.
	var rise := .008+.46*sin(absf(relative)*Frame.PITCH)
	var origin := Frame.pose(start+i,-1.956,rise)*Vector3(relative*span,0.,0.)
	var amount := smoothstep(0.,1.,phase)-smoothstep(10.2,11.2,phase)
	# Turn into the aisle when stopped. Both walking directions are unchanged.
	var yaw := PI+(-1. if returning else 1.)*amount*PI*.5
	var facing := Basis(Z,offset*Frame.PITCH)*Frame.pose(start).basis*Basis(Y,yaw)
	var activity := &"idle"
	if phase>1. and phase<10.2:activity = &"walk"
	elif phase>=11.3 and returning:activity = &"inspect"
	return {"pose":Transform3D(facing,origin),"mode":activity}


func _post(id: int, t: float, powered: bool) -> Dictionary:
	var base := 24*floori(id/3.)
	if id%3 == 0:
		var key_plane := .916+.022*.5
		var contact: Vector2 = Rest.SURFACES.workbench
		var marker := Frame.pose(base+6,-2.418+contact.y,key_plane-contact.x)
		return {"pose":marker,"mode":&"operate" if powered else &"idle"}
	if id%3 == 1:
		return {"pose":Frame.pose(base+10,2.323,.024),"mode":&"seated"}
	return _walker(base+14,t+id*1.38)


func _listener(actor: Rig, eyes: Vector3, t: float) -> Vector3:
	# Ease a seated glance in at the edge of the aisle. Hold the normal
	# wrist-check trajectory and look straight ahead between visitors.
	var head := actor.skeleton.to_local(eyes)
	var facing := smoothstep(.12,1.,-head.z-.66*absf(head.x))
	var close := 1.-smoothstep(2.55,3.63,head.distance_to(Y*1.23))
	var weight := facing*close
	if weight <= .001:return Vector3.INF
	var neutral := Vector3(.17*sin(t*.8),1.25,-1.3)
	return actor.skeleton.to_global(neutral.lerp(head,weight))


func _present(id: int, pose: Dictionary, t: float, eyes: Vector3) -> void:
	var record: Dictionary = _active[id]
	var actor: Rig = record.rig
	var rest: Rest = record.rest
	var state: Dictionary = record.state
	var fresh: bool = record.action == &""
	actor.transform = pose.pose
	if record.action != pose.mode or record.mask != _hull.layers:
		actor.set_activity(pose.mode,1.139 if pose.mode==&"walk" else 0.)
		# New rigs can appear after the orbital camera has isolated the
		# station. Copy the actual field mask, including portrait and gear.
		record.action = pose.mode
		record.mask = _hull.layers
		for model: GeometryInstance3D in actor.find_children("*","GeometryInstance3D",true,false):
			model.layers = _hull.layers
			if _tier<2:model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	state.elapsed = t+id*2.81
	rest.station = "workbench" if id%3 == 0 else ""
	var focus := Vector3.INF
	if pose.mode == &"idle" and Livery.Acknowledge.in_front(actor.to_local(eyes)):
		actor.set_look_target(eyes)
	else:
		actor.clear_look_target()
		if pose.mode == &"seated":focus = _listener(actor,eyes,state.elapsed)
	rest.sample(actor,state,focus,null)
	if fresh:actor.reset_physics_interpolation()


func sample(t: float, powered: bool) -> void:
	if not _count or not is_inside_tree():return
	var camera := get_viewport().get_camera_3d()
	if not camera:return
	var observer := to_local(camera.global_position)
	var range_limit := 20. if _tier<2 else 28.
	var uploaded := false
	for id in _count:
		var post := _post(id,t,powered)
		var foot: Vector3 = post.pose.origin
		var tracked := _active.has(id)
		if observer.distance_to(foot)>range_limit+(3. if tracked else 0.):
			if tracked:_remove(id)
			continue
		if not tracked:
			if uploaded:continue
			_make(id)
			uploaded = true
		_present(id,post,t,camera.global_position)
