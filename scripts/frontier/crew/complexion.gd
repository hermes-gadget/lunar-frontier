extends RefCounted
## Continue the original skinned, UV-mapped Traverse portrait below the edge
## of its respirator. A single continuous surface keeps the cheeks smooth
## across the seam. Cornea, eyelids, brows and all blink weights stay intact.
const NAMES:=["Inez","Sam","Noor"]
static var _faces:={}
var _slot:int
var _nasal:float
var _shape:float

func fit(rig:Skeleton3D,slot:int)->void:
	var face:MeshInstance3D=rig.get_node("Face"+NAMES[slot])
	if not _faces.has(slot):
		_slot=slot
		_nasal=[1.,1.1,.94][slot]
		_shape=[-.8,2.9,-2.8][slot]
		var result:=ArrayMesh.new()
		for j in face.mesh.get_surface_count():
			var arrays:=face.mesh.surface_get_arrays(j)
			var mat:StandardMaterial3D=face.mesh.surface_get_material(j)
			if mat.resource_name=="LF_Suit_Complexion":
				_continue(arrays,rig.find_bone(&"Head"))
				mat=mat.duplicate()
				mat.vertex_color_use_as_albedo=true
				mat.vertex_color_is_srgb=true
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			result.surface_set_material(j,mat)
		_faces[slot]=result
	face.mesh=_faces[slot]

func _nose(r:float,y:float)->float:
	var a:=r/_nasal
	var bridge:=10.1*exp(-pow(a/11.,2)-pow((y-1668.)/30.,2))
	var tip:=13.8*exp(-pow(a/11.,2)-pow((y-1655.)/10.8,2))
	var wings:=11.6*exp(-pow((a-12.)/6.7,2)-pow((y-1650.)/6.8,2))
	var septum:=4.8*exp(-pow(a/4.5,2)-pow((y-1646.)/6.,2))
	return bridge+tip+wings+septum

