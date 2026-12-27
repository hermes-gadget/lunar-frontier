extends "res://tests/frontier/ice_grade.gd"
## Small deterministic incident fixture. The ordinary input replay of
## the corresponding campaign is rim_hold.gd.
const Record:=preload("res://scripts/frontier/sim/carrier_record.gd")
const SHELF:=Vector3(3329.396,-26.03222,-2813.551)
const BANK:=Basis(Vector3(-.587708,.761657,-.272908),Vector3(.672086,.647383,.359437),Vector3(.450443,.027826,-.892372))

func _rig(pose:Transform3D)->Freight:
	var f:=Freight.new()
	root.add_child(f)
	f.vehicle=1
	f.rover=Kestrel.new()
	f.rover.make(0)
	f.add_child(f.rover)
	f.rover.restore_pose(pose)
	return f

func _record(f:Freight)->Dictionary:
	var data:={"vehicle":1,"driving":false,"pose":f.rover.transform,"linear":Vector3.ZERO,"angular":Vector3.ZERO}
	if f.swing.active:
		data.jack_arc=f.swing.snapshot()
		data.jack_axles=f.rover.axle_record()
	else:data.parked_axles=f.rover.parked_axles()
	return data

func _validation(f:Freight)->void:
	var row:=_record(f)
	verify(Record.valid(row),"Archive supported chassis")
	var key:="jack_axles" if f.swing.active else "parked_axles"
	for field in ["heights","pressure","steer","spin","points","normals","ground"]:
		var bad:=row.duplicate(true)
		bad[key][field].resize(4)
		verify(not Record.valid(bad),"Reject partial suspension "+field)
	var finite:=row.duplicate(true)
	finite[key].heights[4]=NAN
	verify(not Record.valid(finite),"Reject nonfinite arm travel")
	var driven:=row.duplicate(true)
	driven.driving=true
	verify(not Record.valid(driven),"Drive cannot resume with locked struts")
	if not f.swing.active:return
	var angle:=row.duplicate(true)
	angle.jack_arc.landing.origin.x+=.3
	verify(not Record.valid(angle),"No lateral movement hidden in a restore")
	for phase in [-.05,NAN,.97,1.23]:
		var bad:=row.duplicate(true)
		bad.jack_arc.phase=phase
		verify(not Record.valid(bad),"Reject an invalid or detached jack phase")
	row.erase("jack_arc")
	verify(not Record.valid(row),"Orphaned hydraulic state")

func _worker(at:Vector3)->CharacterBody3D:
	var person:=CharacterBody3D.new()
	var piece:=CollisionShape3D.new()
	var shell_shape:=CapsuleShape3D.new()
	shell_shape.radius=.341
	shell_shape.height=1.9
	piece.shape=shell_shape
	person.collision_layer=2
	person.add_child(piece)
	person.position=at
	root.add_child(person)
	return person

func _bank()->void:
	var field:=Region.new()
	field.configure(798855,2)
	field.set_quality(0)
	root.add_child(field)
	field.follow(SHELF)
	await wait(4)
	var f:=_rig(Transform3D(BANK.orthonormalized(),SHELF))
	var car:=f.rover
	car.set_load(90.)
	car.linear_velocity=Vector3(.062166,-.024133,.028869)
	car.angular_velocity=Vector3(-.000379,.031127,-.068576)
	await wait(350)
	var start:=car.transform
	print("SHELF  ",car.position,"    %.2f°"%rad_to_deg(car.roll_angle()))
	if not verify(f.tipped() and car.parking_hold,"Real Frost Basin geometry holds on a tipped bank"):
		f.free()
		field.free()
		return
	_validation(f)
	f.energy=0.
	verify(f.recover().contains("cell") and not f.swing.active,"No free hydraulic work")
	f.energy=.73
	var plan:=f._jack.plan(car)
	if not verify(plan.error=="" and plan.axle==-1,"One firm landing at the front"):
		print(plan.error)
		f.free()
		field.free()
		return
	var foot:Vector3=plan.pose*Vector3(1.75,0.,-1.65)
	var query:=PhysicsRayQueryParameters3D.create(foot+Vector3.UP,foot-Vector3.UP*2.,1)
	var floor_hit:=car.get_world_3d().direct_space_state.intersect_ray(query)
	var spot:Vector3=floor_hit.position+Vector3.UP*.96
	var person:=_worker(spot)
	await wait(2)
	verify(f.recover()==f.JackPlan.PERSON and f.energy==.73,"No cycle through a worker on the landing")
	person.free()
	await wait()
	if not verify(f.recover()=="" and f.swing.active and car.position==start.origin,"Begin a real righting stroke"):
		f.free()
		field.free()
		return
	var paid:=f.energy
	await wait(67)
	verify(f.recover()!="" and f.energy==paid,"No double pump")
	verify(f.can_remove(1)!="" and f.parked(car.position,10.).is_empty(),"No dismantling or construction withdrawal in the air")
	verify(f.change_carrier()!="" and f.fit_suspension()!="","No attachment changes in the air")
	_validation(f)
	var paused_at:=car.transform
	f._unloaded=true
	await wait(35)
	verify(car.transform==paused_at,"Unloaded terrain stops the cycle")
	f._unloaded=false
	person=_worker(spot)
	await wait(210)
	var blocked_at:=car.transform
	var fraction:=f.swing.phase
	print("HOLD   %.1f%% "%(100.*fraction),f.swing.obstacle)
	verify(f.swing.active and f.swing.obstacle==f.JackPlan.PERSON,"A new person interrupts before contact")
	await wait(55)
	verify(car.transform==blocked_at and fraction==f.swing.phase and paid==f.energy,"No movement, load or billing while blocked")
	f.control_jacks(false)
	person.free()
	await wait(34)
	verify(f.swing.held and f.swing.phase==fraction,"Hold still applies after the worker leaves")
	f.control_jacks(false)
	var horizontal:=0.
	var support:=6
	for i in 240:
		await wait()
		if not f.swing.active:break
		horizontal=maxf(horizontal,(car.position-start.origin).slide(Vector3.UP).length())
		support=mini(support,car.grounded_wheels)
	await wait(680)
	verify(not f.swing.active and horizontal<.002 and support>0,"No airborne frame or lateral shift under jack power")
	verify(car.parking_hold and car.grounded_wheels==6 and paid==f.energy,"One paid recovery, all six grounded")
	_validation(f)
	car.set_load(180.)
	verify(not car.freeze and not car.parking_hold,"A changed payload wakes the brakes")
	f.free()
	field.free()
	await wait(2)

func _edge()->void:
	var platform:=_box(Vector3(0,3.5,0),Vector3(2.5,1,16))
	var f:=_rig(Transform3D(Basis(Vector3.FORWARD,PI),Vector3(0,6.82,0)))
	await wait(150)
	var at:=f.rover.position
	verify(f.recover()==f.JackPlan.UNSAFE and f.energy==1. and f.rover.position==at,"Do not right a shell over the edge of a deck")
	f.free()
	platform.free()
	await wait()

func exercise():
	await _bank()
	await _edge()
	await _overturned()
	await process_frame
	print("Kestrel jack arc   ",checks," checks   ",failures," failures")
	quit(int(failures>0))
