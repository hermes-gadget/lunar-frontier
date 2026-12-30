extends Node3D
## Sectioned wall rock follows the editable tube. The geological beds break
## into chips on the verge and leave the navigable centre clear.
const Bed=preload("res://scripts/frontier/geo/bedrock.gd")
const Cavern=preload("res://scripts/frontier/geo/cavern.gd")
const Specimen=preload("res://scripts/frontier/geo/specimen.gd")
const HUE={"ice":Color(.352,.543,.656),"iron":Color(.512,.211,.107),
	"basalt":Color(.121,.126,.154),"skylight":Color(.331,.371,.448)}
const FINISH=["ced0c5","da7538","282c35","767a76","eab169","171c20"]
var _bed
var _survey
var _quality:=1
var _last:=Vector3.INF
var _revision:=-1
var _groups:={}
var _stone:ShaderMaterial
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
				surface.emission_energy_multiplier=.32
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
	var mast:=MeshInstance3D.new()
	mast.mesh=Specimen.piece("Mast",_quality)
	mast.visibility_range_end=78.
	frame.add_child(mast)
	_part(frame,Vector3(0,1.367,-.055),Vector3(w*.9,.48,.136),2)
	_part(frame,Vector3(0,1.648,.073),Vector3(w+.022,.043,.241),2)
	_part(frame,Vector3(0,1.655,.159),Vector3(w+.02,.034,.066),0)
	_part(frame,Vector3(0,1.36,0),Vector3(w,.53,.092),0)
	_part(frame,Vector3(0,1.38,.052),Vector3(w-.037,.423,.024),5)
	_part(frame,Vector3(0,1.15,.048),Vector3(w-.037,.067,.035),1)
	for s in [-1.,1.]:
		_part(frame,Vector3(s*(w*.5-.029),1.37,0),Vector3(.056,.55,.127),3)
		_part(frame,Vector3(s*(w*.5-.072),1.26,.067),Vector3(.017,.067,.012),4)
		_part(frame,Vector3(s*(w*.5-.072),1.47,.067),Vector3(.017,.067,.012),4)
		_part(frame,Vector3(s*(w*.5-.031),1.375,.038),Vector3(.052,.127,.097),1)
		_part(frame,Vector3(s*(w*.5-.029),1.384,.103),Vector3(.014,.065,.014),2)
	_type(frame,Vector3(0,1.496,.068),c.name.to_upper() if entrance else c.formation.to_upper(),.00206,Color("f1f1de"))
	if entrance:
		_type(frame,Vector3(0,1.36,.068),"−%02d m    /    %s"%[roundi(c.pos.y-c.center.y),c.formation],.00175,Color("ffcf83"))
		_type(frame,Vector3(0,1.235,.068),"ROOK  /  FIELD SURVEY",.00126,Color("b6cfd7"))
	else:
		_part(frame,Vector3(.34,1.85,0),Vector3(.037,.56,.037),2,true)
		_part(frame,Vector3(.34,2.064,0),Vector3(.114,.048,.114),3,true)
		_part(frame,Vector3(.34,2.124,0),Vector3(.093,.107,.093),4,true)
		_part(frame,Vector3(.34,2.186,0),Vector3(.107,.026,.107),2,true)
		_part(frame,Vector3(0,1.703,0),Vector3(.26,.109,.131),2)
		_part(frame,Vector3(0,1.71,.071),Vector3(.178,.037,.014),4)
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
		if d.kind not in ["rare","expedition"] or d.amount==0 or not d.name.begins_with(str(frame.get_meta("site"))+" · "):continue
		var dist:=frame.global_position.distance_to(d.pos)
		if dist<shortest:
			shortest=dist
			nameplate=_survey.TITLES[d.item]
			goal=d.pos
	var delta:=goal-frame.global_position
	var azimuth:=posmod(roundi(rad_to_deg(atan2(delta.x,-delta.z))),360)
	frame.get_node("Lead").text=nameplate
	frame.get_node("Range").text="%03d°   /   %.0f m    Δ%+d m"%[azimuth,delta.length(),roundi(delta.y)]


