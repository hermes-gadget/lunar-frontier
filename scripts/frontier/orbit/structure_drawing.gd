extends "res://scripts/frontier/hab/milling.gd"
## Pressed, rolled and bolted stock. Draw one indexed mesh per circuit,
## using instancing for repeated registers, cassettes and exterior ribs.
const Assembly := preload("res://scripts/frontier/orbit/structure_module.gd")
const Solid := preload("res://scripts/structures/solid.gd")
const UP := Basis(Vector3.RIGHT,Vector3.FORWARD,Vector3.UP)
const DOWN := Basis(Vector3.RIGHT,Vector3.BACK,Vector3.DOWN)
const AFT := Basis(Vector3.LEFT,Vector3.UP,Vector3.FORWARD)
const RIGHT := Basis(Vector3.FORWARD,Vector3.UP,Vector3.RIGHT)
const LEFT := Basis(Vector3.BACK,Vector3.UP,Vector3.LEFT)
const MICA := Color("e8dfcc80")
const CARBON := Color("101c24b8")
const RUBBER := Color("15232ef4")
const CERAMIC := Color("f1e8d78f")
const COPPER := Color("cc774154")
const ORANGE := Color("ff712689")
const HONEY := Color("fcb34682")
const ROBIN := Color("56a9b497")
const INDIGO := Color("253f70a6")
const SILVER := Color("a6b3be55")
const GRAPHITE := Color("3344519e")
const LAGOON := Color("237783a6")
const LIME := Color("91b98caf")
const PV := Color("14284e4c")
const PV_ALT := Color("25365e55")
var unit: Assembly


func release(label: String, placements: Array = [], reach := 0., shadow := true,
		finish: Material = null, parent: Node3D = null) -> GeometryInstance3D:
	# A release resets the drawing frame as well as the vertex buffers.
	var mesh := model()
	mesh.resource_name = label
	_points.clear()
	_normals.clear()
	_pigments.clear()
	_faces.clear()
	frame = Transform3D.IDENTITY
	var part: GeometryInstance3D
	if placements.is_empty():
		var single := MeshInstance3D.new()
		single.mesh = mesh
		part = single
	else:
		var group := MultiMesh.new()
		group.transform_format = MultiMesh.TRANSFORM_3D
		group.mesh = mesh
		group.instance_count = placements.size()
		for i in placements.size():group.set_instance_transform(i,placements[i])
		var repeat := MultiMeshInstance3D.new()
		repeat.multimesh = group
		part = repeat
	part.material_override = finish if finish else unit.paint
	part.name = label
	if reach > 0.:
		part.visibility_range_end = reach * (1.48 if unit.tier >= 2 else 1.)
		part.visibility_range_end_margin = reach * .08
	if not shadow:part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if parent:parent.add_child(part)
	else:unit.add_child(part)
	return part


func pivot(label: String, position: Vector3, orientation := Basis.IDENTITY) -> Node3D:
	var node := Node3D.new()
	node.name = label
	node.transform = Transform3D(orientation,position)
	unit.add_child(node)
	return node


func guard(p: Vector3, size: Vector3, rotation := Basis.IDENTITY) -> void:
	if not unit.body:return
	var collider := Solid.box(unit.body,frame*p,size)
	collider.basis = frame.basis*rotation


func casing(p: Vector3, size: Vector3, tint: Color, rotation := Basis.IDENTITY) -> void:
	block(p,size,tint,rotation)
	guard(p,size,rotation)


func pillar(p: Vector3, axis: Vector3, length: float, radius: float) -> void:
	if not unit.body:return
	var collider := Solid.column(unit.body,frame*p,radius,length)
	collider.basis = frame.basis*Basis(Quaternion(Y,axis))


func pane(p: Vector3, size: Vector3, rotation := Basis.IDENTITY) -> void:
	unit.pane(frame*Transform3D(rotation,p),size)


func print_face(p: Vector3, words: String, height: float, width: float,
		ink := Assembly.PAPER, orientation := Basis.IDENTITY, title := false) -> void:
	unit.print_plate(frame*Transform3D(orientation,p),words,height,width,ink,title)


func tie(a: Vector3, b: Vector3, width: float, depth: float, tint: Color, normal := Z) -> void:
	var v := a.direction_to(b)
	var u := v.cross(normal).normalized()
	block((a+b)*.5,Vector3(width,a.distance_to(b),depth),tint,Basis(u,v,u.cross(v)))


func handle(p: Vector3, span: float, offset: float, tint: Color,
		orient := Basis.IDENTITY, radius := .028) -> void:
	var half := orient.x*(span*.5)
	var elbow := orient.x*minf(.079,offset*.48)
	var out := orient.z*offset
	hose([p-half,p-half+out*.59,p-half+out+elbow,p+half+out-elbow,p+half+out*.59,p+half],
		radius,STEEL,8)
	sleeve(p+out,orient.x,span*.57,radius*1.18,tint,10)
	for s: float in SIDES:
		block(p+half*s,Vector3(radius*3.52,radius*2.95,radius*2.),SEAL,orient)


