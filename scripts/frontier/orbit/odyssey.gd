extends Node3D
## Halcyon, yard series. Coordinates are relative to the open shipyard
## cell. The vessel moves down −Z, the paid tanker approaches from −Y.
## No process hook. All positions are recoverable from absolute fractions.
const Forms:=preload("res://scripts/frontier/orbit/ride_forms.gd")
const Yard:=preload("res://scripts/frontier/orbit/odyssey_fabrication.gd")
const Drive:=preload("res://scripts/frontier/orbit/odyssey_power.gd")
const Distant:=preload("res://scripts/frontier/orbit/odyssey_far.gd")
const Visit:=preload("res://scripts/frontier/orbit/odyssey_visit.gd")
const Director:=preload("res://scripts/frontier/orbit/odyssey_camera.gd")
const Craft:=preload("res://scripts/vehicles/flight_art.gd")
const Impulse:=preload("res://scripts/frontier/orbit/odyssey_impulse.gd")
const Spray:=preload("res://scripts/vehicles/plume.gd")
const Finish:=preload("res://scripts/frontier/industry/coatings.gd")
const DATUM:=Vector3(0.,0.,-49.8)
const BERTH:=Vector3(4.469,3.61,-5.3)
const SIDES:=[-1.,1.]
const ENGINES:=["EngineLeft","EngineRight","EngineTrim","CruiseHot"]
const LEAVE:=32.
const PUSH:=5.15
const LIGHT:=18.55
static var _stock:Dictionary[int,Forms]={}
static var _wafer:ArrayMesh
static var _lettering:TextMesh
var assembled:=0
var shipped:=0
var distant:=false
var ship:Craft
var visitor:Visit
var cut:=""
var _quality:=0
var _yard:Forms
var _drive:Forms
var _director:=Director.new()
var _motion:=Node3D.new()
var _way:=Node3D.new()
var _power:=Node3D.new()
var _plant:=Node3D.new()
var _mounts:Array[MeshInstance3D]=[]
var _slides:Array[MeshInstance3D]=[]
var _shields:Array[MeshInstance3D]=[]
var _radiators:Array[MeshInstance3D]=[]
var _leaves:Array[MeshInstance3D]=[]
var _gauges:Array[MultiMesh]=[]
var _lamps:Array[SpotLight3D]=[]
var _signal:StandardMaterial3D
var _burn:Spray
var _push:Impulse
var _far_home:MeshInstance3D
var _far_hot:MeshInstance3D
var _far_source:MeshInstance3D
var _travelled:=0.
var _building:=1.
var _dock:=-1.
var _leaving:=0.
var _resting:=false


## Compressed departure. The vessel receives a low impulse after both
## shoes clear. Full burn starts only after >54 m of separation travel.
static func travel(u:float)->float:
	var t:=LEAVE*clampf(u,0.,1.)
	var coast:=maxf(0.,t-PUSH)
	var burn:=maxf(0.,t-LIGHT)
	return .7*coast+.25*coast*coast+2.35*burn*burn


static func _unlit(tint:Color,vertex:=false)->StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=tint
	mat.vertex_color_use_as_albedo=vertex
	mat.vertex_color_is_srgb=vertex
	return mat


static func _instance(parent:Node3D,label:String,model:Mesh,mat:Material=null)->MeshInstance3D:
	var piece:=MeshInstance3D.new()
	piece.name=label
	piece.mesh=model
	if mat:
		piece.material_override=mat
		piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	return piece


func _part(root:Node3D,key:String,mat:Material=null)->MeshInstance3D:
	return _instance(root,key,_yard.drawing(key),mat)


func make(quality:int,small:=false)->void:
	if _yard:return
	distant=small
	_quality=clampi(quality,0,3)
	var group:=4 if distant else (2 if _quality>=2 else 0)
	if not _stock.has(group):
		if distant:_stock[group]=Distant.new()
		else:
			_stock[group]=Yard.new()
			_stock[group+1]=Drive.new()
			_stock[group].detailed=group>0
			_stock[group+1].detailed=group>0
	_yard=_stock[group]
	_drive=_yard if distant else _stock[group+1]
	_motion.name="HalcyonFlight"
	add_child(_motion)
	_way.name="YardRails"
	add_child(_way)
	_power.name="Propulsion"
	_motion.add_child(_power)
	_plant.name="ClosedCycle"
	_motion.add_child(_plant)
	_cradle()
	if distant:_small()
	else:_full()
	sample(0,0,0.)


