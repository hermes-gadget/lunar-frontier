extends "res://tests/frontier/ice_grade.gd"
## The six shadows follow the visible hubs and the same tangent planes
## as the tread, even on a bank. They never furnish physical support.
const Contacts:=preload("res://scripts/frontier/play/tyre_contacts.gd")

func _patches(car:Kestrel,marks:Contacts,number:int)->void:
	var mesh:=marks.multimesh
	verify(car.grounded_wheels==number,"Fixture has %d touching tyres"%number)
	verify(mesh.visible_instance_count==number,"No patch under a free wheel")
	var index:=0
	for i in car.WHEEL_COUNT:
		if not car.wheel_grounded[i]:continue
		var n:=car.contact_normals[i]
		var point:=car.contact_points[i]
		var hub:=car.art.wheels[i].global_position
		var frame:=Contacts.placement(hub,point,n,(-car.global_basis.z).slide(n))
		# The dummy renderer returns identity for every MultiMesh transform.
		if DisplayServer.get_name()!="headless":
			var drawn:=marks.global_transform*mesh.get_instance_transform(index)
			verify(drawn.is_equal_approx(frame),"Low displays the measured transform")
		var offset:=frame.origin-point
		verify(frame.basis.y.dot(n)>.999,"Patch follows the measured slope")
		verify(absf(n.dot(offset)-.014)<.001 and offset.length()<.26,"Patch stays flush and close to the winning probe")
		index+=1

func exercise():
	var deck:=_box(Vector3(0.,-.5,0.),Vector3(16.,1.,16.))
	var car:=Kestrel.new()
	root.add_child(car)
	car.make(0)
	var marks:=Contacts.new()
	car.add_child(marks)
	marks.setup(car,2)
	verify(not marks.multimesh and not marks.is_physics_processing(),"No mesh on higher settings")
	marks.set_detail(0)
	car.recover(Transform3D(Basis.IDENTITY,Vector3.UP*.08))
	await wait(320)
	verify(car.parking_hold,"Held on level ground")
	_patches(car,marks,6)
	for level in [1,2,3]:
		marks.set_detail(level)
		verify(not marks.visible and not marks.is_physics_processing(),"Disable on higher presets")
	marks.set_detail(0)
	await wait(3)
	verify(marks.visible and marks.is_physics_processing(),"Restoring Low refreshes frozen contacts")
	_patches(car,marks,6)
	car.recover(Transform3D(Basis.IDENTITY,Vector3.UP*4.))
	await wait(10)
	_patches(car,marks,0)
	deck.rotation.z=deg_to_rad(11.)
	car.recover(Transform3D(deck.basis,deck.transform*(Vector3.UP*.58)))
	await wait(360)
	_patches(car,marks,6)
	deck.free()
	var ledge:=_box(Vector3(0.,-.5,0.),Vector3(9.,1.,2.))
	car.recover(Transform3D(Basis.IDENTITY,Vector3.UP*.06))
	await wait(9)
	# This chassis is still moving. Read after the same tick has
	# published its suspension and compacted the two visible marks.
	await process_frame
	_patches(car,marks,2)
	car.free()
	ledge.free()
	await process_frame
	print("Kestrel tyre contacts   ",checks," checks   ",failures," failures")
	quit(int(failures>0))
