extends RefCounted
## Shared stainless pipework, ceramic shells, rail joints and service cabinets.
## Group by surface and profile so long runs cost a handful of draw calls.
const Solid=preload("res://scripts/structures/solid.gd")
const Rail=preload("res://assets/industry/rail.glb")
const TINT:={"shell":"e6dfce","alloy":"86909a","dark":"26333f","rubber":"171c27",
	"copper":"c47042","amber":"ff701f","water":"44b6c1","glow":"aae9de","cold":"355a78"}
var groups:={}
var meshes:={}


func _primitive(shape:String,finish:String)->Mesh:
	var key:=shape+finish
	if key in meshes:return meshes[key]
	if shape=="rail" or shape=="support":
		var rig:=Rail.instantiate()
		var part:MeshInstance3D=rig.find_child("RailSpan" if shape=="rail" else "RailSupport",true,false)
		meshes[key]=part.mesh
		rig.free()
		return meshes[key]
	var mesh:PrimitiveMesh
	if shape=="box":mesh=BoxMesh.new()
	elif shape=="dome":
		var sphere:=SphereMesh.new()
		sphere.radial_segments=24
		sphere.rings=10
		mesh=sphere
	else:
		var barrel:=CylinderMesh.new()
		barrel.height=1.
		barrel.radial_segments=24
		mesh=barrel
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color(TINT[finish])
	mat.metallic=.69 if finish in ["alloy","copper","dark"] else .19
	mat.roughness=.37 if finish!="rubber" else .73
	if finish=="glow":
		mat.emission_enabled=true
		mat.emission=mat.albedo_color
		mat.emission_energy_multiplier=1.7
	mesh.material=mat
	meshes[key]=mesh
	return mesh


func put(shape:String,finish:String,pos:Vector3,size:Vector3,rot:=Basis.IDENTITY)->void:
	var mesh:=_primitive(shape,finish)
	if mesh not in groups:groups[mesh]=[]
	groups[mesh].append(Transform3D(rot.scaled_local(size),pos))


func rod(a:Vector3,b:Vector3,width:float,finish:String)->void:
	var span:=a.distance_to(b)
	if span<.001:return
	put("tube",finish,(a+b)*.5,Vector3(width,span,width),Basis(Quaternion(Vector3.UP,a.direction_to(b))))


func flush(node:Node3D)->void:
	for mesh:Mesh in groups.keys():
		var list:Array=groups[mesh]
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=mesh
		mm.instance_count=list.size()
		for i:int in list.size():mm.set_instance_transform(i,list[i])
		var part:=MultiMeshInstance3D.new()
		part.multimesh=mm
		node.add_child(part)
	groups.clear()


func _drum(pos:Vector3,w:float,h:float,surface:String)->void:
	put("tube",surface,pos+Vector3.UP*h*.5,Vector3(w,h,w))
	for level:float in [0.,h]:
		put("dome",surface,pos+Vector3.UP*level,Vector3(w,.42*w,w))
	for t:float in [.05,.18,.76,.95]:
		put("tube","amber" if t==.76 else "alloy",pos+Vector3.UP*t*h,Vector3(w+.05,.08,w+.05))
	for signum:float in [-1.,1.]:
		var tube:=pos+Vector3(signum*w*.39,0.,w*.39)
		rod(tube,tube+Vector3.UP*h,.055,"copper")
		for fraction:float in [.15,.49,.91]:
			put("box","dark",tube+Vector3.UP*h*fraction,Vector3(.1,.09,.12))


