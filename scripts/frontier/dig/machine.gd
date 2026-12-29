extends Node3D
## The launch body remains a fixed station. Independent authored pivots drive
## the carriage, two track loops, telescoping ram, gearbox, pick drum and reel.
const Solid=preload("res://scripts/structures/solid.gd")
const Course=preload("res://scripts/frontier/dig/course.gd")
const FONT=preload("res://assets/identity/transit.ttf")
const HIGH="res://assets/mole/mole.glb"
const LOW="res://assets/mole/mole_low.glb"
const HINGE=Vector3(0,1.24,.16)
const PORT=Vector3(0,1.38,.52)
const SPANS:=12
const AXLE:=.715
const RADIUS:=.349
const LOOP:=4.*AXLE+TAU*RADIUS
const LINKS:=32
static var _kits:={}
static var _contact:ImageTexture
var _crawler:=Node3D.new()
var _spool:=Node3D.new()
var _drum:=Node3D.new()
var _guard:=Node3D.new()
var _arm:=Node3D.new()
var _rams:=Node3D.new()
var _shoes:=MultiMesh.new()
var _members:Dictionary[MeshInstance3D,String]={}
var _hubs:Array[Node3D]=[]
var _hoses:Array[MultiMesh]=[]
var _lights:Array[Light3D]=[]
var _live:=Node3D.new()
var _time:=0.
var _deployed:=-1.
var _plan:={}


static func _drawings(high:bool)->Dictionary:
	if _kits.has(high):return _kits[high]
	# Load the requested model lazily so a Low game never opens the hero GLB.
	var source:PackedScene=load(HIGH if high else LOW)
	var scene:=source.instantiate()
	var meshes:={}
	for node:MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
		var mesh:=node.mesh
		meshes[str(node.name)]=mesh
		if not high:continue
		for i in mesh.get_surface_count():
			var mat:=mesh.surface_get_material(i) as StandardMaterial3D
			if not mat or mat.normal_enabled or mat.resource_name not in ["MoleSteel","MoleCeramic"]:continue
			# Use the same workshop normal and roughness fields as the digger.
			var finish:="CutMetal" if mat.resource_name=="MoleSteel" else "Machine"
			var stock:="res://assets/industry/digger_LFI_"+finish
			mat.normal_enabled=true
			mat.normal_texture=load(stock+"_N.png")
			mat.normal_scale=.64
			mat.roughness_texture=load(stock+"_ORM.png")
			mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			mat.roughness=.99
	scene.free()
	_kits[high]=meshes
	return meshes


func _fit(parent:Node3D,part:String,kit:Dictionary)->MeshInstance3D:
	var member:=MeshInstance3D.new()
	member.name=part
	member.mesh=kit[part]
	_members[member]=part
	parent.add_child(member)
	return member


# Reuse all pivots, colliders and instance transforms while the drill
# is active. The two hubs share one drawing despite their node names.
func set_quality(level:int)->void:
	var kit:=_drawings(level>=2)
	for member:MeshInstance3D in _members:member.mesh=kit[_members[member]]
	_shoes.mesh=kit.Shoes
	_hoses[0].mesh=kit.Feed
	_hoses[1].mesh=kit.Scavenge


func _batch(parent:Node3D,batch:MultiMesh,mesh:Mesh,n:int)->void:
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.mesh=mesh
	batch.instance_count=n
	var member:=MultiMeshInstance3D.new()
	member.multimesh=batch
	parent.add_child(member)


func _badge(label:String,p:Vector3,yaw:float)->void:
	var signboard:=Label3D.new()
	signboard.text=label
	signboard.font=FONT
	signboard.font_size=66
	signboard.pixel_size=.00315
	signboard.outline_size=0
	signboard.modulate=Color("fff1d5")
	signboard.position=p
	signboard.rotation.y=yaw
	signboard.visibility_range_end=45.
	add_child(signboard)


func _lamp(owner_node:Node3D,light:Light3D,at:Vector3,tone:Color,energy:float)->void:
	light.position=at
	light.light_color=tone
	light.light_energy=energy
	light.shadow_enabled=false
	light.distance_fade_enabled=true
	light.distance_fade_begin=23.
	light.distance_fade_length=8.
	light.visible=false
	owner_node.add_child(light)
	_lights.append(light)


