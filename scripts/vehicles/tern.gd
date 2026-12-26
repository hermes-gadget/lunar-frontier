extends Node3D
## A moving body and a nine-place manifest. This rig does not advance a
## timetable or move any inventory. It is safe to reconstruct at any phase.
const Fleet:=preload("res://scripts/routes/fleet.gd")
const Art:=preload("res://scripts/vehicles/hauler_art.gd")
const Freight:=preload("res://scripts/structures/freight.gd")
const Solid:=preload("res://scripts/structures/solid.gd")
const Catalog:=preload("res://scripts/sim/catalog.gd")
const Sled:=preload("res://scripts/structures/sled.gd")
const IDLE:=Vector3(3.48,4.22,-4.48)
const RACK:=Vector3(3.48,1.35,-4.48)
const HEIGHT:=4.22
const Handler:=preload("res://scripts/structures/handler.gd")
var art:=Art.new()
var hull:=AnimatableBody3D.new()
var tray:CollisionShape3D
var platform:Sled
var cargo:={}
var tags:={}
var serial:=0
var last_bay:=-1
var road_lights:=false
var side_lights:=false
var reverse_lights:=false
var cradle:=0
var _far:=false
var _light_quality:=-1


func make(id:int,quality:int) -> void:
	serial=id
	name="Tern%02d"%id
	set_meta("truck_id",id)
	add_child(art)
	art.make(quality)
	_light_quality=quality
	for i in Fleet.CAPACITY:
		var suffix:="%02d"%(i+1)
		art.model.find_child("Pod_"+suffix,true,false).hide()
		art.model.find_child("Manifest_"+suffix,true,false).hide()
		art.slots[i].show()
	hull.name="Rolling stock"
	hull.sync_to_physics=false
	hull.collision_layer=1
	hull.collision_mask=0
	add_child(hull)
	Solid.box(hull,Vector3(0,1.41,0),Vector3(4.06,1.36,7.34))
	Solid.box(hull,Vector3(0,2.49,-2.79),Vector3(3.8,1.26,1.63))
	for side in [-1.,1.]:
		Solid.box(hull,Vector3(1.71*side,.74,0),Vector3(.80,1.49,6.48))
	tray=Solid.box(hull,Vector3(0,1.90,0),Vector3(2.81,.39,1.28))
	tray.disabled=true
	platform=Sled.new()
	platform.name="Exchange sled"
	add_child(platform)
	platform.make({},58.)
	platform.hide()


func _place(slot:int,key:String) -> Node3D:
	if tags.get(slot,"")==key:return cargo.get(slot)
	if cargo.has(slot):
		var old:Node=cargo[slot]
		old.hide()
		old.queue_free()
		cargo.erase(slot)
	tags[slot]=key
	if key=="":return null
	var part:=Freight.item(key)
	add_child(part)
	cargo[slot]=part
	return part


func _lights(headlamps:bool,apron:bool,reverse:=false) -> void:
	var backing:=headlamps and reverse
	if headlamps!=road_lights or backing!=reverse_lights:
		art.set_lights(headlamps,backing)
		road_lights=headlamps
		reverse_lights=backing
	if apron!=side_lights:
		art.set_work_lights(apron)
		side_lights=apron


static func stroke(start:Vector3,finish:Vector3,t:float) -> Dictionary:
	# The trolley must be at transfer height whenever it traverses. Its
	# two cables stretch independently from the rack. Jaws stay closed
	# from lift-off until the receiver bears the pallet.
	var high_a:=Vector3(start.x,HEIGHT,start.z)
	var high_b:=Vector3(finish.x,HEIGHT,finish.z)
	var grip:=smoothstep(.371,.411,t)*(1.-smoothstep(.736,.765,t))
	var head:Vector3
	if t<.26:head=IDLE.lerp(high_a,smoothstep(.13,.26,t))
	elif t<.41:head=high_a.lerp(start,smoothstep(.26,.37,t))
	elif t<.52:head=start.lerp(high_a,smoothstep(.41,.52,t))
	elif t<.63:head=high_a.lerp(high_b,smoothstep(.52,.63,t))
	elif t<.765:head=high_b.lerp(finish,smoothstep(.63,.735,t))
	elif t<.87:head=finish.lerp(high_b,smoothstep(.765,.87,t))
	else:head=high_b.lerp(IDLE,smoothstep(.87,.985,t))
	return {"head":head,"grip":grip,"cargo":start if t<.41 else (head if t<.735 else finish)}


func _table(task:Dictionary,side:int,t:float,exchange:bool,height_at:Callable) -> void:
	var bay:=int(task.slot/3.) if task.stage=="transfer" else -1
	if last_bay>=0 and last_bay!=bay:art.set_transfer(last_bay,0.)
	last_bay=bay
	if bay<0:
		if not tray.disabled:tray.disabled=true
		return
	var extension:=clampf(minf(t/.202,(1.-t)/.194),0.,1.)
	if not exchange:extension=Handler.table_at(t,not task.unloading)
	art.set_transfer(bay,extension,side,Art.SLIDE*2. if exchange else Handler.STROKE,height_at)
	tray.position=to_local(art.slot_transform(bay*3+1).origin)-Vector3.UP*.196
	if tray.disabled:tray.disabled=false


