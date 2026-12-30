extends RefCounted
## One pool for the entire yard. All trajectories are evaluated by the GPU
## from shaft time, so a pause, replay or restored site has no particle clock.
const Rim:=preload("res://scripts/world/rim_light.gd")
const BALLISTICS:=preload("res://scripts/frontier/industry/cuttings.gdshader")
const LIMIT:=[0,0,1,3,4]
const COUNT:=[0,0,16,36,56]
const REACH:=[0.,0.,10.,16.,21.]
const JOIN:=["manifold","heat_pipe","radiator","drum","railstock","truss","chassis","tank","adapter","chamber"]
const TURN:=["assembler","impeller","coupling","pump","drive","gear","axle","rim","suspension","turbopump","injector","rotor","valves"]
enum { SOIL, FROST, BORE, ICE_BORE, TURNING, WELD }
var _density:=0
var _batch:MultiMesh
var _slots:Array[MultiMeshInstance3D]=[]
var _sites:Array[Dictionary]=[]
var _active:Array[Dictionary]=[]


func configure(level:int)->void:
	var cap:=4 if RenderingServer.get_current_rendering_method()=="forward_plus" else 2
	var density:=clampi(level,0,cap)
	if _density==density:return
	_density=density
	for slot in _slots:slot.free()
	_slots.clear()
	_batch=null


func survey(stations:Dictionary,eye:Vector3)->void:
	_sites.clear()
	_active.clear()
	if _density<2:return
	# Include the full 20 m streaming interval and the cutter's overhang.
	for entry:Dictionary in stations.values():
		var m:Dictionary=entry.model
		if m.kind not in ["digger","bore","assembler"] or eye.distance_squared_to(m.pos)>45.*45.:continue
		var rig:Node3D=entry.rig
		var at:=Vector3.ZERO
		if m.kind=="digger":at=rig.rest.CutterWheel+Vector3(.11,-.825,-.09)
		if m.kind=="assembler":at=rig.rest.ToolContact
		_sites.append({"m":m,"rig":rig,"pose":rig.transform*Transform3D(Basis.IDENTITY,at),"distance":0.,"mode":0})


static func operation(m:Dictionary)->int:
	if not m.running or not m.enabled or not m.powered or m.tripped or not m.commissioned:return -1
	if m.kind=="digger":return FROST if m.ore=="ice" else SOIL
	if m.kind=="bore":return ICE_BORE if m.ore=="ice" else BORE
	# No flying metal for sensors, soft goods, medical packs or inspection.
	if m.kind!="assembler" or m.progress<.08 or m.progress>.87:return -1
	if m.recipe in JOIN:return WELD
	if m.recipe in TURN:return TURNING
	return -1


func _drawing()->MultiMesh:
	var batch:=MultiMesh.new()
	var die:=BoxMesh.new()
	var finish:=ShaderMaterial.new()
	finish.shader=BALLISTICS
	die.material=finish
	batch.mesh=die
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.instance_count=COUNT[_density]
	# Per-chip ballistic parameters. A private sequence avoids changing
	# the global RNG or interacting with generation and production.
	var rng:=RandomNumberGenerator.new()
	rng.seed=32859
	for i in batch.instance_count:
		batch.set_instance_transform(i,Transform3D.IDENTITY)
		batch.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	return batch


func update(view:Node3D,eye:Vector3,pending:float)->void:
	if _density<2:return
	_active.clear()
	var reach:float=REACH[_density]
	for site in _sites:
		var mode:=operation(site.m)
		if mode<0:continue
		var distance:=eye.distance_to(site.pose.origin)
		if distance>=reach:continue
		site.distance=distance
		site.mode=mode
		_active.append(site)
	if _active.size()>LIMIT[_density]:
		_active.sort_custom(func(a,b):return a.distance<b.distance)
	var count:=mini(_active.size(),LIMIT[_density])
	for i in count:
		var site:=_active[i]
		if i==_slots.size():
			if not _batch:_batch=_drawing()
			var emitter:=MultiMeshInstance3D.new()
			emitter.multimesh=_batch
			emitter.custom_aabb=AABB(Vector3(-2.,-.65,-4.),Vector3(4.,2.,8.))
			emitter.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			emitter.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
			emitter.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
			view.add_child(emitter)
			_slots.append(emitter)
		var slot:=_slots[i]
		if slot.transform!=site.pose:slot.transform=site.pose
		slot.layers=Rim.INDIRECT if site.rig.get_meta(&"in_terrain_shadow",false) else Rim.DIRECT
		var time:float=site.m.shaft+pending
		var phase:=fmod(time+float(site.m.id%17)*.089,1.)
		var fade:=1.-smoothstep(reach*.73,reach,site.distance)
		slot.set_instance_shader_parameter(&"work",Vector4(phase,fmod(time*1.08,TAU),site.mode,fade))
		slot.show()
	for i in range(count,_slots.size()):_slots[i].hide()
