extends "res://scripts/frontier/orbit/structure_drawing.gd"
## The Echo armature has its original handle, needle and glove poses.
## Only the pressure layer is used. The tether stays at full world scale.
const Finish := preload("res://scripts/crew/flight_finish.gd")
const Trim := preload("res://scripts/crew/suit_trim.gd")
const GLOVE := "res://assets/hands/echo.glb"
const VIEW := .31
var _root: Node3D
var _visor: Node3D
var _animation: AnimationPlayer
var _trigger: Node3D
var _jets: Array[Node3D] = []
var _winch: Node3D
var _cable: MultiMesh
var _strands: MultiMeshInstance3D
var _clip: StringName
var _press := -1.
var _previous := -1.
var _was_firing := false
var _last_v := Vector3.ZERO
var _throttle := 0.


func install() -> void:
	_root = pivot("SuitView",Vector3.ZERO)
	_visor = Node3D.new()
	_visor.name = "Sleeves"
	_root.add_child(_visor)
	var rig := (load(GLOVE) as PackedScene).instantiate() as Node3D
	_visor.add_child(rig)
	var arm := rig.find_child("Skeleton3D",true,false) as Skeleton3D
	_animation = rig.find_child("AnimationPlayer",true,false) as AnimationPlayer
	_animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for child in arm.get_children():
		var model := child as MeshInstance3D
		if not model:continue
		model.visible = model.name in [&"Pressure",&"Reader",&"Needle",&"Gauntlets"]
		if not model.visible:continue
		model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		model.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		model.ignore_occlusion_culling = true
		model.extra_cull_margin = .87
		model.lod_bias = 1.62+.49*unit.tier
		if model.name == &"Gauntlets":Trim.apply(model,unit.tier)
		Finish.dress(model,unit.tier)
	var hand := BoneAttachment3D.new()
	hand.name = "EVAServiceMount"
	arm.add_child(hand)
	hand.bone_name = &"RightHand"
	_ferrule(hand)
	_thrusters(hand)
	_reel()
	_line()
	_root.hide()


func _ferrule(hand: Node3D) -> void:
	# Hand local +Y leads the fingertips. +Z is the thumb side, visible
	# to the wearer when reading the safety catch. Nothing spans a knuckle.
	hoop(Y*.009,.046,.059,.048,CARBON,UP,20)
	hoop(Y*.009,.056,.062,.025,ORANGE,UP,20)
	for s: float in SIDES:
		hoop(Y*(.009+s*.023),.054,.062,.005,SILVER,UP,20)
	var box := Vector3(.046,.046,.043)
	lid(box,Vector3(.073,.126,.054),.011,GRAPHITE)
	lid(box+Z*.018,Vector3(.069,.103,.038),.014,MICA)
	lid(box+Y*.012+Z*.038,Vector3(.054,.064,.014),.009,CARBON)
	for i in 4:
		block(box+Vector3(-.012+i*.008,.009,.047),Vector3(.004,.024,.004),
			ORANGE if i==3 else LENS)
	block(box+Y*.029+Z*.046,Vector3(.034,.004,.003),STEEL)
	for s: float in SIDES:
		sleeve(box+Vector3(.021*s,-.032,.039),Z,.007,.004,STEEL,6)
		sleeve(box+Vector3(.032*s,.011,.013),Y,.091,.005,COPPER,8)
	var body := Vector3(.055,.117,.034)
	sleeve(body,Y,.112,.026,INK,14)
	sleeve(body,Y,.079,.029,COAT,14)
	sleeve(body+Y*.029,Y,.017,.03,HONEY,14)
	sleeve(body+Y*.067,Y,.027,.021,STEEL,14)
	sleeve(body+Y*.079,Y,.016,.022,CARBON,14)
	hoop(body+Y*.09,.008,.021,.011,COPPER,UP,16)
	for s: float in SIDES:
		var runner := body+X*s*.022+Z*.012
		sleeve(runner+Y*.036,Y,.083,.005,STEEL,8)
		sleeve(runner+Y*.068,Y,.015,.006,ORANGE,8)
	hose([box-X*.034+Y*.006,box-X*.042+Y*.024,body-X*.026,body-X*.021+Y*.046],
		.0036,COPPER,6)
	release("BoltDriver",[],0.,false,unit.signal_paint,hand)
	_trigger = Node3D.new()
	_trigger.name = "Fastener"
	hand.add_child(_trigger)
	sleeve(body+Y*.087,Y,.047,.008,STEEL,10)
	sleeve(body+Y*.113,Y,.016,.009,HONEY,6)
	sleeve(body+Y*.12,Y,.006,.008,LENS,8)
	block(box+Vector3(0.,-.027,.039),Vector3(.031,.009,.008),LENS)
	release("Ratchet",[],0.,false,unit.alert_paint,_trigger)


