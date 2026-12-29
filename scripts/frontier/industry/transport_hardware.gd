extends "res://scripts/frontier/industry/machining.gd"
## Both the articulated and pooled vehicles use the authored 95 mm tyre
## radius. All extra geometry sits below the loading pad or outboard of it.
const Sled:=preload("res://scripts/structures/sled.gd")
const CAR_RANGE:=[18.,32.,60.,60.]


func car(sled:Sled,level:int)->void:
	# Update carriers already in the pool as well as new ones. observe()
	# remains the sole owner of visible cargo, with its 2 m hysteresis.
	sled._threshold=CAR_RANGE[clampi(level,0,3)]
	Fittings.Detail.Coatings.apply(sled.car[0],level)
	fit(sled.car[0],"carrier",level,"Suspension",19.)
	for pivot in sled.wheels:fit(pivot,"hub",level,"GreaseCaps",9.)


func route(rig:Node3D,level:int)->void:
	for kind:StringName in [&"rail_sections",&"pipe_sections"]:
		if not rig.has_meta(kind):continue
		var steel:=kind==&"rail_sections"
		var id:=&"rail_hardware" if steel else &"pipe_hardware"
		if level>=2 and not rig.has_meta(id):
			var parts:Array[MultiMeshInstance3D]=[]
			for section:Array in rig.get_meta(kind):
				var mm:=MultiMesh.new()
				mm.transform_format=MultiMesh.TRANSFORM_3D
				mm.mesh=drawing("rail" if steel else "sleeve")
				mm.instance_count=section.size()
				for i in section.size():mm.set_instance_transform(i,section[i])
				var part:=MultiMeshInstance3D.new()
				part.multimesh=mm
				# The authored rail and pipe already cast their silhouette.
				part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				part.visibility_range_end_margin=2.
				rig.add_child(part)
				parts.append(part)
			rig.set_meta(id,parts)
		for part:MultiMeshInstance3D in rig.get_meta(id,[]):
			part.visibility_range_end=32. if level>=3 else 22.
			part.visible=level>=2


func _draw(key:String)->void:
	match key:
		"carrier":_suspension()
		"hub":_caps()
		"rail":_guideway()
		"sleeve":_sleeve()


func _guideway()->void:
	# The steel heads end at x = .479. A recessed conductor sits below
	# the flanges, with a ceramic saddle on every other sleeper.
	for side:float in SIDES:
		var x:=side*.49
		put("box","copper",Vector3(x,.947,0),Vector3(.039,.043,1.999))
		put("box","alloy",Vector3(side*.272,.793,0),Vector3(.052,.067,1.991))
		for z:float in [-.8,0.,.8]:
			var p:=Vector3(x,.905,z)
			put("box","dark",p,Vector3(.084,.104,.11))
			put("box","shell",p+Vector3(.036*side,0,0),Vector3(.046,.116,.077))
	finer(.034)
	for side:float in SIDES:
		for z:float in [-.8,0.,.8]:
			var p:=Vector3(side*.548,.906,z)
			bolt(p,Vector3.RIGHT*side,.041,"dark")
			put("box","amber",p-Vector3(side*.031,.102,0),Vector3(.043,.064,.129))
		for z:float in [-.4,.4]:
			put("panel","alloy",Vector3(side*.309,.787,z),Vector3(.21,.139,.094))


func _sleeve()->void:
	# Sandwich flanges either side of the authored blue wet-line stripe.
	for side:float in SIDES:
		put("tube","alloy",Vector3.UP*side*.097,Vector3(.386,.049,.386))
		put("tube","cold",Vector3.UP*side*.162,Vector3(.32,.088,.32))
	finer(.031)
	for i in 6:
		var outward:=Basis(Vector3.UP,TAU*i/6.).z
		var p:=outward*.179
		put("box","dark",p,Vector3(.028,.271,.028))
		for side:float in SIDES:bolt(p+Vector3.UP*side*.117,Vector3.UP*side,.034)


func _suspension()->void:
	for side:float in SIDES:
		var x:=.55*side
		# Low tie bar below the LIFT stencil, with an arch over each tyre.
		rod(Vector3(x,1.118,-.273),Vector3(x,1.118,.273),.046,"copper")
		for k:float in SIDES:
			var pivot:=Vector3(x,1.145,k*.482)
			var arm:=pivot+Vector3(0,.006,-k*.214)
			put("panel","alloy",arm,Vector3(.096,.121,.131))
			put("panel","dark",pivot+Vector3(.012*side,.136,0),Vector3(.081,.062,.258))
			bolt(arm+Vector3.RIGHT*side*.043,Vector3.RIGHT*side,.059,"dark")
			rod(arm,arm+Vector3(0,.119,-k*.097),.049,"amber")
	finer(.028)
	for side:float in SIDES:
		for k:float in SIDES:
			var p:=Vector3(.55*side,1.118,.195*k)
			rod(p+Vector3.FORWARD*.024,p+Vector3.BACK*.024,.065,"alloy")
			put("panel","amber",Vector3(.443*side,1.222,.652*k),Vector3(.121,.107,.128))


func _caps()->void:
	for side:float in SIDES:
		var axis:=Vector3.RIGHT*side
		var centre:=axis*.553
		rod(centre-axis*.017,centre+axis*.018,.081,"dark")
		bolt(centre+axis*.013,axis,.048)
		put("box","amber",centre+Vector3(0,.049,0),Vector3(.038,.051,.029))