func _ground_contact()->void:
	# A shallow projection darkens dust under the cleats in permanent shade.
	# The patch disappears over open voids and fades with distance.
	var scale:=Vector3(3.52,.34,2.52)
	if not _contact:
		var img:=Image.create(64,64,true,Image.FORMAT_RGBA8)
		for row in 64:
			var z:=absf((row-31.5)*scale.z/64.)
			for column in 64:
				var x:=absf((column-31.5)*scale.x/64.)
				var hull:=(1.-smoothstep(.84,1.69,x))*(1.-smoothstep(.54,1.24,z))
				var tread:=(1.-smoothstep(.19,.39,absf(x-1.118)))*(1.-smoothstep(.72,1.04,z))
				img.set_pixel(column,row,Color(.003,.005,.008,.38*hull+.61*tread))
		img.generate_mipmaps()
		_contact=ImageTexture.create_from_image(img)
	var patch:=Decal.new()
	patch.texture_albedo=_contact
	patch.size=scale
	patch.normal_fade=.55
	patch.distance_fade_enabled=true
	patch.distance_fade_begin=23.
	patch.distance_fade_length=8.
	_crawler.add_child(patch)


func build(preview:bool,quality:int)->void:
	name="Mole drive"
	var kit:=_drawings(quality>=2)
	_fit(self,"Cradle",kit)
	add_child(_spool)
	_fit(_spool,"Reel",kit)
	_spool.position=Vector3(0,1.4,1.54)
	add_child(_live)
	_fit(_live,"Beacon",kit)
	_live.hide()
	_badge("M O L E   /   18 kW",Vector3(0,2.45,2.404),0.)
	_badge("M O L E   /   06",Vector3(0,2.45,.414),PI)
	add_child(_crawler)
	_fit(_crawler,"Crawler",kit)
	_batch(_crawler,_shoes,kit.Shoes,LINKS)
	for s:float in [-1.,1.]:
		var wheel:=_fit(_crawler,"Hubs",kit)
		wheel.position=Vector3(0,.398,s*AXLE)
		_hubs.append(wheel)
	for pair in [[_drum,"Drum"],[_guard,"Guard"],[_arm,"Boom"],[_rams,"Rams"]]:
		_crawler.add_child(pair[0])
		_fit(pair[0],pair[1],kit)
	_arm.position=HINGE
	for hose in ["Feed","Scavenge"]:
		var line:=MultiMesh.new()
		_batch(self,line,kit[hose],SPANS)
		_hoses.append(line)
	_travel(0.,0.,0.)
	_pose(0.)
	if preview:return
	if DisplayServer.get_name()!="headless" and RenderingServer.get_current_rendering_method()!="gl_compatibility":
		_ground_contact()
	var body:=Solid.fixed(self,"Cradle")
	Solid.box(body,Vector3(0,1.34,1.41),Vector3(4.52,2.68,2.14))
	for s in [-1.,1.]:Solid.box(body,Vector3(s*1.88,.62,-.98),Vector3(.67,1.24,2.58))
	# Narrow pools graze the housing and pick tips even inside the bore.
	# A warm pair rides the guard. Cool skirt lamps follow the track loops.
	for side:float in [-1.,1.]:
		var rim:=OmniLight3D.new()
		rim.omni_range=3.7
		rim.omni_attenuation=1.48
		_lamp(_guard,rim,Vector3(side*1.99,.86,-.62),Color("ffebcb"),1.81)
		var skirt:=OmniLight3D.new()
		skirt.omni_range=1.75
		skirt.omni_attenuation=.83
		_lamp(_crawler,skirt,Vector3(side*1.69,1.025,.041),Color("d3eaff"),.54)