func _grow(veins:Dictionary,kind:String,p:Vector3,width:Vector3,yaw:float,tint:Color)->void:
	var local:=Basis.IDENTITY
	if kind!="Spall":local=Specimen.bedding(_bed,p,.47)
	var pose:=Transform3D(local*Basis(Vector3.UP,yaw)*Basis.from_scale(width),p)
	if not _floors.is_empty():
		var bounds:=pose*Specimen.piece(kind,_quality).get_aabb()
		for box in _floors:
			if bounds.intersects(box):return
	veins.get_or_add(kind,[]).append([pose,tint])


func _formation(style:String,index:int)->String:
	if style=="ice":
		if index%5 in [1,4]:return "Strike"
		return "Shelf" if index%3==0 else "Scarp"
	if style=="skylight" and index%2==0:return "Vitreous"
	return "Strike"


func _banks(veins:Dictionary,c:Dictionary,rng:RandomNumberGenerator,station:Vector3)->void:
	var tone:Color=HUE[c.style]
	for branch:Dictionary in c.passages:
		var ridge:Vector2=branch.front
		var bearing:=atan2(-ridge.y,ridge.x)
		for i in (38 if c.major else 20):
			var s:=rng.randf_range(.2,.8)
			var hand:float=-1. if i%2 else 1.
			var p:=Cavern.axis_point(branch,s)
			var q:=p
			var floor_m:float=_bed.column(p.x,p.y)[0]
			# Trace the bed beneath each bank, including floors under an overhang.
			for k in range(5,25):
				var trial:Vector2=p+branch.side*hand*k*.29
				var section:Array=_bed.column(trial.x,trial.y)
				if section.size()==1 or absf(section[0]-floor_m)>1.05:break
				q=trial
			if q.distance_to(p)<1.66:continue
			q=q.move_toward(p,.177)
			var wall:Array=_bed.column(q.x,q.y)
			if wall.size()<3:continue
			var anchor:=Vector3(q.x,wall[0],q.y)
			if anchor.distance_to(station)<1.6:continue
			var length:=rng.randf_range(1.03,2.28)
			var rise:=minf(wall[1]-wall[0]+.07,rng.randf_range(.88,2.75))
			var spread:=minf(q.distance_to(p)-.84,1.16)
			var pose:=Vector3(length,rise,spread)
			var yaw:=bearing+rng.randf_range(-.17,.17)
			_grow(veins,_formation(c.style,i),anchor,pose,yaw,tone)
			# Loose talus piles against the ledge. Vary density only after
			# computing the fixed deposits to keep both presets recognisable.
			for j in 7:
				var scatter:=q.move_toward(p,rng.randf_range(.02,1.26))
				scatter+=ridge*rng.randf_range(-.59,.59)
				var size:=rng.randf_range(.13,.46)
				var h:=rng.randf_range(.34,.93)
				var spin:=rng.randf_range(0.,TAU)
				if (_quality<2 and j>=4) or scatter.distance_to(p)<.96:continue
				var drop:float=_bed.column(scatter.x,scatter.y)[0]
				if absf(drop-floor_m)>1.2:continue
				var pt:=Vector3(scatter.x,drop,scatter.y)
				_grow(veins,"Spall",pt,Vector3(1.,h,.92)*size,spin,tone.darkened(.21))


