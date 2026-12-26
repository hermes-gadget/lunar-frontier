class_name SurfaceServices
extends RefCounted
## Local work lights and the emergency reel both follow the physical rover.
const Power:=preload("res://scripts/sim/grid.gd")
const Converter:=preload("res://scripts/sim/shore.gd")
const Harness:=preload("res://scripts/structures/lead.gd")
const Pilot:=preload("res://scripts/session/pilot.gd")
const Yard:=preload("res://scripts/sim/yard.gd")
const SOCKET:=Vector3(.253,.744,2.619)
var game:Node
var pilot:Pilot
var yard:Yard
var service:Converter
var reel:Harness
var last_pose:=Transform3D.IDENTITY
var _last_station:=0
var _last_yaw:=0.
var _sense:=0.
var _darkness:=0
var _settled:=false


func setup(world:Node) -> void:
	game=world
	pilot=world.pilot
	yard=world.yard
	service=pilot.service
	yard.grid.service=service


func in_range(id:int) -> bool:
	return yard.units.has(id) and pilot.unlocked and service.accessible(pilot.rover.position,Yard.Catalog.power_point(yard.units[id]))


func plug(id:int, setting:int) -> String:
	if not in_range(id):return "Park Kestrel within 12 m of this installation."
	if pilot.rover.speed_mps>.26:return "Stop Kestrel before deploying the reel."
	if setting==Converter.SOURCE and service.charge<=Converter.PROTECTED:
		return "Six kWh reserved for the drive home. Recharge Kestrel."
	if service.station>0 and service.station!=id:return "Unplug the existing service lead first."
	service.attach(id,setting)
	yard._balance(0.)
	_draw()
	game.audio.one("submit","Interface")
	return ""


func _draw() -> void:
	var id:=service.station
	var frame:=pilot.rover.global_transform
	if id==_last_station:
		if id==0:return
		if _last_yaw==yard.units[id].yaw and frame.origin.distance_to(last_pose.origin)<.08 and frame.basis.y.distance_to(last_pose.basis.y)<.052:return
	if is_instance_valid(reel):
		reel.queue_free()
		reel=null
	_last_station=id
	if not id:return
	last_pose=frame
	_last_yaw=yard.units[id].yaw
	var source:=Transform3D(Basis.looking_at(frame.basis.z,frame.basis.y),frame*SOCKET)
	var target:=Harness.terminal(game.camp.rigs[id],yard.units[id].kind,frame.origin)
	reel=Harness.new()
	game.camp.add_child(reel)
	reel.make(source,target,yard.field,game.quality,pilot.rover)
	reel.name="Kestrel service lead"


func _shade() -> bool:
	var p:=pilot.rover.position+Vector3.UP*1.75
	return not yard.field.sun_visible(p,Power.sun(yard.time))


func dismounted() -> void:
	# Dismount into darkness with a work light. Leave the driver in
	# control of the switch for the rest of the EVA.
	if _shade():game.lamp.visible=true


func _headlamps(dt:float) -> void:
	if not pilot.driving or not pilot.automatic_lighting:return
	_sense-=dt
	if _sense>0.:return
	_sense=.35
	_darkness=clampi(_darkness+(1 if _shade() else -1),-2,2)
	if absi(_darkness)<2:return
	_settled=_darkness==2
	if pilot.headlamps!=_settled:pilot.set_beams(_settled)


func tick(dt:float) -> void:
	if service.mode!=Converter.OPEN:
		var moving:=pilot.rover.speed_mps>.48 or (pilot.driving and absf(pilot.throttle)>.06)
		if moving or not in_range(service.station):
			service.unplug()
			yard._balance(0.)
			game.report("Service lead retracted","Kestrel has disconnected from the local circuit.")
		elif service.mode==Converter.SOURCE and service.charge<=Converter.PROTECTED+.000001:
			service.unplug()
			yard._balance(0.)
			game.shift.stop("Kestrel is holding a six kWh driving reserve.")
			game.report("Driving reserve","Kestrel stopped exporting power. Connect another source.")
	_draw()
	_headlamps(dt)
