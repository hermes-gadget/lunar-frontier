extends Node3D
## Harrier and Halcyon keep their original Blender assembly pivots.
## Commands use absolute fractions so an interrupted countdown or a restored
## flight never accumulates translation, yaw or gauge error.
const CRAFT:=["tanker","halcyon"]
const HOLD:={"engine":1,"tank":2,"adapter":1,"guidance":1,"transfer":1,
	"oxygen_liquid":24,"hydrogen_liquid":24}
const PART:={"Engine":"engine","Adapter":"adapter","Guidance":"guidance","Transfer":"transfer"}
var kind:=""
var manifest:={}
var model:Node3D
var parts:={}
var origins:={}
var drives:={}
var camera_mounts:={}
var built:={}
var light:OmniLight3D


static func vector(array:Array) -> Vector3:
	return Vector3(array[0],array[1],array[2])


static func make(craft:String) -> Node3D:
	assert(craft in CRAFT)
	var vessel:=new()
	vessel.name="Harrier01" if craft=="tanker" else "Halcyon"
	vessel.kind=craft
	vessel._load_hardware()
	return vessel


func _load_hardware() -> void:
	var file:="res://assets/tanker/"+kind
	manifest=JSON.parse_string(FileAccess.get_file_as_string(file+".json"))
	model=(load(file+".glb") as PackedScene).instantiate()
	add_child(model)
	for record:Dictionary in manifest.nodes:
		var key:String=record.name
		var part:=model.find_child(key,true,false) as Node3D
		assert(part,"Missing flight frame "+key)
		parts[key]=part
		origins[key]=part.transform
		if record.has("drive"):drives[key]=record.drive
	camera_mounts=manifest.cameras
	if kind=="tanker":
		light=OmniLight3D.new()
		light.name="TransferLamp"
		light.position=Vector3(-4.02,4.67,-.39)
		light.light_color=Color("ffdbab")
		light.omni_range=1.5
		light.light_energy=1.9
		add_child(light)
		assemble({},false)
		command(0.,0.,0.,0.)
	else:command(0.,0.,0.,0.)


func socket(key:String) -> Vector3:
	return parts[key].global_position


func _state(key:String,installed:bool) -> void:
	if built.has(key) and built[key]==installed:return
	built[key]=installed
	for element:String in manifest.stages[key]:parts[element].visible=installed


func assemble(receipt:Dictionary,live:=true) -> void:
	if kind!="tanker":return
	_state("Keel",true)
	for group:String in PART:_state(group,receipt.get(PART[group],0)>0)
	for i in 2:
		var reagent:String=["Oxygen","Hydrogen"][i]
		var present:bool=receipt.get("tank",0)>i
		_state(reagent+"Tank",present)
		var n:int=receipt.get(reagent.to_lower()+"_liquid",0)
		for tick in range(1,9):parts[reagent+"%02d"%tick].visible=present and tick*3<=n
	parts.LandingLights.visible=live
	parts.GuidanceLights.visible=live and built.Guidance
	parts.CaptureLights.visible=live and built.Adapter
	parts.EngineHot.visible=false


func _drive(key:String,progress:float) -> void:
	var fraction:=clampf(progress,0.,1.)
	var frame:Transform3D=origins[key]
	var data:Dictionary=drives[key]
	if data.has("travel_m"):frame.origin+=vector(data.travel_m)*fraction
	if data.has("end_deg"):frame.basis=frame.basis.rotated(Vector3.RIGHT,deg_to_rad(data.end_deg*fraction))
	parts[key].transform=frame


func command(shutter:float,vanes:float,capture:float,throttle:float) -> void:
	if kind=="tanker":
		_drive("CargoShutter",shutter)
		_drive("CaptureRing",capture)
		light.visible=shutter>.06
		light.light_energy=1.9*clampf(shutter,0.,1.)
		for i in range(1,7):_drive("EngineVane%02d"%i,vanes)
		parts.EngineHot.visible=built.Engine and throttle>.025
	else:
		for i in range(1,5):_drive("CaptureLatch%02d"%i,capture)
		parts.CruiseHot.visible=throttle>.025


func view(key:String) -> Transform3D:
	var mount:Dictionary=camera_mounts[key]
	var to:=vector(mount.aim_m)
	var eye:=vector(mount.position_m)
	return global_transform*Transform3D(Basis.looking_at(to-eye,vector(mount.up)),eye)
