extends RefCounted
## Bolt-on service heads hang above the selected instrument. The work
## order owns the parts, so disassembly and a vacant bench leave no ghost.
const T:=preload("res://scripts/frontier/sim/neighbourhood.gd")
const Parts:=preload("res://scripts/frontier/industry/fittings.gd")
const Hearth:=preload("res://scripts/structures/hearth.gd")
const Type:=preload("res://assets/identity/apogee.ttf")
var mounts:={}
var kit:=Parts.new()

func clear()->void:
	for i in mounts:_drop(mounts[i])
	mounts.clear()

func _drop(m:Dictionary)->void:
	if is_instance_valid(m.frame):
		m.frame.visible=false
		m.frame.queue_free()

func _pipes(i:int)->void:
	var gas:=i in [0,1,8,9,10]
	var paint:="water" if i==0 else "amber" if i in [3,6,9] else "frost"
	if gas:
		for k in 3:
			var at:=Vector3(-.385+k*.17,-.63,.06)
			kit.put("tube","alloy",at,Vector3(.14,.364,.14))
			kit.put("dome","alloy",at+Vector3.UP*.182,Vector3(.14,.081,.14))
			kit.put("tube",paint,at+Vector3.UP*.083,Vector3(.144,.07,.144))
			kit.rod(at+Vector3.UP*.21,at+Vector3.UP*.35,.031,"copper")
			kit.put("tube","dark",at+Vector3.UP*.27,Vector3(.102,.024,.102))
	else:
		var lamp:=i==2
		for k in 8:
			var at:=Vector3(-.43+k*.059,-.601,.03)
			kit.put("box",("glow" if lamp else paint) if k%2==0 else "alloy",at,Vector3(.039,.35,.17))
		kit.put("box","copper",Vector3(-.216,-.414,.021),Vector3(.5,.033,.137))
	kit.put("box","shell",Vector3(.29,-.57,0),Vector3(.46,.47,.29))
	kit.put("box","dark",Vector3(.29,-.5,.152),Vector3(.412,.223,.027))
	kit.put("box","dark",Vector3(.29,-.5,-.152),Vector3(.412,.223,.027))
	for side:float in [-1.,1.]:
		for k in 5:
			kit.put("box","copper",Vector3(.18+.066*k,-.731,.151*side),Vector3(.029,.095,.021))
		kit.put("box",paint,Vector3(.29,-.39,.174*side),Vector3(.41,.027,.016))

func _fixture(carrier:Node3D,i:int,station:Dictionary)->Dictionary:
	var frame:=Node3D.new()
	frame.name="Watch_"+str(i)
	carrier.add_child(frame)
	frame.position=station.pos+Vector3.UP*3.65
	frame.rotation.y=station.yaw*PI*.5
	if station.kind in ["workshop","control"]:
		var job:String=T.TEAMS[i][3]
		frame.position+=frame.basis*{"lab":Vector3(-2.5,0,.95),"control":Vector3(0,0,-2.4),
			"greenhouse":Vector3(2.55,0,1.),"bench":Vector3(2.55,0,-1.9)}[job]
	for s:float in [-1.,1.]:
		kit.rod(Vector3(.421*s,.19,0),Vector3(.421*s,-.36,0),.068,"alloy")
		kit.put("box","dark",Vector3(.421*s,.088,0),Vector3(.205,.17,.276))
		kit.put("box","amber",Vector3(.421*s,-.14,0),Vector3(.079,.069,.079))
	kit.put("box","shell",Vector3(0,-.308,0),Vector3(1.087,.119,.347))
	kit.put("box","dark",Vector3(0,-.832,0),Vector3(1.085,.06,.35))
	kit.rod(Vector3(-.545,-.336,0),Vector3(-.545,-.829,0),.042,"copper")
	kit.rod(Vector3(.533,-.327,0),Vector3(.533,-.829,0),.036,"alloy")
	_pipes(i)
	kit.flush(frame)
	for part in frame.get_children():
		if part is GeometryInstance3D:
			part.layers|=Hearth.LIGHT_MASK
			part.visibility_range_end=22.
	var lamps:=[]
	for side:float in [-1.,1.]:
		var label:=Label3D.new()
		label.text=T.TEAMS[i][0].to_upper()
		label.position=Vector3(.29,-.506,.17*side)
		label.rotation.y=0. if side>0 else PI
		label.font=Type
		label.font_size=56
		label.outline_size=0
		label.pixel_size=minf(.0013,.38/Type.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,56).x)
		label.modulate=Color("ffdfb1")
		label.visibility_range_end=13.
		frame.add_child(label)
		var light:=MeshInstance3D.new()
		light.mesh=kit._primitive("box","glow")
		light.position=Vector3(.29,-.58,.169*side)
		light.scale=Vector3(.34,.014,.02)
		light.layers|=Hearth.LIGHT_MASK
		light.visibility_range_end=18.
		frame.add_child(light)
		lamps.append(light)
	return {"frame":frame,"lamps":lamps,"id":station.id,"pos":station.pos,"yaw":station.yaw}

func sync(crew,town)->void:
	var sites:Dictionary=crew.w.works.sites
	for i in mounts.keys():
		var g:Dictionary=town.groups.get(i,{})
		var m:Dictionary=mounts[i]
		if g.get("work",0)!=m.id or m.id not in sites or m.pos!=sites[m.id].pos or m.yaw!=sites[m.id].yaw:
			_drop(m)
			mounts.erase(i)
	for i in town.groups:
		var g:Dictionary=town.groups[i]
		if not g.paid or g.work not in sites:continue
		if not mounts.has(i):mounts[i]=_fixture(crew,i,sites[g.work])
		var frame:Node3D=mounts[i].frame
		frame.visible=frame.position.distance_squared_to(crew.w.actor.position)<48.*48.
		if frame.visible:
			for lamp in mounts[i].lamps:
				lamp.visible=town.enabled(i)
