extends Node3D
## Yard fittings share four mesh batches and a finite pool of work lights.
## All transforms are local to FieldWorks. The exposed collar changes as the
## settlement grows, with no lights between two joined pressure vessels.
const Rim := preload("res://scripts/world/rim_light.gd")
const EXTERIOR_LAYERS := Rim.DIRECT | Rim.INDIRECT
const INTERIOR_LAYER := preload("res://scripts/structures/hearth.gd").LIGHT_MASK
const SOURCE := preload("res://assets/luminaires/yard.glb")
const FINISH := preload("res://assets/luminaires/fixture.gdshader")
const PROFILES := [&"Cove", &"Crown", &"Deck", &"Distant"]
const COVE := 0
const CROWN := 1
const DECK := 2
const FAR := 3
const SOCKET := [Vector3(0,-.106219,-.373041), Vector3(0,-.084632,-.399358), Vector3(0,-.07548,-.210018)]
const DOWN := [53., 41., 57.]
const REDUCED := [Vector3.ONE, Vector3(.70,1.10,1.06), Vector3(.454,.65,.63)]
const FULL_M := [10., 16., 24., 32.]
const VISIBLE_M := [290., 380., 510., 650.]
const LIGHT_M := [135., 165., 210., 270.]
const LIMIT := [4, 7, 12, 16]
const SHADOWS := [0, 0, 1, 2]
const HOME := Color("ffcb89")
const LAB := Color("ffe8c1")
const BEACON := Color("c7e6ff")
const TASK := Color("f7f1dc")
# Centres on the fixed cabinet or headstock, clear of moving tool envelopes.
const APRONS := {
	"depot": Vector3(-.667,2.94,-1.882),
	"digger": Vector3(-1.136,3.47,-2.235),
	"press": Vector3(.958,3.21,-1.868),
	"smelter": Vector3(.824,2.664,-1.815),
	"assembler": Vector3(.56,2.562,-1.911),
	"purifier": Vector3(1.81,2.84,-1.356),
	"electrolyser": Vector3(.325,2.325,-1.748),
	"cold": Vector3(.611,3.32,-1.929),
}
# The opposite side has fixed service panels and coolant access. A second
# fitting over that work area keeps rear approaches readable on a long row.
const SERVICE := {
	"depot": Vector3(.667,2.94,1.882),
	"digger": Vector3(-1.75,3.82,1.414),
	"press": Vector3(-.76,3.52,1.713),
	"smelter": Vector3(-.824,2.664,1.815),
	"assembler": Vector3(-.56,2.416,1.826),
	"purifier": Vector3(.04,2.553,1.772),
	"electrolyser": Vector3(.366,2.716,1.138),
	"cold": Vector3(-1.49,2.94,1.703),
}

var detail := 1
var quality := 1
var _batches: Array[MultiMesh] = []
var _heads: Array[Dictionary] = []
var _spots: Array[SpotLight3D] = []
var _focus := Vector3.ZERO
var _last := Vector3.INF


func setup(level: int) -> void:
	name = "Yard luminaires"
	detail = clampi(level,0,3)
	quality = detail


func set_detail(level: int) -> void:
	detail = clampi(level,0,3)
	_refresh()


func set_light_quality(level: int) -> void:
	quality = clampi(level,0,3)
	_refresh()


func _make_batches() -> void:
	var source := SOURCE.instantiate()
	var finish := ShaderMaterial.new()
	finish.shader = FINISH
	for key: StringName in PROFILES:
		var batch := MultiMeshInstance3D.new()
		batch.name = key
		batch.material_override = finish
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Preserve the hand-built signal faces on the 140-triangle silhouette.
		if key == PROFILES[FAR]:
			batch.lod_bias = 128.
		var meshes := MultiMesh.new()
		meshes.transform_format = MultiMesh.TRANSFORM_3D
		meshes.use_custom_data = true
		meshes.mesh = (source.find_child(key,true,false) as MeshInstance3D).mesh
		batch.multimesh = meshes
		add_child(batch)
		_batches.append(meshes)
	source.free()


static func _shield(room: Node3D) -> void:
	# The interior still receives the room's own lamps on layer 8. Keep
	# outward-facing work spots off furnishings even on shadowless presets.
	for mesh: MeshInstance3D in room.find_children("*","MeshInstance3D",true,false):
		if (mesh.layers & INTERIOR_LAYER) == 0:
			continue
		var piece := String(mesh.name)
		if piece.ends_with("Shell") or piece.ends_with("DialOutside") or piece == "LockRamp":
			continue
		if piece.ends_with("RearL") or piece.ends_with("RearR") or piece in ["LockOuterL","LockOuterR"]:
			continue
		mesh.layers &= ~EXTERIOR_LAYERS


