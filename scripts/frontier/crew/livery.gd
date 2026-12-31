extends RefCounted
## The original pressure suits retain their safety colours. On the dry
## deck each trade wears its own overshirt and head protection. Geometry
## is attached to the moving portrait, with no animation of its own.
const Acknowledge:=preload("res://scripts/frontier/crew/acknowledge.gd")
const CAIRN:=preload("res://assets/crew/cairn_tapes.svg")
const TAPE:=preload("res://assets/crew/watch_tapes.svg")
const FIELD:=preload("res://assets/crew/field_tapes.svg")
const LETTERS:=preload("res://shaders/watch_tape.gdshader")
const COLORS:=[Color("468da9"),Color("c0d5d2"),Color("568c74"),Color("c47134"),
	Color("8292a3"),Color("ab8b61"),Color("795a4d"),Color("b97958"),
	Color("b34c43"),Color("45668c"),Color("7875a0")]
const HAIR:=[Color("926347"),Color("b78a5d"),Color("37292a"),Color("543a34"),
	Color("ccbaa2"),Color("292124"),Color("bd7954")]
const TRIM:=Color("e3d9b8")

static func _part(head:Node3D,model:PrimitiveMesh,at:Vector3,dimensions:Vector3,shade:Color)->void:
	var piece:=MeshInstance3D.new()
	piece.layers|=8
	piece.mesh=model
	piece.position=at
	piece.scale=dimensions
	var paint:=StandardMaterial3D.new()
	paint.albedo_color=shade
	paint.roughness=.7
	piece.material_override=paint
	piece.visibility_range_end=23.
	head.add_child(piece)

static func _oval(head:Node3D,at:Vector3,size:Vector3,shade:Color)->void:
	var lens:=SphereMesh.new()
	lens.radial_segments=18
	lens.rings=9
	_part(head,lens,at,size,shade)

static func fit(art,face:BoneAttachment3D,team:int,slot:int,survey:=false,watch_id:=0)->void:
	if not survey:Acknowledge.install(art,team,slot)
	var dye:Color=COLORS[team].lightened(.06*slot)
	var item:MeshInstance3D=art._layers[StringName(art.PROFILES[art.specialist][0]+"Station")]
	for surface in item.mesh.get_surface_count():
		var cloth:=item.mesh.surface_get_material(surface) as StandardMaterial3D
		if cloth and cloth.resource_name=="LF_Suit_stencil":
			var badge:=ShaderMaterial.new()
			badge.shader=LETTERS
			badge.set_shader_parameter("cloth",cloth.albedo_texture)
			if watch_id >= 1 and watch_id <= 12:
				badge.set_shader_parameter("tape",CAIRN)
				badge.set_shader_parameter("atlas",Vector2(3,4))
				var index:=watch_id-1
				badge.set_shader_parameter("badge",Vector2(index%3,floori(index/3.)))
			else:
				badge.set_shader_parameter("tape",FIELD if survey else TAPE)
				if survey:badge.set_shader_parameter("atlas",Vector2(2,1))
				badge.set_shader_parameter("badge",Vector2(slot,0 if survey else team))
			item.set_surface_override_material(surface,badge)
			continue
		var jacket:=item.get_surface_override_material(surface) as StandardMaterial3D
		if jacket:
			var uniform:=jacket.duplicate() as StandardMaterial3D
			uniform.albedo_color=dye
			item.set_surface_override_material(surface,uniform)
	var head:MeshInstance3D=face.get_node("Cabin")
	var fibre:=head.mesh.surface_get_material(1).duplicate() as StandardMaterial3D
	fibre.albedo_color=HAIR[(team*3+slot)%HAIR.size()]
	fibre.vertex_color_use_as_albedo=false
	head.set_surface_override_material(1,fibre)
	var cap:=team in [1,2,3,6,7,8] or slot==2
	if cap:
		_oval(head,Vector3(0.,1.762,.011),Vector3(.205,.14,.247),dye)
		if team in [3,6,7,8]:
			_oval(head,Vector3(0.,1.735,-.091),Vector3(.176,.012,.141),dye.darkened(.19))
		for bar in 1+slot:
			_part(head,BoxMesh.new(),Vector3(.013*(bar-slot*.5),1.76,-.113),Vector3(.007,.022,.004),TRIM)
	if team in [0,3,6,8,9] and slot!=1:
		for signum:float in [-1.,1.]:
			_oval(head,Vector3(signum*.098,1.66,.007),Vector3(.042,.094,.082),Color("1b2c34"))
			_oval(head,Vector3(signum*.114,1.66,.007),Vector3(.025,.073,.061),dye)
			_oval(head,Vector3(signum*.125,1.66,.007),Vector3(.007,.032,.029),TRIM)
