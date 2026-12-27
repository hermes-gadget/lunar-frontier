extends RefCounted
## Indoor hands use the existing Traverse finger tracks. Build the relaxed
## palm in its bind pose once, then sweep each digit along its own knuckles.
## All rings use millimetres in the unscaled rest frame of the original rig.
const SIDES:=16
const PALM:=[
	# Y, centre X and Z, thickness, breadth, forearm influence.
	[922.,343.,-43.,36.,42.,.95],
	[899.,346.,-50.,32.,38.,.53],
	[884.,346.,-54.,29.,34.,.23],
	[874.,346.,-57.,28.,34.,.12],
	[859.,345.,-61.,29.,41.,0.],
	[836.,342.,-69.,29.,47.,0.],
	[817.,344.,-73.,25.,49.,0.],
	[802.,346.,-76.,19.,47.,0.],
	[795.,346.,-78.,15.,42.,0.],
	[791.,346.,-79.,9.,32.,0.],
	[791.,346.,-79.,.2,.3,0.]
]
const DIGITS:=[["Index",21.,10.5],["Middle",22.,11.],["Ring",20.,10.],["Little",17.,8.7],["Thumb",24.,13.]]
var _v:=PackedVector3Array()
var _n:=PackedVector3Array()
var _c:=PackedColorArray()
var _b:=PackedInt32Array()
var _w:=PackedFloat32Array()
var _i:=PackedInt32Array()

func skin(rig:Skeleton3D)->Array:
	for side in ["Left","Right"]:
		var s:float=-1. if side=="Left" else 1.
		var wrist:=rig.find_bone(side+"Hand")
		var elbow:=rig.find_bone(side+"Forearm")
		for j in PALM.size():
			var row:Array=PALM[j]
			var at:=Vector3(s*row[1],row[0],row[2])
			_ring(at,Vector3.DOWN,s,Vector2(row[3],row[4]),wrist,elbow,row[5],j>0)
		for digit in DIGITS:_finger(rig,side,s,wrist,digit)
	var a:=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=_v
	a[Mesh.ARRAY_NORMAL]=_n
	a[Mesh.ARRAY_COLOR]=_c
	a[Mesh.ARRAY_BONES]=_b
	a[Mesh.ARRAY_WEIGHTS]=_w
	a[Mesh.ARRAY_INDEX]=_i
	return a

func _finger(rig:Skeleton3D,side:String,s:float,wrist:int,digit:Array)->void:
	var ids:=[wrist]
	var points:Array[Vector3]=[]
	for i in 3:
		var bone:=rig.find_bone(side+digit[0]+str(i+1))
		ids.append(bone)
		points.append(rig.get_bone_global_rest(bone).origin*1000.)
	var tip:Vector3=points[2]+rig.get_bone_global_rest(ids[3]).basis.y*digit[1]
	points.append(tip)
	var size:float=digit[2]
	for i in 3:
		var direction:=points[i].direction_to(points[i+1])
		var across:=direction
		if i:across=direction.lerp(points[i-1].direction_to(points[i]),.5).normalized()
		if not i:
			_ring(points[0]-direction*12.,direction,s,Vector2.ONE*size,wrist,ids[1],.08,false)
		var radius:=size*(1.13-i*.082)
		_ring(points[i],across,s,Vector2.ONE*radius,ids[i],ids[i+1],.5,true)
		for t:float in [.23,.48,.68,.79,.88,.97,1.]:
			if i<2 and t>.80:break
			var r:=size*(1.-i*.07)
			if i==2:r*=sqrt(maxf(.0001,1.-pow(smoothstep(.61,1.,t),2.)))
			var nail:=smoothstep(.19,.34,t)*smoothstep(.95,.73,t) if i==2 else 0.
			_ring(points[i].lerp(points[i+1],t),direction,s,Vector2(r*.94,r),ids[i+1],ids[i],.05 if t<.24 else 0.,true,nail)

func _ring(at:Vector3,axis:Vector3,side:float,r:Vector2,bone:int,other:int,weight:float,join:bool,nail:=0.)->void:
	var start:=_v.size()
	var dorsal:=(Vector3.RIGHT*side).slide(axis).normalized()
	var edge:=axis.cross(dorsal)
	for j in SIDES:
		var phi:=TAU*j/SIDES
		var a:=cos(phi)
		var b:=sin(phi)
		var plate:=nail*smoothstep(.60,.83,a)
		var shade:=Color(.939,.923,.893).lerp(Color("ffebe4"),maxf(0.,-a)*.67)
		_c.append(shade.lerp(Color(1.,.941,.921),plate))
		_v.append((at+dorsal*(r.x*a+.43*plate)+edge*r.y*b)*.001)
		var n:=(dorsal*a*r.y+edge*b*r.x).normalized()
		_n.append(n.lerp(axis,smoothstep(5.,0.,r.x)).normalized())
		for k in [bone,other,0,0]:_b.append(k)
		for f in [1.-weight,weight,0.,0.]:_w.append(f)
		if not join:continue
		var x:=start+j
		var y:=start+(j+1)%SIDES
		for k in [x-SIDES,x,y-SIDES,x,y,y-SIDES]:_i.append(k)
