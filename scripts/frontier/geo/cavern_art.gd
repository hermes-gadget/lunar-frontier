extends Node3D
## Mineral druses follow the actual, editable walls. A passive survey plate
## at the primary portal identifies the known feature. Deep inside, a small
## instrument on the outer bank points to the nearest unrecovered find.
const Cavern=preload("res://scripts/frontier/geo/cavern.gd")
const COLORS={
	"ice":["5c9cac","a9c3cd","e1ebec"],
	"iron":["6d4233","a97854","ce9775"],
	"basalt":["53575f","817d73","aca698"],
	"skylight":["5a687f","88999f","bfc0b5"]
}
const FINISH=["ced0c5","da7538","282c35","767a76","eab169","171c20"]
var _bed
var _survey
var _quality:=1
var _last:=Vector3.INF
var _revision:=-1
var _groups:={}
var _crystals:={}
var _alloys:=[]
var _box:=BoxMesh.new()
var _tripod:=CylinderMesh.new()
var _floors:Array[AABB]=[]
var _archive_size:=-1


func prepare(field,atlas,level:int)->void:
	_bed=field
	_survey=atlas
	_quality=level
	_tripod.top_radius=.36
	_tripod.bottom_radius=.5
	_tripod.height=1.
	_tripod.radial_segments=8


func set_quality(level:int)->void:
	if level==_quality:return
	_quality=level
	_reset()


func protect(boxes:Array[AABB])->void:
	for bounds in boxes:
		for c:Dictionary in _survey.caves:
			if bounds.get_center().distance_to(c.center)<c.length+55.:
				_floors.append(bounds.grow(.5))
				_drop(c.name)
				_last=Vector3.INF
				break


func _drop(key:String)->void:
	if key not in _groups:return
	_groups[key].queue_free()
	_groups.erase(key)


func _reset()->void:
	for k:String in _groups.keys():_drop(k)
	_last=Vector3.INF


func follow(eye:Vector3)->void:
	if _revision!=_bed.revision:
		_revision=_bed.revision
		_reset()
	if _archive_size!=_survey.taken.size():
		_archive_size=_survey.taken.size()
		for key in _groups:
			var needle:Node3D=_groups[key].get_node_or_null("Pointer")
			if needle:_target(needle)
	if _last.distance_squared_to(eye)<16.*16.:return
	_last=eye
	for c:Dictionary in _survey.caves:
		var distance:=eye.distance_to(c.center)
		if distance>c.length+114.:
			_drop(c.name)
		elif distance<c.length+88. and c.name not in _groups:
			_build(c)


func _protected(p:Vector3)->bool:
	for box in _floors:
		if box.has_point(p):return true
	return false


func _material(index:int)->StandardMaterial3D:
	if _alloys.is_empty():
		for hex:String in FINISH:
			var surface:=StandardMaterial3D.new()
			surface.albedo_color=Color(hex)
			surface.metallic=.47
			surface.roughness=.39
			if hex==FINISH[5]:surface.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			if hex==FINISH[4]:
				surface.emission_enabled=true
				surface.emission=Color(hex)
				surface.emission_energy_multiplier=.84
			_alloys.append(surface)
	return _alloys[index]


func _part(root:Node3D,pos:Vector3,size:Vector3,id:int,pole:=false)->MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.position=pos
	part.scale=size
	part.mesh=_tripod if pole else _box
	part.material_override=_material(id)
	part.visibility_range_end=78.
	root.add_child(part)
	return part


func _type(root:Node3D,pos:Vector3,legend:String,pixel:float,color:Color)->Label3D:
	var label:=Label3D.new()
	label.position=pos
	label.font_size=48
	label.pixel_size=pixel
	label.modulate=color
	label.outline_size=3
	label.text=legend
	label.visibility_range_end=32.
	root.add_child(label)
	return label