func equipment(kind:String,size:Vector3)->Node3D:
	var node:=Node3D.new()
	var body:=Solid.fixed(node,"Process skid")
	Solid.box(body,Vector3.UP*size.y*.5,size-Vector3(.15,0,.15))
	put("box","dark",Vector3.UP*.22,Vector3(size.x,.27,size.z))
	var w:=size.x*.5-.16
	var d:=size.z*.5-.16
	for x:float in [-w,w]:
		for z:float in [-d,d]:
			put("tube","rubber",Vector3(x,.12,z),Vector3(.29,.24,.29))
			put("tube","alloy",Vector3(x,.33,z),Vector3(.25,.19,.25))
		rod(Vector3(x,.45,-d),Vector3(x,.45,d),.13,"amber")
	for z:float in [-d,d]:rod(Vector3(-w,.46,z),Vector3(w,.46,z),.105,"alloy")
	match kind:
		"radiator":
			for i in 18:
				var x:=(i-8.5)*.294
				var tilt:=Basis(Vector3.RIGHT,-.31)
				put("box","cold",Vector3(x,1.77,0),Vector3(.24,2.6,.28),tilt)
				for side:float in [-1.,1.]:
					put("box","alloy",Vector3(x+side*.12,1.77,0),Vector3(.022,2.62,.33),tilt)
			for t:float in [0.,1.]:
				var left:=Vector3(-w,.55+t*2.44,.4-t*.8)
				rod(left,left+Vector3.RIGHT*w*2.,.15,"copper")
			for x:float in [-w,w]:
				rod(Vector3(x,.45,1.3),Vector3(x,2.85,-.38),.13,"alloy")
		"manifold","pump":
			for t:float in [-.42,.42]:
				rod(Vector3(-w,.85,t),Vector3(w,.85,t),.27,"copper")
				for side:float in [-1.,1.]:
					var p:=Vector3(w*side*.63,.58,t)
					_drum(p,.4,.7,"alloy")
					put("tube","amber",p+Vector3.UP*.9,Vector3(.42,.11,.42))
			if kind=="pump":
				rod(Vector3(-.87,1.62,0),Vector3(.87,1.62,0),.53,"dark")
				for i in 10:
					var x:=(i-4.5)*.13
					rod(Vector3(x,1.62,0),Vector3(x+.07,1.62,0),.66,"alloy")
		"tank":
			_drum(Vector3(0,.88,0),2.54,2.72,"shell")
			for dx:float in [-1.,1.]:
				var p:=Vector3(1.32,.36,dx*.285)
				rod(p,p+Vector3.UP*3.5,.055,"amber")
			for i in 12:rod(Vector3(1.33,.56+i*.27,-.28),Vector3(1.33,.56+i*.27,.28),.05,"alloy")
		"chemical","separator":
			var towers:=3 if kind=="separator" else 2
			for i in towers:
				var x:=(i-(towers-1)*.5)*(1.23 if towers==3 else 1.94)
				var h:=size.y-1.08-i*.19
				_drum(Vector3(x,.74,-.32),1. if towers==3 else 1.65,h,"shell" if i==0 else "alloy")
				for z:float in [-.32,.01]:
					var from:=Vector3(x,.35,d-.46+z)
					var bend:=Vector3(x,h+1.,d-.46+z)
					rod(from,bend,.115,"copper")
					rod(bend,Vector3(x,h+1.,-.36),.115,"copper")
					put("dome","dark",bend,Vector3.ONE*.18)
	# Field controller with inset terminal and guarded isolation switch.
	var face:=Vector3(-w*.46,.99,d-.13)
	put("box","shell",face,Vector3(.82,1.09,.34))
	put("box","dark",face+Vector3(0,.19,.181),Vector3(.65,.53,.03))
	put("box","cold",face+Vector3(-.06,.21,.204),Vector3(.42,.32,.02))
	for i in 5:
		put("box","glow",face+Vector3(-.21+i*.07,.16+i*.02,.22),Vector3(.04,.07+i*.04,.014))
	for i in 6:
		put("box","alloy",face+Vector3(-.13,-.16-i*.05,.18),Vector3(.35,.024,.03))
	rod(face+Vector3(.21,-.24,.18),face+Vector3(.21,-.24,.27),.17,"amber")
	flush(node)
	return node


static func mounting_height(m:Dictionary)->float:
	# H01's construction origin is the walkable deck. Land the flange
	# inside the roof skin (2.81–3.55 m), clear of the pressurised cabin.
	match m.get("site_kind",""):
		"hearth":return 3.21
		"station","terminal":return 3.65
		"air_plant":return 2.16
	return .17