func _transfer(terminal:Node3D,task:Dictionary,t:float,exchange:bool,eye:Vector3,side:int) -> void:
	var parcel:=_place(task.slot,task.parcel)
	var slot:=art.slot_transform(task.slot)
	if not exchange:
		parcel.global_transform=slot
		var lift:Handler=terminal.handler
		if not lift.freight or lift.freight.get_meta(&"product","")!=task.parcel:
			# Several products share the same crate scene. Refresh the painted
			# band and labels exactly once when the manifest changes.
			lift.set_payload(null)
			lift.set_payload(load(Catalog.crate(task.parcel,false)))
			lift.freight.set_meta(&"product",task.parcel)
			Freight.mark(lift.freight,task.parcel)
		# Receiver alignment follows the final, fully extended position of
		# the actual table. Never chase its moving retraction on the way up.
		var offset := Vector3((task.slot%3-1)*.873 + side*Handler.STROKE,
				Handler.SLOT_Y, Handler.BAYS[int(task.slot/3.)])
		var plate := lift.global_transform.affine_inverse() * art.global_transform.translated_local(offset)
		lift.set_cycle(task.slot,side,t,not task.unloading,plate)
		parcel.visible=Handler.carrier_has_load(t,not task.unloading)
		return
	platform.show()
	platform.global_transform=terminal.global_transform*Transform3D(Basis.IDENTITY,RACK-Vector3.UP*1.35)
	platform.observe(eye)
	# Once the jaws have released, the table can withdraw while the
	# head rises. Its target must stay fixed at full presentation.
	var bay:=int(task.slot/3.)
	var column:=float(task.slot%3-1)
	var corner:=1. if global_basis.x.dot(terminal.global_basis.x)>0. else -1.
	var level:=Vector3(.873*column+corner*Art.SLIDE*2.,2.065,[-1.032,.367,1.766][bay])
	var car:=terminal.to_local(to_global(level))
	var start:=car if task.unloading else RACK
	var end:=RACK if task.unloading else car
	var pick:=stroke(start,end,t)
	terminal.gantry(pick.head,pick.grip)
	parcel.visible=true
	# Keep the print on the same side through pickup on a reverse berth.
	if (task.unloading and t<=.41) or (not task.unloading and t>=.735):
		parcel.global_transform=slot
	else:
		parcel.global_transform=Transform3D(slot.basis,terminal.to_global(pick.cargo))


func sample(fleet:Fleet,task:Dictionary,stations:Dictionary,eye:Vector3,substep:float,detail:int) -> void:
	if _light_quality!=detail:
		art.set_light_quality(detail)
		_light_quality=detail
	var near_enough:float=[260.,420.,850.,1400.][clampi(detail,0,3)]
	var current:=fleet.pose(task,substep)
	if not current.is_finite():return
	var d:=eye.distance_to(current.origin)
	global_transform=current
	visible=d<near_enough
	if cradle and (task.stage!="transfer" or Fleet.where(task)!=cradle or not visible):
		if stations.has(cradle):stations[cradle].park_lift()
		cradle=0
	if not visible:
		if not _far:_lights(false,false)
		_far=true
		return
	if _far:reset_physics_interpolation()
	_far=false
	var moving:bool=task.stage=="moving"
	var active:bool=task.stage=="transfer"
	var station:int=Fleet.where(task)
	var terminal:Node3D=stations[station]
	var u:Dictionary=fleet.yard.units[station]
	var exchange:bool=u.kind=="dispatch"
	var close:=d<188.
	# Stopping for a pedestrian keeps the current travel direction lit.
	# A queued service waiting at its berth has no road lights.
	_lights(moving and task.road.ok and close,active and u.powered and close,task.reverse)
	if task.road.ok and close:
		var state:=fleet.history.sample(task.road,Fleet.sample_time(task,substep),task.reverse)
		art.set_travel(state.metres,state.steering,state.travel)
		var clock:float=fleet.yard.time+substep
		art.set_scanner(sin(clock*1.13)*.87 if moving else .13*sin(clock*.38))
	platform.hide()
	var t:=0.
	var side:=1
	if active:
		side=Fleet.Road.side(u,global_transform)
		var span:float=Fleet.HANDLING[u.kind]
		var lift:float=fleet.yard.commissions.lift_clock(task.timer,substep if task.advancing else 0.,span,task.unloading)
		t=clampf(lift/span,0.,1.)
		cradle=station
	_table(task,side,t,exchange,fleet.yard.field.height)
	for i in Fleet.CAPACITY:
		var slot:int=Art.ORDER[i]
		if active and slot==task.slot:continue
		var key:String=task.loads[i] if i<task.loads.size() else ""
		var part:=_place(slot,key)
		if part:
			part.visible=true
			part.global_transform=art.slot_transform(slot)
	if active:_transfer(terminal,task,t,exchange,eye,side)
