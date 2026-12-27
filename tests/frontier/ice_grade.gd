extends "res://tests/frontier/survey_drive.gd"
## Default run stands the real Kestrel on the actual surveyed outcrop.
## With --incident, put a COPY of the stopped vehicle's Manual 01 into an
## isolated LF_PROFILE as quick.lfc. That path uses only player inputs.
## --reverse leaves down-slope. --to-ice extends the forward drive to the seam.
const Region=preload("res://scripts/frontier/geo/region.gd")
const Freight=preload("res://scripts/frontier/play/freight.gd")
const Kestrel=preload("res://scripts/vehicles/kestrel.gd")
const WORLD_SEED:=307387
const START:=Vector3(-576.4472,74.08437,-803.971)
const STONE:=Vector3i(-608,-832,0)
const FRAME:=Basis(Vector3(.458842,-.141094,-.877244),
	Vector3(.237383,.970889,-.031993),Vector3(.85622,-.193563,.478978))

func wheel_load(r:Kestrel)->float:
	var force:=0.
	for wheel in r.wheel_pressure:force+=wheel
	return force/(r.mass*Kestrel.LUNAR_G)

func before_lift(r:Kestrel)->bool:
	print("KEEL ",r.position,"  ",r.grounded_wheels," tyres touching, %.1f%% of weight on tyres"%(wheel_load(r)*100.))
	return verify(r.high_centered and r.keel_on_rock and wheel_load(r)<.5,"Underside support on real clast")

func _crawl(r:Kestrel,direction:float,keyboard:bool)->bool:
	var last:=r.position
	var start:=last
	var peak:=0.
	var discontinuity:=0.
	var deepest:=0.
	var worst_speed:=0.
	var power:=0.
	var sample:=0
	var title:="forward" if direction>0. else "reverse"
	if keyboard:key(KEY_W if direction>0. else KEY_S,true)
	else:r.drive(direction,0.,0.,false)
	for i in 925:
		await wait()
		var step:=r.position.distance_to(last)
		discontinuity=maxf(discontinuity,step)
		last=r.position
		for h in r.wheel_heights:deepest=maxf(deepest,Kestrel.RADIUS-h)
		if r.jacked:
			sample+=1
			peak=maxf(peak,r.speed_mps)
		worst_speed=maxf(worst_speed,r.speed_mps)
		power+=r.propulsion_w/60.
		if not r.jacked and start.distance_to(last)>14.:break
	if keyboard:key(KEY_W if direction>0. else KEY_S,false)
	print("CRAWL  %s   %.0f kg   %.2f m   jacked %.2f m/s   clear %.2f m/s   %.1f cm/step   %.2f Wh work"%[
		title,r.load_kg,start.distance_to(last),peak,worst_speed,100.*discontinuity,power/3600.])
	var intact:=verify(sample>100 and peak<2.45 and discontinuity<.13,"Powered crawl, no launch or teleport")
	intact=verify(deepest<=Kestrel.JACK_REACH+.0001,"Wheel centres stay within arm travel") and intact
	intact=verify(not r.jacked and not r.high_centered and r.grounded_wheels>=3,"Automatic retraction and normal support") and intact
	return verify(direction*(start-last).dot(FRAME.z)>10. and power>500.,"Drive off the boulder under power") and intact

