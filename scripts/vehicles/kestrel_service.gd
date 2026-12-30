extends Node3D
## S6 service pack. The three running assemblies are rigid to the original
## rotor, fender and wishbone datums. No extra joints or physics queries.
const SURFACE:=preload("res://scripts/frontier/industry/plant_surface.gdshader")
enum { RUBBER, GRAPHITE, ALLOY, IVORY, ORANGE, COPPER, CLOTH, WEBBING, NICKEL }
const PIGMENTS:=[
	Color("141a22"),Color("34414a"),Color("9da9ae"),Color("e1ddd0"),Color("f07932"),
	Color("bd6b3d"),Color("a0abb0"),Color("505a62"),Color("c5c9c9"),
]
# Metallic and roughness are packed in UV for the existing hardware shader.
const FINISHES:=[
	Vector2(.01,.83),Vector2(.41,.52),Vector2(.77,.34),Vector2(.05,.42),Vector2(.13,.42),
	Vector2(.82,.34),Vector2(.01,.76),Vector2(.01,.85),Vector2(.89,.32),
]
const LEFT:=Transform3D(Basis(Vector3.UP,PI),Vector3.ZERO)
const PORT_ROTOR:=Transform3D(Basis(Vector3.FORWARD,PI),Vector3.ZERO)
static var _wheel:WeakRef
var rotors:MultiMeshInstance3D
var guards:MultiMeshInstance3D
var links:MultiMeshInstance3D
var body:MeshInstance3D
var cabin:MeshInstance3D
var _exterior_parts:Array[MeshInstance3D]=[]
var _exposure:Array[Vector4]=[]
var _dust_step:=-1
var _headlight:MeshInstance3D
var _lamp_slot:=-1
var _rest:Material
var _dark:=StandardMaterial3D.new()


