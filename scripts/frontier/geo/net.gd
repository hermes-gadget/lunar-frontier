extends RefCounted
## Sparse surface nets. Each ray/solid transition contributes one quad and
## one point to its four neighbouring cells. A one-sample halo on each side
## gives identical vertices in independent chunks. All buffers are local to
## this job and safe to assemble on a worker.

const Bed = preload("res://scripts/frontier/geo/bedrock.gd")
const N := Bed.TILE * 2
const X := Vector3i(1,0,0)
const Y := Vector3i(0,1,0)
const Z := Vector3i(0,0,1)
const OFFSET := .126
var field: Bed
var corner: Vector2i
var ops: Array
var vertices := PackedVector3Array()
var indices := PackedInt32Array()
var normals := PackedVector3Array()
var tint := PackedVector2Array()
var faces := PackedVector3Array()
var _map:Dictionary[Vector3i,int]={}
var _counts:=PackedInt32Array()
var _natural:=PackedByteArray()


func _init(bed:Bed,key:Vector2i) -> void:
	field=bed
	corner=key
	ops=bed.sectors.get(key,[]).duplicate()


func _point(cell:Vector3i,point:Vector3,natural:bool) -> int:
	var id:int=_map.get(cell,-1)
	if id<0:
		id=vertices.size()
		_map[cell]=id
		vertices.append(point)
		_counts.append(1)
		_natural.append(1 if natural else 0)
	else:
		vertices[id]+=point
		_counts[id]+=1
		if not natural:_natural[id]=0
	return id


func _face(p:Vector3i,u:Vector3i,v:Vector3i,point:Vector3,positive:bool,natural:bool,draw:bool) -> void:
	var a:=_point(p,point,natural)
	var b:=_point(p+u,point,natural)
	var c:=_point(p+v,point,natural)
	var d:=_point(p+u+v,point,natural)
	if not positive:
		var temp:=b
		b=c
		c=temp
	# Bitwise complement marks adjacency-only faces for edge-normal blending.
	indices.append(a if draw else ~a)
	indices.append(b)
	indices.append(c)
	indices.append(b if draw else ~b)
	indices.append(d)
	indices.append(c)


# The samples above and below each boundary have opposite signs. The
# symmetric difference of adjacent columns contains every transverse edge,
# including the vertical mouths of tunnels. Empty space costs nothing.
func _wall(i:int,j:int,a:Array[float],b:Array[float],along_x:bool,natural:bool) -> void:
	var ia:=0
	var ib:=0
	var begin:=0
	while ia<a.size() or ib<b.size():
		var above:=a[ia] if ia<a.size() else INF
		var adjacent:=b[ib] if ib<b.size() else INF
		var end:=floori((minf(above,adjacent)-OFFSET)*2.)
		if (ia%2)!=(ib%2):
			for k in range(begin+1,end+1):
				var h:=float(k)*.5+OFFSET
				var da:=minf(above-h,h-a[ia-1] if ia>0 else INF)
				var db:=minf(adjacent-h,h-b[ib-1] if ib>0 else INF)
				var f:=clampf(da/maxf(.001,da+db),.025,.975)
				var point:=Vector3(float(i)*.5+.25,h,float(j)*.5+.25)
				if along_x:
					point.x+=.5*f
					_face(Vector3i(i+1,k-1,j),Z,Y,point,ia%2==0,natural,i>=0 and j>=0 and j<N)
				else:
					point.z+=.5*f
					_face(Vector3i(i,k-1,j+1),Y,X,point,ia%2==0,natural,j>=0 and i>=0 and i<N)
		if above<=adjacent:ia+=1
		if adjacent<=above:ib+=1
		begin=end


func build() -> void:
	var row:Array=[]
	var clean:Array[bool]=[]
	for j in range(-1,N+1):
		var prev:Array[float]=[]
		var prev_clean:=false
		for i in range(-1,N+1):
			var x:=i*.5+.25
			var z:=j*.5+.25
			var q:=Vector2(corner.x+x,corner.y+z)
			var profile:=field.slice(q.x,q.y,ops)
			var natural:=profile.size()==1 and profile[0]==field.base(q.x,q.y)
			for k in profile.size():
				var h:=profile[k]
				var layer:=floori((h-OFFSET)*2.)
				_face(Vector3i(i,layer,j),X,Z,Vector3(x,h,z),k%2==0,natural,i>=0 and j>=0 and i<N and j<N)
			if i>=0:_wall(i-1,j,prev,profile,true,natural and prev_clean)
			if j>=0:
				_wall(i,j-1,row[i+1],profile,false,natural and clean[i+1])
				row[i+1]=profile
				clean[i+1]=natural
			else:
				row.append(profile)
				clean.append(natural)
			prev=profile
			prev_clean=natural
	tint.resize(vertices.size())
	normals.resize(vertices.size())
	var contact:=PackedVector3Array()
	contact.resize(vertices.size())
	for key:Vector3i in _map:
		var idx:=_map[key]
		var pt:=vertices[idx]/float(_counts[idx])
		if _natural[idx]:
			pt.x=key.x*.5
			pt.z=key.z*.5
			pt.y=field.base(corner.x+pt.x,corner.y+pt.z)
			# Match every point on the border of a one-metre relief tile.
			if (key.x==0 or key.x==N) and key.z%2!=0:
				pt.y=(field.base(corner.x+pt.x,corner.y+pt.z-.5)+field.base(corner.x+pt.x,corner.y+pt.z+.5))*.5
			elif (key.z==0 or key.z==N) and key.x%2!=0:
				pt.y=(field.base(corner.x+pt.x-.5,corner.y+pt.z)+field.base(corner.x+pt.x+.5,corner.y+pt.z))*.5
		var cover:=field.base(corner.x+pt.x,corner.y+pt.z)-pt.y
		# UV2.x tells the material which normal to use. The uncut part of
		# this sector must shade exactly like the adjacent survey grid.
		# 0 = displaced grid, 1 = actual cut, 2 = intact ground on this mesh.
		tint[idx]=Vector2(2. if _natural[idx] else 1.,clampf(cover*.1,0.,1.))
		vertices[idx]=pt
		# Jolt quantizes each triangle mesh separately. A ray exactly on
		# a tile boundary can pass through both rounded edges. Overlap
		# just the outer collision edges by a millimetre on each side.
		if key.x==0:pt.x-=.001
		elif key.x==N:pt.x+=.001
		if key.z==0:pt.z-=.001
		elif key.z==N:pt.z+=.001
		contact[idx]=pt
	var write:=0
	for j in range(0,indices.size(),3):
		var a:=indices[j]
		var draw:=a>=0
		if not draw:a=~a
		var b:=indices[j+1]
		var c:=indices[j+2]
		var n:=(vertices[c]-vertices[a]).cross(vertices[b]-vertices[a])
		if n.length_squared()<.000000001:continue
		normals[a]+=n
		normals[b]+=n
		normals[c]+=n
		if not draw:continue
		indices[write]=a
		indices[write+1]=b
		indices[write+2]=c
		write+=3
		faces.append(contact[a])
		faces.append(contact[b])
		faces.append(contact[c])
	indices.resize(write)
	for idx in normals.size():
		normals[idx]=normals[idx].normalized() if normals[idx].length_squared()>0. else Vector3.UP
	_map.clear()
	_counts.clear()
	_natural.clear()


func mesh() -> ArrayMesh:
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV2]=tint
	arrays[Mesh.ARRAY_INDEX]=indices
	var output:=ArrayMesh.new()
	output.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return output
