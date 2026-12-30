extends RefCounted
## Distance meshes are visual children of their original hinges. The
## simulation, status lights, interaction targets and collisions stay live.
const Coatings:=preload("res://scripts/frontier/industry/coatings.gd")
const Assemblies=preload("res://assets/plant_lod/assemblies.res")
const Finish=preload("res://scripts/frontier/industry/plant_surface.gdshader")
const PARTS:=&"industrial_detail"
# Low keeps the original working face in reach. Beyond the aisle the
# pre-baked batches preserve individual pivots, lenses and circuit state.
const RANGE:=[12.,38.,85.,142.]
var _sets:Dictionary=Assemblies.get_meta("parts")
var _finish:=ShaderMaterial.new()

func _init()->void:
	_finish.shader=Finish

func install(rig:Node3D)->void:
	var root:Node3D=rig.model
	for draw in _sets.get(rig.kind,[]):
		var pivot:=root.get_node(draw.pivot) as Node3D
		var shell:=MeshInstance3D.new()
		shell.mesh=draw.mesh
		shell.name="DistanceShell"
		pivot.add_child(shell)
		for s in shell.mesh.get_surface_count():shell.set_surface_override_material(s,_finish)
		for binding in draw.materials:
			var source:=root.get_node(binding[1]) as MeshInstance3D
			var slot:int=binding[0]
			var index:int=binding[2]
			# A stale LOD bake must not index past a changed source model; rebake
			# is the fix (art/plant_lod/README.md), this guard keeps play alive.
			if slot<0 or slot>=shell.mesh.get_surface_count():continue
			if index<0 or index>=source.mesh.get_surface_count():continue
			# Always use the actual source lens or stencil. Circuit power
			# can change while this surface is outside the close radius.
			if not shell.mesh.surface_get_material(slot):
				shell.mesh.surface_set_material(slot,source.mesh.surface_get_material(index))
			shell.set_surface_override_material(slot,source.get_surface_override_material(index))
			for circuit in rig.circuits:
				if circuit.part==source and circuit.surface==index:
					rig.circuits.append({"part":shell,"surface":slot,"unlit":circuit.unlit})
					break
		var box:=shell.get_aabb().grow(.06)
		shell.custom_aabb=box
		var fine:=[]
		for path in draw.parts:
			var node:=root.get_node(path) as MeshInstance3D
			var relative:=Transform3D.IDENTITY
			var n:Node3D=node
			while n!=pivot:
				relative=n.transform*relative
				n=n.get_parent()
			# The renderer compares the eye to the centre of each AABB.
			# Every piece in this batch needs exactly the same centre.
			node.custom_aabb=relative.affine_inverse()*box
			fine.append(node)
		pair(rig,fine,shell)

static func pair(rig:Node3D,fine:Array,coarse:GeometryInstance3D)->void:
	if not rig.has_meta(PARTS):rig.set_meta(PARTS,[])
	rig.get_meta(PARTS).append([fine,coarse])

static func configure(rig:Node3D,level:int)->void:
	Coatings.apply(rig,level)
	if not rig.has_meta(PARTS):return
	var at:float=RANGE[clampi(level,0,3)]
	# These are independent render instances. A margin on both sides
	# leaves a newly streamed machine with neither representation visible.
	# The two meshes already share one AABB centre and one switch distance.
	for pair_data in rig.get_meta(PARTS):
		for part:GeometryInstance3D in pair_data[0]:
			part.visibility_range_end=at
			part.visibility_range_end_margin=0.
		var far:GeometryInstance3D=pair_data[1]
		far.visibility_range_begin=at
		far.visibility_range_begin_margin=0.