func _portal(veins:Dictionary,c:Dictionary,retreat:bool)->void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=c.name.hash()+(374 if retreat else 661)
	var end:Vector3=c.exit if retreat else c.pos
	var origin:=Vector2(end.x,end.z)
	var along:Vector2=-c.axis if retreat else c.axis
	var bearing:=atan2(-along.y,along.x)
	var flank:=along.orthogonal()
	var signpost:=origin-flank*3.4
	var tone:Color=HUE[c.style]
	for side in [-1.,1.]:
		var hand:Vector2=flank*side
		var courses:=5 if retreat or not c.major else 10
		for j in courses:
			# Start outside the travel corridor, then step down onto the lip.
			# Keep the field of view to the sign and both return lanes clear.
			var run:float=-1.94+j*1.31+rng.randf_range(-1.16,1.16)
			var span:float=maxf(5.52,c.width*.73)+rng.randf_range(-1.39,2.91)
			var point:=origin+along*run+hand*span
			var x:=rng.randf_range(.99,2.16)
			var z:=rng.randf_range(.83,1.64)
			var h:=rng.randf_range(.54,1.48)
			if not retreat and point.distance_to(signpost)<2.:continue
			var y:float=_bed.top(point.x,point.y)
			if absf(y-_bed.base(point.x,point.y))>1.06:continue
			var anchor:=Vector3(point.x,y,point.y)
			var yaw:=bearing+rng.randf_range(-.85,.85)
			var host:=j%4 in [1,3] or j<2
			var size:=Vector3(x,h,z)
			if host:size*=Vector3(1.42,1.61,1.49)
			var material:=Color(.098,.097,.103) if host else tone
			_grow(veins,"Strike" if host else _formation(c.style,j),anchor,size,yaw,material)
			for n in 7:
				var offset:=point+along*rng.randf_range(-1.65,1.28)+hand*rng.randf_range(-1.43,1.27)
				var width:=rng.randf_range(.12,.69)
				var phase:=rng.randf_range(0.,TAU)
				if (_quality<2 and n>=4) or absf((offset-origin).dot(flank))<2.65:continue
				if not retreat and offset.distance_to(signpost)<.86:continue
				var foot:float=_bed.top(offset.x,offset.y)
				if absf(foot-y)>1.12:continue
				var small:=Vector3(offset.x,foot,offset.y)
				_grow(veins,"Spall",small,Vector3(1.,.57,.79)*width,phase,tone.darkened(.28))


# The largest horizontal radius of the High Spall mesh is under .63 m.
func _margin(p:Vector3,size:float,keep:Array[Vector3])->bool:
	var radius:=1.48+size*.63
	for spot in keep:
		if p.distance_squared_to(spot)<radius*radius:return false
	return true


# A bank of the main gallery can sit across the mouth of another
# passage. Sample the side paths across the width of each fragment.
func _clear_routes(paths:Array,t:float,across:float,radius:float)->bool:
	var reach:=radius+1.1
	if absf(across)<reach+.24:return false
	for path:Dictionary in paths:
		if across*path.reach<0.:continue
		var span:Vector2=path.span
		var dt:float=reach/path.length
		if t<span.x-dt or t>span.y+dt:continue
		var a:=Cavern.lateral(path,clampf(t-dt,span.x,span.y))
		var b:=Cavern.lateral(path,clampf(t,span.x,span.y))
		var c:=Cavern.lateral(path,clampf(t+dt,span.x,span.y))
		if across>=minf(a,minf(b,c))-reach and across<=maxf(a,maxf(b,c))+reach:return false
	return true


