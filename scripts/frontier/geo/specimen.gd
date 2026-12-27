extends RefCounted
## Finds re-use the field case used on the descent vehicle. Survey heads,
## cables and optical ports are in metres, independent of graphics profile.
const Capsule=preload("res://assets/nadir/nadir.glb")
const TONES={"dark":"222b33","brass":"ce8444","enamel":"e2ddc9","blue":"396a84",
	"bright":"ff702c","retro":"7adcff","tape":"fab941"}
var _case:Mesh
var _parts:={}
var _metal:={}


func _init()->void:
	var set_root:=Capsule.instantiate()
	_case=set_root.find_child("DropCase",true,false).mesh
	set_root.free()
	for key:String in TONES:
		var finish:=StandardMaterial3D.new()
		finish.albedo_color=Color(TONES[key])
		finish.metallic=.66 if key in ["dark","brass"] else .18
		finish.roughness=.29 if key in ["brass","blue"] else .48
		if key in ["bright","retro"]:
			finish.emission_enabled=true
			finish.emission=finish.albedo_color
			finish.emission_energy_multiplier=1.28
		_metal[key]=finish


func _fit(parent:Node3D,key:String,point:Vector3,size:Vector3,tone:String)->MeshInstance3D:
	var part:=MeshInstance3D.new()
	if key not in _parts:
		if key=="barrel":
			var cylinder:=CylinderMesh.new()
			cylinder.height=1.
			cylinder.radial_segments=18
			_parts[key]=cylinder
		else:_parts[key]=BoxMesh.new()
	part.mesh=_parts[key]
	part.position=point
	part.scale=size
	part.material_override=_metal[tone]
	# Keep the silhouette of the mast and head across the full survey range.
	if size.y<.5 and size.x<.25 and not (key=="barrel" and size.x>.112):
		part.visibility_range_end=87.
	parent.add_child(part)
	return part


func _tube(host:Node3D,a:Vector3,b:Vector3,width:float,tone:String)->void:
	var part:=_fit(host,"barrel",(a+b)*.5,Vector3(width,a.distance_to(b),width),tone)
	part.basis=Basis(Quaternion(Vector3.UP,a.direction_to(b)))*part.basis


func field_case(instrument:bool)->Node3D:
	var rig:=Node3D.new()
	var case:=MeshInstance3D.new()
	case.mesh=_case
	case.scale=Vector3.ONE*.765
	case.position.y=-.032
	rig.add_child(case)
	for side:float in [-1.,1.]:
		var face:=Vector3(0,.215,.215*side)
		_fit(rig,"box",face,Vector3(.235,.114,.029),"dark")
		for i in 4:
			_fit(rig,"box",face+Vector3((i-1.5)*.045,.008,.019*side),Vector3(.032,.045,.009),"retro" if i==0 else "bright")
		_tube(rig,Vector3(-.194,.403,.134*side),Vector3(.194,.403,.134*side),.023,"brass")
		for x:float in [-.19,.19]:
			_fit(rig,"box",Vector3(x,.384,.134*side),Vector3(.026,.069,.04),"dark")
	if not instrument:
		_fit(rig,"box",Vector3(-.09,.395,0),Vector3(.184,.043,.202),"dark")
		_fit(rig,"box",Vector3(-.09,.419,0),Vector3(.147,.012,.152),"blue")
		for i in 5:_fit(rig,"box",Vector3(-.09,.429,.045-.023*i),Vector3(.113,.009,.01),"tape")
		return rig
	var base:=Vector3(.128,.355,0.)
	_tube(rig,base,base+Vector3.UP*.112,.116,"dark")
	_tube(rig,base+Vector3.UP*.105,base+Vector3.UP*.618,.042,"enamel")
	_tube(rig,base+Vector3.UP*.605,base+Vector3.UP*.696,.029,"brass")
	for i in 4:
		var h:=base+Vector3.UP*(.15+.13*i)
		_tube(rig,h,h+Vector3.UP*.031,.055,"dark")
	_tube(rig,base+Vector3.LEFT*.113,base+Vector3.UP*.18,.016,"brass")
	var head:=base+Vector3.UP*.673
	_fit(rig,"box",head,Vector3(.264,.137,.126),"enamel")
	_fit(rig,"box",head+Vector3.UP*.076,Vector3(.284,.022,.197),"dark")
	_tube(rig,head+Vector3.DOWN*.089,head+Vector3.DOWN*.064,.095,"brass")
	for side:float in [-1.,1.]:
		_fit(rig,"box",head+Vector3.BACK*.059*side,Vector3(.248,.109,.017),"dark")
		for x:float in [-.078,.078]:
			var lens:=head+Vector3(x,0,0)
			var dir:=Vector3.BACK*side
			_tube(rig,lens,lens+dir*.091,.09,"brass")
			_tube(rig,lens+dir*.086,lens+dir*.099,.079,"dark")
			_tube(rig,lens+dir*.097,lens+dir*.101,.056,"blue")
			_tube(rig,lens+dir*.1,lens+dir*.102,.028,"retro")
	_fit(rig,"box",head+Vector3.UP*.093,Vector3(.171,.012,.11),"bright")
	return rig