func fit(units: Dictionary, rigs: Dictionary, next_rooms: Dictionary) -> void:
	_heads.clear()
	for u: Dictionary in units.values():
		var rig: Node3D = rigs[u.id]
		if u.kind in ["hearth","crew_wing","workshop"]:
			_shield(rig)
			var home: bool = u.kind == "hearth"
			var tint := LAB if u.kind == "workshop" else HOME
			var width := 3.073 if home else 4.127
			var level := 3.46 if home else 3.165
			var rear := 4.944 if home else 4.953
			var successor: Dictionary = units.get(next_rooms.get(u.id,0),{})
			for side: int in [-1,1]:
				if home:
					_mount(u,rig,COVE,Vector3(side*1.43,3.61,-8.547),0.,HOME,2)
				_mount(u,rig,COVE,Vector3(side*2.12,3.61,rear),PI,tint,2,successor)
				for end: int in [-1,1]:
					_mount(u,rig,COVE,Vector3(side*width,level,end*3.11),-side*PI*.5,tint,1,{},.194 if home else 0.)
		elif u.kind == "mast":
			_mount(u,rig,CROWN,Vector3(0,3.37,-.21),0.,BEACON,2)
			_mount(u,rig,CROWN,Vector3(0,3.37,.21),PI,BEACON,2)
		elif APRONS.has(u.kind):
			_mount(u,rig,DECK,APRONS[u.kind],0.,TASK,0)
			_mount(u,rig,DECK,SERVICE[u.kind],PI,TASK,0)
	if not _heads.is_empty() and _batches.is_empty():
		_make_batches()
	_refresh()


func _mount(u: Dictionary, rig: Node3D, style: int, p: Vector3, yaw: float, tint: Color,
		priority: int, successor := {}, rake := 0.) -> void:
	var mount := rig.transform * Transform3D(Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,rake),p)
	var beam := mount * Transform3D(Basis(Vector3.RIGHT,-deg_to_rad(DOWN[style])),SOCKET[style])
	_heads.append({"unit":u, "successor":successor, "style":style, "mount":mount,
			"beam":beam, "tint":tint, "priority":priority, "installed":false,
			"live":false, "rank":0., "distance":INF})


func _refresh() -> void:
	_last = Vector3.INF
	observe(_focus)


func observe(eye: Vector3) -> void:
	_focus = eye
	var dirty := _last.distance_squared_to(eye) >= 2.25
	for head: Dictionary in _heads:
		var u: Dictionary = head.unit
		var installed: bool = u.deploy <= 0. and (head.successor.is_empty() or head.successor.deploy > 0.)
		var live: bool = installed and u.enabled and u.powered
		if live != head.live or installed != head.installed:
			head.live = live
			head.installed = installed
			dirty = true
	if dirty and not _batches.is_empty():
		_last = eye
		_pack()


func _pack() -> void:
	var visible := [[], [], [], []]
	var targets: Array[Dictionary] = []
	for head: Dictionary in _heads:
		if not head.installed:
			continue
		var mount: Transform3D = head.mount
		var delta := _focus - mount.origin
		var distance := delta.length()
		head.distance = distance
		if distance < VISIBLE_M[detail]:
			var band: int = head.style if distance < FULL_M[detail] else FAR
			visible[band].append(head)
		if not head.live or distance > LIGHT_M[quality]:
			continue
		# Prefer a visible face over a bright, hidden far side of the same
		# building. At a distance prioritise the relay and the exposed hatch.
		var back := maxf(0.,delta.dot(mount.basis.z)/maxf(distance,.01))
		head.rank = (distance + 4.) * (1. + back*.64 - .105*head.priority)
		targets.append(head)
	for i in _batches.size():
		var batch := _batches[i]
		var count: int = visible[i].size()
		if count > batch.instance_count:
			batch.instance_count = maxi(8,nearest_po2(count))
		batch.visible_instance_count = count
		for j in count:
			var head: Dictionary = visible[i][j]
			var pose: Transform3D = head.mount
			if i == FAR:
				pose.basis = pose.basis * Basis.from_scale(REDUCED[head.style])
			var lens: Color = head.tint.srgb_to_linear()
			lens.a = 1. if head.live else 0.
			batch.set_instance_transform(j,pose)
			batch.set_instance_custom_data(j,lens)
	targets.sort_custom(_nearer)
	# A survey view needs a pool on each working site. Preserve paired
	# terminal lights while lowering the rank of repeated side fixtures.
	var visited := {}
	for target in targets:
		var id: int = target.unit.id
		var n: int = visited.get(id,0)
		visited[id] = n+1
		if n > 0:
			if n == 1 and target.priority == 2 and target.style == COVE:
				continue
			var penalty := 29. if n == 1 else n*42.
			target.rank += penalty*smoothstep(19.,46.,target.distance)
	targets.sort_custom(_nearer)
	_allocate(targets)


static func _nearer(a: Dictionary,b: Dictionary) -> bool:
	return a.rank < b.rank


func _allocate(targets: Array[Dictionary]) -> void:
	var count := mini(LIMIT[quality],targets.size())
	while _spots.size() < count:
		var lamp := SpotLight3D.new()
		lamp.name = "Apron%02d" % _spots.size()
		lamp.light_cull_mask = EXTERIOR_LAYERS
		lamp.light_specular = .075
		lamp.shadow_bias = .04
		lamp.shadow_normal_bias = .65
		lamp.shadow_contact_shadows_allow = false
		lamp.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(lamp)
		_spots.append(lamp)
	for i in _spots.size():
		var lamp := _spots[i]
		if i >= count:
			lamp.shadow_enabled = false
			lamp.hide()
			continue
		var head := targets[i]
		var style: int = head.style
		lamp.transform = head.beam
		lamp.light_color = head.tint
		lamp.spot_range = [9.7, 13.5, 7.8][style]
		lamp.spot_angle = [53., 44., 50.][style]
		lamp.spot_attenuation = 1.18
		lamp.spot_angle_attenuation = .86
		var fade := 1. - smoothstep(.75*LIGHT_M[quality],LIGHT_M[quality],head.distance)
		lamp.light_energy = [4.6, 7.8, 4.1][style] * fade
		lamp.shadow_enabled = i < SHADOWS[quality] and head.distance < 34.
		lamp.show()