# Follow the original lip, checking each foot against the live, edited column.
# Use a separate stream and the existing Spall batch for the dull host rock.
func _talus(veins:Dictionary,op:Dictionary,paths:Array,span:Vector2,keep:Array[Vector3],seed_value:int)->void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=seed_value
	var branch:bool=op.mode=="passage"
	var length:float=op.length if branch else op.half.z
	var width:float=op.width if branch else op.half.x
	var steps:=mini(12,ceili((span.y-span.x)*length/(4.5 if branch else 6.4)))
	var bearing:=atan2(-op.front.y,op.front.x)
	for i in steps:
		var t:=lerpf(span.x,span.y,(i+rng.randf())/steps)
		var edge:Vector2=op.side*(-1. if rng.randf()<.5 else 1.)
		var bend:float=op.bend*width*.48*sin(t*TAU)*(1.-absf(t))
		if branch:bend+=Cavern.lateral(op,t)
		var axis:Vector2=op.origin+op.front*t*length+op.side*bend
		var lo:=0.
		var hi:=7. if branch else width*1.2
		# Keep the sample inside the cut even as its profile contracts.
		for k in 7:
			var mid:float=(lo+hi)*.5
			if Bed.section(axis+edge*mid,op)==Vector2.ZERO:hi=mid
			else:lo=mid
		var wall:=axis+edge*lo
		var scale_m:=rng.randf_range(.67,1.32)
		var direction:=1. if rng.randf()<.5 else -1.
		for j:int in 5:
			# A split plate and its shorter neighbour, then the fan of chips.
			var slab:=j<2
			var run:float=rng.randf_range(-.28,.28)+j*direction if slab else rng.randf_range(-1.4,1.55)
			var inward:=rng.randf_range(.21,.62) if slab else rng.randf_range(.47,1.97)
			var size:=(1.9 if j==0 else 1.12) if slab else rng.randf_range(.19,.66)
			var height:=rng.randf_range(.31,.83)
			var yaw:=bearing+rng.randf_range(-.44,.44) if slab else rng.randf_range(0.,TAU)
			var colour:=Color(.154,.145,.14).darkened(rng.randf_range(.02,.44))
			size*=scale_m
			var q:Vector2=wall+op.front*run-edge*inward
			var across:float=(q-op.origin).dot(op.side)
			if not branch and absf(t)>.44 and absf(across)<2.66+size*.63:continue
			var at:=t+run/length
			var centre:float=op.bend*width*.48*sin(at*TAU)*(1.-absf(at))
			if not _clear_routes(paths,at,across-centre,size*.63):continue
			var cut:=Bed.section(q,op)
			if cut.y-cut.x<.35:continue
			var p:=Vector3(q.x,cut.x,q.y)
			if absf(_bed.column(q.x,q.y)[0]-p.y)>.035:continue
			if not _bed.solid(p+Vector3(edge.x*(inward+.48),.43,edge.y*(inward+.48))):continue
			if _margin(p,size,keep):_grow(veins,"Spall",p,Vector3(1.,height,.91)*size,yaw,colour)


# Find the first actual roof, well down the open ramp. Break its two shoulders
# at unequal heights but keep the middle open to the sky and the return path.
func _crown(veins:Dictionary,c:Dictionary,tube:Dictionary,retreat:bool,keep:Array[Vector3])->void:
	var end:Vector3=c.exit if retreat else c.pos
	var along:Vector2=-c.axis if retreat else c.axis
	var origin:=Vector2(end.x,end.z)
	var flank:=along.orthogonal()
	var rng:=RandomNumberGenerator.new()
	rng.seed=c.name.hash()+(3187 if retreat else 1711)
	for hand:float in [-1.,1.]:
		var shoulder:=origin+flank*hand*maxf(4.2,c.width*.28)
		for step in range(5,ceili(c.length*.53),2):
			var q:=shoulder+along*step
			# Trace the immutable cut so an excavation only removes pieces.
			var roof:=Bed.section(q,tube)
			if roof==Vector2.ZERO or _bed.base(q.x,q.y)-roof.y<.96:continue
			var scale_m:=rng.randf_range(.71,1.32)
			for j:int in 6:
				var offset:=flank*hand*(j*.66+rng.randf_range(-.23,.23))
				var site:=q+offset+along*rng.randf_range(.06,1.53)
				var row:Array=_bed.column(site.x,site.y)
				var width:=rng.randf_range(1.35,2.84)*scale_m
				var rise:=rng.randf_range(.86,2.53)*scale_m
				var yaw:=atan2(-flank.y,flank.x)+rng.randf_range(-.65,.65)
				if row.size()>1 and row[-1]-row[-2]<.72:continue
				var top:float=row.back()
				if absf(top-_bed.base(site.x,site.y))>.04:continue
				var pos:=Vector3(site.x,top,site.y)
				if not _margin(pos,width,keep):continue
				_grow(veins,"Spall",pos,Vector3(width,rise,width*.77),yaw,Color(.121,.114,.11))
			break


