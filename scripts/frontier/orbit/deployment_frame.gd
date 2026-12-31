extends RefCounted
## Keep the flight seals and all thirty-two real starter tiles. Only the
## rails and sliding pressure trunks need split drawings until they seat.
const Stock:=preload("res://scripts/frontier/orbit/deployment_stock.gd")
const Module:=preload("res://scripts/frontier/orbit/structure_module.gd")
const SIDES:=[-1.,1.]
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const LAMP:=Vector3(2.45,1.254,5.072)
const THROW:=2.539
const WIDTH:=1.342
const FOLD:=1.288
const PRESSURISED:=8.852
var pressure:=0.
var reach:=Vector2.ZERO
var spread:=Vector2.ZERO
var _core:Module
var _drawings:Dictionary
var _mobile:Node3D
var _bays:Node3D
var _shell:MeshInstance3D
var _welded:Mesh
var _frames:MultiMesh
var _panels:MultiMesh
var _spans:MeshInstance3D
var _arms:Array[Arm]=[]
var _tiles:Array[Transform3D]=[]
var _meter:=MultiMesh.new()
var _bulb:=StandardMaterial3D.new()
var _light:=OmniLight3D.new()
var _interior:Array[OmniLight3D]=[]
var _awake:=true
var _split:=false
var _last:=-1.


class Arm:
	var port:int
	var flange:Transform3D
	var seal:Node3D
	var closed:=Vector3.ZERO
	var duct:MeshInstance3D
	var knuckle:MeshInstance3D
	var root:MeshInstance3D
	var tip:MeshInstance3D
	var caps:Array[MeshInstance3D]=[]
	var struts:Array[MeshInstance3D]=[]
	var rams:Array[MeshInstance3D]=[]


func _part(root:Node3D,key:String)->MeshInstance3D:
	var plate:=MeshInstance3D.new()
	plate.name=key.capitalize().replace(" ","")
	plate.mesh=_drawings[key]
	plate.material_override=_core.paint
	root.add_child(plate)
	return plate


static func _batch(stock:MultiMesh)->MultiMesh:
	var group:=MultiMesh.new()
	group.transform_format=MultiMesh.TRANSFORM_3D
	group.mesh=stock.mesh
	group.instance_count=stock.instance_count
	return group


func bind(core:Module)->void:
	_core=core
	_drawings=Stock.drawings(core.tier)
	_pressure_kit()
	_shell=core.get_node_or_null("WeldedShell") as MeshInstance3D
	_spans=core.get_node_or_null("StarterBooms") as MeshInstance3D
	var axial:=core.get_node_or_null("CommonRegister") as MultiMeshInstance3D
	var solar:=core.get_node_or_null("StarterPhotovoltaics") as MultiMeshInstance3D
	if not (_shell and _spans and axial and solar):return
	# The factory supplies a private presentation unit. Keep instancing
	# private too if a later factory shares immutable drawing resources.
	if axial.multimesh.instance_count!=4 or solar.multimesh.instance_count!=32:return
	_frames=_batch(axial.multimesh)
	_panels=_batch(solar.multimesh)
	for i in 4:
		_frames.set_instance_transform(i,Transform3D(Stock.PORTS[i],Vector3.ZERO))
	axial.multimesh=_frames
	solar.multimesh=_panels
	_welded=_shell.mesh
	_mobile=Node3D.new()
	_bays=Node3D.new()
	_mobile.name="ArrayMechanisms"
	_bays.name="RetractableVestibules"
	core.add_child(_mobile)
	core.add_child(_bays)
	# Same ordering as StructureCabin._folds, including in headless
	# viewport configurations which have no transform buffer to read.
	for s:float in SIDES:
		var base:=Basis(Z,s*.147)*Stock.UP
		var hub:=Vector3(4.392*s,2.872,0.)
		for j in 8:
			for k:float in SIDES:
				var centre:=hub+base.x*k*.671+base.y*(j-3.5)*1.039
				_tiles.append(Transform3D(base,centre))
		var arm:=Arm.new()
		arm.port=1 if s>0. else 3
		arm.flange=Transform3D(Stock.PORTS[arm.port],Vector3.ZERO)
		var gate:=3 if s>0. else 1
		arm.seal=core.get_node_or_null("Seal"+str(gate)) as Node3D
		if arm.seal:arm.closed=arm.seal.position
		arm.duct=_part(_bays,"lock")
		arm.knuckle=_part(_mobile,"knuckle")
		arm.root=_part(_mobile,"rail")
		arm.tip=_part(_mobile,"rail")
		for j in 2:
			arm.caps.append(_part(_mobile,"end"))
			arm.struts.append(_part(_mobile,"sleeve"))
			arm.rams.append(_part(_mobile,"ram"))
		_arms.append(arm)
	_split=true


