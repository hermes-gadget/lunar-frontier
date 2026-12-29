extends RefCounted
## A press brake, a tube bender and a lathe for the pressure modules.
## Build once in deck-space metres. Outward normals, clockwise triangles,
## one indexed surface per range and light mask. Alpha selects the finish.
const SEAL := Color("18252dcd")
const INK := Color("304351a8")
const COAT := Color("e0dfd491")
const FACE := Color("b8c6c79c")
const STRIPE := Color("e7733396")
const BRASS := Color("dca56759")
const STEEL := Color("8498a361")
const SATIN := Color("d6e4e940")
const TAPE := Color("f8bb64a8")
const SILK := Color("47677beb")
const JADE := Color("459f9ba0")
const LENS := Color("fff8e600")
const SIDES := [-1.,1.]
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
var frame := Transform3D.IDENTITY
var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _pigments := PackedColorArray()
var _faces := PackedInt32Array()


func model() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _pigments
	arrays[Mesh.ARRAY_INDEX] = _faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh


func _corner(p:Vector3,n:Vector3,tint:Color) -> void:
	_points.push_back(frame*p)
	_normals.push_back(frame.basis*n)
	_pigments.push_back(tint)


func _face(a:int,b:int,c:int,d:int) -> void:
	_faces.append_array(PackedInt32Array([a,c,b,a,d,c]))


func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color) -> void:
	var n := (b-a).cross(d-a).normalized()
	var v := _points.size()
	_corner(a,n,tint)
	_corner(b,n,tint)
	_corner(c,n,tint)
	_corner(d,n,tint)
	_face(v,v+1,v+2,v+3)


func _pair(p:Vector3,u:Vector3,v:Vector3,w:Vector3,tint:Color) -> void:
	_quad(p+w-u-v,p+w+u-v,p+w+u+v,p+w-u+v,tint)
	_quad(p-w+u-v,p-w-u-v,p-w-u+v,p-w+u+v,tint)


func block(p:Vector3,size:Vector3,tint:Color,basis:=Basis.IDENTITY) -> void:
	var u := basis.x*size.x*.5
	var v := basis.y*size.y*.5
	var w := basis.z*size.z*.5
	_pair(p,u,v,w,tint)
	_pair(p,v,w,u,tint)
	_pair(p,w,u,v,tint)


func _cap(loop:PackedVector3Array,n:Vector3,tint:Color,reverse:bool) -> void:
	var start := _points.size()
	for p in loop:_corner(p,n,tint)
	for j in range(1,loop.size()-1):
		_faces.push_back(start)
		_faces.push_back(start+j if reverse else start+j+1)
		_faces.push_back(start+j+1 if reverse else start+j)


# Eight-sided stamped cover with a coined edge facing +Z.
func lid(p:Vector3,size:Vector3,cut:float,tint:Color,basis:=Basis.IDENTITY) -> void:
	var w := size.x*.5
	var h := size.y*.5
	var d := size.z*.5
	var r := minf(cut,.91*minf(w,h))
	var lip := minf(.4*r,d*.68)
	var back := PackedVector3Array()
	var front := PackedVector3Array()
	var top := PackedVector3Array()
	for corner:Vector3 in [Vector3(-w+r,-h,0),Vector3(w-r,-h,0),Vector3(w,-h+r,0),Vector3(w,h-r,0),
			Vector3(w-r,h,0),Vector3(-w+r,h,0),Vector3(-w,h-r,0),Vector3(-w,-h+r,0)]:
		back.push_back(p+basis*(corner-Z*d))
		front.push_back(p+basis*(corner+Z*(d-lip)))
		top.push_back(p+basis*(corner-lip*corner.sign()+Z*d))
	for j in 8:
		var i := (j+1)%8
		_quad(back[j],back[i],front[i],front[j],tint)
		_quad(front[j],front[i],top[i],top[j],tint)
	_cap(back,-basis.z,tint,true)
	_cap(top,basis.z,tint,false)


# A continuous mitered section through the supplied bend centres. Transport
# the spoke around corners so that a pipe has no daylight at the joints.
func hose(path:PackedVector3Array,r:float,tint:Color,sides:=8) -> void:
	var axis := (path[1]-path[0]).normalized()
	var u := (Y if absf(axis.y)<.9 else X).cross(axis).normalized()
	var ring := PackedVector3Array()
	var first := PackedVector3Array()
	var facing := axis
	for i in path.size():
		var outgoing := (path[i+1]-path[i]).normalized() if i+1<path.size() else axis
		var normal := (axis+outgoing).normalized()
		u = (u-normal*u.dot(normal)).normalized()
		var v := normal.cross(u)
		var start := _points.size()
		ring.clear()
		for j in sides:
			var theta := TAU*j/sides
			var spoke := u*cos(theta)+v*sin(theta)
			var point := path[i]+r*spoke
			_corner(point,spoke,tint)
			ring.push_back(point)
			if i>0:
				var k := start+(j+1)%sides
				_face(start+j-sides,k-sides,k,start+j)
		if i==0:first=ring.duplicate()
		axis = outgoing
	_cap(first,-facing,tint,true)
	_cap(ring,axis,tint,false)


func rod(a:Vector3,b:Vector3,r:float,tint:Color,sides:=8) -> void:
	hose(PackedVector3Array([a,b]),r,tint,sides)


func sleeve(p:Vector3,axis:Vector3,length:float,r:float,tint:Color,sides:=10) -> void:
	var half := axis*(length*.5)
	rod(p-half,p+half,r,tint,sides)