func insulator(m:Dictionary,socket:Vector3)->Node3D:
	var node:=Node3D.new()
	node.position=socket
	var depth:float=socket.y-m.pos.y-mounting_height(m)
	var base:=Vector3.DOWN*depth
	rod(base,Vector3.DOWN*.31,.13,"alloy")
	if depth<1.5:
		rod(base,base+Vector3.UP*.16,.44,"dark")
		rod(base+Vector3.UP*.16,base+Vector3.UP*.21,.34,"copper")
	else:
		rod(base,base+Vector3.UP*minf(.86,depth*.38),.23,"dark")
	rod(Vector3.DOWN*.45,Vector3.ZERO,.09,"copper")
	for i in 4:
		var centre:=Vector3.DOWN*(.14+i*.06)
		rod(centre-Vector3.UP*.016,centre+Vector3.UP*.016,.23,"shell")
	put("tube","amber",Vector3.DOWN*.39,Vector3(.18,.1,.18))
	put("dome","copper",Vector3.ZERO,Vector3(.16,.145,.16))
	flush(node)
	return node

func _support(at:Vector3,axis:Vector3,height:Callable)->void:
	var direction:=Vector3(axis.x,0.,axis.z).normalized()
	var yaw:=Basis.looking_at(direction,Vector3.UP)
	var drop:=.746
	if height.is_valid():drop=at.y-float(height.call(at))
	if drop<.06:return
	if drop<2.15:
		put("support","",at,Vector3(1.,drop/.746,1.),yaw)
		return
	# Keep the bogie saddle and foot proportions on elevated spans.
	put("support","",at,Vector3.ONE,yaw)
	var floor_at:=at-Vector3.UP*drop
	put("box","dark",floor_at+Vector3.UP*.075,Vector3(.84,.15,.57),yaw)
	for side in [-1.,1.]:
		var offset:Vector3=yaw.x*side*.23
		rod(floor_at+offset,at+offset-Vector3.UP*.61,.14,"alloy")
		rod(floor_at+offset+Vector3.UP*.19,floor_at+offset+Vector3.UP*.32,.18,"amber")
	var steps:=maxi(1,ceili((drop-.86)/1.35))
	for i in steps:
		var lower:=floor_at+Vector3.UP*(.18+(drop-.86)*i/steps)
		var upper:=lower+Vector3.UP*(drop-.86)/steps
		var across:=yaw.x*(.23 if i%2==0 else -.23)
		rod(lower+across,upper-across,.052,"dark")

func route(line:Dictionary,height:=Callable())->Node3D:
	var node:=Node3D.new()
	var body:=Solid.fixed(node,"Track" if line.kind in ["lift","belt"] else "Line")
	body.set_meta(&"piece_id",line.id)
	var p:PackedVector3Array=line.path
	for i in range(1,p.size()):
		var a:=p[i-1]
		var b:=p[i]
		var length:=a.distance_to(b)
		if length<.01:continue
		var dir:=a.direction_to(b)
		var vertical:=absf(dir.y)>.90
		var rot:=Basis.looking_at(dir,Vector3.BACK if vertical else Vector3.UP)
		var mid:=(a+b)*.5
		if line.kind in ["pipe","power"]:
			var pipe:bool=line.kind=="pipe"
			var width:=.29 if pipe else .075
			rod(a,b,width,"alloy" if pipe else "rubber")
			Solid.strut(body,a,b,width*.5)
			for j in maxi(1,ceili(length/2.5)):
				var pos:=a+dir*j*2.5
				rod(pos-dir*.08,pos+dir*.08,width*1.16,"dark")
				rod(pos-dir*.038,pos+dir*.038,width*1.21,"water" if pipe else "amber")
			put("dome","alloy" if pipe else "amber",b,Vector3.ONE*width*1.05)
			continue
		var count:=maxi(1,ceili(length/2.))
		var span:=length/count
		for j in count:
			var pos:=a.lerp(b,(j+.5)/count)
			put("rail","",pos-rot.y*1.05,Vector3(1.,1.,(span+.02)/2.),rot)
			if not vertical and j%2==0 and length>=1.2:
				_support(pos-rot.y*.304,dir,height)
			if vertical:
				for side:float in [-1.,1.]:
					put("box","amber",pos+rot.x*(side*.55),Vector3(.09,.13,span),rot)
			for signum:float in [-1.,1.]:
				var aim:=rot*Basis(Vector3.UP,signum*.57)
				put("box","glow",pos+rot.x*signum*.36+rot.y*.02,Vector3(.056,.022,.26),aim)
		var block:=Solid.box(body,mid-rot.y*.16,Vector3(1.07,.35,length))
		block.basis=rot
	flush(node)
	return node
