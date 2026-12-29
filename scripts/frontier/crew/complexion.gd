extends RefCounted
## Continue the original skinned, UV-mapped Traverse portrait below the edge
## of its respirator. A single continuous surface keeps the cheeks smooth
## across the seam. Cornea and eyelids retain shared landmarks and original blink weights.
const NAMES:=["Inez","Sam","Noor"]
# Matches art/crew/unmasked.py (millimetres in bind space).
const SPAN:=[25.8,28.2,24.1]
const HEIGHT:=[1.,1.21,.89]
const SLOPE:=[-.052,.018,-.024]
const SMILE:=[3.64,1.94,2.83]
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
			# The short hood fringe is entirely replaced on the pressure
			# deck. Its strands formerly crossed the unmasked forehead.
			if mat.resource_name.ends_with("Base") or mat.resource_name.ends_with("Strand"):continue
			if mat.resource_name in ["LF_Suit_Cornea","LF_Suit_Catchlight","LF_Suit_Lash","LF_Suit_TearLine"]:
				var orbit:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
				for i in orbit.size():
					var point:=_relax_lids(orbit[i]*1000.)
					# Seat both specular marks with the cornea.
					if slot==1 and mat.resource_name in ["LF_Suit_Cornea","LF_Suit_Catchlight"]:
						point.z+=1.12*smoothstep(17.,6.,absf(absf(point.x)-32.8))
					orbit[i]=point*.001
				arrays[Mesh.ARRAY_VERTEX]=orbit
			if slot==1 and mat.resource_name=="LF_Suit_Lash":
				_bind_lash(arrays)
			if mat.resource_name=="LF_Suit_Cornea":
				var uvs:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
				var centre:=Vector2((slot+.5)*320./1024.,1696./2048.)
				# Balance the apparent iris centres against each palpebral opening.
				# The wide-set iris pair needs slightly more medial offset.
				var eye:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
				var inset:float=[-.32,.22,-.08][slot]*320./(47.*1024.)
				for i in uvs.size():
					uvs[i]=centre.lerp(uvs[i],.904)+Vector2(signf(eye[i].x)*inset,0.)
				arrays[Mesh.ARRAY_TEX_UV]=uvs
			if mat.resource_name=="LF_Suit_Complexion":
				_continue(arrays,rig.find_bone(&"Head"))
				mat=mat.duplicate()
				mat.albedo_texture=load("res://assets/crew/unmasked.png")
				mat.normal_texture=load("res://assets/crew/unmasked_n.png")
				mat.normal_enabled=true
				mat.normal_scale=.41
				mat.albedo_color=Color("f1edec")
				mat.roughness_texture=mat.albedo_texture
				mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
				mat.roughness=1.
				mat.metallic_specular=.21
				mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			result.surface_set_material(result.get_surface_count()-1,mat)
		_faces[slot]=result
	face.mesh=_faces[slot]

# The underside of Sam's 0.511 mm lash cord falls below the source
# lid cutoff. Its head-only vertices must follow the upper rim or the
# cord stretches across the closed lid. Use only the original neighbours
# on the same triangle, so the stationary eye corners stay anchored.
func _bind_lash(a:Array)->void:
	var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var triangles:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var bone:PackedInt32Array=a[Mesh.ARRAY_BONES]
	var weight:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
	var donor:Dictionary[int,int]={}
	for t in range(0,triangles.size(),3):
		for k in 3:
			var i:=triangles[t+k]
			if weight[4*i+1]>0.:continue
			for j in 3:
				var other:=triangles[t+j]
				if weight[4*other+1]<=0.:continue
				if not donor.has(i) or v[i].distance_squared_to(v[other])<v[i].distance_squared_to(v[donor[i]]):
					donor[i]=other
	for i in donor:
		for k in 4:
			bone[4*i+k]=bone[4*donor[i]+k]
			weight[4*i+k]=weight[4*donor[i]+k]
	a[Mesh.ARRAY_BONES]=bone
	a[Mesh.ARRAY_WEIGHTS]=weight