static func _link(metres:float,i:int)->Transform3D:
	var d:=fposmod(metres+i*LOOP/LINKS,LOOP)
	var y:float
	var angle:float
	if d<2.*AXLE:
		angle=0.
		y=-AXLE+d
	elif d<2.*AXLE+PI*RADIUS:
		angle=(d-2.*AXLE)/RADIUS
		y=AXLE+RADIUS*sin(angle)
	elif d<4.*AXLE+PI*RADIUS:
		angle=PI
		y=3.*AXLE+PI*RADIUS-d
	else:
		angle=PI+(d-4.*AXLE-PI*RADIUS)/RADIUS
		y=-AXLE+RADIUS*sin(angle)
	return Transform3D(Basis(Vector3.RIGHT,-angle),Vector3(0,.398+RADIUS*cos(angle),-y))


func _tracks(metres:float)->void:
	# Paired cleats share a single mesh. The lower straight has exactly the
	# opposite velocity to the chassis, so the ground contact never skates.
	for hub in _hubs:hub.rotation.x=-metres/RADIUS
	for i in LINKS:
		_shoes.set_instance_transform(i,_link(metres,i))


func _travel(distance:float,pitch:float,height:float)->void:
	var metres:=distance-.94*clampf(distance/1.5,0.,1.)
	_crawler.position=Vector3(0,height,-.82-metres)
	_crawler.rotation.x=pitch
	_spool.rotation.x=metres/.67
	_tracks(metres)
	for i in 2:
		var offset:=Vector3((i-.5)*.24,0,0)
		var a:=PORT+offset
		var b:=_crawler.transform*(Vector3(0,1.16,.899)+offset)
		var sag:=minf(.76,a.distance_to(b)*.037)
		var last:=a
		for k in SPANS:
			var t:=float(k+1)/SPANS
			var q:=a.lerp(b,t)-Vector3.UP*(4.*sag*t*(1.-t))
			var link:=Basis(Quaternion(Vector3.UP,last.direction_to(q))).scaled_local(Vector3(1.,last.distance_to(q)+.004,1.))
			_hoses[i].set_instance_transform(k,Transform3D(link,last.lerp(q,.5)))
			last=q


func _pose(distance:float)->void:
	# Fold into the transport saddle before the tracks return between the legs.
	var target:=Vector3(0,1.74,-.95)
	if not _plan.is_empty():
		var sweep:float=sin(_time*1.47)*(_plan.width*.5-1.69)
		var limit:float=2. if _plan.mode=="grade" else _plan.height
		var height:=.92+(limit-1.88)*(.5-.5*cos(_time*.65))
		var head:=Vector3(sweep*smoothstep(1.5,3.7,distance),height,-2.09)
		target=target.lerp(head,smoothstep(0.,1.5,distance))
	_drum.position=target
	_drum.rotation.x=-_time*5.5
	_guard.position=target
	var pivot:=target+Vector3.BACK*.67
	var length:=HINGE.distance_to(pivot)
	var axis:=HINGE.direction_to(pivot)
	var extend:=maxf(1.,length/1.032)
	_arm.basis=Basis.looking_at(axis).scaled_local(Vector3(1.,1.,extend))
	_rams.basis=_arm.basis
	_rams.position=pivot-axis*.61*extend


func sample(m:Dictionary,dt:float)->void:
	var target:=0.
	if Course.busy(m):
		_plan=m.drive.plan
		target=Course.START-2.+m.drive.index*Course.TRAVEL
	var running:bool=m.running and target>0.
	var previous:=_deployed
	if _deployed<0.:_deployed=target if target>0. and (m.drive.index or m.drive.spent>0.) else 0.
	elif target==0. or running:_deployed=move_toward(_deployed,target,minf(dt,.12)*6.5)
	if running:_time+=dt
	for light in _lights:light.visible=running
	_live.visible=running and fmod(_time,1.)<.54
	if previous!=_deployed:
		var pitch:=0.
		var lift:=0.
		if _deployed>0. and not _plan.is_empty():
			var grade:float=_plan.grade*.01
			pitch=atan(grade)*clampf(_deployed/1.5,0.,1.)
			lift=_plan.lift*.25*smoothstep(1.5,3.62,_deployed)+maxf(0.,_deployed-Course.START-.12)*grade
		_travel(_deployed,pitch,lift)
	if running or previous!=_deployed:_pose(_deployed)
