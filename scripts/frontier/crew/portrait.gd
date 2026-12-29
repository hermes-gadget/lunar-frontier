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
var _far:=PackedInt32Array()
var _fibre_uv:=PackedVector2Array()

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
	_features()
	_commit(result)
	_hair()
	_commit(result,true)
	_cast[slot]=result
	return result

func _commit(mesh:ArrayMesh,hair:=false)->void:
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=_v
	arrays[Mesh.ARRAY_NORMAL]=_n
	arrays[Mesh.ARRAY_COLOR]=_c
	arrays[Mesh.ARRAY_INDEX]=_i
	if hair:
		arrays[Mesh.ARRAY_TEX_UV]=_fibre_uv
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{.026:_far})
	else:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var pigment:=StandardMaterial3D.new()
	pigment.vertex_color_use_as_albedo=true
	pigment.vertex_color_is_srgb=true
	pigment.roughness=.69 if hair else .68
	pigment.metallic_specular=.21 if hair else .23
	if hair:
		pigment.albedo_texture=load("res://assets/crew/traverse_thread_grain.png")
		pigment.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		pigment.rim_enabled=true
		pigment.rim=.13
		pigment.rim_tint=.85
	mesh.surface_set_material(mesh.get_surface_count()-1,pigment)
	_v=PackedVector3Array()
	_n=PackedVector3Array()
	_c=PackedColorArray()
	_i=PackedInt32Array()

func _add(at:Vector3,tint:Color,normal:=Vector3.ZERO)->void:
	_v.append(Complexion.contour(at,_slot)*.001)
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

func _ear_profile(at:Vector3,side:float,sections:Array,receiver:=false)->void:
	# Radius fraction, projection in mm, pigment. Sweep from the centre
	# outward and tuck the final section back into the underlying surface.
	var root:=_v.size()
	var cols:=18
	for section:Array in sections:
		var radius:float=section[0]
		for k in cols:
			var angle:=side*TAU*k/cols
			var h:=sin(angle)*radius
			var d:=-cos(angle)*radius
			var out:float=section[1]
			var color:Color=section[2]
			var p:=Vector3(out,15.*h,10.*d)
			if not receiver:
				# Broader upper helix, recessed bowl and rounded lobe.
				var lobe:=smoothstep(-.22,-.88,h)*smoothstep(-5.,5.,out)
				p.x=lerpf(out,9.,lobe*.61)+1.8*h
				p.y=29.*h
				p.z=16.*d*(1.+.19*h)+4.*h
				color=color.lerp(PIGMENT[_slot],.52*lobe)
			p.x*=side
			_add(at+p,color)
	_finish(root,cols,sections.size())
	var back:=root+(sections.size()-1)*cols
	for k in range(1,cols-1):
		_i.append(root)
		_i.append(root+k+1)
		_i.append(root+k)
		_i.append(back)
		_i.append(back+k)
		_i.append(back+k+1)

func _receiver(ear:Vector3)->void:
	# A graphite acoustic insert, a keyed band and a rolled outer seal.
	var seal:=Color("24313a")
	var enamel:Color=BAND[_slot]
	_ear_profile(ear+Vector3(0,4.,-1.),1.,[
		[.16,20.1,Color("172328")],[.29,20.1,seal],[.34,20.9,seal],
		[.39,21.,Color("bbbab1")],[.45,20.9,enamel],[.61,20.,enamel],
		[.68,18.9,enamel.darkened(.23)],[.72,18.5,seal],
		[.87,17.6,Color("465864")],[.98,15.3,seal],[1.,12.,seal],
		[.83,7.,seal.darkened(.35)],[.55,2.,seal]],true)

func _features()->void:
	var tint:Color=PIGMENT[_slot]
	for s in [-1.,1.]:
		var ear:=Vector3(86.*s,1660,1.)
		_ear_profile(ear,s,[
			[.12,6.,tint.darkened(.42)],[.34,6.2,tint.darkened(.31)],
			[.48,10.7,tint.darkened(.05)],[.58,11.5,tint],
			[.71,8.4,tint.darkened(.21)],[.83,11.7,tint],[.93,9.6,tint],
			[1.,5.,tint.darkened(.10)],[.91,-6.,tint.darkened(.28)],
			[.44,-9.,tint.darkened(.28)]])
		_oval(ear+Vector3(8.9*s,-4.,-7.),Vector3(6.,8.,7.),tint)
		if s>0:_receiver(ear)
		else:_oval(ear+Vector3(7.*s,-19.,-3.),Vector3.ONE*3.2,Color("eaa15e"),Basis.IDENTITY,10)

