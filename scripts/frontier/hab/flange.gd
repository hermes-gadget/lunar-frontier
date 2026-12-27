extends RefCounted
## Compression flanges are shared by face size. All of the seal strips,
## corner dogs and witness marks on one panel submit as a single surface.
const CORK:=Color("27343a")
const METAL:=Color("98a8a9")
const SEAL:=Color("34b9b1")
const CHECK:=Color("eff6e4")
var _meshes:={}
var _box:=BoxMesh.new().get_mesh_arrays()
var _paint:=StandardMaterial3D.new()
var _tool:SurfaceTool

func _init()->void:
	_paint.vertex_color_use_as_albedo=true
	_paint.vertex_color_is_srgb=true
	_paint.roughness=.51
	_paint.metallic=.22

func _bar(at:Vector3,span:Vector3,colour:Color)->void:
	var vertices:PackedVector3Array=_box[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=_box[Mesh.ARRAY_NORMAL]
	_tool.set_color(colour)
	for i in _box[Mesh.ARRAY_INDEX]:
		_tool.set_normal(normals[i])
		_tool.add_vertex(at+vertices[i]*span)

func _make(w:float,h:float,depth:float,door:bool)->ArrayMesh:
	_tool=SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tool.set_material(_paint)
	# Keep the sill free across the aperture of a lock. The other three
	# sides retain their witness marks even when the doors are open.
	for face:float in [-1.,1.]:
		var d:=face*depth*.5
		for side:float in [-1.,1.]:
			var x:=side*(w*.5-.21)
			var y:=side*(h*.5-.22)
			_bar(Vector3(x,0,d),Vector3(.168,h-.26,.084),CORK)
			_bar(Vector3(x,0,d+face*.044),Vector3(.075,h-.48,.019),SEAL)
			for cap:float in [-1.,1.]:
				var a:=Vector3(x,cap*(h*.5-.46),d+face*.05)
				_bar(a,Vector3(.22,.12,.053),METAL)
				_bar(a+Vector3(0,0,face*.028),Vector3(.083,.055,.014),CORK)
			if side<0 and door:continue
			_bar(Vector3(0,y,d),Vector3(w-.58,.146,.08),CORK)
			_bar(Vector3(0,y,d+face*.043),Vector3(w-.61,.075,.017),SEAL)
			for i in 3:
				_bar(Vector3(w*.5-.61-i*.135,y,d+face*.052),Vector3(.067,.092,.012),CHECK)
	var result:=_tool.commit()
	_tool=null
	return result

func attach(parent:Node3D,size:Vector3,door:bool,layers:int)->void:
	var vertical:=size.y>1.
	var key:=[size,door]
	if not _meshes.has(key):
		_meshes[key]=_make(size.x,size.y if vertical else size.z,size.z if vertical else size.y,door)
	var strip:=MeshInstance3D.new()
	strip.name="SealFlange"
	strip.mesh=_meshes[key]
	strip.layers|=layers
	strip.position.y=size.y*.5 if vertical else -size.y*.5
	if not vertical:strip.rotation.x=PI*.5
	strip.visibility_range_end=76.
	strip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(strip)
