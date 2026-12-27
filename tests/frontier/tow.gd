extends "res://tests/frontier/settler.gd"
## A sandbox fixture with real material costs. Couple using a controller,
## tow over terrain, then transfer cargo and pack through the rover page.
const R2:=preload("res://scripts/frontier/play/carrier.gd")
var truck:=0

func focus(k:String)->bool:
	for i in w.book.rows.size():
		if w.book.current().id==k:return true
		await pad(JOY_BUTTON_DPAD_DOWN)
	return verify(false,"Focus "+k)

func bay()->bool:
	var pos:=surface(Vector3(171,0,60))
	w.actor.warp(surface(pos+Vector3(-5,0,-1))+Vector3.UP*.15)
	w.geo.follow(w.actor.position,w.actor.position)
	await wait(80)
	truck=w.works._install({"kind":"kestrel","pos":pos,"yaw":0,"color":0})
	await wait(135)
	var f=w.freight
	print("BAY  ",f.rover.position,"  ",w.actor.position,"  ",f.rover.grounded_wheels)
	if not verify(f.rover.grounded_wheels>=4 and f.rover.parked and f.capacity()==1100.,"Stock rover ready"):return false
	if not await inspect_station(truck) or not await focus("carrier"):return false
	await capture("01-carrier")
	await pad(JOY_BUTTON_X)
	if not verify(w.book.page=="plan" and w.book.context.item=="chassis","Open the correct parts list"):return false
	await pad(JOY_BUTTON_B)
	if not await focus("carrier"):return false
	await pad(JOY_BUTTON_A)
	print("CHECK ",w.book.message)
	if not verify(not f.carrier and w.book.message.contains("chassis"),"No free chassis"):return false
	# 136 × 8 kg would leave too little room for the 16 kg kit.
	f.cargo={"ore":135,"chassis":1}
	await pad(JOY_BUTTON_A)
	await wait(50)
	print("ATTACH  ",w.book.message,"  ",f.cargo)
	if not verify(f.carrier and f.capacity()==2000. and f.cargo=={"ore":135},"Use exactly one kit from the vehicle"):return false
	if not verify(f.carrier.paid and f.carrier.grounded==2,"Two loaded wheels and paid chassis"):return false
	if not verify(f.recover().contains("Outrider") and f.can_remove(truck).contains("Outrider"),"Protect coupled assembly"):return false
	var site:Dictionary=w.works.snap("depot",f.carrier.position,0,false,0)
	if not verify(w.works.check(site).contains("Outrider"),"Protected trailer footprint"):return false
	if not verify(w.traces.carrier==f.carrier,"Physical trailer feeds the soil renderer"):return false
	if not verify(f.parked(f.rover.position,10.).size()==1,"No duplicate stock where both ranges overlap"):return false
	var aft:Vector3=f.carrier.position+f.carrier.basis.z*7.
	if not verify(f.parked(aft,10.).size()==1 and f.parked(aft,6.).is_empty(),"Transfer radius follows trailer"):return false
	var snapshot:Dictionary=w.snapshot()
	if not verify(w.Manifest.valid(snapshot),"Parked trailer can be archived"):return false
	var cart:Dictionary=snapshot.freight.carrier
	cart.pose.origin.x+=100.
	if not verify(not w.Manifest.valid(snapshot),"Refuse a disconnected drawbar"):return false
	cart.pose=f.carrier.transform
	cart.heights[0]=NAN
	if not verify(not w.Manifest.valid(snapshot),"Reject corrupt wheel travel"):return false
	snapshot.freight.erase("carrier")
	if not verify(w.Manifest.valid(snapshot),"Accept existing saves without a trailer"):return false
	await close_pages()
	await face(f.carrier.global_position+Vector3.UP*1.15)
	await wait(12)
	if not verify(w._target==truck,"Inspect Kestrel through trailer"):return false
	await capture("02-attached")
	await tap(KEY_E)
	if not verify(w.book.page=="vehicle","Vehicle controls at the drawbar"):return false
	await close_pages()
	return true