## Indexed, single-surface fittings in metres. Build once at the drawing
## datum, with optional attachment to named joints in the Traverse skin.
class Drawing:
	static var _finish:ShaderMaterial
	var bind:=-1
	var _point:=PackedVector3Array()
	var _normal:=PackedVector3Array()
	var _colour:=PackedColorArray()
	var _response:=PackedVector2Array()
	var _index:=PackedInt32Array()
	var _bones:=PackedInt32Array()
	var _weights:=PackedFloat32Array()

	func mesh()->ArrayMesh:
		var data:=[]
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX]=_point
		data[Mesh.ARRAY_NORMAL]=_normal
		data[Mesh.ARRAY_COLOR]=_colour
		data[Mesh.ARRAY_TEX_UV]=_response
		data[Mesh.ARRAY_INDEX]=_index
		if not _bones.is_empty():
			data[Mesh.ARRAY_BONES]=_bones
			data[Mesh.ARRAY_WEIGHTS]=_weights
		var result:=ArrayMesh.new()
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		if not _finish:
			_finish=ShaderMaterial.new()
			_finish.shader=SURFACE
		result.surface_set_material(0,_finish)
		return result

	func _vertex(p:Vector3,n:Vector3,paint:int)->void:
		_point.append(p)
		_normal.append(n)
		_colour.append(PIGMENTS[paint])
		_response.append(FINISHES[paint])
		if bind>=0:
			_bones.append_array([bind,0,0,0])
			_weights.append_array([1.,0.,0.,0.])

	func _cap(loop:PackedVector3Array,n:Vector3,paint:int)->void:
		var k:=_point.size()
		var reverse:=(loop[1]-loop[0]).cross(loop[2]-loop[0]).dot(n)>0.
		for p in loop:_vertex(p,n,paint)
		for i in range(k+1,k+loop.size()-1):
			if reverse:_index.append_array([k,i+1,i])
			else:_index.append_array([k,i,i+1])

	func _face(a:Vector3,b:Vector3,c:Vector3,d:Vector3,paint:int)->void:
		var n:=(b-a).cross(c-a).normalized()
		var i:=_point.size()
		_vertex(a,n,paint)
		_vertex(b,n,paint)
		_vertex(c,n,paint)
		_vertex(d,n,paint)
		_index.append_array([i,i+2,i+1,i,i+3,i+2])

	# A chamfered die with a narrow rolled edge on the exposed face.
	func plate(at:Vector3,n:Vector3,up:Vector3,size:Vector3,paint:int)->void:
		var y:=up.slide(n).normalized()
		var x:=y.cross(n)
		var w:=size.x*.5
		var h:=size.y*.5
		var t:=size.z*.5
		var c:=minf(w,h)*.32
		var lip:=minf(t*.56,c*.49)
		var top:=PackedVector3Array()
		var outer:=PackedVector3Array()
		var back:=PackedVector3Array()
		for q:Vector2 in [Vector2(-w+c,-h),Vector2(w-c,-h),Vector2(w,-h+c),Vector2(w,h-c),
				Vector2(w-c,h),Vector2(-w+c,h),Vector2(-w,h-c),Vector2(-w,-h+c)]:
			var p:=at+x*q.x+y*q.y
			back.append(p-n*t)
			outer.append(p+n*(t-lip))
			top.append(p+n*t-(x*signf(q.x)+y*signf(q.y))*lip)
		_cap(top,n,paint)
		_cap(back,-n,paint)
		for i in 8:
			var j:=(i+1)%8
			_face(back[i],back[j],outer[j],outer[i],paint)
			_face(outer[i],outer[j],top[j],top[i],paint)

	# Transport the section along the hose so its radius and facets remain
	# continuous around bends. End caps have a separate machined normal.
	func hose(path:PackedVector3Array,r:float,paint:int,sides:=8)->void:
		var first:=path[0].direction_to(path[1])
		var x:=(Vector3.RIGHT if absf(first.x)<.81 else Vector3.UP).slide(first).normalized()
		var k:=_point.size()
		for i in path.size():
			var n:=path[maxi(0,i-1)].direction_to(path[mini(path.size()-1,i+1)])
			x=x.slide(n).normalized()
			var y:=n.cross(x)
			for j in sides:
				var a:=TAU*j/sides
				var out:=x*cos(a)+y*sin(a)
				var p:=path[i]+out*r
				_vertex(p,out,paint)
			if i>0:
				for j in sides:
					var a:=k+j
					var b:=k+(j+1)%sides
					_index.append_array([a,b+sides,b,a,a+sides,b+sides])
				k+=sides
		_cap(_point.slice(k,k+sides),path[-2].direction_to(path[-1]),paint)
		var start:=k-(path.size()-1)*sides
		_cap(_point.slice(start,start+sides),-first,paint)

	func rod(from:Vector3,to:Vector3,r:float,paint:int,sides:=8)->void:
		hose(PackedVector3Array([from,to]),r,paint,sides)


static func _rotor()->ArrayMesh:
	if _wheel:
		var shared:=_wheel.get_ref() as ArrayMesh
		if shared:return shared
	var d:=Drawing.new()
	# Three raised, split retaining straps tie pairs of dogbones to the
	# motor casing. Leave the cooling windows and the leaf springs open.
	var axis:=Vector3.RIGHT
	for i in 3:
		var clock:=TAU*i/3.
		var run:=PackedVector3Array()
		for j in 9:
			var direction:=Vector3.FORWARD.rotated(axis,clock+.089+PI*j/24.)
			run.append(direction*.286+axis*.174)
		d.hose(run,.013,COPPER)
		for j in 3:
			var angle:=clock+PI*j/6.
			var spoke:=Vector3.FORWARD.rotated(axis,angle+.106)
			var p:=axis*.1795+spoke*.286
			d.plate(p,axis,spoke,Vector3(.044,.063,.029),GRAPHITE)
			d.rod(p+axis*.013,p+axis*.026,.014,ALLOY,6)
			d.rod(p+axis*.024,p+axis*.027,.0065,RUBBER,6)
		var blade:=Vector3.FORWARD.rotated(axis,clock+.045)
		var centre:=axis*.184+blade*.217
		d.plate(centre,axis,blade,Vector3(.047,.114,.031),ORANGE if i==0 else ALLOY)
		d.plate(centre+axis*.016,axis,blade,Vector3(.019,.066,.008),GRAPHITE)
	# The outboard lock nut has a recessed socket and twin torque marks.
	d.rod(axis*.295,axis*.312,.039,GRAPHITE,6)
	d.rod(axis*.31,axis*.314,.024,NICKEL,6)
	d.rod(axis*.313,axis*.316,.015,RUBBER,6)
	for z:float in [-.012,.012]:
		d.plate(Vector3(.216,.139,z),axis,Vector3.UP,Vector3(.009,.032,.009),ORANGE)
	var result:=d.mesh()
	_wheel=weakref(result)
	return result


