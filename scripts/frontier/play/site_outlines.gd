extends MeshInstance3D
## A single locally cached line list. The unbuilt geometry is deliberately
## absent from physics, logistics, construction support and air volumes.
var markers:=[]
var expiry:=0
var _version:=-1
var _centre:=Vector3.INF
var _lines:=ImmediateMesh.new()
var _active:=false
const MARK:=Color(.48,.88,1.,.66)

func _init()->void:
	mesh=_lines
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ink:=StandardMaterial3D.new()
	ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.vertex_color_use_as_albedo=true
	ink.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material_override=ink

func _line(a:Vector3,b:Vector3,c:Color)->void:
	if not _active:
		_lines.surface_begin(Mesh.PRIMITIVE_LINES)
		_active=true
	for v in [a,b]:
		_lines.surface_set_color(c)
		_lines.surface_add_vertex(v)

func mark(points:Array)->void:
	markers=points.duplicate()
	expiry=Time.get_ticks_msec()+45000
	_version=-1

func update(works,centre:Vector3)->void:
	if markers and Time.get_ticks_msec()>expiry:
		markers=[]
		_version=-1
	if _version==works.revision and ((not works.plans and not markers) or _centre.distance_squared_to(centre)<256.):return
	_centre=centre
	_version=works.revision
	_active=false
	_lines.clear_surfaces()
	for pt:Vector3 in markers:
		for axis in [Vector3.RIGHT,Vector3.BACK]:
			for dy in [-1.,1.]:
				var arm:Vector3=axis*.58+Vector3.UP*.58*dy
				_line(pt-arm,pt+arm,Color("ff853e"))
		_line(pt,pt+Vector3.UP*2.,Color("fffbb6"))
	for plan in works.plans.values():
		for i in plan.parts.size():
			if i in plan.built:continue
			var p:Dictionary=plan.parts[i]
			if centre.distance_squared_to(p.pos)>16384.:continue
			var box:AABB=works.box(p).grow(.02)
			for corner in 8:
				for bit in [1,2,4]:
					if not corner&bit:_line(box.get_endpoint(corner),box.get_endpoint(corner|bit),MARK)
			var cap:=box.get_center()+Vector3.UP*box.size.y*.5
			var arm:=Vector3.RIGHT.rotated(Vector3.UP,p.yaw*PI*.5)*minf(.7,box.size.x*.4)
			_line(cap-arm,cap+arm,MARK)
			_line(cap,cap+Vector3.UP*.45,MARK)
		for i in plan.paths.size():
			if i in plan.wired:continue
			var path:PackedVector3Array=plan.paths[i]
			for j in range(1,path.size()):
				if centre.distance_squared_to(path[j])<=16384.:_line(path[j-1],path[j],Color("ffa55a"))
	if _active:_lines.surface_end()