func _thrusters(hand: Node3D) -> void:
	# Two diverging purge nozzles. Their short translucent plumes respond
	# to acceleration, then decay even while the player continues coasting.
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.albedo_color = Color(.593,.862,1.,.37)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	for s: float in SIDES:
		var nozzle := Vector3(.066,.027,s*.028)
		var axis := Vector3(.784,.325,s*.574).normalized()
		var b := Basis(Quaternion(Y,axis))
		sleeve(nozzle,axis,.052,.012,GRAPHITE,10)
		sleeve(nozzle+axis*.024,axis,.016,.013,SILVER,10)
		sleeve(nozzle+axis*.031,axis,.006,.009,CARBON,10)
		release("GasValve",[],0.,false,null,hand)
		var jet := Node3D.new()
		jet.transform = Transform3D(b,nozzle+axis*.034)
		hand.add_child(jet)
		_jets.append(jet)
		for i in 9:
			var a := Basis(Y,i*TAU/9.).x
			var c := Basis(Y,(i+1)*TAU/9.).x
			var v := _points.size()
			_corner(a*.0052,a,Color.WHITE)
			_corner(c*.0052,c,Color.WHITE)
			_corner(c*.024+Y*.061,c,Color(1,1,1,0))
			_corner(a*.024+Y*.061,a,Color(1,1,1,0))
			_face(v,v+1,v+2,v+3)
		release("ColdGas",[],0.,false,material,jet)
		jet.hide()


func _reel() -> void:
	_winch = Node3D.new()
	_winch.name = "TetherSwivel"
	_root.add_child(_winch)
	# A pivot at the attachment eye lets the drum follow a moving line.
	sleeve(Z*.038,Z,.076,.098,INK,16)
	sleeve(Z*.061,Z,.034,.104,ORANGE,16)
	var reel := Z*.185
	sleeve(reel,X,.191,.109,SEAL,16)
	sleeve(reel,X,.136,.115,TAPE,16)
	for i in 7:sleeve(reel+X*(i-3)*.018,X,.006,.117,COPPER,16)
	for s: float in SIDES:
		var side := reel+X*s*.09
		sleeve(side,X,.027,.142,STEEL,16)
		sleeve(side+X*s*.024,X,.047,.081,CARBON,12)
		sleeve(side+X*s*.049,X,.033,.041,COPPER,8)
		block(Vector3(s*.084,0,.115),Vector3(.041,.104,.187),SILVER)
		block(Vector3(s*.058,0,.306),Vector3(.027,.061,.094),INK)
	sleeve(Z*.341,X,.156,.031,STEEL,12)
	sleeve(Z*.347,X,.086,.037,HONEY,12)
	sleeve(Z*.39,Z,.083,.026,CARBON,10)
	sleeve(Z*.428,Z,.033,.023,LENS,10)
	release("Retractor",[],0.,true,unit.alert_paint,_winch)


func _line() -> void:
	# A single multimesh, no geometry allocation per frame. Subtle
	# alternating ferrules carry the scale even with the Sun behind it.
	sleeve(Vector3.ZERO,Y,1.025,.012,HONEY,8)
	sleeve(Y*.432,Y,.076,.014,GRAPHITE,8)
	sleeve(Y*.476,Y,.021,.014,LENS,8)
	var links := []
	for i in (24 if unit.tier<2 else 36):links.append(Transform3D.IDENTITY)
	_strands = release("SafetyLine",links,0.,false,unit.alert_paint,_root) as MultiMeshInstance3D
	_cable = _strands.multimesh


