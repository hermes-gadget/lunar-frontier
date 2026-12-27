extends RefCounted
## The Blender feet meet their original datum 0.9 m below the cabin.
## On a slope each of those spreaders seats on a different screw pile.
## Mounting centres come from the surveyed GLB contact patches.
const Survey:=preload("res://scripts/structures/footing.gd")
const Solid:=preload("res://scripts/structures/solid.gd")
const KINDS:=["hearth","crew_wing","workshop"]
const SHOE:=Color("555e69")
const ROD:=Color("b2bec5")
const DARK:=Color("232935")
const CERAMIC:=Color("d6dbd6")
const VERMILION:=Color("ee6b25")
const LEVEL:=-.9
const SIDES:=16
var _contacts:Dictionary
var _material:=StandardMaterial3D.new()
var _cylinder:Array
var _taper:Array
var _nut:Array
var _tool:SurfaceTool

func _init()->void:
	_contacts=JSON.parse_string(FileAccess.get_file_as_string(Survey.CONTACTS)).profiles
	_material.vertex_color_use_as_albedo=true
	_material.vertex_color_is_srgb=true
	_material.roughness=.49
	_material.metallic=.32
	var die:=CylinderMesh.new()
	die.top_radius=1.
	die.bottom_radius=1.
	die.height=1.
	die.radial_segments=SIDES
	die.rings=0
	_cylinder=die.get_mesh_arrays()
	die.top_radius=.62
	_taper=die.get_mesh_arrays()
	die.top_radius=1.
	die.radial_segments=6
	_nut=die.get_mesh_arrays()

func profile(hab,p:Dictionary)->Array:
	var decks:Array[AABB]=[]
	for support in hab.near(p.pos,18.):
		if support.id==p.id or hab.shape(support) not in ["floor","roof","beam","module"]:continue
		var bounds:AABB=hab.bounds(support)
		if bounds.end.y<=p.pos.y+LEVEL+.05:decks.append(bounds)
	var result:=[]
	for pad:Array in _contacts[p.kind]:
		var shoe:=Vector3(pad[0],LEVEL,pad[1])
		var world:Vector3=p.pos+hab.turn(shoe,p.yaw)
		var ground:float=hab.floor_level(Vector3(world.x,p.pos.y,world.z))
		for platform in decks:
			if platform.has_point(Vector3(world.x,platform.get_center().y,world.z)):
				ground=maxf(ground,platform.end.y)
		var gap:=world.y-ground
		# Cantilevered upper levels can cross a shaft. Do not run a pile
		# through another floor to reach remote terrain at the bottom.
		if gap<.018 or gap>5.5:continue
		var radius:=.34 if int(pad[2])==1 else .435
		result.append({"seat":shoe,"gap":gap,"radius":radius})
	return result

func _band(at:Vector3,low:float,high:float,radius:float,colour:Color,die:Array=[])->void:
	if high<=low:return
	if die.is_empty():die=_cylinder
	var vertices:PackedVector3Array=die[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=die[Mesh.ARRAY_NORMAL]
	var centre:=at+Vector3.UP*((high+low)*.5)
	var size:=Vector3(radius,high-low,radius)
	# Recesses under a collar get less reflected light even in deep shade.
	# Keep the cast and lit sides responsive to actual terrain lighting.
	var recess:=colour.darkened(.21)
	for i in die[Mesh.ARRAY_INDEX]:
		_tool.set_color(recess if vertices[i].y<0. else colour)
		_tool.set_normal((normals[i]/size).normalized())
		_tool.add_vertex(centre+vertices[i]*size)

func _pile(body:StaticBody3D,part:Dictionary)->void:
	var h:float=part.gap
	var r:float=part.radius
	var foot:Vector3=part.seat-Vector3.UP*h
	# The sunk lip hides the uneven edge of the drilled socket. Leave
	# the original upper yoke and its bearings untouched.
	_band(foot,-.22,minf(h+.016,.064),r*1.08,SHOE)
	if h<.065:return
	_band(foot,.056,minf(h,.116),r*.93,DARK)
	_band(foot,.088,minf(h,.15),r*.89,CERAMIC,_taper)
	_band(foot,.11,h+.028,r*.51,ROD)
	if h>.24:
		_band(foot,.13,.192,r*.68,VERMILION)
		_band(foot,h-.1,h+.013,r*.89,SHOE)
	if h>.42:
		var sleeve:=minf(h-.18,.15+h*.43)
		for i in 6:
			var bolt:=foot+Vector3.BACK.rotated(Vector3.UP,TAU*i/6.)*r*.98
			_band(bolt,.04,.103,r*.061,ROD,_nut)
		_band(foot,.18,sleeve,r*.626,SHOE)
		_band(foot,sleeve-.054,sleeve+.035,r*.735,DARK)
		_band(foot,sleeve-.032,sleeve+.018,r*.753,VERMILION)
		_band(foot,h-.156,h-.085,r*.7,DARK)
		_band(foot,h-.187,h-.15,r*.65,SHOE)
		_band(foot,h-.069,h-.044,r*.91,ROD)
		# Quartered flats on the travel indicator clamp.
		for i in 4:
			var latch:=foot+Vector3.BACK.rotated(Vector3.UP,PI*i*.5)*r*.735
			_band(latch,sleeve-.076,sleeve+.021,r*.09,SHOE,_nut)
			_band(latch,sleeve+.018,sleeve+.035,r*.075,ROD,_nut)
		# Service bands give a quick read on exposed travel.
		for mark in range(1,floori((sleeve-.19)/.25)+1):
			var y:=.175+mark*.25
			_band(foot,y-.015,y+.015,r*.656,ROD)
	# Cover the shaft and the broad foot. The original strut collider
	# starts at the seat on Hearth. The annex export has no lower ram.
	if h>.16:Solid.column(body,foot+Vector3.UP*(h*.5),r*.61,h)
	Solid.column(body,foot,r,.21)

func fit(node:Node3D,id:int,data:Array,layers:int)->void:
	var old:=node.get_node_or_null("Piles") as StaticBody3D
	if old:
		if old.get_meta("supports")==data:return
		node.remove_child(old)
		old.queue_free()
	if data.is_empty():return
	var body:=Solid.fixed(node,"Piles")
	body.set_meta("piece_id",id)
	body.set_meta("supports",data)
	_tool=SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tool.set_material(_material)
	for piece in data:_pile(body,piece)
	_tool.index()
	var view:=MeshInstance3D.new()
	view.layers|=layers
	view.mesh=_tool.commit()
	_tool=null
	body.add_child(view)