static func _guard()->ArrayMesh:
	var d:=Drawing.new()
	# The three ceramic leaves on a steered knuckle have independent
	# fasteners. Follow the 711 mm tooling radius instead of the tread.
	for angle:float in [-.508,0.,.508]:
		var n:=Vector3.UP.rotated(Vector3.LEFT,angle)
		var u:=Vector3.FORWARD.rotated(Vector3.LEFT,angle)
		var p:=n*.723+Vector3.RIGHT*.014
		d.plate(p,n,u,Vector3(.218,.142,.017),GRAPHITE)
		for i in 4:
			var centre:=p+n*.011+u*((i-1.5)*.029)
			d.plate(centre,n,u,Vector3(.168,.015,.013),ALLOY if i!=3 else ORANGE)
		var rim:=n*.717+Vector3.RIGHT*.161
		d.plate(rim,Vector3.RIGHT,n,Vector3(.153,.036,.026),ORANGE if angle==0. else GRAPHITE)
		for side:float in [-1.,1.]:
			var anchor:=rim+u*side*.055
			d.rod(anchor+Vector3.RIGHT*.012,anchor+Vector3.RIGHT*.021,.011,NICKEL,6)
	return d.mesh()


static func _link()->ArrayMesh:
	var d:=Drawing.new()
	# Damper circuit stays on its moving links. The hard line and gland
	# follow the original two end fittings in the wishbone's own frame.
	for s:float in [-1.,1.]:
		var lower:=Vector3(.492,-.18,s*.129)
		var upper:=Vector3(.46,.368,s*.39)
		var n:=lower.direction_to(upper)
		var back:=Vector3.LEFT.slide(n).normalized()
		var pair:=PackedVector3Array([upper-n*.078,upper+back*.071-n*.087,
			upper+back*.087-n*.121,lower+back*.087+n*.316,lower+back*.068+n*.287,lower+n*.277])
		d.hose(pair,.013,COPPER)
		var seat:=upper+back*.087-n*.187
		d.rod(seat-n*.061,seat+n*.065,.027,GRAPHITE)
		d.rod(seat+n*.025,seat+n*.047,.03,NICKEL)
		for offset:float in [.102,.137,.172]:
			var p:=lower+n*offset
			d.rod(p-n*.009,p+n*.009,.044,RUBBER)
	return d.mesh()