func _pressure_kit()->void:
	var box:=_part(_core,"frame")
	box.name="ChargeWitness"
	box.position=LAMP
	_part(box,"dials")
	_bulb.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	_meter.transform_format=MultiMesh.TRANSFORM_3D
	_meter.mesh=_drawings.lamp
	_meter.instance_count=7
	for j in 7:
		_meter.set_instance_transform(j,Transform3D(Basis.IDENTITY,Vector3(0.,(j-3)*.063,.124)))
	var marks:=MultiMeshInstance3D.new()
	marks.name="Charge"
	marks.multimesh=_meter
	marks.material_override=_bulb
	marks.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box.add_child(marks)
	_light.name="Spill"
	_light.position=Z*.369
	_light.omni_range=1.39
	_light.light_specular=.46
	_light.shadow_enabled=false
	box.add_child(_light)
	# Showcase units omit the cabin's practical lamps. Recreate them on
	# the private stage for the final interior pass through the real glass.
	for s:float in SIDES:
		var task:=OmniLight3D.new()
		task.position=Vector3(0.,1.14,s*2.22)
		task.omni_range=6.1
		task.omni_attenuation=.93
		task.light_specular=.58
		task.light_color=Module.WARM
		task.shadow_enabled=false
		_core.add_child(task)
		_interior.append(task)


func _trunk(i:int,s:float,fraction:float)->void:
	var arm:=_arms[i]
	var draw:=arm.flange
	var stroke:=-s*X*(THROW*(1.-fraction))
	draw.origin+=stroke
	arm.duct.transform=draw
	_frames.set_instance_transform(arm.port,draw)
	if arm.seal:arm.seal.position=arm.closed+stroke


func _wing(i:int,s:float,fraction:float)->void:
	var arm:=_arms[i]
	var hub:=Vector3(4.392*s,2.872,0.)
	var base:=Basis(Z,s*.147)*Stock.UP
	var post:=hub-base.x*(WIDTH*s)
	var angle:=s*FOLD*(1.-fraction)
	var near_turn:=Basis(Z,angle)
	var far_turn:=Basis(Z,-angle)
	var inner:=near_turn*base
	var outer:=far_turn*base
	var pivot:=post+inner.x*(WIDTH*s)
	arm.root.transform=Transform3D(inner,post)
	arm.tip.transform=Transform3D(outer,pivot+outer.x*(WIDTH*s))
	arm.knuckle.transform=Transform3D(base,pivot)
	arm.caps[0].transform=Transform3D(inner,post+inner.x*(.5*WIDTH*s))
	arm.caps[1].transform=Transform3D(outer,pivot+outer.x*(.5*WIDTH*s))
	var first:=Transform3D(near_turn,post-near_turn*post)
	var second:=Transform3D(far_turn,pivot-far_turn*hub)
	for j in _tiles.size():
		var pose:=_tiles[j]
		if pose.origin.x*s<0.:continue
		var out:=(pose.origin.x-hub.x)*s>0.
		_panels.set_instance_transform(j,(second if out else first)*pose)
	var shoe:=pivot-base.z*.171
	for j in 2:
		var foot:=Vector3(s*2.215,2.516,0.) if not j else Vector3(s*2.876,1.718,0.)
		var line:=foot.direction_to(shoe)
		var axle:=Basis(line.cross(Z),line,Z)
		arm.struts[j].transform=Transform3D(axle,foot)
		arm.rams[j].transform=Transform3D(axle,shoe)


func _pressure(t:float)->void:
	pressure=smoothstep(7.777,PRESSURISED,t)
	var charged:=t>=PRESSURISED
	if charged:
		_core.sample(t-PRESSURISED,true)
	elif _awake:
		# Restore the recirculator as well as the light state on a seek.
		_core.sample(0.,true)
		_core.sample(0.,false)
	_awake=charged
	var hue:=Color("9efee3") if charged else Color("ff9232")
	_bulb.albedo_color=hue
	_light.light_color=hue
	_light.light_energy=.32*pressure
	_meter.visible_instance_count=7 if charged else floori(7.*pressure)
	for lamp in _interior:
		lamp.visible=pressure>.001
		lamp.light_energy=pressure*1.18


func sample(t:float)->void:
	if t==_last:return
	_pressure(t)
	if not _split:return
	var open:=t>=5.972
	var deployed:=t>=7.842
	_bays.visible=not open
	_mobile.visible=not deployed
	_spans.visible=deployed
	var body:Mesh=_welded if open else _drawings.hull
	if body!=_shell.mesh:_shell.mesh=body
	for i in 2:
		var s:float=SIDES[i]
		var a:=smoothstep(3.671-i*.201,5.954-i*.193,t)
		var b:=smoothstep(5.961+i*.151,7.669+i*.154,t)
		if _last<0. or a!=reach[i]:_trunk(i,s,a)
		if _last<0. or b!=spread[i]:_wing(i,s,b)
		reach[i]=a
		spread[i]=b
	_last=t