func _publish(root:Node3D,veins:Dictionary)->void:
	if not _stone:_stone=Specimen.finish(get_parent().get("rock_material"))
	for kind:String in veins:
		var rows:Array=veins[kind]
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.use_custom_data=true
		batch.mesh=Specimen.piece(kind,_quality)
		batch.instance_count=rows.size()
		for i in rows.size():
			var t:Transform3D=rows[i][0]
			t.origin-=root.global_position
			batch.set_instance_transform(i,t)
			batch.set_instance_custom_data(i,rows[i][1])
		var bed:=MultiMeshInstance3D.new()
		bed.name=kind
		bed.multimesh=batch
		bed.material_override=_stone
		bed.visibility_range_end=89. if kind=="Spall" else 148.
		root.add_child(bed)


func _build(c:Dictionary)->void:
	var root:=Node3D.new()
	root.position=c.center
	add_child(root)
	_groups[c.name]=root
	var rng:=RandomNumberGenerator.new()
	rng.seed=c.name.hash()
	var veins:={}
	var point:=Cavern.station(c,_bed) if c.major else Vector3.INF
	_banks(veins,c,rng,point)
	var tube:Dictionary={}
	var keep:Array[Vector3]=[point]
	if _quality>=2:
		for brush:Dictionary in _bed.sectors.get(Bed.key(c.center.x,c.center.z),[]):
			if brush.mode=="gallery" and brush.pos==c.center:
				tube=brush
				break
		var entrance:Vector2=Vector2(c.pos.x,c.pos.z)-c.axis.orthogonal()*3.4
		keep.append(Vector3(entrance.x,c.pos.y,entrance.y))
		for d:Dictionary in _survey.deposits:
			if d.pos.distance_to(c.center)<c.length+12.:keep.append(d.pos)
		for branch:Dictionary in c.passages:
			var span:Vector2=branch.span
			var middle:=Vector2(lerpf(span.x,span.y,.23),lerpf(span.x,span.y,.77))
			_talus(veins,branch,c.passages,middle,keep,c.name.hash()+roundi(branch.reach*71.))
		if not tube.is_empty():_talus(veins,tube,c.passages,Vector2(-.44,.44),keep,c.name.hash()+4731)
	_publish(root,veins)
	for retreat:bool in [false,true]:
		var porch:=Node3D.new()
		porch.name="Return" if retreat else "Entry"
		porch.position=(c.exit if retreat else c.pos)-root.position
		root.add_child(porch)
		var cut:={}
		_portal(cut,c,retreat)
		if _quality>=2 and not tube.is_empty():
			var ramp:=Vector2(.44,.92) if retreat else Vector2(-.92,-.44)
			_talus(cut,tube,c.passages,ramp,keep,c.name.hash()+(1892 if retreat else 2377))
			_crown(cut,c,tube,retreat,keep)
		_publish(porch,cut)
	if not c.major:return
	var face:Vector2=-c.axis
	var margin:Vector2=Vector2(c.pos.x,c.pos.z)+face.orthogonal()*3.4
	var surface:float=_bed.top(margin.x,margin.y)
	if absf(surface-c.pos.y)<1.3:
		_marker(root,c,Vector3(margin.x,surface,margin.y),Vector3(face.x,0,face.y),true)
	var op:Dictionary=c.passages[0]
	var outward:Vector2=op.side*signf(op.reach)
	_marker(root,c,point,Vector3(-outward.x,0,-outward.y),false)
