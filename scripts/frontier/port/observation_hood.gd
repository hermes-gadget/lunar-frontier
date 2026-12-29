extends "res://scripts/frontier/industry/machining.gd"
## Removable retaining shoes on the cabin side of Halcyon's SightGallery.
## One indexed surface in the window mount's own frame, looking down -Z.
const Vessel:=preload("res://scripts/vehicles/flight_art.gd")


func configure(ship:Vessel,level:int)->void:
	var mount:Node3D=ship.parts.SightGallery
	fit(mount,"window",level,"RetainingShoes",2.1)
	if level<2:return
	var shoes:=mount.get_node("RetainingShoes") as MeshInstance3D
	shoes.transform=mount.global_transform.affine_inverse()*ship.view("window")
	shoes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _draw(_key:String)->void:
	# art/tanker/halcyon.py, sight_gallery. The 1683 x 743 bronze rim
	# starts at 937 mm depth. Its flat land starts 6 mm beyond the
	# 1563 x 623 opening. The next seal starts at |x|=820, |y|=358.
	# Lay one continuous 8 mm compression bead against its inside edge.
	_sweep(PackedVector3Array([
		Vector3(-.702,.352,-.936),Vector3(.702,.352,-.936),
		Vector3(.813,.241,-.936),Vector3(.813,-.241,-.936),
		Vector3(.702,-.352,-.936),Vector3(-.702,-.352,-.936),
		Vector3(-.813,-.241,-.936),Vector3(-.813,.241,-.936)
	]),.008,"rubber",true)
	for side:float in SIDES:
		for x:float in [-.572,-.218,.218,.572]:
			_shoe(Vector3(x,side*.334,-.933),Basis.IDENTITY,absf(x)<.3)
		for y:float in [-.146,.146]:
			_shoe(Vector3(side*.803,y,-.933),Basis(Vector3.BACK,PI*.5),false)


func _shoe(p:Vector3,frame:Basis,keyed:bool)->void:
	# Resilient pad, chamfered jaw, then two captive socket heads.
	put("panel","rubber",p,Vector3(.122,.030,.012),frame)
	var jaw:=p+Vector3.BACK*.008
	put("panel","dark",jaw,Vector3(.11,.025,.01),frame)
	if keyed:
		for side:float in SIDES:
			put("box","amber",jaw+frame.x*side*.007+Vector3.BACK*.005,
				Vector3(.006,.017,.003),frame)
	for side:float in SIDES:
		_socket(jaw+frame.x*side*.037+Vector3.BACK*.005)


func _socket(p:Vector3)->void:
	# Turned outer shoulder, flat face, then a true hexagonal recess
	# down to the graphite jaw. Alternate vertices split each hex flat.
	var start:=_vertices.size()
	for i in 12:
		var a:=i*TAU/12.
		var radial:=Vector3(cos(a),sin(a),0.)
		var hex_radius:=.0045 if i%2==0 else .0045*cos(PI/6.)
		var bore:=radial*hex_radius
		_vertices.append_array([
			p+radial*.009-Vector3.BACK*.001,
			p+radial*.009+Vector3.BACK*.002,
			p+radial*.0075+Vector3.BACK*.0035,
			p+bore+Vector3.BACK*.0035,
			p+bore-Vector3.BACK*.001])
		_normals.append_array([radial,radial,(radial+Vector3.BACK).normalized(),Vector3.BACK,-radial])
		for j in 5:
			var finish:="alloy" if j<4 else "rubber"
			_colours.append(Color(Fittings.TINT[finish]))
			_finishes.append(Fittings.metal_rough(finish))
		for j in 4:
			var u:=start+i*5+j
			var v:=start+((i+1)%12)*5+j
			_indices.append_array([u,u+1,v,v,u+1,v+1])