func _cradle()->void:
	if not distant:
		_part(_way,"Socket")
		_signal=_unlit(Color("b0f7e6"))
	for s:float in SIDES:
		var tag:="Port" if s<0. else "Starboard"
		var arm:=_part(_way,"Arm" if distant else "Arm"+tag)
		arm.position=Vector3(s*BERTH.x,BERTH.y,BERTH.z)
		_mounts.append(arm)
		if distant:continue
		var claw:=_part(arm,"Claw"+tag)
		_slides.append(claw)
		_part(claw,"Ready"+tag,_signal)
		var lamp:=SpotLight3D.new()
		lamp.name="ReleaseLamp"
		lamp.position=Vector3(s*.479,.437,-11.12)
		lamp.basis=Basis.looking_at(Vector3(-s*2.137,-1.36,-4.247))
		lamp.light_color=Color("eedec6")
		lamp.light_energy=3.49
		lamp.light_specular=.56
		lamp.spot_range=8.65
		lamp.spot_angle=37.
		lamp.spot_angle_attenuation=.49
		lamp.shadow_enabled=false
		arm.add_child(lamp)
		_lamps.append(lamp)


func _small()->void:
	_part(_motion,"Spine")
	_part(_power,"Power")
	_shields.append(_part(_motion,"Shield"))
	_far_home=_part(_motion,"Habitat")
	_part(_plant,"Plant")
	_far_source=_part(_motion,"Tanker")
	_far_hot=_part(_motion,"Hot",_unlit(Color.WHITE,true))


func _full()->void:
	# The port can supply its existing receiver. Its measured DockRing
	# then stays in the very same frame used for the fluid receipt.
	if not ship:
		ship=Craft.make("halcyon") as Craft
		_motion.add_child(ship)
		ship.position=Vector3.DOWN*Visit.SEAT
	ship._state("Photovoltaics",false)
	ship._state("Propulsion",false)
	ship._state("Spine",true)
	ship._state("Harbour",true)
	Finish.apply(ship,_quality)
	_part(_motion,"Hardpoints")
	_instance(_power,"Stores",_drive.drawing("Power"))
	_part(_plant,"Yokes")
	_part(_plant,"Greenhouse",_unlit(Color.WHITE,true))
	if not _wafer:_wafer=Drive.wafers()
	for s:float in SIDES:
		var tag:="Port" if s<0. else "Starboard"
		_shields.append(_part(_motion,"Shield"+tag))
		_part(_plant,"Regenerator"+tag)
		_radiators.append(_instance(_power,"Radiator"+tag,_drive.drawing("Panel")))
		for i in 3:
			var leaf:=_instance(_plant,"Solar"+tag+str(i+1),_yard.drawing("Leaf"))
			var panel:=_instance(leaf,"Junctions",_wafer)
			panel.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_leaves.append(leaf)
		_gauges.append(_gauge(s,tag))
		_nameplate(s,tag)


func _gauge(s:float,tag:String)->MultiMesh:
	var tick:=BoxMesh.new()
	tick.size=Drive.MARK
	tick.material=_unlit(Color("81fff1") if s>0. else Color("ffaf54"))
	var bank:=MultiMesh.new()
	bank.transform_format=MultiMesh.TRANSFORM_3D
	bank.mesh=tick
	bank.instance_count=24
	for j in 3:
		var p:=Vector3(Drive.LEVEL.x*s,Drive.LEVEL.y-.139,Drive.LEVEL.z+4.437*j+1.792)
		for i in 8:
			var site:=p+Vector3.BACK*(i-3.5)*.4435
			bank.set_instance_transform(j*8+i,Transform3D(Basis.IDENTITY,site))
	var meter:=MultiMeshInstance3D.new()
	meter.name="Gauge"+tag
	meter.multimesh=bank
	meter.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_power.add_child(meter)
	return bank