func loops(p: Vector3, width: float, height: float, cut: float,
		rotation := Basis.IDENTITY) -> PackedVector3Array:
	var w := width*.5
	var h := height*.5
	var r := minf(cut,.99*minf(w,h))
	var ring := PackedVector3Array()
	for k: Vector3 in [Vector3(-w+r,-h,0),Vector3(w-r,-h,0),Vector3(w,-h+r,0),Vector3(w,h-r,0),
			Vector3(w-r,h,0),Vector3(-w+r,h,0),Vector3(-w,h-r,0),Vector3(-w,-h+r,0)]:
		ring.push_back(p+rotation*k)
	return ring


func band(inner: PackedVector3Array, outer: PackedVector3Array, tint: Color) -> void:
	# Coplanar rings wind counter-clockwise as seen from the finished face.
	# The same stitch builds a sleeve if "inner" is forward of "outer".
	for i in inner.size():
		var j := (i+1)%inner.size()
		_quad(outer[i],outer[j],inner[j],inner[i],tint)


func surround(p: Vector3, width: float, height: float, cut: float, border: float,
		depth: float, tint: Color, rotation := Basis.IDENTITY) -> void:
	var a := loops(p,width,height,cut,rotation)
	var b := loops(p,width+border*2.,height+border*2.,cut+border*.58,rotation)
	var c := loops(p+rotation.z*depth,width,height,cut,rotation)
	var d := loops(p+rotation.z*depth,width+border*2.,height+border*2.,cut+border*.58,rotation)
	band(c,d,tint)
	band(d,b,tint)
	band(a,c,tint)
	band(b,a,tint)


func hoop(p: Vector3, inner: float, outer: float, depth: float, tint: Color,
		rotation := Basis.IDENTITY, count := 32) -> void:
	var a := PackedVector3Array()
	var b := PackedVector3Array()
	var c := PackedVector3Array()
	var d := PackedVector3Array()
	for i in count:
		var theta := TAU*i/count
		var arm := rotation.x*cos(theta)+rotation.y*sin(theta)
		var front := rotation.z*(depth*.5)
		a.push_back(p+arm*inner-front)
		b.push_back(p+arm*outer-front)
		c.push_back(p+arm*inner+front)
		d.push_back(p+arm*outer+front)
	band(c,d,tint)
	band(d,b,tint)
	band(a,c,tint)
	band(b,a,tint)


func dial(p: Vector3, size: float, tint: Color, angle: float) -> void:
	sleeve(p,Z,size*.21,size,STEEL,16)
	sleeve(p+Z*size*.12,Z,size*.07,size*.86,RUBBER,16)
	for i in 9:
		var heading := Basis(Z,(i-4)*.49)
		block(p+heading.y*size*.65+Z*size*.16,Vector3(.08,.15,.03)*size,FACE if i<7 else ORANGE,heading)
	var needle := Basis(Z,angle)
	block(p+needle.y*size*.28+Z*size*.19,Vector3(.096,.77,.076)*size,tint,needle)
	sleeve(p+Z*size*.24,Z,size*.073,size*.15,BRASS,8)


func chevrons(p: Vector3, span: float, count: int, tint: Color,
		orientation := Basis.IDENTITY) -> void:
	var scale := span/(count+.5)
	for i in count:
		var at := p+orientation.x*((i-(count-1)*.5)*scale)
		block(at,Vector3(.37*scale,1.09*scale,.009),tint,orientation*Basis(Z,-.45))


func grille(p: Vector3, width: float, height: float, count: int,
		rotation := Basis.IDENTITY) -> void:
	lid(p,Vector3(width,height,.038),.038,SEAL,rotation)
	for i in count:
		var off := rotation.y*((i-(count-1)*.5)*(height*.85/count))
		block(p+off+rotation.z*.018,Vector3(width-.078,height*.41/count,.035),
			STEEL,rotation*Basis(X,-.41))


func prism(vertices: PackedVector3Array, extrusion: Vector3) -> void:
	if not unit.body:return
	var points := PackedVector3Array()
	for p in vertices:
		points.append(p)
		points.append(p+extrusion)
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	var collider := Solid.piece(unit.body,frame.origin,hull)
	collider.basis = frame.basis


func cell_blanks(placements: Array, width: float, height: float, label: String) -> void:
	# One panel is in the XY plane, collectors facing +Z. Each visible
	# block of cells has a copper bus, an insulated back and edge clips.
	block(Vector3.ZERO,Vector3(width,height,.084),SILVER)
	block(-Z*.054,Vector3(width-.052,height-.053,.03),INDIGO)
	block(Z*.052,Vector3(width-.051,height-.058,.041),PV)
	for s: float in SIDES:
		block(X*s*(width*.5-.047)+Z*.076,Vector3(.019,height-.064,.014),BRASS)
		tie(Vector3(-width*.47,s*height*.452,-.081),Vector3(width*.47,-s*height*.452,-.081),
			.028,.034,STEEL)
		for t: float in SIDES:
			block(Vector3(s*(width*.5-.073),t*(height*.5-.062),.071),Vector3(.097,.059,.053),SEAL)
	for k in 4:
		var pitch := (width-.119)/4.
		var x := (k-1.5)*pitch
		block(Vector3(x,0,.074),Vector3(pitch-.015,height-.096,.012),PV_ALT if k%2 else PV)
		if unit.tier >= 1:block(Vector3(x,0,.081),Vector3(.008,height-.105,.006),STEEL)
	for k in 3:
		block(Vector3(0,(k-1)*height*.238,.085),Vector3(width-.096,.015,.014),GRAPHITE)
	release(label,placements)
