extends Node3D
## Presentation only. A pad, a scheduled service and a passenger camera
## all use this same drawing. Origins are the landing feet, +Y at the nose.
const Flight:=preload("res://scripts/frontier/orbit/ride_hull.gd")
const Bell:=preload("res://scripts/frontier/orbit/ride_capsule.gd")
const Forms:=preload("res://scripts/frontier/orbit/ride_forms.gd")
const Burn:=preload("res://scripts/frontier/orbit/ride_burn.gd")
const Letters:=preload("res://assets/identity/transit.ttf")
const NOSE:=Flight.RING_Y
const FOOT:=3.72
const AXLE:=.325
const STOWED:=Vector3(0.,1.45,3.55)
const EXTENDED:=Vector3(0.,AXLE,FOOT*sqrt(2.))
static var _drawings:Dictionary[int,Forms]={}
static var _nameplate:TextMesh
var capsule:=false
var riding:=false
var above_deck:=INF
var _tier:=0
var _yard:Forms
var _shoes:MultiMesh
var _sleeves:MultiMesh
var _pistons:MultiMesh
var _dogs:MultiMesh
var _signal:MeshInstance3D
var _flame:MeshInstance3D
var _glow:=StandardMaterial3D.new()
var _burn:Burn
var _extension:=-1.
var _locked:=-1.


## A short ignition lead while the shoes still carry weight, followed by
## 5 m/s² net climb. The terminal descent retraces this braking profile.
static func lift(seconds:float)->float:
	var run:=maxf(0.,seconds-.68)
	return 2.5*run*run


static func gear(seconds:float)->float:
	return 1.-smoothstep(2.8,6.2,seconds)


static func burn(seconds:float)->float:
	return smoothstep(.12,.8,seconds)


static func emergency(quality:int)->Node3D:
	var craft:=new()
	craft.name="ReturnCapsule"
	craft.capsule=true
	craft.make(quality)
	return craft


func _part(key:String,label:String,finish:Material=null)->MeshInstance3D:
	var skin:=MeshInstance3D.new()
	skin.name=label
	skin.mesh=_yard.drawing(key)
	if finish:
		skin.material_override=finish
		skin.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(skin)
	return skin


func _repeat(key:String,label:String)->MultiMesh:
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.mesh=_yard.drawing(key)
	batch.instance_count=4
	var instances:=MultiMeshInstance3D.new()
	instances.name=label
	instances.multimesh=batch
	add_child(instances)
	return batch


func _insignia()->void:
	if not _nameplate:
		_nameplate=TextMesh.new()
		_nameplate.font=Letters
		_nameplate.font_size=76
		_nameplate.pixel_size=.0105
		_nameplate.text="ORIOLE"
		_nameplate.depth=.004
		var enamel:=StandardMaterial3D.new()
		enamel.albedo_color=Color("15252f")
		enamel.roughness=.57
		_nameplate.material=enamel
	for i in 2:
		var rot:=Basis(Vector3.UP,PI*i)
		var label:=MeshInstance3D.new()
		label.mesh=_nameplate
		label.name="Mark%d"%i
		label.transform=Transform3D(rot,rot*(Flight.PLAQUE+Vector3(-.354,0.,.176)))
		label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		label.visibility_range_end=105.
		add_child(label)


func make(quality:int)->void:
	_tier=clampi(quality,0,3)
	var key:=2*int(capsule)+int(_tier>=2)
	if not _drawings.has(key):
		var tools:Forms=Bell.new() if capsule else Flight.new()
		tools.detailed=_tier>=2
		_drawings[key]=tools
	_yard=_drawings[key]
	_part("hull","RescueBell" if capsule else "PressureShell")
	var glass:=StandardMaterial3D.new()
	glass.albedo_color=Color("183747")
	glass.metallic=.41
	glass.roughness=.147
	glass.clearcoat_enabled=_tier>=2
	glass.clearcoat=.65
	glass.clearcoat_roughness=.107
	glass.emission_enabled=true
	glass.emission=Color("0d2133")
	_part("glass","Sapphire",glass)
	var running:=StandardMaterial3D.new()
	running.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	running.vertex_color_use_as_albedo=true
	running.vertex_color_is_srgb=true
	_part("beacons","PositionLights",running)
	_glow.albedo_color=Color("ffe0ad")
	_glow.emission_enabled=true
	_glow.emission=Color("ffbc81")
	_flame=_part("hot","Throats",_glow)
	_shoes=_repeat("shoe","Skids")
	if not capsule:
		_insignia()
		_sleeves=_repeat("jack","Jacks")
		_pistons=_repeat("piston","Pistons")
		_dogs=_repeat("capture","CaptureDogs")
		_signal=_part("index","Sealed",running)
		capture(0.)
	# A cold, parked vehicle needs no jet meshes, shaders or spill lamps.
	# A ride creates them up front so layer changes also reach the lights.
	if riding:_prepare_engines()
	sample(0.,0. if capsule else 1.,0.)


func _prepare_engines()->void:
	_burn=Burn.new()
	_burn.name="VacuumExhaust"
	add_child(_burn)
	_burn.make(_tier,capsule,riding)


func _landing(legs:float)->void:
	if legs==_extension:return
	_extension=legs
	var ankle:=STOWED.lerp(EXTENDED,legs)
	var shaft:=Basis(Quaternion(Vector3.UP,ankle.direction_to(Flight.PIVOT)))
	if capsule:ankle=Vector3(0.,.14,lerpf(Bell.STOWED,Bell.LANDED,legs))
	for i in 4:
		var bearing:=Basis(Vector3.UP,(.25+.5*i)*PI)
		_shoes.set_instance_transform(i,Transform3D(bearing,bearing*ankle))
		if capsule:continue
		_sleeves.set_instance_transform(i,Transform3D(bearing*shaft,bearing*Flight.PIVOT))
		_pistons.set_instance_transform(i,Transform3D(bearing*shaft,bearing*ankle))


func capture(lock:float)->void:
	if capsule or lock==_locked:return
	_locked=clampf(lock,0.,1.)
	var shoe:=Vector3(0.,13.839+.381*_locked,2.426)
	for i in 4:
		var bearing:=Basis(Vector3.UP,(.25+.5*i)*PI)
		_dogs.set_instance_transform(i,Transform3D(bearing,bearing*shoe))
	_signal.visible=_locked>=.993


func trim(pulse:float)->void:
	if _burn:_burn.settle(pulse)


func sample(engines:float,legs:float,t:float)->void:
	_landing(clampf(legs,0.,1.))
	var power:=clampf(engines,0.,1.)
	if power>.003 and not _burn:_prepare_engines()
	if _burn:_burn.fire(t,power,above_deck)
	_flame.visible=power>.003
	if _flame.visible:_glow.emission_energy_multiplier=power*(2.81+.057*sin(31.*t))
