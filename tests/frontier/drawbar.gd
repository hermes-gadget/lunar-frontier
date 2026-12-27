extends SceneTree
## Direct Jolt checks in metres, kg and seconds. The gameplay-level exercise
## in tow.gd uses the real vehicle page, stock, controller and saved profile.
const Car:=preload("res://scripts/vehicles/kestrel.gd")
const Cart:=preload("res://scripts/frontier/play/carrier.gd")
var car:Car
var rig:Cart
var checks:=0
var errors:=0
var max_offset:=0.
var max_bend:=0.
var peak_speed:=0.
var governor:=false

func _initialize()->void:_run.call_deferred()

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		errors+=1
		push_error(what)

func slab(size:Vector3,p:Vector3,angle:=0.)->StaticBody3D:
	var body:=StaticBody3D.new()
	body.position=p
	body.rotation.x=angle
	var box:=BoxShape3D.new()
	box.size=size
	var shape:=CollisionShape3D.new()
	shape.shape=box
	body.add_child(shape)
	root.add_child(body)
	return body

func couple(kg:float)->bool:
	var site:=Cart.fit(car)
	if site.error!="":
		check(false,site.error)
		return false
	rig=Cart.new()
	root.add_child(rig)
	rig.couple(car,site.pose,true)
	rig.set_payload(kg)
	return true

func run_frames(n:int,gas:=0.,steer:=0.,brake:=0.,park:=false)->float:
	var joules:=0.
	for t in n:
		if rig:
			var input:=rig.controls(gas,brake)
			car.drive(input.x,steer,input.y,park)
			governor=governor or rig.folded
		else:car.drive(gas,steer,brake,park)
		await physics_frame
		joules+=car.propulsion_w/60.
		peak_speed=maxf(peak_speed,car.speed_mps)
		if rig:
			max_offset=maxf(max_offset,(car.transform*Cart.MOUNT).distance_to(rig.transform*Cart.EYE))
			max_bend=maxf(max_bend,absf(rig.bend()))
	return joules

func report(label:String)->void:
	print(label,"   ",car.position,"  ",rig.position,"  ",car.speed_mps,
		"  contacts ",car.grounded_wheels," + ",rig.grounded,"  bend ",rad_to_deg(rig.bend()),
		"  max ",rad_to_deg(max_bend),"  error ",max_offset)

func reset(at:=Transform3D.IDENTITY)->void:
	if rig:
		rig.queue_free()
		rig=null
		await physics_frame
	car.recover(at)
	car.set_load(1100.)
	max_offset=0.
	max_bend=0.
	peak_speed=0.
	governor=false
	await run_frames(90,0.,0.,1.,true)

func road()->void:
	await reset()
	var plain:=await run_frames(180,1.)
	var solo:=car.forward_mps
	await reset()
	if not await couple(Cart.CAPACITY):return
	await run_frames(30,0.,0.,1.,true)
	check(car.freeze and rig.freeze,"Parked assembly rests together")
	var towed:=await run_frames(180,1.)
	report("Tow")
	print("Drive comparison   ",solo," m/s  ",plain," J  vs  ",car.forward_mps," m/s  ",towed," J")
	check(car.forward_mps<solo*.9 and car.forward_mps>1.,"Extra inertia under power")
	check(is_equal_approx(car.mass+rig.mass,Car.DRY_MASS+1100.+Cart.TARE+Cart.CAPACITY),"All cargo rides on physical axles")
	await run_frames(225,1.,.46)
	report("Corner")
	check(max_bend>.1 and max_bend<Cart.MAX_BEND,"Drawbar traces turn")
	check(rig.grounded==2 and rig.basis.y.y>.95,"Loaded carrier on both wheels")
	await run_frames(240,1.)
	check(absf(rig.bend())<.1 and car.forward_mps>5.,"Trail aligns on a straight")
	check(peak_speed<9.6,"Heavy train speed limit")
	await run_frames(540,0.,0.,1.)
	report("Braking")
	check(car.speed_mps<.05 and rig.linear_velocity.length()<.05,"Combination brakes to rest")
	check(max_offset<.05,"Hitch remains coupled under load")

func reverse()->void:
	await reset()
	if not await couple(225.):return
	await run_frames(240,-1.)
	report("Reverse")
	check(car.forward_mps<-1. and rig.position.z>9.5,"Trailer pushed backwards")
	await run_frames(420,-1.,.74)
	report("Fold")
	check(governor and max_bend<Cart.MAX_BEND,"Reverse governor catches a folding drawbar")
	check(car.speed_mps<.1,"Reverse interlock holds")
	await run_frames(430,1.)
	report("Pull clear")
	check(car.forward_mps>3. and absf(rig.bend())<.08,"Pulling forward clears interlock")
	check(max_offset<.05,"Hitch holds through direction changes")

func uphill()->void:
	var at:=Vector3(360.,.16,0.)
	var tilt:=Basis(Vector3.RIGHT,.15)
	slab(Vector3(100,1,200),Vector3(360,0,0)-tilt.y*.5,.15)
	await reset(Transform3D(tilt,at))
	if not await couple(Cart.CAPACITY):return
	await run_frames(450,1.)
	report("Climb")
	check(car.position.y>.6 and rig.position.y>.06,"Loaded climb follows the grade")
	check(rig.basis.y.dot(tilt.y)>.995 and rig.grounded==2,"Carrier tracks road pitch")
	check(max_offset<.05,"Hitch travel uphill")
	await run_frames(360,0.,0.,1.)
	var brake_point:=rig.position
	await run_frames(180,0.,0.,1.,true)
	check(brake_point.distance_to(rig.position)<.03,"Carrier parking brake holds a slope")