func _marker(root:Node3D,c:Dictionary,p:Vector3,facing:Vector3,entrance:bool)->void:
	if _protected(p) or _bed.solid(p+Vector3.UP*1.85) or not _bed.solid(p-Vector3.UP*.1):return
	var frame:=Node3D.new()
	frame.name="Survey" if entrance else "Pointer"
	frame.position=p-root.position
	frame.rotation.y=atan2(facing.x,facing.z)
	root.add_child(frame)
	var w:=1.5 if entrance else 1.36
	_part(frame,Vector3(0,.65,0),Vector3(.078,1.78,.078),3,true)
	_part(frame,Vector3(0,.17,0),Vector3(.32,.58,.32),2,true)
	for h in [.39,.49,.85,1.03]:
		_part(frame,Vector3(0,h,0),Vector3(.10,.058,.10),1,true)
	_part(frame,Vector3(0,1.36,0),Vector3(w,.53,.092),0)
	_part(frame,Vector3(0,1.38,.052),Vector3(w-.037,.423,.024),5)
	_part(frame,Vector3(0,1.15,.048),Vector3(w-.037,.067,.035),1)
	for s in [-1.,1.]:
		_part(frame,Vector3(s*(w*.5-.029),1.37,0),Vector3(.056,.55,.127),3)
		_part(frame,Vector3(s*(w*.5-.072),1.26,.067),Vector3(.017,.067,.012),4)
		_part(frame,Vector3(s*(w*.5-.072),1.47,.067),Vector3(.017,.067,.012),4)
		var leg:=_part(frame,Vector3(.226*s,.42,.02),Vector3(.035,1.18,.035),3,true)
		leg.rotation.z=s*.43
	_type(frame,Vector3(0,1.496,.068),c.name.to_upper() if entrance else c.formation.to_upper(),.00206,Color("f1f1de"))
	if entrance:
		_type(frame,Vector3(0,1.36,.068),"−%02d m    /    %s"%[roundi(c.pos.y-c.center.y),c.formation],.00175,Color("ffcf83"))
		_type(frame,Vector3(0,1.235,.068),"ROOK  /  FIELD SURVEY",.00126,Color("b6cfd7"))
	else:
		_part(frame,Vector3(.34,1.85,0),Vector3(.037,.56,.037),2,true)
		_part(frame,Vector3(.34,2.09,0),Vector3(.188,.09,.092),4)
		_part(frame,Vector3(0,1.68,0),Vector3(.24,.12,.115),1)
		_type(frame,Vector3(0,1.36,.068),"",.00194,Color("ffcf83")).name="Lead"
		_type(frame,Vector3(0,1.234,.068),"",.00175,Color("b6cfd7")).name="Range"
		frame.set_meta("outlet",c.exit)
		frame.set_meta("site",c.name)
		_target(frame)


func _target(frame:Node3D)->void:
	var goal:Vector3=frame.get_meta("outlet")
	var nameplate:="Exit"
	var shortest:=INF
	for d:Dictionary in _survey.deposits:
		if d.kind!="rare" or d.amount==0 or not d.name.begins_with(str(frame.get_meta("site"))+" · "):continue
		var dist:=frame.global_position.distance_to(d.pos)
		if dist<shortest:
			shortest=dist
			nameplate=_survey.TITLES[d.item]
			goal=d.pos
	var delta:=goal-frame.global_position
	var azimuth:=posmod(roundi(rad_to_deg(atan2(delta.x,-delta.z))),360)
	frame.get_node("Lead").text=nameplate
	frame.get_node("Range").text="%03d°   /   %.0f m    Δ%+d m"%[azimuth,delta.length(),roundi(delta.y)]


# Chipped hexagonal prisms and platy inclusions. A single MultiMesh is
# sufficient per material per gallery, including the outer and inner banks.
func _facet(style:String)->Mesh:
	if _crystals.has(style):return _crystals[style]
	var material:=StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.vertex_color_is_srgb=true
	material.roughness=.24 if style=="ice" else .53
	material.metallic=.43 if style=="iron" else .14
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	st.set_smooth_group(-1)
	var sides:=6 if style in ["ice","skylight"] else 5
	var rings:Array[PackedVector3Array]=[]
	for j in 3:
		var points:=PackedVector3Array()
		for i in sides:
			var a:=TAU*i/sides
			var w:float=[.7,.91,.62][j]*(1.+sin(a*3.+j)*.15)
			var h:float=[-.42,.22,.87][j]+.08*sin(a*2.+j)
			points.append(Vector3(sin(a)*w*.52+.088*j,h,cos(a)*w*.52))
		rings.append(points)
	for i in sides:
		var k:=(i+1)%sides
		for j in 2:
			for p:Vector3 in [rings[j][i],rings[j+1][i],rings[j][k],rings[j][k],rings[j+1][i],rings[j+1][k]]:
				st.add_vertex(p)
		for p:Vector3 in [rings[2][i],Vector3(.11,1.14,.03),rings[2][k]]:st.add_vertex(p)
	st.generate_normals()
	var mesh:=st.commit()
	_crystals[style]=mesh
	return mesh


