extends RefCounted
## A common field case carries either a spectral camera or a folding data tray.
## Each mineral formation is a single draw with embedded contact and facet data.
const Capsule=preload("res://assets/nadir/nadir.glb")
const STRATA=preload("res://shaders/frontier_geo_lithology.gdshader")
const KINDS=["Shelf","Scarp","Resonance","Inclusion","Vitreous","Strike"]
const HIGH="res://assets/lithology/lithology.glb"
const LOW="res://assets/lithology/lithology_low.glb"
const Fittings:=preload("res://scripts/frontier/industry/fittings.gd")
const Housing:=preload("res://scripts/frontier/industry/enclosure_kit.gd")
const Finds:=preload("res://scripts/frontier/geo/expedition_find.gd")
static var _drawings:={}
static var _receiver:ArrayMesh
var _case:Mesh


func _init()->void:
	var set_root:=Capsule.instantiate()
	_case=set_root.find_child("DropCase",true,false).mesh
	set_root.free()


static func piece(key:String,quality:int)->Mesh:
	var high:=quality>=2
	if not _drawings.has(high):
		var file:PackedScene=load(HIGH if high else LOW)
		var root:=file.instantiate()
		var kit:={}
		for node:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
			kit[str(node.name)]=node.mesh
		root.free()
		_drawings[high]=kit
	return _drawings[high][key]


static func bedding(field,p:Vector3,radius:float)->Basis:
	# Seat the apron on the local support plane. At a sharp cut or shelf,
	# keep the buried centre upright instead of fitting across a cliff.
	var q:=p+Vector3.UP*.62
	var west:float=field.below(q-Vector3.RIGHT*radius)
	var east:float=field.below(q+Vector3.RIGHT*radius)
	var north:float=field.below(q-Vector3.BACK*radius)
	var south:float=field.below(q+Vector3.BACK*radius)
	var tilt:=Vector3(west-east,2.*radius,north-south)
	if tilt.length_squared()>5.46*radius*radius:return Basis.IDENTITY
	return Basis(Quaternion(Vector3.UP,tilt.normalized()))


static func finish(stock:ShaderMaterial=null)->ShaderMaterial:
	# Share the active region's light field between portal rock and deposits.
	if stock and stock.has_meta(&"strata"):return stock.get_meta(&"strata")
	var m:=ShaderMaterial.new()
	m.shader=STRATA
	m.set_shader_parameter("breccia",preload("res://assets/terrain/breccia.png"))
	m.set_shader_parameter("grain",preload("res://assets/terrain/fines.png"))
	m.set_shader_parameter("ejecta",preload("res://assets/terrain/ejecta.png"))
	if stock:
		for key:String in ["relief","drift","sun_vector","cascade_range"]:
			m.set_shader_parameter(key,stock.get_shader_parameter(key))
		stock.set_meta(&"strata",m)
	return m


func field_case(instrument:bool,quality:int=2)->Node3D:
	var rig:=Node3D.new()
	var case:=MeshInstance3D.new()
	case.mesh=_case
	case.scale=Vector3.ONE*.765
	case.position.y=-.032
	rig.add_child(case)
	var head:=MeshInstance3D.new()
	head.mesh=piece("Instrument" if instrument else "Record",quality)
	rig.add_child(head)
	return rig


func probe(item:String)->Node3D:
	var art:=Fittings.new()
	var rig:=Housing.new()
	rig._kit=art
	rig.name=Finds.SITES[item].title
	var trim:String=Finds.SITES[item].colour
	var dish:=item=="morrow_probe"
	# Telescoping legs share a braced collar. Neither survey signal needs
	# animated nodes or a constantly updating texture in a remote cave.
	art.put("tube","alloy",Vector3.UP*.315,Vector3(.07,.24,.07))
	art.put("tube","dark",Vector3.UP*.24,Vector3(.12,.059,.12))
	for i in 3:
		var axis:=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/3.)
		var foot:=axis*.41+Vector3.UP*.032
		var pivot:=Vector3.UP*.398+axis*.092
		art.rod(pivot,foot,.044,"alloy")
		art.rod(pivot,pivot.lerp(foot,.57),.068,trim)
		art.rod(pivot.lerp(foot,.49),pivot.lerp(foot,.6),.082,"dark")
		art.rod(Vector3.UP*.24,pivot.lerp(foot,.54),.018,"copper")
		art.put("tube","dark",foot,Vector3(.135,.048,.135))
		art.put("tube","alloy",foot+Vector3.UP*.029,Vector3(.118,.017,.118))
	rig._case(Vector3.UP*.542,Vector3(.453,.36,.264),.051,"shell")
	rig._case(Vector3.UP*.543,Vector3(.377,.324,.286),.035,"enamel")
	for face:float in [-1.,1.]:
		var az:=PI if face>0. else 0.
		art.put("box",trim,Vector3(0,.646,face*.144),Vector3(.333,.079,.013))
		rig._mark(Vector3(0,.645,face*.152),"MORROW" if dish else "SABLE",.043,Color("102333"),az,true)
		rig._mark(Vector3(0,.567,face*.15),"RX  04" if dish else "SPEC  12",.026,Color("d2e6e5"),az,true)
		for j in 9:
			art.put("box","glow" if j<6 else "dark",Vector3((j-4)*.031,.513,face*.147),Vector3(.019,.036,.008))
		for s:float in [-1.,1.]:
			var knob:=Vector3(.098*s,.441,face*.144)
			art.rod(knob,knob+Vector3.BACK*face*.033,.056,"copper")
			art.rod(knob+Vector3.BACK*face*.032,knob+Vector3.BACK*face*.038,.039,"rubber")
			art.put("box","copper",Vector3(.211*face,.552,.096*s),Vector3(.049,.11,.053))
		for j in 7:
			art.put("box","dark",Vector3(.227*face,.476+.024*j,0),Vector3(.015,.013,.123))
	art.put("tube","dark",Vector3.UP*.743,Vector3(.25,.059,.25))
	art.put("tube","copper",Vector3.UP*.781,Vector3(.196,.024,.196))
	art.put("tube","alloy",Vector3.UP*.812,Vector3(.152,.076,.152))
	if dish:_dish(rig,art)
	else:_spectrometer(rig,art)
	art.flush(rig,true)
	# A tripod is smaller than any production machine. Collapse its
	# brackets and fasteners at 19 m, keeping the beacon visible.
	Fittings.Detail.configure(rig,0)
	return rig