static func _exterior(lamps:Transform3D)->ArrayMesh:
	var d:=Drawing.new()
	for side:float in [-1.,1.]:
		var out:=Vector3.RIGHT*side
		# Open lamp cages terminate in the existing light carrier, clear
		# of the centre of the two lenses and the navigation strip.
		var p:=lamps*Vector3(side*.643,1.502,-2.483)
		d.plate(p+Vector3(0,.109,-.131),Vector3.UP,Vector3.FORWARD,
				Vector3(.418,.121,.025),GRAPHITE)
		for x:float in [-.178,0.,.178]:
			var edge:=p+Vector3.RIGHT*x
			d.hose(PackedVector3Array([edge+Vector3(0,-.081,-.088),
				edge+Vector3(0,-.081,-.161),edge+Vector3(0,-.061,-.19),
				edge+Vector3(0,.073,-.19),edge+Vector3(0,.112,-.165)]),.009,ALLOY)
			if x!=0.:
				var clip:=edge+Vector3(0,.073,-.19)
				d.rod(clip,clip+Vector3.DOWN*.048,.012,ORANGE)
		for x:float in [-.087,.087]:
			var lip:=p+Vector3(x,0.,-.157)
			var braid:=PackedVector3Array()
			for i in 25:
				braid.append(lip+Vector3.UP.rotated(Vector3.FORWARD,i*TAU/24.)*.068)
			d.hose(braid,.006,COPPER,6)
		# An external service loop runs over the aft heat exchanger.
		# Leave the centre plate, payload bay and hitch lens unobscured.
		for offset:float in [0.,.066]:
			var start:=Vector3(side*(.584+offset),2.46,1.039)
			var end:=Vector3(side*(.563+offset),2.89,.699)
			d.hose(PackedVector3Array([start,start+Vector3(0,.062,.066),
				start+Vector3(0,.185,.086),start+Vector3(0,.273,.051),
				end+Vector3(0,-.049,.254),end+Vector3(0,.034,.148),
				end+Vector3(0,.037,.045),end]),.022,COPPER if offset==0. else RUBBER)
			d.rod(start,start+Vector3(0,.058,.062),.034,ALLOY)
			d.rod(end+Vector3.DOWN*.051,end+Vector3.UP*.027,.042,GRAPHITE)
		d.plate(Vector3(side*.616,2.642,1.123),Vector3.BACK,Vector3.UP,
				Vector3(.143,.038,.059),ORANGE)
		# Anti-chafe shield and pin retainers on the exposed bell cranks.
		# The forward port bay is reserved for the boarding step.
		for z:float in [-.907,.907]:
			if side<0. and z<0.:continue
			var mount:=Vector3(side*1.057,.781,z)
			var middle:=mount+out*.188
			d.rod(middle-out*.022,middle+out*.032,.043,GRAPHITE)
			d.rod(middle+out*.028,middle+out*.043,.026,NICKEL,6)
			for signum:float in [-1.,1.]:
				var guide:=Vector3.BACK*signum
				var seat:=middle+guide*.172
				var foot:=Vector3(1.29*side,.514,z+signum*.545)
				d.hose(PackedVector3Array([mount+out*.085+guide*.169,
					seat,seat+guide*.098+Vector3.DOWN*.041,
					foot-guide*.127+Vector3.UP*.096,foot]),.018,COPPER)
				d.rod(seat-guide*.024,seat+guide*.039,.031,GRAPHITE)
				d.rod(foot-out*.018,foot+out*.013,.052,ALLOY)
	return d.mesh()