func _nameplate(s:float,tag:String)->void:
	if not _lettering:
		_lettering=TextMesh.new()
		_lettering.font=load("res://assets/identity/transit.ttf") as Font
		_lettering.font_size=82
		_lettering.pixel_size=.0183
		_lettering.text="HALCYON"
		_lettering.depth=.011
		var enamel:=StandardMaterial3D.new()
		enamel.albedo_color=Color("192631")
		enamel.roughness=.494
		_lettering.material=enamel
	var plate:=_instance(_power,"Legend"+tag,_lettering)
	var size:=_lettering.get_aabb()
	var fit:=minf(9.23/maxf(size.size.x,.001),.942/maxf(size.size.y,.001))
	var origin:=Vector3(.419,0.,.31)-size.get_center()*fit
	plate.transform=Drive.plate(s)*Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*fit),origin)
	plate.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plate.visibility_range_end=188.


## Stage and fills are the already accepted totals. Animate only the
## most recently paid stage/delivery. Dock < 0 means no visiting vehicle.
func sample(stage:int,fills:int,t:float,departure:=0.,dock:=-1.,deploy:=1.)->void:
	var level:=clampi(stage,0,5)
	var count:=clampi(fills,0,3) if level>=5 else 0
	var moving:=clampf(departure,0.,1.) if level>=5 and is_finite(departure) else 0.
	var visit:=clampf(dock,0.,1.) if count>0 and dock>=0. and moving==0. else -1.
	var install:=clampf(deploy,0.,1.) if is_finite(deploy) else 1.
	var quiet:=visit<0. and install>=1. and (moving==0. or moving==1.)
	if quiet and _resting and level==assembled and count==shipped and moving==_leaving:return
	var parts_changed:=level!=assembled or install!=_building
	var pose_changed:=parts_changed or moving!=_leaving
	var meter_changed:=parts_changed or count!=shipped or visit!=_dock
	_resting=quiet
	assembled=level
	shipped=count
	_dock=visit
	_building=install
	_leaving=moving
	_way.visible=level>0
	_motion.visible=level>0 and _leaving<1.
	if visitor and visit<0.:
		visitor.free()
		visitor=null
	if level==0:return
	if parts_changed:_install()
	if meter_changed and not distant:_meter()
	if pose_changed:
		_release()
		_travelled=travel(_leaving)
		var slide:=4.761*(1.-smoothstep(0.,.729,_progress(1)))
		_motion.position=DATUM+Vector3.FORWARD*(_travelled+slide)
	if not _motion.visible:return
	var clock:=t if is_finite(t) else 0.
	var thrust:=smoothstep(LIGHT,LIGHT+1.262,_leaving*LEAVE)
	if distant:
		_far_hot.visible=thrust>.025
		if _far_hot.visible:
			var fraction:=.24+.76*sqrt(thrust)
			_far_hot.scale=Vector3(1.,1.,fraction)
			_far_hot.position=Vector3.BACK*(37.82*(1.-fraction))
		_far_source.visible=visit>=0.
		if _far_source.visible:_far_source.position=Visit.origin(visit*Visit.DURATION)
		return
	_manoeuvre(clock,thrust)


func _progress(level:int)->float:
	if level==assembled:return _building
	return 1. if level<assembled else 0.


func _release()->void:
	var t:=_leaving*LEAVE
	var open:=1.-smoothstep(.729,.979,_progress(1))+smoothstep(.166,1.448,t)
	var angle:=smoothstep(1.691,PUSH-.103,t)*.504
	for i in 2:
		_mounts[i].basis=Basis(Vector3.RIGHT,angle)
		if distant:continue
		var s:float=SIDES[i]
		_slides[i].position=Vector3(s*1.233*open,0.,-Yard.ARM)
		_lamps[i].visible=(t>0. and t<PUSH) or _building<1.
		_lamps[i].light_energy=3.49*(1.-smoothstep(3.43,PUSH,t))
	if not distant:
		_signal.albedo_color=Color("ffac45") if open>.01 else Color("b0f7e6")