func _fixture(region:Region,weight:float,direction:float,early:=false):
	var f:=Freight.new()
	var r:=Kestrel.new()
	root.add_child(f)
	f.rover=r
	f.vehicle=1
	r.make(0)
	f.add_child(r)
	r.set_load(weight)
	r.recover(Transform3D(FRAME.orthonormalized(),START))
	await wait(300)
	before_lift(r)
	if weight==0.:verify(r.grounded_wheels>=2,"Wheel count alone missed the original obstruction")
	f.energy=0.
	verify(not f.recover().is_empty() and not r.jacked,"Empty pack cannot cycle pump")
	f.energy=.64
	var position:=r.position
	var arm_mount:=r.art.arms[3].position.y
	verify(f.recover()=="" and r.position==position,"No instantaneous lift")
	var after:=f.energy
	verify(is_equal_approx((.64-after)*Freight.PACK_KWH,Freight.JACK_KWH),"One metered hydraulic cycle")
	verify(not f.recover().is_empty() and f.energy==after,"No double activation")
	if early:
		await wait(15)
	else:
		await wait(220)
		verify(r.jacked and r.position.distance_to(position)<.6 and wheel_load(r)>.55,"Lift transfers load to tyres")
		verify(r.art.arms[3].position.y<arm_mount-.10 and r.art._jacks.visible,"Hydraulic guides carry the bogies")
	await _crawl(r,direction,false)
	verify(is_equal_approx(r.art.arms[3].position.y,arm_mount) and not r.art._jacks.visible,"Hydraulic guides stowed")
	verify(STONE not in region.snapshot().cleared_rocks,"No free boulder splitting")
	f.free()
	await physics_frame

func _box(at:Vector3,size:Vector3)->StaticBody3D:
	var base:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=size
	shape.shape=box
	base.add_child(shape)
	base.position=at
	root.add_child(base)
	return base

func _overturned():
	var deck:=_box(Vector3(0,3.5,0),Vector3(20,1,20))
	var obstacle:=_box(Vector3(1.54,4.95,0),Vector3(.16,.18,.28))
	var f:=Freight.new()
	var r:=Kestrel.new()
	f.rover=r
	root.add_child(f)
	r.make(0)
	r.transform=Transform3D(Basis(Vector3.FORWARD,PI),Vector3(0,6.82,0))
	f.add_child(r)
	await wait(160)
	var p:=r.position
	verify(not f.recover().is_empty() and f.energy==1. and r.position==p,"Do not right through equipment")
	obstacle.free()
	await physics_frame
	verify(f.recover()=="" and r.basis.y.y>.99,"Right overturned shell")
	var charge:=f.energy
	verify(Vector2(r.position.x-p.x,r.position.z-p.z).length()<.01 and absf(r.position.y-4.)<.1,"Right on the same deck without horizontal jump")
	await wait(180)
	verify(not f.recover().is_empty() and f.energy==charge and not r.jacked,"No pump repeat on clear ground")
	f.free()
	deck.free()

func _brake_setting()->void:
	var deck:=_box(Vector3(0,-.5,0),Vector3(90,1,120))
	var r:=Kestrel.new()
	r.make(0)
	root.add_child(r)
	r.recover(Transform3D(Basis.IDENTITY,Vector3(0,.55,20)))
	r.terrain_preview.obstacle_scan=func(_at,_direction,_speed,_yaw):return Vector3(3.,0.,1.2)
	r.assist_enabled=false
	r.drive(1.,0.,0.,false)
	await wait(255)
	verify(r.speed_mps>3. and not r.assist_active and not r.obstacle_stop and r.assist_brake==0.,"Manual driving never engages the obstacle brake")
	verify(r.terrain_preview.obstruction and r.terrain_preview.obstacle_distance==3.,"Hazard readings in manual mode")
	r.assist_enabled=true
	await wait(12)
	verify(r.obstacle_stop and r.assist_active,"Enable braking mid-drive")
	r.assist_enabled=false
	await wait(8)
	verify(not r.obstacle_stop and r.assist_brake==0.,"Disabling assistance releases hold")
	r.free()
	deck.free()
	await physics_frame

func _standalone():
	var field:=Region.new()
	field.configure(WORLD_SEED)
	field.set_quality(0)
	root.add_child(field)
	field.follow(START)
	await physics_frame
	await physics_frame
	await _fixture(field,0.,1.)
	await _fixture(field,1100.,-1.)
	await _fixture(field,1600.,1.)
	await _fixture(field,0.,-1.,true)
	await _fixture(field,1100.,1.,true)
	await _fixture(field,1600.,-1.,true)
	field.free()
	await _overturned()
	await _brake_setting()
	await process_frame
	print("Kestrel ice grade   ",checks," checks   ",failures," failures")
	quit(1 if failures else 0)