static func _dish(rig:Housing,art:Fittings)->void:
	var centre:=Vector3.UP*.864
	var tilt:=Basis(Vector3.RIGHT,.43)
	if not _receiver:
		# Revolve the concave reflector, rolled lip and conical backplate
		# together. The ten brushed petals share one cacheable draw.
		var s:=SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		var curve:=[Vector2(0,0),Vector2(.08,.005),Vector2(.19,.027),Vector2(.29,.064),Vector2(.36,.098),
			Vector2(.38,.109),Vector2(.387,.103),Vector2(.387,.084),Vector2(.278,.016),Vector2(.14,-.036),Vector2(.041,-.052)]
		for i in 40:
			var a:=Vector3.RIGHT.rotated(Vector3.DOWN,TAU*i/40.)
			var b:=Vector3.RIGHT.rotated(Vector3.DOWN,TAU*(i+1)/40.)
			for j in curve.size()-1:
				var one:Vector2=curve[j]
				var two:Vector2=curve[j+1]
				var delta:=two-one
				var tint:=Color("e56c20") if (i/4)%2 else Color("fa862d")
				if j>=4:tint=Color("ecdebd") if j==4 else Color("374955") if j in [5,8] else Color("cb531c")
				for k in [0,1,2,0,2,3]:
					var axis:=a if k<2 else b
					var p:=one if k==0 or k==3 else two
					s.set_color(tint)
					s.set_normal((Vector3.UP*delta.x-axis*delta.y).normalized())
					s.add_vertex(axis*p.x+Vector3.UP*p.y)
		var metal:=StandardMaterial3D.new()
		metal.vertex_color_use_as_albedo=true
		metal.vertex_color_is_srgb=true
		metal.roughness=.49
		metal.metallic=.39
		s.set_material(metal)
		_receiver=s.commit()
	var bowl:=MeshInstance3D.new()
	bowl.name="Reflector"
	bowl.mesh=_receiver
	bowl.transform=Transform3D(tilt,centre)
	rig.add_child(bowl)
	var feed:=centre+tilt.y*.252
	for j in 3:
		var anchor:=centre+tilt*(Vector3.RIGHT.rotated(Vector3.UP,j*TAU/3.)*.359+Vector3.UP*.099)
		art.rod(anchor,feed,.014,"alloy")
	art.rod(feed-tilt.y*.057,feed+tilt.y*.03,.078,"dark")
	art.rod(feed+tilt.y*.03,feed+tilt.y*.072,.069,"glow")
	art.rod(centre-tilt.y*.01,centre+tilt.y*.032,.145,"alloy")
	art.rod(centre+tilt.y*.032,centre+tilt.y*.038,.094,"dark")


static func _spectrometer(rig:Housing,art:Fittings)->void:
	var at:=Vector3.UP*.981
	art.rod(at+Vector3.BACK*.34,at+Vector3.FORWARD*.34,.339,"water")
	for face:float in [-1.,1.]:
		var axis:=Vector3.BACK*face
		art.rod(at+axis*.123,at+axis*.189,.367,"dark")
		art.rod(at+axis*.132,at+axis*.18,.377,"shell")
		for n in 5:
			var p:=at+axis*(.23+.021*n)
			art.rod(p,p+axis*.012,.367,"alloy")
		art.rod(at+axis*.325,at+axis*.369,.392,"shell")
		art.rod(at+axis*.368,at+axis*.379,.317,"dark")
		art.rod(at+axis*.378,at+axis*.389,.263,"copper")
		art.rod(at+axis*.388,at+axis*.391,.221,"cold")
		art.rod(at+axis*.39,at+axis*.394,.166,"enamel")
		art.rod(at+axis*.393,at+axis*.398,.089,"water")
		for j in 8:
			var rim:=at+axis*.367+Vector3.UP.rotated(Vector3.BACK,j*TAU/8.)*.178
			art.rod(rim,rim+axis*.012,.021,"alloy")
	art.put("box","dark",at+Vector3.UP*.187,Vector3(.107,.064,.32))
	art.put("box","glow",at+Vector3.UP*.222,Vector3(.067,.009,.12))
	rig._line([at+Vector3.RIGHT*.15,at+Vector3.RIGHT*.274,Vector3(.277,.791,0.),Vector3(.172,.696,0.)],.026,"copper")