func _lay(camera: Transform3D, anchor: Vector3, v: Vector3, t: float) -> void:
	var end := camera*Vector3(-.211,-.283,-.031)
	var end_ray := end-anchor
	var length := end_ray.length()
	_winch.visible = length>.491
	_strands.visible = length>.491
	if length<=.491:return
	var direction := end_ray/length
	var up := Y if absf(direction.y)<.94 else X
	_winch.transform = Transform3D(Basis.looking_at(-direction,up),anchor)
	var start := anchor+direction*.439
	var slack := minf((length-.43)*.057,.848)
	var bow := (camera.basis*Vector3(-.19,-.71,.06)-v*.187).slide(direction).limit_length()
	var cross := direction.cross(bow)
	var p := start
	for i in _cable.instance_count:
		var f := (i+1.)/_cable.instance_count
		var drift := bow+cross*.216*sin(t*1.717-f*5.64)
		var q := start.lerp(end,f)+drift*slack*sin(PI*f)
		var b := Basis(Quaternion(Y,p.direction_to(q)))
		var size := Vector3(1.,p.distance_to(q),1.)
		_cable.set_instance_transform(i,Transform3D(b.scaled_local(size),(p+q)*.5))
		p = q


func _pose(t: float, firing: bool, speed: float, dt: float) -> void:
	if firing and not _was_firing:_press = t
	_was_firing = firing
	var elapsed := t-_press
	var mode := &"Build"
	if elapsed>=0. and elapsed<.567 and _press>=0.:mode = &"Place"
	elif not firing and speed>(1.4 if _clip==&"Float" else 2.08):mode = &"Float"
	if mode != _clip:
		_animation.play(mode,.123 if _clip!=&"" else 0.)
		_clip = mode
		if mode!=&"Place":
			_animation.seek(fposmod(t,_animation.current_animation_length),true)
		_animation.advance(0.)
	var span := _animation.current_animation_length
	if mode != &"Place" and span>0. and _animation.current_animation_position+dt>=span:
		_animation.seek(fposmod(_animation.current_animation_position+dt,span),true)
	else:
		_animation.advance(dt)
	if firing:
		_trigger.position = Y*(.006+.006*sin(48.*t))
	else:
		_trigger.position = _trigger.position.move_toward(Vector3.ZERO,.11*dt)
	for i in _jets.size():
		var jet := _jets[i]
		jet.visible = _throttle>.085
		if jet.visible:
			var reach := .17+.82*_throttle*(.86+.14*sin(39.*t+i*2.3))
			jet.scale = Vector3(.841,reach,.841)


func show_suit(camera: Camera3D, anchor: Vector3, velocity: Vector3,
		t: float, firing: bool, active: bool) -> void:
	_root.visible = active
	if not active:
		_previous = -1.
		_press = -1.
		_was_firing = false
		_throttle = 0.
		_clip = &""
		return
	var view := unit.global_transform.affine_inverse()*camera.global_transform
	var spread := tan(deg_to_rad(camera.fov*.5))/tan(deg_to_rad(35.5))
	var size := camera.get_viewport().get_visible_rect().size
	var aspect := clampf(size.x/maxf(1.,size.y)*9./16.,.88,1.075)
	var shape := Vector3(spread*aspect,spread,1.)*VIEW
	_visor.transform = view*Transform3D(Basis.from_scale(shape),Vector3.ZERO)
	var interval := t-_previous
	var dt := interval if _previous>=0. and interval>=0. and interval<=.21 else 0.
	if dt>0.:
		var load_factor := clampf(velocity.distance_to(_last_v)/dt*.268,0.,1.)
		_throttle = lerpf(_throttle,load_factor,1.-exp(-dt*12.))
	elif interval!=0.:_throttle = 0.
	_previous = t
	_last_v = velocity
	_pose(t,firing,velocity.length(),dt)
	_lay(view,unit.to_local(anchor),unit.global_basis.inverse()*velocity,t)