func load_carrier()->bool:
	var f=w.freight
	var bin:int=w.works._install({"kind":"depot","pos":surface(f.rover.position+Vector3(0,0,-18)),"yaw":0,"color":0})
	var supply:Dictionary=w.net.machines[bin].stock
	supply.ore=121
	var truck_pos:Vector3=f.rover.position
	var side:=surface(truck_pos+Vector3(-4,0,-9))
	w.actor.warp(side+Vector3.UP*.12)
	await wait(40)
	var message:String=w.ops.transfer(bin,truck,"ore",121)
	print("TRANSFER  ",message,"  ",supply,"  ",f.cargo)
	if not verify(f.cargo.get("ore")==250 and supply.get("ore")==6,"Enforce combined mass limit and conserve surplus"):return false
	w.actor.warp(surface(truck_pos+Vector3(-5,0,0))+Vector3.UP*.12)
	await wait(50)
	if not verify(f.rover.load_kg==1100. and f.carrier.payload==900.,"Shared stock divided across two bodies"):return false
	if not await inspect_station(truck) or not await pick("carrier"):return false
	if not verify(w.book.message.contains("900") and f.carrier and f.cargo.ore==250,"No packing away loaded trailer"):return false
	await capture("03-full")
	await close_pages()
	if images:
		if not await walk(surface(f.carrier.position+Vector3(-4,0,3.9)),.45,false):return false
		await face(f.carrier.position+Vector3.UP*1.15)
		await wait(10)
		if not verify(w._target==truck,"Loaded trailer gives a physical vehicle prompt"):return false
		await capture("03-stowed")
		if not await walk(surface(truck_pos+Vector3(-5,0,0)),.45,false):return false
	if not await reload():return false
	return verify(w.freight.carrier and w.freight.carrier.paid and w.freight.cargo.ore==250 and w.freight.capacity()==2000.,"Parked load restored")

func tow()->bool:
	if not await inspect_station(truck) or not await pick("board"):return false
	if not images:w.traces.set_detail(1)
	if not w.freight.chase:await pad(JOY_BUTTON_DPAD_DOWN)
	key(KEY_W,true)
	await wait(150)
	key(KEY_D,true)
	await wait(117)
	key(KEY_D,false)
	key(KEY_W,false)
	var old=w.freight
	var angle:float=old.carrier.bend()
	var speed:float=old.rover.speed_mps
	var stock:Dictionary=old.cargo.duplicate()
	var charge:float=old.energy
	var point:Vector3=old.carrier.position
	if not images:
		for i in [6,7]:
			if not verify(w.traces._tyres[i].point.is_finite(),"Each carrier tyre imprints regolith"):return false
	print("TOW  ",point,"  ",speed," m/s  ",rad_to_deg(angle),"°  ",charge)
	if not verify(old.driving and old.chase and speed>.6 and absf(angle)>.08 and charge<1.,"Loaded powered turn"):return false
	await capture("04-turn")
	await tap(KEY_F5)
	await tap(KEY_F9)
	await tap(KEY_F9)
	if not await settle():return false
	w=shell.world
	var f=w.freight
	if not verify(f!=old and f.driving and f.chase and f.carrier,"Driving restored"):return false
	if not verify(f.cargo==stock and absf(f.energy-charge)<.002,"Cargo and power conserved through reload"):return false
	if not verify(absf(f.carrier.bend()-angle)<.11 and f.carrier.position.distance_to(point)<.9,"Preserve articulation on reload"):return false
	if not verify(absf(f.rover.speed_mps-speed)<.3,"Saved momentum"):return false
	key(KEY_SPACE,true)
	await wait(290)
	key(KEY_SPACE,false)
	if not verify(f.rover.speed_mps<.08,"Both vehicles stopped"):return false
	await capture("05-halt")
	if not await reverse_lens():return false
	await tap(KEY_E)
	await wait(120)
	return verify(not f.driving and f.rover.freeze and f.carrier.freeze,"Park and climb down")

func reverse_lens()->bool:
	var f=w.freight
	var sensor=f.console
	var post:=StaticBody3D.new()
	var pole:=CollisionShape3D.new()
	pole.shape=BoxShape3D.new()
	pole.shape.size=Vector3(.5,2.,.5)
	post.add_child(pole)
	if images:
		# Mark the measured obstruction so the camera can verify it visually.
		for i in 5:
			var band:=MeshInstance3D.new()
			var segment:=BoxMesh.new()
			segment.size=Vector3(.5,.4,.5)
			var marking:=StandardMaterial3D.new()
			marking.albedo_color=Color("ff6f20" if i%2==0 else "ece5d2")
			segment.material=marking
			band.position.y=(i-2)*.4
			band.mesh=segment
			post.add_child(band)
	post.transform=f.carrier.transform.translated_local(Vector3(0.,1.,R2.BUMPER+3.25))
	w.add_child(post)
	await pad(JOY_BUTTON_DPAD_DOWN)
	key(KEY_S,true)
	await wait(32)
	if not verify(not f.chase and sensor.gear_code=="R","Cab reverse instrument"):return false
	if images:
		var pickup:Vector3=f.carrier.global_transform*R2.LENS
		if not verify(sensor.rear_active and sensor._eye.global_position.distance_to(pickup)<.14,"Look back from the trailer sill"):return false
		if not verify(sensor._lamp.visible and sensor._lamp.global_position.distance_to(pickup)<.2,"Aft floodlight follows the same mount"):return false
		if not verify(sensor._eye.is_position_in_frustum(post.position),"The measured marker is in view"):return false
		if not verify(absf(sensor.clearance_m-3.)<.30,"Clearance from trailer bumper"):return false
		await capture("06-aft")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await wait(8)
	key(KEY_S,false)
	if not verify(f.chase and not sensor.rear_active,"Controller returns to chase while reversing"):return false
	key(KEY_SPACE,true)
	await wait(90)
	key(KEY_SPACE,false)
	post.queue_free()
	return true

