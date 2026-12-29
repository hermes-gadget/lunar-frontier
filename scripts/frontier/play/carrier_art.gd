extends Node3D
## R2 drawbar links and Outrider bodywork. The tyres share the S6 wheel
## meshes. Their angles and compression come from this carrier's contacts.
const Service:=preload("res://scripts/vehicles/kestrel_service.gd")
const Coatings:=preload("res://scripts/frontier/industry/coatings.gd")
const Finish:=preload("res://scripts/frontier/industry/plant_surface.gdshader")
var _model:Node3D
var _rotors:MultiMeshInstance3D
var _tractor:Node3D
var _arms:Array[Node3D]=[]
var wheels:Array[Node3D]=[]
var _pallets:Array[Node3D]=[]
var _stop:=StandardMaterial3D.new()
var _low:=false
var _lit:=false

func make(car:RigidBody3D,quality:int)->void:
	name="R2"
	for i in 2:
		var wheel:=car.art.wheels[4+i].duplicate() as Node3D
		add_child(wheel)
		wheels.append(wheel)
	_stop.albedo_color=Color("9b281b")
	_stop.emission_enabled=true
	_stop.emission=Color("ff4010")
	_stop.emission_energy_multiplier=.85
	set_detail(quality)

func set_detail(level:int)->void:
	var low:=level<2
	if _model and low==_low:return
	if not low and not _rotors:
		_rotors=Service.wheel_bank(self,2)
		_rotors.visibility_range_end=29.
	if _rotors:_rotors.visible=not low
	_low=low
	for wheel in wheels:
		if wheel is MeshInstance3D:Coatings.dress(wheel,level)
	if _model:
		_model.hide()
		_model.queue_free()
		_pallets.clear()
		_arms.clear()
	var source:=load("res://assets/rover/outrider_low.glb" if low else "res://assets/rover/outrider.glb") as PackedScene
	_model=source.instantiate() as Node3D
	add_child(_model)
	if low:
		var finish:=ShaderMaterial.new()
		finish.shader=Finish
		for part:MeshInstance3D in _model.find_children("*","MeshInstance3D",true,false):
			part.material_override=finish
	_tractor=_model.find_child("Tractor",true,false)
	for key in ["LinkL","LinkR"]:_arms.append(_model.find_child(key,true,false))
	var pod:=_model.find_child("FreightPod",true,false) as Node3D
	var upper:=pod.duplicate() as Node3D
	_model.add_child(upper)
	for layer:Node3D in [pod,upper]:
		layer.position.y=1.064+.566*_pallets.size()
		_pallets.append(layer)
	var tail:=_model.find_child("TailLenses",true,false) as MeshInstance3D
	tail.material_override=_stop
	sync(get_parent())

func sync(rig:RigidBody3D)->void:
	_tractor.global_transform=rig.car.global_transform.translated_local(rig.MOUNT)
	for i in 2:
		var side:=1. if i else -1.
		wheels[i].position=Vector3(side*rig.TRACK,rig.heights[i],0.)
		wheels[i].rotation.x=-rig.spin[i]
		if _rotors and _rotors.visible:
			var turn:=Transform3D.IDENTITY if i else Service.PORT_ROTOR
			_rotors.multimesh.set_instance_transform(i,wheels[i].transform*turn)
		var rise:float=rig.heights[i]-rig.RADIUS
		var span:float=rig.TRACK-absf(_arms[i].position.x)
		_arms[i].rotation.z=atan2(side*rise,span)
		_arms[i].scale.x=sqrt(span*span+rise*rise)/span
		_pallets[i].visible=rig.payload>i*rig.CAPACITY*.5
	var braking:bool=not rig.car.parked and rig.brake>.1
	if braking!=_lit:
		_lit=braking
		_stop.emission_energy_multiplier=3.8 if braking else .85
