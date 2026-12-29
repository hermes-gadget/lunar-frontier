extends RefCounted
## Indexed, single-surface drawings for installed mechanisms. Cache by design,
## including moving parts in their own pivot space. All dimensions are metres.
const Fittings:=preload("res://scripts/frontier/industry/fittings.gd")
const SIDES:=[-1.,1.]
var _lods:={}
var _drawings:Dictionary[String,ArrayMesh]={}
var _finish:=ShaderMaterial.new()
var _vertices:=PackedVector3Array()
var _normals:=PackedVector3Array()
var _finishes:=PackedVector2Array()
var _colours:=PackedColorArray()
var _indices:=PackedInt32Array()
var _dies:={}


# Reusable indexed dies, generated directly on the CPU. Constructing
# PrimitiveMeshes and pulling their arrays back would sync the GPU.
static func _box()->Array:
	var points:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var indices:=PackedInt32Array()
	for n:Vector3 in [Vector3.UP,Vector3.DOWN,Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
		var i:=points.size()
		var u:=Vector3.RIGHT if n.y!=0. else Vector3.UP
		var v:=u.cross(n)
		for corner:Vector3 in [n-u-v,n+u-v,n+u+v,n-u+v]:
			points.append(corner*.5)
			normals.append(n)
		indices.append_array([i,i+1,i+2,i,i+2,i+3])
	return [points,normals,indices]


static func _tube(sides:int)->Array:
	var points:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var indices:=PackedInt32Array()
	for i in sides:
		var angle:=i*TAU/sides
		var n:=Vector3(cos(angle),0,sin(angle))
		var bottom:=(n+Vector3.DOWN)*.5
		var top:=(n+Vector3.UP)*.5
		points.append_array([bottom,top,bottom,top])
		normals.append_array([n,n,Vector3.DOWN,Vector3.UP])
		var a:=i*4
		var b:=((i+1)%sides)*4
		indices.append_array([a,b,a+1,a+1,b,b+1])
		if i>0 and i<sides-1:indices.append_array([2,b+2,a+2,3,a+3,b+3])
	return [points,normals,indices]


# Give the panels true corner facets and a light-catching edge on all
# twelve seams. Each plane owns its normals. Godot faces wind clockwise.
static func _facet(die:Array,poly:PackedVector3Array)->void:
	var n:=(poly[2]-poly[0]).cross(poly[1]-poly[0]).normalized()
	if n.dot(poly[0])<0.:
		poly.reverse()
		n=-n
	var offset:int=die[0].size()
	die[0].append_array(poly)
	for i in poly.size():die[1].append(n)
	for i in range(1,poly.size()-1):die[2].append_array([offset,offset+i,offset+i+1])


static func _panel()->Array:
	var die:=[PackedVector3Array(),PackedVector3Array(),PackedInt32Array()]
	var frame:=[Vector3.RIGHT,Vector3.UP,Vector3.BACK]
	for i in 3:
		var x:Vector3=frame[i]
		var y:Vector3=frame[(i+1)%3]
		var z:Vector3=frame[(i+2)%3]
		for side:float in SIDES:
			var p:=x*side*.5
			var u:=y*.442
			var v:=z*.442
			_facet(die,PackedVector3Array([p-u-v,p+u-v,p+u+v,p-u+v]))
			for signum:float in SIDES:
				var a:=p+u*signum
				var b:=x*side*.442+y*signum*.5
				_facet(die,PackedVector3Array([a-v,b-v,b+v,a+v]))
	for x:float in SIDES:
		for y:float in SIDES:
			for z:float in SIDES:
				var p:=Vector3(x,y,z)*.442
				_facet(die,PackedVector3Array([p+Vector3.RIGHT*x*.058,p+Vector3.UP*y*.058,p+Vector3.BACK*z*.058]))
	return die


func put(shape:String,finish:String,pos:Vector3,size:Vector3,rot:=Basis.IDENTITY)->void:
	if _dies.is_empty():
		_dies={"box":_box(),"tube":_tube(12),"stud":_tube(6),"panel":_panel()}
	var die:Array=_dies[shape]
	var points:PackedVector3Array=die[0]
	var normals:PackedVector3Array=die[1]
	var colour:=Color(Fittings.TINT[finish])
	var rm:=Fittings.metal_rough(finish)
	var offset:=_vertices.size()
	_vertices.append_array(Transform3D(rot.scaled_local(size),pos)*points)
	# Use inverse transpose for the chamfers on a non-uniform panel.
	if shape=="panel":
		var normal_basis:=rot.scaled_local(size.inverse())
		for n in normals:_normals.append((normal_basis*n).normalized())
	else:
		_normals.append_array(Transform3D(rot,Vector3.ZERO)*normals)
	for i in points.size():
		_finishes.append(rm)
		_colours.append(colour)
	for index:int in die[2]:_indices.append(offset+index)


func rod(a:Vector3,b:Vector3,width:float,finish:String)->void:
	put("tube",finish,(a+b)*.5,Vector3(width,a.distance_to(b),width),Basis(Quaternion(Vector3.UP,a.direction_to(b))))


func bolt(p:Vector3,axis:Vector3,width:float,finish:="alloy")->void:
	# Recess the shank slightly into its mating face.
	put("stud",finish,p+axis*width*.16,Vector3(width,width*.46,width),Basis(Quaternion(Vector3.UP,axis)))


# A continuous tube with parallel-transported cross sections. Clamped
# fillets at short corners keep the two sockets at their authored centres.
func pipe(path:Array[Vector3],width:float,finish:String,bend:=.16)->void:
	var points:=PackedVector3Array([path[0]])
	for i in range(1,path.size()-1):
		var p:=path[i]
		var radius:=minf(bend,.43*minf(p.distance_to(path[i-1]),p.distance_to(path[i+1])))
		var a:=p+p.direction_to(path[i-1])*radius
		var b:=p+p.direction_to(path[i+1])*radius
		for j in 5:
			var t:=j*.25
			points.append(a.lerp(p,t).lerp(p.lerp(b,t),t))
	points.append(path[-1])
	_sweep(points,width,finish,false)


func ring(p:Vector3,axis:Vector3,radius:float,width:float,finish:String,segments:=24)->void:
	var points:=PackedVector3Array()
	var frame:=Basis(Quaternion(Vector3.UP,axis))
	for i in segments:
		var a:=i*TAU/segments
		points.append(p+radius*(frame.x*cos(a)+frame.z*sin(a)))
	_sweep(points,width,finish,true)


func _sweep(points:PackedVector3Array,width:float,finish:String,closed:bool)->void:
	const COUNT:=8
	var colour:=Color(Fittings.TINT[finish])
	var rm:=Fittings.metal_rough(finish)
	var first:=_vertices.size()
	var u:=Vector3.ZERO
	for i in points.size():
		var p:=points[i]
		var incoming:=points[i-1].direction_to(p) if i>0 or closed else Vector3.ZERO
		var outgoing:=p.direction_to(points[(i+1)%points.size()]) if i<points.size()-1 or closed else Vector3.ZERO
		var tangent:=(incoming+outgoing).normalized()
		if i==0:u=Vector3.UP if absf(tangent.y)<.88 else Vector3.RIGHT
		u=u.slide(tangent).normalized()
		var v:=u.cross(tangent)
		for j in COUNT:
			var angle:=j*TAU/COUNT
			var n:=u*cos(angle)+v*sin(angle)
			_vertices.append(p+n*(width*.5))
			_normals.append(n)
			_finishes.append(rm)
			_colours.append(colour)
			if i==points.size()-1 and not closed:continue
			var a:=first+i*COUNT+j
			var b:=first+i*COUNT+(j+1)%COUNT
			var advance:=COUNT if i<points.size()-1 else -i*COUNT
			_indices.append_array([a,b,a+advance,a+advance,b,b+advance])


# Store index prefixes only. The brackets, pipes and large profiles remain
# intact when the screen-space LOD drops the shorter fasteners and ribs.
func finer(edge:=.018)->void:
	if not _indices.is_empty():_lods[edge]=_indices.size()


func drawing(key:String)->ArrayMesh:
	if not _drawings.has(key):
		_draw(key)
		_drawings[key]=_bake()
	return _drawings[key]


func _draw(_key:String)->void:
	pass


func fit(parent:Node3D,key:String,level:int,name:="FixedServices",reach:=41.)->void:
	var part:=parent.get_node_or_null(NodePath(name)) as MeshInstance3D
	if level<2:
		if part:part.hide()
		return
	if not part:
		part=MeshInstance3D.new()
		part.name=name
		part.mesh=drawing(key)
		part.visibility_range_end_margin=minf(3.,reach*.1)
		parent.add_child(part)
	part.visibility_range_end=reach*(1.415 if level>=3 else 1.)
	part.show()


func _bake()->ArrayMesh:
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=_vertices
	data[Mesh.ARRAY_NORMAL]=_normals
	data[Mesh.ARRAY_TEX_UV]=_finishes
	data[Mesh.ARRAY_COLOR]=_colours
	data[Mesh.ARRAY_INDEX]=_indices
	var result:=ArrayMesh.new()
	var levels:={}
	for edge:float in _lods:
		if _lods[edge]<_indices.size():levels[edge]=_indices.slice(0,_lods[edge])
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],levels)
	_lods.clear()
	if not _finish.shader:_finish.shader=Fittings.Detail.Finish
	result.surface_set_material(0,_finish)
	_vertices.clear()
	_normals.clear()
	_finishes.clear()
	_colours.clear()
	_indices.clear()
	return result
