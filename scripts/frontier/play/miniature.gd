extends RefCounted
## One source of meshes for catalogue illustrations and the construction tool.
## Never attach an installation, its scripts, bodies or lights to the scene.
const Station:=preload("res://scripts/frontier/transit/view.gd")
const Rover:=preload("res://assets/rover/kestrel_s6.glb")
const Launch:=preload("res://scripts/structures/launch_site.gd")
const Plant:=preload("res://scripts/structures/plant.gd")

static func assemble(w:Node,piece:Dictionary)->Node3D:
	var kind:String=piece.kind
	var p:=piece.duplicate()
	p.id=-1
	if kind in w.hab.catalog:return w.hab_view._spawn(p,true)
	if kind in w.net.cards:
		p.size=w.net.cards[kind].size
		p.ore=piece.get("ore","ore")
		p.yaw*=PI*.5
		return w.net_view._station(p,true)
	if kind in w.freight.transit.cards:
		var rig:=Station.new()
		rig.d=w.freight.transit
		var stop:=rig._station(p,true)
		rig.free()
		return stop
	match kind:
		"wayfarer":
			var base:=preload("res://scripts/frontier/range/cabin.gd").new()
			base.assemble({},true)
			return base
		"kestrel":return Rover.instantiate()
		"pad":return Launch.make("launch",false)
		"telemetry":return Launch.make("gallery",false)
		"assembly_hall":
			var hall:=Plant.new()
			hall.make("dispatch","",false)
			return hall
	return null

static func meshes(w:Node,piece:Dictionary,signal_mat:Material=null)->Node3D:
	var original:=assemble(w,piece)
	if not original:return null
	var root:=Node3D.new()
	_copy(original,root,Transform3D.IDENTITY,signal_mat)
	original.free()
	return root

static func _copy(source:Node3D,root:Node3D,pose:Transform3D,signal_mat:Material)->void:
	var model:GeometryInstance3D
	if source is MeshInstance3D and source.mesh:
		var mesh:=MeshInstance3D.new()
		mesh.mesh=source.mesh
		if not signal_mat:
			for i in source.get_surface_override_material_count():
				var mat:Material=source.get_surface_override_material(i)
				if mat:mesh.set_surface_override_material(i,mat)
		model=mesh
	elif source is MultiMeshInstance3D and source.multimesh:
		var batch:=MultiMeshInstance3D.new()
		batch.multimesh=source.multimesh
		model=batch
	if model:
		model.transform=pose
		model.material_override=signal_mat if signal_mat else source.material_override
		model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(model)
	for child in source.get_children():
		if child is Node3D and child.visible:_copy(child,root,pose*child.transform,signal_mat)
