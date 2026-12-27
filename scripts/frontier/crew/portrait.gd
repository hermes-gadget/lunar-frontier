extends RefCounted
## Traverse's moving lids, eyes, brow and temples were sculpted for a narrow
## hood opening. Finish each sitter's jaw, ears and hair for the pressure deck.
## Coordinates use the portrait atlas' original millimetres and rest frame.
## One cached head per operator. The source rig and its EVA suit stay shared.
const Complexion:=preload("res://scripts/frontier/crew/complexion.gd")
const HAIR := [Color("38221c"),Color("1e1717"),Color("211c22")]
const STRAND := [Color("85432e"),Color("3c2725"),Color("533a3c")]
const BAND := [Color("ef7941"),Color("3db6a1"),Color("bc8fe7")]
const PIGMENT := [Color("c58664"),Color("8e553e"),Color("b67853")]
static var _cast:={}
var _v:=PackedVector3Array()
var _n:=PackedVector3Array()
var _c:=PackedColorArray()
var _i:=PackedInt32Array()
var _slot:int

func install(rig:Skeleton3D,slot:int)->BoneAttachment3D:
	Complexion.new().fit(rig,slot)
	var joint:=BoneAttachment3D.new()
	joint.name="Portrait"
	rig.add_child(joint)
	joint.bone_name=&"Head"
	var head:=MeshInstance3D.new()
	joint.add_child(head)
	head.name="Cabin"
	head.transform=rig.get_bone_global_rest(rig.find_bone(&"Head")).affine_inverse()
	head.layers|=8
	head.mesh=model(slot)
	return joint

func model(slot:int)->ArrayMesh:
	if _cast.has(slot):return _cast[slot]
	_slot=slot
	var result:=ArrayMesh.new()
	result.resource_name=["Inez","Sam","Noor"][slot]
	_nape()
	_features()
	_hair()
	_commit(result)
	_cast[slot]=result
	return result

func _commit(mesh:ArrayMesh)->void:
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=_v
	arrays[Mesh.ARRAY_NORMAL]=_n
	arrays[Mesh.ARRAY_COLOR]=_c
	arrays[Mesh.ARRAY_INDEX]=_i
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var pigment:=StandardMaterial3D.new()
	pigment.vertex_color_use_as_albedo=true
	pigment.vertex_color_is_srgb=true
	pigment.roughness=.83
	pigment.metallic_specular=.18
	mesh.surface_set_material(mesh.get_surface_count()-1,pigment)
	_v=PackedVector3Array()
	_n=PackedVector3Array()
	_c=PackedColorArray()
	_i=PackedInt32Array()

func _add(at:Vector3,tint:Color,normal:=Vector3.ZERO)->void:
	_v.append(at*.001)
	_n.append(normal)
	_c.append(tint)

func _lace(start:int,cols:int,rows:int)->void:
	for y in rows-1:
		for x in cols:
			var a:=start+y*cols+x
			var b:=start+y*cols+(x+1)%cols
			for index in [a,b,a+cols,b,b+cols,a+cols]:_i.append(index)

func _finish(start:int,cols:int,rows:int)->void:
	_lace(start,cols,rows)
	for y in rows:
		for x in cols:
			var a:=start+y*cols
			var across:=_v[a+(x+1)%cols]-_v[a+posmod(x-1,cols)]
			var rise:=_v[a+x+(cols if y<rows-1 else 0)]-_v[a+x-(cols if y else 0)]
			_n[a+x]=rise.cross(across).normalized()

func _nape()->void:
	var root:=_v.size()
	var tint:Color=PIGMENT[_slot].darkened(.17)
	var rows:=[[1570.,8.,33.],[1575.,29.,61.],[1580.,43.,72.],[1588.,57.,83.],[1596.,68.,89.],[1604.,74.,94.],[1612.,77.,97.],[1624.,81.,102.],[1634.,83.,105.],[1646.,86.,109.],[1659.,86.,110.],[1680.,86.,112.],[1711.,87.,112.],[1733.,87.,102.],[1753.,81.,98.]]
	for row in rows:
		for k in 40:
			var angle:=TAU*k/40.
			var width:float=row[1]+[0.,3.,-3.][_slot]*smoothstep(1646.,1591.,row[0])
			var depth:float=-cos(angle)*(row[2] if cos(angle)<0. else 19.)
			_add(Vector3(width*sin(angle),row[0],depth),tint)
	_finish(root,40,rows.size())

