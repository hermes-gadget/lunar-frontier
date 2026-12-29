extends MultiMeshInstance3D
## Levelling sleeves bridge the gap between the installed feet and the
## surveyed floor. No colliders, terrain edits or extra support for placement.
## Share one near batch across the entire group of machines.
const CONTACTS:="res://assets/footings/contacts.json"
const LIMBS:=&"mount_survey"
const SKIDS:=["tank","manifold","pump","radiator","separator","chemical"]
const STEEL:=Color("b1babe")
const SHOE:=Color("47545c")
const COLLAR:=Color("b67542")
# Streaming polls after 20 m of travel. Keep a margin beyond the near
# drawing on Low so the ground seats are in place before inspection.
const REACH:=[34.,48.,68.,90.]
var revision:=Vector2i(-1,-1)
var _profiles:Dictionary={}
var _pieces:Array[Transform3D]=[]
var _colours:=PackedColorArray()


func _init()->void:
	name="LevellingSleeves"
	var survey:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(CONTACTS))
	for kind:String in survey.profiles:
		var feet:Array[Vector3]=[]
		for row in survey.profiles[kind]:
			var edge:Array=survey.shapes[int(row[2])][0]
			var radius:=Vector2(edge[0],edge[1]).length()
			# Skip slab foundations and the large central beams.
			if radius<.7:feet.append(Vector3(row[0],radius,row[1]))
		_profiles[kind]=feet
	_profiles["borer"]=_profiles["digger"]
	_profiles["oxy_station"]=_skid(.842,.794,.18)
	_profiles["heat_exchanger"]=_skid(1.439,1.292,.214)
	var material:=StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.vertex_color_is_srgb=true
	# Dry, bead-blasted castings preserve value separation from the black
	# cable jacketing in indirect light. No unlit or emissive surfaces.
	material.roughness=.59
	material.metallic=.28
	var tube:=CylinderMesh.new()
	tube.radial_segments=12
	tube.rings=0
	tube.height=1.
	tube.material=material
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.mesh=tube
	multimesh.use_colors=true


static func _skid(width:float,length:float,radius:float)->Array[Vector3]:
	var feet:Array[Vector3]=[]
	for x:float in [-width,width]:
		for z:float in [-length,length]:feet.append(Vector3(x,radius,z))
	return feet


func _measure(rig:Node3D,kind:String,floor_at:Callable)->Array:
	var supports:=[]
	for foot:Vector3 in _profiles[kind]:
		var anchor:=rig.transform*Vector3(foot.x,0.,foot.z)
		var gap:=anchor.y-float(floor_at.call(anchor+Vector3.UP*.12))
		# The F40 has a flared sole up to .18 m, then a raised axle at
		# .409 m. Seat its shoulder where the uphill lip is lost in soil.
		# Never run a post through a floor, tunnel or unsupported platform.
		var buried:=kind=="fission" and gap<-.17 and gap>-.245
		if buried or (gap>.012 and gap<1.75):
			supports.append({"point":anchor,"gap":gap,"radius":foot.y})
	return supports


func _band(p:Vector3,a:float,b:float,r:float,tint:Color)->void:
	var size:=Vector3(2.*r,b-a,2.*r)
	_pieces.append(Transform3D(Basis.from_scale(size),p+Vector3.UP*((a+b)*.5)))
	_colours.append(tint)


func rebuild(stations:Dictionary,cards:Dictionary,floor_at:Callable,stamp:Vector2i,eye:Vector3,quality:int)->void:
	revision=stamp
	_pieces.clear()
	_colours.clear()
	var reach:float=REACH[clampi(quality,0,3)]
	for entry in stations.values():
		var kind:String=cards[entry.model.kind].art
		var rig:Node3D=entry.rig
		if not _profiles.has(kind) and kind in SKIDS:
			# Match the four rubber shoes on the process skid in Fittings.
			var size:Vector3=entry.model.size
			_profiles[kind]=_skid(size.x*.5-.16,size.z*.5-.16,.145)
		if not _profiles.has(kind) or rig.position.distance_squared_to(eye)>reach*reach:continue
		var cached:Dictionary=rig.get_meta(LIMBS,{})
		if cached.get("stamp")!=stamp or cached.get("pose")!=rig.transform:
			cached={"stamp":stamp,"pose":rig.transform,"feet":_measure(rig,kind,floor_at)}
			rig.set_meta(LIMBS,cached)
		for seat:Dictionary in cached.feet:
			var p:Vector3=seat.point
			var gap:float=seat.gap
			var radius:float=seat.radius
			if gap<0.:
				# Expose a narrow pressure ring above the ground. Limit it
				# below the lowest face of the pin (.291 m).
				_band(p,-gap-.085,minf(-gap+.037,.257),radius*.99,SHOE)
				if quality>=2:_band(p,-gap+.008,minf(-gap+.055,.273),radius*.88,STEEL)
			elif gap<.12:
				_band(p,-gap-.075,.008,radius*.97,SHOE)
			elif quality<2:
				# A sunk seat and piston suffice across the aisle. Reuse
				# the same cached terrain sample when changing presets.
				_band(p,-gap-.085,-gap+.066,radius,SHOE)
				_band(p,-gap+.058,.01,radius*.72,STEEL)
			else:
				_band(p,-gap-.085,-gap+.072,radius,SHOE)
				_band(p,-gap+.068,.012,.54*radius,STEEL)
				_band(p,-.072,.009,.83*radius,SHOE)
				if gap>.245:_band(p,-.104,-.068,.72*radius,COLLAR)
	if _pieces.size()>multimesh.instance_count:
		multimesh.instance_count=nearest_po2(_pieces.size())
	multimesh.visible_instance_count=_pieces.size()
	for i in _pieces.size():
		multimesh.set_instance_transform(i,_pieces[i])
		multimesh.set_instance_color(i,_colours[i])
	visible=not _pieces.is_empty()