func _bank(root:Node3D,c:Dictionary,rng:RandomNumberGenerator)->void:
	var colors:Array=[]
	var transforms:Array=[]
	var tones:Array=COLORS[c.style]
	for branch:Dictionary in c.passages:
		var size:int=[27,34,44,56][_quality]
		for i in size:
			var s:=rng.randf_range(.24,.76)
			var hand:float=-1. if i%2 else 1.
			var p:=Cavern.axis_point(branch,s)
			var q:=p
			var floor_m:float=_bed.column(p.x,p.y)[0]
			# Walk the lateral section out to the wall. Stop before another
			# chamber or the exterior shoulder. Only plant supported rock.
			for k in range(5,25):
				var trial:Vector2=p+branch.side*hand*k*.29
				var section:Array=_bed.column(trial.x,trial.y)
				if section.size()==1 or absf(section[0]-floor_m)>1.05:break
				q=trial
			if q.distance_to(p)<1.56:continue
			q=q.move_toward(p,.29)
			var anchor:=Vector3(q.x,_bed.column(q.x,q.y)[0],q.y)
			if _protected(anchor):continue
			var scale_y:=rng.randf_range(.47,1.89)
			if c.style=="ice":scale_y*=1.35
			var dir:=Basis(Vector3.UP,rng.randf_range(0.,TAU))
			for j in (3 if _quality<2 else 5):
				var width:=rng.randf_range(.22,.54)
				var point:=anchor+dir.x*(j-1)*width*.31
				var turn:=dir*Basis(Vector3.BACK,(j-1.5)*.16)
				var scale3:=Vector3(width,scale_y*maxf(.34,1.-absf(j-1.5)*.32),width)
				if c.style=="iron":scale3*=Vector3(1.58,.83,.84)
				transforms.append(Transform3D(turn*Basis.from_scale(scale3),point-root.position))
				colors.append(Color(tones[rng.randi_range(0,2)]).darkened(.23))
			# Smaller spalled crystals and talus collect below the vein.
			for j in range(5+_quality*3):
				var scatter:=q.move_toward(p,rng.randf_range(.02,1.26))
				scatter+=branch.front*rng.randf_range(-.48,.48)
				var drop:float=_bed.column(scatter.x,scatter.y)[0]
				if absf(drop-floor_m)>1.2:continue
				var scale3:=Vector3(.8,rng.randf_range(.16,.68),.52)*rng.randf_range(.09,.41)
				var pt:=Vector3(scatter.x,drop,scatter.y)
				transforms.append(Transform3D(dir*Basis.from_scale(scale3),pt-root.position))
				colors.append(Color(tones[0]).darkened(rng.randf_range(.35,.68)))
	if transforms.is_empty():return
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	batch.mesh=_facet(c.style)
	batch.instance_count=transforms.size()
	for i in transforms.size():
		batch.set_instance_transform(i,transforms[i])
		batch.set_instance_color(i,colors[i])
	var bed:=MultiMeshInstance3D.new()
	bed.multimesh=batch
	bed.visibility_range_end=88.
	root.add_child(bed)


func _build(c:Dictionary)->void:
	var root:=Node3D.new()
	root.position=c.center
	add_child(root)
	_groups[c.name]=root
	var rng:=RandomNumberGenerator.new()
	rng.seed=c.name.hash()
	_bank(root,c,rng)
	if not c.major:return
	var face:Vector2=-c.axis
	var margin:Vector2=Vector2(c.pos.x,c.pos.z)+face.orthogonal()*3.4
	var surface:float=_bed.top(margin.x,margin.y)
	if absf(surface-c.pos.y)<1.3:
		_marker(root,c,Vector3(margin.x,surface,margin.y),Vector3(face.x,0,face.y),true)
	var op:Dictionary=c.passages[0]
	var outward:Vector2=op.side*signf(op.reach)
	var point:=Cavern.station(c,_bed)
	_marker(root,c,point,Vector3(-outward.x,0,-outward.y),false)