static func _cabin()->ArrayMesh:
	var d:=Drawing.new()
	for side:float in [-1.,1.]:
		# Dual heater feeds follow the actual taper of the A-pillar,
		# on its inside face. Stay within the opaque gasket's width.
		var toe:=Vector3(side*.825,1.576,-2.284)
		var head:=Vector3(side*.784,2.642,-2.015)
		var tangent:=toe.direction_to(head)
		var inner:=Vector3.BACK.slide(tangent).normalized()
		var across:=tangent.cross(inner)
		for offset:float in [-.013,.013]:
			var root:=toe+inner*.061+across*offset
			var tip:=head+inner*.061+across*offset
			d.hose(PackedVector3Array([root+tangent*.026-inner*.057,
				root+tangent*.073,tip-tangent*.093,tip-tangent*.038-inner*.053]),
				.009,COPPER if offset<0. else WEBBING)
		for t:float in [.117,.41,.72,.909]:
			var at:=toe.lerp(head,t)+inner*.059
			d.plate(at,inner,tangent,Vector3(.071,.044,.03),GRAPHITE)
			d.plate(at+inner*.016,inner,tangent,Vector3(.054,.016,.008),ALLOY)
			d.rod(at+inner*.018,at+inner*.024,.0065,RUBBER,6)
		# A roof return set into the pressure liner above each seat. Keep
		# the adjustable nozzle behind the edge of the windshield header.
		var down:=Vector3.DOWN
		var vent:=Vector3(.428*side,2.557,-1.503)
		d.plate(vent,down,Vector3.FORWARD,Vector3(.396,.144,.012),ALLOY)
		d.plate(vent+down*.005,down,Vector3.FORWARD,Vector3(.384,.131,.011),GRAPHITE)
		var duct:=vent+Vector3(.063*side,-.011,0.)
		d.plate(duct,down,Vector3.FORWARD,Vector3(.207,.101,.006),RUBBER)
		for i in 6:
			var vane:=duct+down*.004+Vector3.FORWARD*((i-2.5)*.0147)
			d.plate(vane,down,Vector3.FORWARD,Vector3(.192,.007,.007),ALLOY)
		var nozzle:=vent+Vector3(-.113*side,-.009,0.)
		d.rod(nozzle,nozzle+down*.01,.056,ALLOY,18)
		d.rod(nozzle+down*.009,nozzle+down*.017,.048,RUBBER,18)
		d.rod(nozzle+down*.015,nozzle+down*.02,.033,GRAPHITE,18)
		var thumb:=nozzle+down*.021
		d.plate(thumb,down,Vector3.FORWARD,Vector3(.049,.019,.009),ORANGE)
		for signum:float in [-1.,1.]:
			for z:float in [-.039,.039]:
				var latch:=vent+Vector3(signum*.178,-.01,z)
				d.rod(latch,latch+down*.004,.007,NICKEL,6)
		# A replaceable anti-glare brow runs along the front edge of
		# each display hood, with satin fasteners and an orange end stop.
		var face:=Vector3(0,.54,.842).normalized()
		var tilt:=Vector3(0,face.z,-face.y)
		var hood:=Vector3(side*.402,1.586,-1.71)+tilt*.224+face*.159
		d.plate(hood,face,tilt,Vector3(.647,.031,.021),RUBBER)
		for i in 10:
			var k:=hood+Vector3.RIGHT*((i-4.5)*.056)+face*.011
			d.plate(k,face,tilt,Vector3(.041,.008,.008),GRAPHITE)
		for end:float in [-1.,1.]:
			var stop:=hood+Vector3.RIGHT*end*.305+face*.005
			d.plate(stop,face,tilt,Vector3(.024,.026,.024),ORANGE)
			d.rod(stop+face*.01,stop+face*.016,.0052,NICKEL,6)
		# Shoulder webbing guides and a sprung release on the outer seat
		# bolster. Avoid the fastened driver's restraint and yoke volume.
		var x:=side*.404
		for signum:float in [-1.,1.]:
			var keeper:=Vector3(x+signum*.144,1.907,-.458)
			d.plate(keeper,Vector3.FORWARD,Vector3.UP,Vector3(.077,.067,.024),RUBBER)
			d.plate(keeper+Vector3.FORWARD*.012,Vector3.FORWARD,Vector3.UP,
				Vector3(.065,.052,.011),ALLOY)
			d.plate(keeper+Vector3.FORWARD*.019,Vector3.FORWARD,Vector3.UP,
				Vector3(.044,.044,.008),WEBBING)
			for k:float in [-1.,1.]:
				var stitch:=keeper+Vector3.FORWARD*.023+Vector3.UP*k*.012
				d.rod(stitch+Vector3.LEFT*.019,stitch+Vector3.RIGHT*.019,.002,IVORY,6)
		var release:=Vector3(side*.652,1.569,-.734)
		d.plate(release,Vector3.UP,Vector3.FORWARD,Vector3(.079,.127,.048),GRAPHITE)
		d.plate(release+Vector3.UP*.026,Vector3.UP,Vector3.FORWARD,Vector3(.048,.067,.019),ORANGE)
		for z:float in [-.018,0.,.018]:
			var rib:=release+Vector3(0,.036,z)
			d.rod(rib+Vector3.LEFT*.021,rib+Vector3.RIGHT*.021,.002,NICKEL,6)
	return d.mesh()