# Fit the same rest-space aperture to both lids, the tear line, lash roots
# and ocular surface. Blend to zero before reaching the brow or nasal root.
func _relax_lids(p:Vector3)->Vector3:
	var centre:float=[30.7,32.8,31.6][_slot]
	var height:float=[1698.2,1696.6,1699.1][_slot]
	var amount:float=[.061,.104,.076][_slot]
	var blend:=smoothstep(20.,11.,absf(absf(p.x)-centre))*smoothstep(14.,6.,absf(p.y-height))
	p.y+=(height-p.y)*amount*blend
	return p

# Proportion the cartilage, ears, hair and skull in one frame. Keep the
# eye openings and all weighted landmarks in the original orbital frame.
static func contour(p:Vector3,slot:int)->Vector3:
	var side:=smoothstep(48.,88.,absf(p.x))
	var temple:float=[.112,.078,.12][slot]
	p.x*=1.-temple*side
	# Move the pinna forward with the ear canal and shorten the occiput.
	p.z-=8.*smoothstep(-84.,0.,p.z)+.193*maxf(p.z,0.)
	p.y+=7.8*smoothstep(1723.,1815.,p.y)
	return p

# Shape the profile in the sagittal plane without carving a seam through
# the cheek. The recessed root sits between the orbits. The oral mound
# and the chin have separate projections below the nose.
func _profile(r:float,y:float)->float:
	var root:float=[10.2,9.1,11.3][_slot]
	var chin:float=[9.1,8.8,8.1][_slot]
	var nasion:=root*exp(-pow(r/13.2,2)-pow((y-1696.)/15.8,2))
	var brow:=5.1*exp(-pow(r/40.,2)-pow((y-1724.)/17.,2))
	var mouth:=6.7*exp(-pow(r/39.,2)-pow((y-1621.)/24.,2))
	var pad:=chin*exp(-pow(r/39.,2)-pow((y-1588.)/19.,2))
	return mouth+pad-(nasion+brow)*maxf(smoothstep(17.,10.,r),maxf(smoothstep(1707.,1715.,y),smoothstep(1691.,1682.,y)))

func _nose(r:float,y:float)->float:
	var a:=r/_nasal
	var bridge:float=[9.6,7.7,10.8][_slot]*exp(-pow(a/11.,2)-pow((y-1668.)/30.,2))
	var tip:float=[12.,13.1,11.5][_slot]*exp(-pow(a/10.6,2)-pow((y-1658.)/12.2,2))
	var wings:=5.3*exp(-pow((a-12.1)/6.,2)-pow((y-1651.)/7.9,2))
	var septum:=2.3*exp(-pow(a/4.,2)-pow((y-1645.)/8.,2))
	var hollow:=.58*exp(-pow((a-8.5)/3.7,2)-pow((y-1646.)/3.5,2))
	return bridge+tip+wings+septum-hollow

func _uv(x:float,y:float)->Vector2:
	return Vector2(.5+x/188.,(_slot+(1762.-y)/244.)/3.)

func _cheek(r:float,y:float)->float:
	var arch:float=[4.3,3.7,5.3][_slot]
	var hollow:float=[1.4,.7,2.9][_slot]
	var cheek:=arch*exp(-pow((r-40.)/24.,2)-pow((y-1668.)/21.,2))
	# Carry the malar pad up to the lower orbital rim instead of leaving
	# a trough between the original inset eye and the new cheek.
	cheek+=4.4*exp(-pow((r-46.)/28.,2)-pow((y-1679.)/22.,2))
	cheek+=2.7*exp(-pow(r/28.,2)-pow((y-1632.)/16.,2))
	var fold:=r-(17.*_nasal+.374*(1645.-y)-.003*pow(1632.-y,2))
	cheek-=.79*exp(-pow(fold/3.8,2)-pow((y-1631.)/16.,2))
	return cheek-hollow*exp(-pow((r-47.)/18.,2)-pow((y-1618.)/23.,2))

