extends SceneTree
## CPU checks, including on desktops without a ray tracing pipeline.
const Solar := preload("res://scripts/world/solar_visibility.gd")
const Geometry := preload("res://scripts/world/solar_geometry.gd")
const Equipment := preload("res://scripts/frontier/industry/equipment.gdshader")
const Habitat := preload("res://shaders/habitat.gdshader")
var _issues := PackedStringArray()


func _initialize() -> void:
	_run.call_deferred()


func _publication() -> void:
	var effect:=Solar.RayPass.new()
	effect._ready=Texture2DRD.new()
	effect._published=Texture2DRD.new()
	effect._render_callback(CompositorEffect.EFFECT_CALLBACK_TYPE_PRE_OPAQUE,null)
	var state:=effect.exchange({})
	if state.mask or state.indirect or state.failed:
		_issues.append("A skipped pass must withdraw both images and permit retry")
	effect._invalidate(true)
	if not effect.exchange({}).failed:_issues.append("Fatal errors must stop retries")


func _pigments() -> void:
	var mesh:=ArrayMesh.new()
	var arrays: Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3.ZERO,Vector3.RIGHT,Vector3.UP,Vector3.ONE])
	for indices in [[0,1,2],[0,1,2,1,3,2]]:
		arrays[Mesh.ARRAY_INDEX]=PackedInt32Array(indices)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var trim:=StandardMaterial3D.new()
	trim.albedo_color=Color.RED
	mesh.surface_set_material(0,trim)
	var panel:=MeshInstance3D.new()
	panel.mesh=mesh
	var geometry:=Geometry.new()
	geometry._gather_color=true
	var poses:={}
	var shapes:={}
	var key:=mesh.get_instance_id()
	for shader in [Equipment,Habitat]:
		var coat:=ShaderMaterial.new()
		coat.shader=shader
		coat.set_shader_parameter("pigment" if shader==Equipment else "paint",Color.BLUE)
		panel.set_surface_override_material(1,coat)
		for metal in [0.,1.]:
			coat.set_shader_parameter("base_rm" if shader==Equipment else "material_rm",Vector2(.4,metal))
			if not geometry._retain(key,mesh,Transform3D.IDENTITY,shapes,poses,panel):
				_issues.append("Two-surface panel rejected")
				continue
			var tint:Color=geometry._pigments[key].back()
			if tint.r>.001 or absf(tint.b-(.72 if metal==0. else .108))>.001:
				_issues.append("Dominant surface pigment or metal attenuation")
		# Release the server's surface binding while the temporary finish
		# is still alive. The dummy renderer can refresh parameters on free.
		panel.set_surface_override_material(1,null)
	if geometry._loaded!=1:_issues.append("A pigment change reloaded geometry")
	panel.free()


func _mixed() -> void:
	var mesh:=ArrayMesh.new()
	var arrays: Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	var paint:=StandardMaterial3D.new()
	paint.albedo_color=Color.RED
	var pane:=StandardMaterial3D.new()
	pane.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	# The pane has more triangles than either retained surface. It must
	# not contribute to counts, vertices or the dominant pigment.
	arrays[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3.ZERO,Vector3.RIGHT,Vector3.UP,Vector3.ONE])
	arrays[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,1,3,2])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,pane)
	arrays[Mesh.ARRAY_INDEX]=PackedInt32Array([2,1,0])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(1,paint)
	arrays[Mesh.ARRAY_INDEX]=null
	arrays[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3.UP,Vector3.RIGHT,Vector3.BACK])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var panel:=MeshInstance3D.new()
	panel.mesh=mesh
	var wet:=ShaderMaterial.new()
	wet.shader=preload("res://scripts/frontier/hab/lock_beads.gdshader")
	for film in [null,wet,null]:
		panel.set_surface_override_material(0,film)
		if Geometry._filter(panel)!=1:_issues.append("Dry and wet glass must have the same exclusion")
	var rig:=Node3D.new()
	root.add_child(rig)
	rig.add_child(panel)
	var twin:=MeshInstance3D.new()
	twin.mesh=mesh
	twin.set_surface_override_material(0,paint)
	twin.set_surface_override_material(1,pane)
	rig.add_child(twin)
	var geometry:=Geometry.new()
	geometry._gather(rig)
	if not geometry._mixed.has(panel) or not geometry._mixed.has(twin):
		_issues.append("Missing mixed panels")
		rig.free()
		return
	var key:String=geometry._mixed[panel][2]
	var other:String=geometry._mixed[twin][2]
	if key==other:_issues.append("Different surface masks must not share one BLAS")
	var poses:={}
	var shapes:={}
	geometry._gather_color=true
	geometry._sun_layers=2
	for layer in [2,1]:
		panel.layers=layer
		if not geometry._retain(key,mesh,Transform3D.IDENTITY,shapes,poses,panel,1):
			_issues.append("Mixed panel rejected")
			rig.free()
			return
	var expected:=PackedVector3Array([Vector3.UP,Vector3.RIGHT,Vector3.ZERO,Vector3.UP,Vector3.RIGHT,Vector3.BACK])
	if shapes[key]!=expected or geometry.triangles!=2 or geometry._mixed_count!=2 or geometry._loaded!=1:
		_issues.append("Filtered geometry, winding or shared triangle budget")
	var colors:Array=geometry._pigments[key]
	if not colors[0].is_equal_approx(Color.RED) or colors[1]!=Color.BLACK or poses[key].size()!=2:
		_issues.append("Shaded panel must block rays without returning sunlight")
	if geometry._retain(other,mesh,Transform3D.IDENTITY,shapes,poses,twin,2):
		_issues.append("Only one cold mixed extraction per frame")
	geometry._mixed_loaded=false
	geometry._mixed_count=Geometry.MIXED_TOTAL-1
	if geometry._retain(other,mesh,Transform3D.IDENTITY,shapes,poses,twin,2) or geometry._loaded!=1:
		_issues.append("Reject excess mixed triangles before reading vertices")
	rig.free()


func _run() -> void:
	_publication()
	_pigments()
	_mixed()
	for issue in _issues:printerr("FAIL ",issue)
	if _issues.is_empty():print("Passed ray publication, mixed surfaces, sun layers and metal attenuation")
	quit(0 if _issues.is_empty() else 1)
