extends "res://scripts/frontier/orbit/structure_pressure.gd"
## Draw the same aperture and pressure shell as the walkable cabin, with
## the two sliding lateral tunnels machined separately. This avoids both
## GPU readback and deformation of a finished station's mesh.
static var _stamps:Dictionary={}


static func drawings(tier:int)->Dictionary:
	var detail:=clampi(tier,0,2)
	if _stamps.has(detail):return _stamps[detail]
	var factory:=new()
	factory.unit=Assembly.new()
	factory.unit.configure("core",detail,false)
	_stamps[detail]=factory._make()
	factory.unit.free()
	return _stamps[detail]


func _finish(label:String)->Mesh:
	var piece:=release(label) as MeshInstance3D
	return piece.mesh


func _make()->Dictionary:
	var parts:={}
	_shoulders()
	_axial_faces()
	_viewports(false)
	_deck(DOWN,true,false)
	_deck(UP,false,false)
	for face:Basis in [PORTS[0],PORTS[2]]:
		frame=Transform3D(face,Vector3.ZERO)
		_tunnel(END)
	parts.hull=_finish("LaunchShell")
	_tunnel(WALL)
	parts.lock=_finish("SlidingTrunk")
	_collector(parts)
	_rods(parts)
	_indicator(parts)
	return parts


func _collector(parts:Dictionary)->void:
	# Sunward +Z in panel coordinates. Width X folds around longitudinal Y.
	# The centre bus and the outer runners continue into StarterBooms.
	sleeve(-Z*.083,Y,8.367,.079,CARBON)
	for s:float in SIDES:
		var p:=Y*2.788*s-Z*.171
		sleeve(p,Y,.436,.196,SEAL,12)
		sleeve(p,Y,.246,.206,COPPER,12)
		block(p+Z*.081,Vector3(.439,.172,.368),STEEL)
		sleeve(Y*3.936*s,Y,.294,.113,ORANGE)
		sleeve(Y*3.936*s,Y,.176,.131,STEEL)
	parts.knuckle=_finish("CollectorKnuckle")
	sleeve(Vector3.ZERO,Y,8.383,.049,STEEL)
	sleeve(-Y*3.447,Y,.451,.063,ORANGE)
	for s:float in SIDES:
		sleeve(Y*2.788*s,Y,.27,.097,SEAL)
		sleeve(Y*2.788*s,Y,.134,.113,COPPER)
	parts.rail=_finish("LeafRunner")
	for s:float in SIDES:
		block(Y*4.162*s,Vector3(1.364,.078,.141),HONEY)
	parts.end=_finish("LeafEndCaps")


func _rods(parts:Dictionary)->void:
	# A shared pair of struts reaches both hinges at z = ±2.788 m.
	# The ram and its bore overlap at every point in the arc.
	for s:float in SIDES:
		var p:=Z*2.788*s
		sleeve(p+Y*.61,Y,1.22,.107,GRAPHITE)
		sleeve(p+Y*1.168,Y,.157,.118,COPPER)
		sleeve(p+Y*1.217,Y,.089,.122,ORANGE)
		sleeve(p,Z,.244,.153,STEEL,12)
		sleeve(p,Z,.279,.088,SEAL,12)
	parts.sleeve=_finish("FoldJack")
	for s:float in SIDES:
		var p:=Z*2.788*s
		sleeve(p-Y*.614,Y,1.236,.072,SILVER)
		sleeve(p-Y*.097,Y,.13,.084,COPPER)
	parts.ram=_finish("FoldRam")


func _indicator(parts:Dictionary)->void:
	# The little mechanical pressure witness sits on the blue-starboard
	# service block, clear of both guide pins and the registered land.
	lid(Vector3.ZERO,Vector3(.359,.678,.117),.062,GRAPHITE)
	lid(Z*.063,Vector3(.314,.619,.033),.036,STEEL)
	lid(Z*.084,Vector3(.281,.581,.037),.028,SEAL)
	for s:float in SIDES:
		for h:float in SIDES:
			var bolt:=Vector3(s*.143,h*.289,.078)
			sleeve(bolt,Z,.059,.018,COPPER,8)
		block(Y*s*.241+Z*.102,Vector3(.171,.014,.016),ORANGE)
	parts.frame=_finish("PressureWitness")
	for j in 7:
		var p:=Z*.103+Y*(j-3.)*.063
		block(p,Vector3(.212,.046,.019),CARBON)
	parts.dials=_finish("WitnessTrough")
	block(Vector3.ZERO,Vector3(.203,.039,.016),LENS)
	parts.lamp=_finish("WitnessVane")