func _vehicle_action(action:String)->bool:
	if not await inspect_station(w.freight.vehicle):return false
	return verify(w.book.page=="vehicle" and await pick(action),"Select "+action)

func _incident()->bool:
	if not verify(shell.menu.latest=="quick","Copy incident checkpoint to quick.lfc"):return false
	var data:Dictionary=shell.archive.read("quick")
	if not verify(data.state.seed==WORLD_SEED and data.state.freight.pose.origin.distance_to(START)<.3,"Incident identity"):return false
	await tap(KEY_ENTER)
	if not await settle():return false
	w=shell.world
	var r:Kestrel=w.freight.rover
	await wait(65)
	if not before_lift(r):return false
	var battery:float=w.freight.energy
	var cargo:Dictionary=w.freight.cargo.duplicate()
	var stock:Dictionary=w.pilot.cargo.duplicate()
	if not await _vehicle_action("board"):return false
	for pedal in [KEY_W,KEY_S]:
		if pedal==KEY_S:
			await tap(KEY_SHIFT)
			key(KEY_A,true)
		key(pedal,true)
		await wait(90)
		key(pedal,false)
		key(KEY_A,false)
		if not verify(r.position.distance_to(START)<.1 and w.prompt=="Chassis grounded","Stationary under torque"):return false
		if not verify(w.visor.headline=="Boulder under chassis","Identify vertical boulder contact"):return false
		if not verify(r.propulsion_w<5. and w.freight.indicated_kw<2.,"No traction load without motion"):return false
	await capture("ice-blocked")
	await tap(KEY_SHIFT)
	await tap(KEY_E)
	await wait(42)
	if not verify(not w.freight.riding,"Dismount"):return false
	var start:float=w.freight.energy
	if not await _vehicle_action("jacks"):return false
	await wait(34)
	var charged:float=w.freight.energy
	if not verify(is_equal_approx((start-charged)*Freight.PACK_KWH,Freight.JACK_KWH),"Exact pump cost"):return false
	var stroke:=r.jack_stroke
	if not verify(stroke>0. and stroke<Kestrel.JACK_LIFT,"Hydraulic extension takes time"):return false
	await tap(KEY_F5)
	await tap(KEY_F9)
	await tap(KEY_F9)
	if not await settle():return false
	w=shell.world
	r=w.freight.rover
	if not verify(r.jack_stroke>=stroke and r.jacked and w.freight.energy==charged,"Resume mid-stroke, no repeat charge"):return false
	await wait(180)
	if not verify(wheel_load(r)>.6 and r.position.distance_to(START)<.5,"Restore traction at the same site"):return false
	await capture("ice-lifted")
	if not await _vehicle_action("board"):return false
	var reverse:bool="--reverse" in OS.get_cmdline_user_args()
	if not await _crawl(r,-1. if reverse else 1.,true):return false
	if not verify(w.freight.energy<charged and charged<battery,"Net cost after recovery"):return false
	if not verify(cargo==w.freight.cargo and stock==w.pilot.cargo and STONE not in w.geo.snapshot().cleared_rocks,"No resource changes"):return false
	await capture("ice-recovered")
	if reverse or "--to-ice" not in OS.get_cmdline_user_args():return true
	var at:Vector3=w.pilot.pin.pos
	if not await run_to(at.x,at.z,4.2,true,6.):return false
	release()
	return verify(at.distance_to(r.position)<7. and r.speed_mps<.4,"Stopped at the pinned ice seam")

func exercise():
	if "--incident" not in OS.get_cmdline_user_args():
		await _standalone()
		return
	await cold()
	var ok:=await _incident()
	if not ok and not failures:verify(false,"Incident route completed")
	finish()