func obstruction()->void:
	await reset()
	var wall:=slab(Vector3(7,3,.5),Vector3(0,1.5,6.8))
	await physics_frame
	check(Cart.fit(car).error!="","Check full bay before folding out")
	wall.position.z=13.
	await physics_frame
	if not await couple(420.):return
	await run_frames(420,-1.)
	report("Obstructed")
	check(rig.position.z<11.45 and absf(car.forward_mps)<.2,"Wall arrests a reversing carrier")
	check(max_offset<.07,"No broken joint on a rear impact")
	await run_frames(270,1.)
	check(rig.position.z<7.,"Can drive out of a blocked reverse")
	wall.queue_free()

func energy()->void:
	# Compare motor work to reach the same speed, including the
	# unpowered axle's rolling resistance. Draw remains metered by Kestrel.
	var sample:=[]
	for load in [-1.,0.,Cart.CAPACITY]:
		await reset()
		if load>=0. and not await couple(load):return
		var energy_j:=0.
		for frame in 600:
			energy_j+=await run_frames(1,1.)
			if car.forward_mps>=2.5:break
		check(car.forward_mps>=2.5,"Reached work sample speed")
		sample.append(energy_j)
	print("Motor work at 2.5 m/s   ",sample)
	check(sample[1]>sample[0]*1.04 and sample[2]>sample[1]*1.18,"Towing pays for both tare and payload")

func flight()->void:
	await reset()
	if not await couple(410.):return
	await run_frames(155,1.)
	var axle_height:=rig.global_position.y
	var phase:float=rig.spin[0]
	var jump:=Vector3.UP*4.
	# Launch both bodies with the same velocity, preserving their local
	# transforms and wheel motion. Neither has any traction in free fall.
	car.global_position+=jump
	rig.global_position+=jump
	await run_frames(8,1.)
	var weighted:Vector3=car.linear_velocity*car.mass+rig.linear_velocity*rig.mass
	await run_frames(30,1.)
	check(car.grounded_wheels==0 and rig.grounded==0 and rig.position.y>axle_height+3.,"No airborne contact patches")
	check(absf(rig.spin[0]-phase)>.2,"Wheels keep spinning without traction")
	var final:Vector3=car.linear_velocity*car.mass+rig.linear_velocity*rig.mass
	var acceleration:Vector3=(final-weighted)*2./(car.mass+rig.mass)
	print("Airborne acceleration   ",acceleration)
	check(acceleration.distance_to(Vector3.DOWN*Car.LUNAR_G)<.03,"Ballistic lunar gravity with no wheel thrust")
	check(max_offset<.05,"No separation in flight")

func forward_stop()->void:
	await reset()
	if not await couple(Cart.CAPACITY):return
	var wall:=slab(Vector3(7,3,.50),Vector3(0,1.5,-12))
	await run_frames(425,1.)
	check(car.position.z> -9.55 and absf(car.forward_mps)<.2,"Front impact arrests tractor and trailer")
	check(max_offset<.10,"Front impact contained by the drawbar")
	await run_frames(320,-1.)
	check(car.position.z> -4.25,"Can reverse out of a blocked approach")
	wall.queue_free()

func turn_sweep()->void:
	for carried in [0.,Cart.CAPACITY]:
		await reset()
		if not await couple(carried):return
		await run_frames(1050,1.)
		var min_up:=1.
		for command in [1.,0.,-1.,0.]:
			for t in 200:
				await run_frames(1,1.,command)
				min_up=minf(min_up,rig.basis.y.y)
		await run_frames(520,0.,0.,1.)
		print("Switchback ",carried," kg  up ",min_up,"  bend ",rad_to_deg(max_bend),"°  ",max_offset," m drift")
		check(min_up>.8 and max_offset<.12,"Level-road steering remains coupled")
		check(car.speed_mps<.1 and rig.linear_velocity.length()<.1,"Trailer stops after steering")

func detail()->void:
	await reset()
	if not await couple(540.):return
	await run_frames(60,1.)
	var art:=rig.art
	var origin:=rig.transform*Cart.EYE
	check(origin.distance_to(art._tractor.global_position)<.05,"Baked coupler follows the live anchor")
	check(art.wheels.size()==2 and art._arms.size()==2,"Two working hubs and links")
	for i in 2:
		var hub:=art.wheels[i].global_position
		check(absf(hub.y-Cart.RADIUS)<.03 and absf(rig.spin[i])>.1,"Rolling hub clears soil")
	var counts:=[]
	for level in [0,2,0]:
		art.set_detail(level)
		await physics_frame
		var triangles:=0
		for part:MeshInstance3D in art._model.find_children("*","MeshInstance3D",true,false):
			for surface in part.mesh.get_surface_count():triangles+=part.mesh.surface_get_array_index_len(surface)/3
		counts.append(triangles)
		check(art._pallets[0].visible and art._pallets[1].visible,"Retain both loads across detail changes")
	print("Carrier triangles, without shared S6 wheels   ",counts)
	check(counts[0]>1000 and counts[0]==counts[2] and counts[1]>counts[0],"Higher detail increases visible geometry")
	rig.set_payload(200.)
	await run_frames(2)
	check(art._pallets[0].visible and not art._pallets[1].visible,"Light load occupies the first pallet")
	rig.set_payload(0.)
	await run_frames(2)
	check(not art._pallets[0].visible and not art._pallets[1].visible and rig._tier.disabled,"Withdrawn supplies leave an empty bed")

func _run()->void:
	slab(Vector3(500,1,500),Vector3(0,-.5,0))
	car=Car.new()
	car.make(0)
	root.add_child(car)
	await road()
	await reverse()
	await uphill()
	await obstruction()
	await energy()
	await flight()
	await forward_stop()
	await turn_sweep()
	await detail()
	print("Drawbar   %d checks   %d failures"%[checks,errors])
	quit(1 if errors else 0)