func _oval(at:Vector3,r:Vector3,tint:Color,rot:=Basis.IDENTITY,n:=14)->void:
	var start:=_v.size()
	var rings:=n/2+1
	for j in rings:
		var rad:=PI*(float(j)/(rings-1)-.5)
		for k in n:
			var phi:=TAU*k/n
			var unit:=Vector3(sin(phi)*cos(rad),sin(rad),-cos(phi)*cos(rad))
			_add(at+rot*(unit*r),tint,rot*(unit/r).normalized())
	_lace(start,n,rings)

func _features()->void:
	var tint:Color=PIGMENT[_slot]
	var wide:float=[1.,1.11,.95][_slot]
	for s in [-1.,1.]:
		_oval(Vector3(8.5*wide*s,1646.,-126.9),Vector3(3.4,1.7,2.3),tint.darkened(.66),Basis(Vector3.BACK,s*.27),12)
		var ear:=Vector3(86.*s,1660,1.)
		_oval(ear,Vector3(12.,29.,17.),tint,Basis(Vector3.FORWARD,.12*s))
		_oval(ear+Vector3(9.2*s,3.,-2.),Vector3(4.,18.,10.),tint.darkened(.24))
		_oval(ear+Vector3(8.9*s,-4.,-7.),Vector3(6.,8.,7.),tint)
		if s>0:
			_oval(ear+Vector3(11.,4.,-1.),Vector3(7.,15.,10.),Color("213039"))
			_oval(ear+Vector3(16.,4.,-1.),Vector3(4.,10.,7.),BAND[_slot])
			_oval(ear+Vector3(18.,4.,-1.),Vector3(3.,6.,5.),Color("24323a"))
		else:_oval(ear+Vector3(7.*s,-19.,-3.),Vector3.ONE*3.2,Color("eaa15e"),Basis.IDENTITY,10)

func _hair()->void:
	var dark:Color=HAIR[_slot]
	var shine:Color=STRAND[_slot]
	var root:=_v.size()
	var count:=142
	var rows:=39
	var curls:=_slot==1
	var twist:=.38 if _slot==2 else -.2
	# Cropped at the temples, feathered into the existing fringe. Vary the
	# crown and silhouette, with longer hair gathered clear of the collar.
	for j in rows:
		var t:=float(j)/(rows-1)
		for k in count:
			var theta:=TAU*k/count
			var face:=cos(theta)
			var hairline:=lerpf(1596.,1740.,smoothstep(-.46,.81,face))
			if _slot==2:hairline-=maxf(face,0.)*12.*sin(theta*4.)
			hairline-=23.*exp(-pow((face-.31)/.135,2))
			hairline+=1.7*sin(11.*theta)+3.4*sin(5.*theta)+6.*sin(2.*theta)*twist
			var phi:=lerpf(asin(clampf((hairline-1690.)/127.,-1.,1.)),1.565,t)
			var rib:=sin(49.*theta+twist*45.*t+2.*sin(theta*3.+t*2.))+.21*sin(k*45.+j*12.)
			if curls:rib=1.3+1.6*sin(29.*theta+sin(42.*t))*cos(32.*t+sin(12.*theta))
			var pressure:=cos(phi)*(1.+.017*rib+.016*cos(6.*theta-4.*t))
			var x:=sin(theta)*96.*pressure
			var y:=1690.+127.*sin(phi)
			var z:=-face*(130. if face>0. else 128.)*pressure+2.
			var pos:=Vector3(x,y,z)
			pos.x+=5.2*sin(PI*t)*face*twist
			pos.y+=1.3*sin(17.*theta+37.*t)*sin(10.*theta-23.*t)
			pos.y+=rib*1.35*sin(phi)
			if j==0:pos.z+=13.*maxf(face,0.)
			var fleck:=clampf((rib+.66)*.18+.103*sin(k*59.),0.,1.)
			_add(pos,dark.lerp(shine,fleck))
	_finish(root,count,rows)
	if not curls:
		var high:=_slot==2
		var bundle:=Vector3(2.,1777.,108.) if high else Vector3(1.,1655.,113.)
		var axis:=Basis(Vector3.RIGHT,-.57 if high else .48)
		_oval(bundle,Vector3(37.,39.,25.),BAND[_slot],axis,18)
		bundle+=axis*Vector3(0,0,26.)
		_oval(bundle,Vector3(52.,50.,43.),dark,axis,24)
		for i in 18:
			var a:=TAU*i/18.
			var radial:=Vector3(cos(a),sin(a),0.)
			_oval(bundle+axis*radial*38.,Vector3(15.,10.,34.),dark.lerp(shine,.25+.21*cos(i*29.)),axis*Basis(Vector3.BACK,a+.31),12)
		for s in [-1.,1.]:
			var base:=Vector3(81.*s,1708.,-47.)
			_oval(base,Vector3(9.,36.,17.),dark,Basis(Vector3.RIGHT,.21*s))