func _continue(a:Array,head:int)->void:
	var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
	var bone:PackedInt32Array=a[Mesh.ARRAY_BONES]
	var weight:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
	var triangles:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var color:=PackedColorArray()
	color.resize(v.size())
	color.fill(Color.WHITE)
	var edge:={}
	for i in v.size():
		var p:=v[i]*1000.
		var y:=p.y
		var r:=absf(p.x)
		var x:=roundi(p.x*100.)
		if not edge.has(x) or y<v[edge[x]].y*1000.:edge[x]=i
		# Unfold the edge that used to turn inward under the mask.
		var theta:=sqrt(maxf(.0001,1.-pow(r/86.,2)))
		var cheek:=6.*exp(-pow((r-40.)/24.,2)-pow((y-1668.)/21.,2))
		var depth:=(114.+.13*(y-1646.))*theta+cheek+_nose(r,y)
		if y<1715.:
			var fade:=maxf(smoothstep(1687.,1667.,y),smoothstep(21.,10.,r)*smoothstep(1715.,1694.,y))
			p.z=lerpf(p.z,-depth,fade)
		elif y>1730.:
			p.z=lerpf(p.z,-(114.-(y-1730.)*.28)*theta,smoothstep(1730.,1745.,y))
			var tuck:=smoothstep(1735.,1748.,y)
			p.z+=25.*tuck
			p.x*=1.-.18*tuck
			p.y+=(y-1730.)*.58
		v[i]=p*.001
	var columns:=edge.keys()
	columns.sort()
	var last:=[]
	for key in columns:last.append(edge[key])
	# Height, width at the angle of the jaw, depth of the mouth or chin.
	# The closed lip line follows each subject's own slight smile.
	for row in [
		[1641.,85.,113.],[1638.,84.,112.],[1634.,83.,111.4],[1630.,82.,111.],[1626.,81.,111.],
		[1623.,80.,111.7],[1621.,79.5,112.],[1619.,79.,112.6],[1616.,78.,112.4],
		[1615.,77.8,112.5],[1614.,77.5,112.5],[1611.,77.,112.3],[1608.,76.,111.4],
		[1604.,74.,109.],[1600.,71.,108.],[1596.,68.,108.],[1591.,63.,107.],
		[1586.,55.,104.],[1582.,45.,100.],[1578.,32.,93.],[1575.,22.,82.],[1572.,9.,64.]
	]:
		var next:=[]
		for key in columns:
			var y:float=row[0]
			var width:float=row[1]+_shape*smoothstep(1646.,1591.,y)
			var t:float=key/8600.
			var x:=t*width
			var r:=absf(x)
			var angle:=sqrt(maxf(.0001,1.-t*t))
			var depth:float=row[2]*angle+_nose(r,y)
			depth+=3.7*exp(-pow((r-44.)/24.,2)-pow((y-1668.)/23.,2))
			depth+=4.1*exp(-pow(r/37.,2)-pow((y-1592.)/13.,2))
			var f:=r/(24.*_nasal)
			var bow:float=exp(-pow((f-.27)/.24,2.))
			var shape:=smoothstep(1.04,.53,f)
			var lips:=smoothstep(1.,.86,f)
			var crease:=smoothstep(1.86,1.,f)*exp(-pow((y-1615.)/15.,2))
			var shade:=Color.WHITE
			var roll:=0.
			var ink:=Color("e4acae")
			match int(y):
				1623:roll=1.+.54*bow
				1621:roll=3.+.66*bow
				1619:
					roll=4.15+.62*bow
					shade=shade.lerp(ink,lips)
				1616:
					roll=2.94
					shade=shade.lerp(ink.darkened(.15),lips)
				1615:
					roll=1.86
					shade=shade.lerp(Color("7e4a50"),lips)
				1614:
					roll=3.04
					shade=shade.lerp(ink,lips)
				1611:
					roll=3.81
					shade=shade.lerp(Color("f5b9b9"),lips)
				1608:roll=2.23
			depth+=roll*shape-1.62*exp(-pow((f-1.)/.31,2))*crease
			depth+=1.28*exp(-pow((r-4.)/3.6,2)-pow((y-1631.)/8.,2))
			var level:=y+crease*(3.37*minf(f*f,1.)-.039*x+.46*bow)
			shade=shade.darkened(.106*smoothstep(1628.,1574.,y))
			if y<1608.:level+=7.*absf(t)*smoothstep(1608.,1578.,y)
			next.append(v.size())
			v.append(Vector3(x,level,-depth)*.001)
			var along:=x+7.*sin(.164*y-.08*x)*smoothstep(1641.,1616.,y)
			uv.append(Vector2(.5+along/188.,(_slot+(118.-(1641.-y)*.395)/122.)*.25))
			color.append(shade)
			for j in 4:
				bone.append(head if not j else 0)
				weight.append(1. if not j else 0.)
		for i in columns.size()-1:
			for j in [next[i],next[i+1],last[i],next[i+1],last[i+1],last[i]]:triangles.append(j)
		last=next
	# Area-weighted normals meet on the shared rim. Recreate tangents from
	# the portrait UVs once, before sharing the finished mesh across saves.
	var n:=PackedVector3Array()
	n.resize(v.size())
	for i in range(0,triangles.size(),3):
		var a0:=triangles[i]
		var b:=triangles[i+1]
		var c:=triangles[i+2]
		var normal:=(v[c]-v[a0]).cross(v[b]-v[a0])
		n[a0]+=normal
		n[b]+=normal
		n[c]+=normal
	for i in n.size():n[i]=n[i].normalized()
	var tangents:=PackedFloat32Array()
	for normal in n:
		var right:=Vector3.RIGHT.slide(normal).normalized()
		for value in [right.x,right.y,right.z,1.]:tangents.append(value)
	a[Mesh.ARRAY_VERTEX]=v
	a[Mesh.ARRAY_NORMAL]=n
	a[Mesh.ARRAY_TANGENT]=tangents
	a[Mesh.ARRAY_TEX_UV]=uv
	a[Mesh.ARRAY_COLOR]=color
	a[Mesh.ARRAY_INDEX]=triangles
	a[Mesh.ARRAY_BONES]=bone
	a[Mesh.ARRAY_WEIGHTS]=weight