func _install()->void:
	_power.visible=assembled>=2
	var insertion:=4.92*(1.-smoothstep(0.,.623,_progress(2)))
	_power.position=Vector3.BACK*insertion
	for piece in _shields:piece.visible=assembled>=3
	var lift:=7.148*(1.-smoothstep(.019,.946,_progress(4)))
	_plant.visible=assembled>=5
	_plant.position=Vector3.UP*(3.82*(1.-smoothstep(0.,.438,_progress(5))))
	if distant:
		_far_home.visible=assembled>=4
		_far_home.position=Vector3.UP*lift
		return
	for key:String in ENGINES:
		var rest:Transform3D=ship.origins[key]
		var nozzle:Node3D=ship.parts[key]
		nozzle.position=rest.origin+Vector3.BACK*(insertion-4.2)
		nozzle.visible=_power.visible and key!="CruiseHot"
	ship._state("Habitat",assembled>=4)
	for key:String in ship.manifest.stages.Habitat:
		var anchor:Transform3D=ship.origins[key]
		ship.parts[key].position=anchor.origin+Vector3.UP*lift
	for i in 2:
		var s:float=SIDES[i]
		var turn:=lerpf(1.342,.176,smoothstep(.344+i*.062,.938+i*.039,_progress(2)))
		var rot:=Basis(Vector3.BACK,-s*turn)
		var hub:=Vector3(s*Drive.HINGE.x,Drive.HINGE.y,Drive.HINGE.z)
		_radiators[i].transform=Transform3D(rot,hub+rot.x*s*Drive.FIN*.5)
		var travel_x:=1.-smoothstep(i*.104,.823+i*.141,_progress(3))
		_shields[i].position=Vector3.RIGHT*s*travel_x*5.77
		_fold(i,s)


func _fold(i:int,s:float)->void:
	var current:=Vector3(s*4.76,4.09,.74)
	var fold:=1.236*(1.-smoothstep(.337+i*.048,.907+i*.062,_progress(5)))
	for j in 3:
		var angle:=s*(.09+(fold if j%2==0 else -fold))
		var frame:=Basis(Vector3.BACK,angle)
		var span:=frame.x*s*Yard.WING
		_leaves[i*3+j].transform=Transform3D(frame,current+span*.5)
		current+=span


func _meter()->void:
	var totals:=Vector2.ONE*shipped
	if _dock>=0. and shipped>0:
		totals+=Visit.received(_dock*Visit.DURATION)-Vector2.ONE
	gauge_levels(totals)


## In tanker equivalents. The flight director can feed measured oxygen
## and hydrogen independently, without staging another visiting tanker.
func gauge_levels(totals:Vector2)->void:
	if distant:return
	# The starboard meter reads oxygen, the port meter hydrogen. All
	# 24 physical marks are held by a single MultiMesh on each side.
	_gauges[0].visible_instance_count=clampi(floori(totals.y*8.+.0001),0,24)
	_gauges[1].visible_instance_count=clampi(floori(totals.x*8.+.0001),0,24)


func _manoeuvre(clock:float,thrust:float)->void:
	var mask:=_mounts[0].layers
	var second:=_dock*Visit.DURATION
	ship.command(0.,0.,Visit.locking(second),thrust)
	if _dock>=0.:
		if not visitor:
			visitor=Visit.new()
			visitor.name="HarrierTransfer"
			_motion.add_child(visitor)
			visitor.make(ship,_quality,mask)
		visitor.sample(second,clock,mask)
	if _burn:_burn.visible=thrust>.001
	if not is_inside_tree() or _leaving<=0.:
		if _push:_push.visible=false
		return
	if not _push:
		_push=Impulse.new()
		_push.name="ColdGas"
		_motion.add_child(_push)
		_push.make(_quality)
		Visit.isolate(_push,mask)
	_push.fire(clock,_leaving*LEAVE-PUSH,LIGHT-PUSH)
	if not _burn:
		_burn=Spray.new()
		_burn.name="Departure"
		_motion.add_child(_burn)
		_burn.setup(ship,_quality)
		# Leave headroom for overlapping bells above the Moon in additive sRGB.
		for outlet:Spray.Outlet in _burn.outlets.values():
			outlet.material.set_shader_parameter("srgb_gain",.52)
		Visit.isolate(_burn,mask)
	_burn.sample(clock,thrust)


## Sample first. Returned pose is in gantry coordinates. Multiply by
## this node's global_transform once when using a detached station eye.
func shot(key:String,u:float,aspect:=16./9.)->Dictionary:
	var progress:=clampf(u,0.,1.) if is_finite(u) else 0.
	var frame:=_director.shot(key,progress,aspect,_motion.position,assembled,visitor)
	cut=_director.cut
	return frame