static func _bank(parent:Node3D,label:String,drawing:Mesh,count:int)->MultiMeshInstance3D:
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.mesh=drawing
	batch.instance_count=count
	var part:=MultiMeshInstance3D.new()
	part.name=label
	part.multimesh=batch
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.visibility_range_end_margin=1.5
	parent.add_child(part)
	return part


static func wheel_bank(parent:Node3D,count:int)->MultiMeshInstance3D:
	return _bank(parent,"RotorRetainers",_rotor(),count)


func _fixed(label:String,drawing:Mesh)->MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.name=label
	part.mesh=drawing
	part.visibility_range_end_margin=1.5
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part


func make(headlight:MeshInstance3D)->void:
	name="KestrelServices"
	_collect_exterior()
	rotors=wheel_bank(self,6)
	guards=_bank(self,"GuardLeaves",_guard(),6)
	links=_bank(self,"DamperCircuit",_link(),6)
	body=_fixed("LightCages",_exterior(headlight.transform))
	cabin=_fixed("PressureLoom",_cabin())
	cabin.layers|=4
	# Only this four-lens surface belongs to the two driving beams.
	# The roof, reverse and cabin lights have their own circuits.
	_headlight=headlight
	_dark.albedo_color=Color("445462")
	_dark.metallic=.49
	_dark.roughness=.18
	for index in headlight.mesh.get_surface_count():
		if headlight.mesh.surface_get_material(index).resource_name=="K6_Lamp":
			_lamp_slot=index
			_rest=headlight.get_surface_override_material(index)
			break


# Only named exterior parts. Keep crew seats, optics, lamps, labels
# and displays clean, even when a shared drawing is used in another rig.
func _collect_exterior()->void:
	for part:MeshInstance3D in get_parent().find_children("*","MeshInstance3D",true,false):
		var key:=String(part.name)
		var height:=1.
		var amount:=.42
		if key.begins_with("Wheel_"):
			amount=1.
			height=.625
		elif key.begins_with("Fender_") or key.begins_with("PinnedLinks_"):
			amount=.82
			height=.39
		elif key in ["DescentLadder","CentralKeel","TowCoupler","Bogie_Flange_L","Bogie_Flange_R"]:
			amount=.71
			height=.34
		elif key not in ["Sunshield","Photovoltaics","VacuumInterfaces","AftService","LoadRails","StowageDeck"]:
			continue
		_exterior_parts.append(part)
		_exposure.append(Vector4(amount,.63*amount,_exterior_parts.size()*.371,height))


func weather(metres:float)->void:
	# Half coverage after 180 m. At most 65 updates over a whole run.
	var step:=roundi(64.*metres/(metres+180.))
	if step==_dust_step:return
	_dust_step=step
	var use:=step/64.
	for index in _exterior_parts.size():
		var data:=_exposure[index]
		data.x*=use
		data.y*=use
		_exterior_parts[index].set_instance_shader_parameter(&"service_data",data)


func set_lamps(on:bool)->void:
	if _lamp_slot>=0:
		_headlight.set_surface_override_material(_lamp_slot,_rest if on or not visible else _dark)


func set_detail(level:int)->void:
	visible=level>=2
	if not visible:
		_dust_step=-1
		return
	var reach:=36. if level>=3 else 25.
	rotors.visibility_range_end=reach
	guards.visibility_range_end=reach
	links.visibility_range_end=reach*.67
	body.visibility_range_end=reach*1.24
	cabin.visibility_range_end=reach*.45


func follow(i:int,knuckle:Transform3D,wheel:Transform3D,arm:Transform3D)->void:
	var mirror:=Transform3D.IDENTITY if i%2 else LEFT
	rotors.multimesh.set_instance_transform(i,knuckle*wheel*(Transform3D.IDENTITY if i%2 else PORT_ROTOR))
	guards.multimesh.set_instance_transform(i,knuckle*mirror)
	links.multimesh.set_instance_transform(i,arm*mirror)