func return_kit()->bool:
	var f=w.freight
	var bin:int=w.works._install({"kind":"depot","pos":surface(f.rover.position-f.rover.basis.x*8.),"yaw":0,"color":0})
	var bin_stock:Dictionary=w.net.machines[bin].stock
	if not await inspect_station(truck):return false
	if not verify(w.pilot.retain("traction",1)==1,"Carry one upgrade kit"):return false
	await pick("upgrade")
	if not verify(f.upgrade and f.capacity()==2500. and w.pilot.cargo.get("traction",0)==0,"Upgrade shared deck from local stock"):return false
	if not verify(f.rover.load_kg==1600. and f.carrier.payload==400.,"New suspension shifts the load"):return false
	await close_pages()
	var message:String=w.ops.transfer(truck,bin,"ore",50)
	print("UNLOAD  ",message)
	if not verify(f.cargo.ore==200 and bin_stock.ore==50,"Unload to 1600 kg"):return false
	await wait(25)
	if not verify(f.carrier.payload==0.,"Deck repacked after leaving the transfer screen"):return false
	if not await inspect_station(truck) or not await focus("carrier"):return false
	await pad(JOY_BUTTON_A)
	await wait(8)
	if not verify(not f.carrier and f.capacity()==1600. and w.pilot.cargo.get("chassis")==1,"Return exactly the paid chassis"):return false
	if not verify(not f.console._tail and f.console.lens_position==f.console.LENS,"Restore the Kestrel rear camera"):return false
	if not verify(not w.traces.carrier,"Release the trailer tyre feed"):return false
	if not verify(f.cargo=={"ore":200} and bin_stock.ore==50,"Cargo remains on Kestrel"):return false
	await close_pages()
	if not await reload():return false
	return verify(not w.freight.carrier and w.freight.upgrade_paid and w.freight.capacity()==1600. and w.pilot.cargo.get("chassis")==1,"Packed state remains packed")

func free_kit()->bool:
	# Isolate the unlimited-materials switch in this disposable sandbox.
	# Even a changed rule on reload cannot turn a free kit into real parts.
	await wait(65)
	if not await inspect_station(truck):return false
	var held:Dictionary=w.pilot.cargo.duplicate()
	w.unlimited=true
	if not await pick("carrier"):return false
	if not verify(w.freight.carrier and not w.freight.carrier.paid and w.pilot.cargo==held,"Free fitting keeps the paid kit"):return false
	await close_pages()
	var here:Vector3=w.actor.position
	var parked:Vector3=w.freight.carrier.position
	w.actor.warp(surface(here+Vector3(-430.,0.,0.))+Vector3.UP*.1)
	w.geo.follow(w.actor.position,w.actor.position)
	await wait(90)
	if not await reload():return false
	await wait(70)
	if not verify(w.freight.carrier.freeze and w.freight.carrier.position.distance_to(parked)<.1,"Trailer stays with parked rover outside streamed terrain"):return false
	if not verify(w.freight.change_carrier().contains("beside"),"No remote dismantling"):return false
	w.actor.warp(here+Vector3.UP*.1)
	w.geo.follow(here,here)
	await wait(100)
	if not verify(w.unlimited and w.freight.carrier and not w.freight.carrier.paid,"Persist free fitting"):return false
	w.unlimited=false
	if not await inspect_station(truck) or not await pick("carrier"):return false
	if not verify(not w.freight.carrier and w.pilot.cargo==held,"Packing free equipment creates no chassis"):return false
	await close_pages()
	return true

func exercise()->void:
	await cold()
	seed(48211)
	if await fresh(1):
		w=shell.world
		var ok:=await bay() and await load_carrier() and await tow() and await return_kit() and await free_kit()
		if not ok:
			if not failures:verify(false,"Complete trailer exercise")
			await capture("problem")
	finish()