func _hair()->void:
	var dark:Color=HAIR[_slot]
	var shine:Color=STRAND[_slot]
	var root:=_v.size()
	var count:=120
	var rows:=33
	var curls:=_slot==1
	var twist:=.38 if _slot==2 else -.2
	# Cropped at the temples, feathered into the existing fringe. Vary the
	# crown and silhouette, with longer hair gathered clear of the collar.
	for j in rows:
		var t:=float(j)/(rows-1)
		for k in count:
			var theta:=TAU*k/count
			var face:=cos(theta)
			var hairline:=lerpf(1624.,1739.,smoothstep(-.46,.81,face))
			if curls:hairline-=4.*maxf(face,0.)
			if _slot==0:hairline-=10.*sin(3.*theta+.1)*maxf(face,0.)
			if _slot==2:hairline-=maxf(face,0.)*8.*sin(theta*4.)
			hairline-=21.*exp(-pow((face-.31)/.156,2))
			hairline+=1.1*sin(11.*theta)+2.1*sin(5.*theta)+6.*sin(2.*theta)*twist
			var phi:=lerpf(asin(clampf((hairline-1690.)/127.,-1.,1.)),1.565,t)
			var rib:=sin(37.*theta+twist*38.*t+2.*sin(theta*3.+t*2.))
			if curls:rib=1.3+1.3*sin(23.*theta+sin(31.*t))*cos(27.*t+sin(12.*theta))
			var pressure:=cos(phi)*(1.+.009*rib+.011*cos(6.*theta-4.*t))
			var x:=sin(theta)*96.*pressure
			var y:=1690.+127.*sin(phi)
			var z:=-face*(124. if face>0. else 123.)*pressure+2.
			var pos:=Vector3(x,y,z)
			# A side part sweeps toward the temple. The short crop breaks
			# into smaller whorls and is tighter around the ears and nape.
			var crest:=sin(t*PI)*maxf(face,0.)
			var volume:=Vector3(sin(theta)*cos(phi),sin(phi),-face*cos(phi))
			if curls:
				var rosette:=sin(16.*theta+2.*sin(23.*t))*sin(28.*t+2.*sin(theta*8.))
				pos+=volume*(2.35*rosette+5.1*smoothstep(.14,.46,t)-4.*smoothstep(.26,.0,t))
			else:
				var part:float=.28 if _slot==0 else -.39
				pos+=volume*crest*(5.2+3.2*cos(4.*theta+2.*t)-8.*exp(-pow((wrapf(theta-part+.19*t,-PI,PI))/.091,2.)))
				pos.x+=crest*(-9. if _slot==0 else 13.)
			pos.x+=5.2*sin(PI*t)*face*twist
			pos.y+=.62*sin(17.*theta+28.*t)*sin(10.*theta-21.*t)
			pos.y+=rib*1.35*sin(phi)
			var tuck:=smoothstep(.132,.0,t)
			# Pull the root row inside the scalp at both temples and the
			# nape. Preserve a continuous shell beneath the large locks.
			pos.z+=15.*maxf(face,0.)*tuck
			pos.z-=11.*maxf(-face,0.)*tuck
			pos.x*=1.-.068*tuck
			# Follow groups of strands from root to crown. Avoid bright,
			# isolated points as the operator looks down at the wrist unit.
			var lock:=.5+.5*cos(13.*theta+twist*17.*t+sin(theta*3.))
			var fleck:=clampf((rib+.86)*.17+.22*lock,.0,.82)
			var roots:=smoothstep(.19,0.,t)
			_add(pos,dark.lerp(shine,fleck*(1.-.22*roots)).darkened(.04*roots).lightened(.047))
			_fibre_uv.append(Vector2(float(k)*17./count+t*twist*2.4,t*3.))
	_finish(root,count,rows)
	# Drop every second scalp ring at distance. Keep the actual part,
	# sideburns and knot while dropping individual locks completely.
	for j in range(0,rows-1,2):
		for k in range(0,count,2):
			var a:=root+j*count+k
			var b:=root+j*count+(k+2)%count
			_far.append_array([a,b,a+count*2,b,b+count*2,a+count*2])
	var first:=_i.size()
	if not curls:
		var high:=_slot==2
		var bundle:=Vector3(2.,1770.,102.) if high else Vector3(1.,1657.,109.)
		var axis:=Basis(Vector3.RIGHT,-.57 if high else .48)
		_oval(bundle,Vector3(37.,39.,25.),BAND[_slot],axis,18)
		bundle+=axis*Vector3(0,0,26.)
		_oval(bundle,Vector3(44.,43.,40.),dark,axis,24)
		for i in 18:
			var a:=TAU*i/18.
			var radial:=Vector3(cos(a),sin(a),0.)
			_oval(bundle+axis*radial*33.,Vector3(12.,8.,29.),dark.lerp(shine,.25+.21*cos(i*29.)),axis*Basis(Vector3.BACK,a+.31),12)
		for s in [-1.,1.]:
			var base:=Vector3(81.*s,1708.,-41.)
			_oval(base,Vector3(7.,29.,14.),dark,Basis(Vector3.RIGHT,.21*s))

	_far.append_array(_i.slice(first))
	# Project the knot along its axis. Crown lock strands have their own
	# flow coordinates below, independent of the shell's UV seam.
	for i in range(_fibre_uv.size(),_v.size()):
		var p:=_v[i]
		_fibre_uv.append(Vector2(p.x+p.z*.38,p.y)/.046)
	var groups:=86 if curls else 69
	for k in groups:
		var phase:=TAU*(k+.19*sin(k*2.7))/groups
		var length:=(.23 if curls else .53)+.11*sin(3.72*k)
		var start:=.012+.14*pow(absf(cos(k*1.56)),3) if not curls else .006+.51*fposmod(k*.381,1.)
		var turn:=.132 if curls else (.37 if _slot==2 else -.24)
		var hue:=dark.lerp(shine,.39+.14*cos(17.*k)).lightened(.049)
		var base:=_v.size()
		var steps:=12
		for j in steps:
			var t:=float(j)/(steps-1)
			var row:=clampf(start+t*length,0.,.94)*(rows-1)
			var angle:=phase+turn*t+.034*sin(6.*t+phase)
			if curls:angle+=.059*cos(6.*t+phase)
			var f:=fposmod(angle/TAU,1.)*count
			var a:=root+floori(row)*count+floori(f)
			var b:=root+floori(row)*count+(floori(f)+1)%count
			var p:=_v[a].lerp(_v[b],f-floorf(f))
			var q:=_v[a+count].lerp(_v[b+count],f-floorf(f))
			var point:=p.lerp(q,row-floorf(row))*1000.
			var normal:=_n[a].lerp(_n[b],f-floorf(f)).normalized()
			var guide:=Vector3(point.x/86.,(point.y-1690.)/135.,(point.z+10.)/106.).normalized()
			normal=guide.lerp(normal,.24).normalized()
			var tangent:=Vector3(cos(angle),0.,sin(angle)).slide(normal).normalized()
			var arch:=sin(PI*t)
			var radius:=(5.2 if curls else 4.7)*(.06+.94*arch)*(.94+.16*sin(37.*k))
			var lift:=(3.4 if curls else 2.8)*arch-2.6
			for edge in 6:
				var polar:=TAU*edge/6.
				var direction:=normal*cos(polar)+tangent*sin(polar)
				# Flatten the cross section into the scalp and soften its
				# edge normals so isolated black ribs do not divide locks.
				var tint:=hue.darkened(.11*(1.-cos(polar)))
				_v.append((point+normal*lift+(direction-.61*normal*cos(polar))*radius)*.001)
				_c.append(tint)
				_n.append(normal.lerp(direction,.36).normalized())
				_fibre_uv.append(Vector2(edge*.16,t*1.6))
		_lace(base,6,steps)