func _continue(a:Array,head:int)->void:
	var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
	var bone:PackedInt32Array=a[Mesh.ARRAY_BONES]
	var weight:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
	var triangles:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var edge:={}
	# Select the seam in the untouched bind frame. Comparing new source
	# rows with a previously raised cheek selected interior vertices and
	# left overlapping triangles beneath the nose.
	for i in v.size():
		var key:=roundi(v[i].x*100000.)
		if not edge.has(key) or v[i].y<v[edge[key]].y:edge[key]=i
	var left:Array[int]=[]
	var right:Array[int]=[]
	for i in v.size():
		var p:=v[i]*1000.
		var y:=p.y
		var r:=absf(p.x)
		if p.x<=-85.95:left.append(i)
		if p.x>=85.95:right.append(i)
		# Unfold the edge that used to turn inward under the mask.
		var theta:=sqrt(maxf(.0001,1.-pow(r/86.,2)))
		var cheek:=_cheek(r,y)
		uv[i]=_uv(p.x,y)
		var depth:=(114.+.13*(y-1646.))*theta+cheek+_nose(r,y)
		if y<1715.:
			var fade:=maxf(smoothstep(1688.,1653.,y),smoothstep(21.,10.,r)*smoothstep(1715.,1694.,y))
			p.z=lerpf(p.z,-depth,fade)
		elif y>1730.:
			p.z=lerpf(p.z,-(114.-(y-1730.)*.28)*theta,smoothstep(1730.,1745.,y))
			var tuck:=smoothstep(1735.,1748.,y)
			p.z+=15.*tuck
			p.x*=1.-.13*tuck
			p.y+=(y-1730.)*.35
		# A cheek continues smoothly into the temporal plane. The
		# imported edge previously turned under the respirator gasket.
		p.z=lerpf(p.z,-depth,smoothstep(68.,86.,r))
		p.z-=_profile(r,y)
		p.y+=8.4*smoothstep(1686.,1647.,y)
		v[i]=_relax_lids(p)*.001
	left.sort_custom(func(a0:int,b0:int)->bool:return v[a0].y<v[b0].y)
	right.sort_custom(func(a0:int,b0:int)->bool:return v[a0].y<v[b0].y)
	var columns:=edge.keys()
	columns.sort()
	var last:=[]
	for key in columns:
		assert(v[edge[key]].y<1.659)
		last.append(edge[key])
	# Height, width at the angle of the jaw, depth of the mouth or chin.
	# The closed lip line follows each subject's own slight smile.
	for row in [
		[1639.7,85.8,113.2],[1638.,85.5,113.],[1634.,84.7,112.6],[1630.,83.5,112.4],[1626.,81.6,112.1],
		[1623.,80.,111.7],[1621.,79.5,112.],[1619.,79.,112.6],[1616.,78.,112.4],
		[1615.,77.8,112.5],[1614.,77.5,112.5],[1611.,77.,112.3],[1608.,76.,111.4],
		[1604.,74.,109.],[1600.,71.,108.],[1596.,68.,108.],[1591.,63.,107.],
		[1586.,57.,104.],[1582.,50.,101.],[1578.,43.,95.],[1575.,38.,86.],[1572.,33.,73.],
		# Carry the underside of the chin inside the moving throat.
		[1569.,27.,55.],[1566.,21.,32.]
	]:
		var next:=[]
		for key in columns:
			var y:float=row[0]
			var width:float=row[1]+_shape*smoothstep(1646.,1591.,y)
			width-=1.1*exp(-pow((y-1612.)/22.,2))
			var t:float=key/8600.
			var x:=t*width
			var r:=absf(x)
			var angle:=sqrt(maxf(.0001,1.-t*t))
			var depth:float=row[2]*angle+_nose(r,y)
			depth+=_cheek(r,y)+_profile(r,y)
			depth+=[4.2,6.2,4.8][_slot]*exp(-pow(r/37.,2)-pow((y-1592.)/13.,2))
			var f:float=r/SPAN[_slot]
			var bow:float=exp(-pow((f-.27)/.24,2.))
			var shape:=smoothstep(1.23,.48,f)
			var crease:=smoothstep(1.86,1.,f)*exp(-pow((y-1615.)/15.,2))
			var roll:=0.
			match int(y):
				1623:roll=1.+.54*bow
				1621:roll=3.+.66*bow
				1619:roll=4.15+.62*bow
				1616:roll=2.94
				1615:roll=1.86
				1614:roll=3.04
				1611:roll=3.81
				1608:roll=2.23
			depth+=.74*roll*shape-.78*exp(-pow((f-1.)/.31,2))*crease
			depth+=1.65*exp(-pow(r/22.,2)-pow((y-1621.)/10.,2))
			depth+=1.09*exp(-pow((r-4.7)/3.6,2)-pow((y-1632.)/10.,2))
			var level:float=y+crease*(SMILE[_slot]*minf(f*f,1.)+SLOPE[_slot]*x+.46*bow)
			level+=(y-1615.)*(HEIGHT[_slot]-1.)*crease
			if y<1608.:level+=6.*t*t*smoothstep(1608.,1578.,y)
			next.append(v.size())
			v.append(Vector3(x,level+8.4,-depth)*.001)
			uv.append(_uv(x,level))
			for j in 4:
				bone.append(head if not j else 0)
				weight.append(1. if not j else 0.)
		for i in columns.size()-1:
			for j in [next[i],next[i+1],last[i],next[i+1],last[i+1],last[i]]:triangles.append(j)
		left.push_front(next.front())
		right.push_front(next.back())
		last=next
	# Continue both open edges around the occiput, sharing rim indices
	# and normals. The old overlapping ellipsoid cut a line down each jaw.
	assert(left.size()==right.size())
	var sides:=24
	var previous:Array[int]=[]
	for j in left.size():
		var row:Array[int]=[right[j]]
		var l:=v[left[j]]*1000.
		var r:=v[right[j]]*1000.
		for k in range(1,sides):
			var fraction:=float(k)/sides
			var angle:=fraction*PI
			var at:=r.lerp(l,fraction)
			var radius:=lerpf(18.,112.,smoothstep(1576.,1634.,at.y-8.4))
			radius*=1.-.23*smoothstep(1719.,1764.,at.y)
			at.x=cos(angle)*(r.x-l.x)*.5
			at.z+=sin(angle)*radius
			# Continue the temporal skin colour past the pinna. The rear
			# wash occupies unused space below the chin on the same tile.
			var wash:=_uv(at.x,1529.+(at.y-1572.)*.16)
			var outer:=uv[left[j] if fraction>.5 else right[j]]
			row.append(v.size())
			v.append(at*.001)
			uv.append(outer.lerp(wash,smoothstep(0.,.26,sin(angle))))
			bone.append_array([head,0,0,0])
			weight.append_array([1.,0.,0.,0.])
		row.append(left[j])
		if j:
			for k in sides:
				triangles.append_array([previous[k],previous[k+1],row[k],previous[k+1],row[k+1],row[k]])
		previous=row
	# Fit the combined surface only once, including vertices shared by
	# the jaw and the cap. Rebuild all affected normals below.
	for j in v.size():v[j]=contour(v[j]*1000.,_slot)*.001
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
	# Relax the lateral plane through the denser mask rim. Leave the
	# nose, lids and weighted blink landmarks exactly where they are.
	for pass_index in 3:
		var avg:=n.duplicate()
		for i in range(0,triangles.size(),3):
			var a0:=triangles[i]
			var b:=triangles[i+1]
			var c:=triangles[i+2]
			avg[a0]+=n[b]+n[c]
			avg[b]+=n[a0]+n[c]
			avg[c]+=n[a0]+n[b]
		for j in n.size():
			if v[j].y<1.689:
				var amount:=maxf(smoothstep(.019,.045,absf(v[j].x)),.51*smoothstep(1.638,1.655,v[j].y))
				amount*=smoothstep(1.689,1.679,v[j].y)
				n[j]=n[j].lerp(avg[j].normalized(),amount).normalized()
	var tangents:=PackedFloat32Array()
	for normal in n:
		var tangent:=Vector3.RIGHT.slide(normal).normalized()
		for value in [tangent.x,tangent.y,tangent.z,1.]:tangents.append(value)
	a[Mesh.ARRAY_VERTEX]=v
	a[Mesh.ARRAY_NORMAL]=n
	a[Mesh.ARRAY_TANGENT]=tangents
	a[Mesh.ARRAY_TEX_UV]=uv
	a[Mesh.ARRAY_INDEX]=triangles
	a[Mesh.ARRAY_BONES]=bone
	a[Mesh.ARRAY_WEIGHTS]=weight
