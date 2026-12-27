extends SceneTree
## Loaded western run. The two inner crowns used to leave 6% and 2% of
## vehicle weight on the wheels. The other two require a real detour.
const Region:=preload("res://scripts/frontier/geo/region.gd")
const Rover:=preload("res://scripts/vehicles/kestrel.gd")
const Freight:=preload("res://scripts/frontier/play/freight.gd")
const Visor:=preload("res://scripts/frontier/ui/visor.gd")
const SITES:=[Vector2(-454.12,66.17),Vector2(-477.54,56.75),Vector2(-584.3,110.8),Vector2(-644.,73.9)]
const ROCKS:=[Vector3i(-480,64,0),Vector3i(-480,32,1),Vector3i(-608,96,0),Vector3i(-672,64,1)]

class Driver extends Node:
	var freight:=Freight.new()
	var controls:=preload("res://scripts/input/bindings.gd").new()

var geo:=Region.new()
var w:=Driver.new()
var car:=Rover.new()
var visor:=Visor.new()
var checks:=0
var failures:=0

func _initialize()->void:_run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	if ok:return
	failures+=1
	printerr("FAIL  ",label)

func _stage(site:int)->Vector3:
	var q:Vector2=SITES[site]
	var heading:=Vector3.LEFT.rotated(Vector3.UP,deg_to_rad(-1. if site==3 else 0.))
	var start:=geo.ground(q-Vector2(heading.x,heading.z)*22.)
	geo.follow(geo.ground(q))
	await physics_frame
	car.recover(Transform3D(Basis.looking_at(heading,geo.up(start.x,start.z)),start+Vector3.UP*.2))
	car.low_range=false
	for i in 122:await physics_frame
	return heading

func _drive(site:int,detour:=false)->void:
	var q:=geo.ground(SITES[site])
	var ahead:=await _stage(site)
	var gap:=Vector3.INF
	var stopped:=0
	var held:=false
	var grounded:=false
	var lean:=0.
	var progress:=-22.
	var pass_side:=0.
	var marked:=false
	car.drive(1.,0.,0.,false)
	for i in 1200:
		await physics_frame
		var info:=car.terrain_preview.contact
		visor._monitor_road(1./60.)
		if not marked and info.get("id")==ROCKS[site]:
			marked=true
			check(info.nose>10. and visor.road_warning.begins_with("Boulder"),"Warning before contact at "+str(site))
			gap=info.gap
			pass_side=visor.road_offset
			check(gap.is_finite() and absf(pass_side)>1.,"Lateral gap on the selected hull")
			if gap.is_finite():
				var shift:=car.global_basis.x.dot(gap-car.position)
				check(shift*pass_side>0.,"Advice in the driver's left/right frame")
		if detour and gap.is_finite():
			# As a driver would, aim a few metres short of the indicated
			# shoulder, straighten up before crossing, then continue west.
			var cross:=ahead.cross(Vector3.UP)
			var side:=(gap-car.position).dot(cross)
			var line:=ahead*clampf((gap-car.position).dot(ahead)-6.,4.,13.)+cross*side
			var error:=wrapf(atan2(line.x,-line.z)+car.rotation.y+car.angular_velocity.y*.38,-PI,PI)
			car.drive(1. if car.forward_mps<4.6 else 0.,clampf(error*4.,-1.,1.),1. if car.forward_mps>5.0 else 0.,false)
		held=held or car.obstacle_stop
		grounded=grounded or car.high_centered
		lean=maxf(lean,absf(rad_to_deg(car.roll_angle())))
		progress=(car.position-q).dot(ahead)
		stopped=stopped+1 if car.speed_mps<.14 else 0
		if progress>8. or stopped>150:break
		if i%20==0:geo.follow(car.position)
	print("Line ",site,"  offset %.1f m   progress %.1f m   lean %.1f°   grounded "%[pass_side,progress,lean],grounded)
	check(marked and not held and not grounded and lean<25.,"Stable, no spurious emergency hold")
	if detour or site in [1,2]:
		check(progress>8. and car.grounded_wheels>=3,"Clear the occupied line "+str(site))
	else:
		check(stopped>150 and car.blocked_by_rock>0.,"Steep front still blocks powered chassis")
		check(visor.road_warning=="Boulder ahead" and absf(visor.road_offset)>1.,"Guidance stays visible while stopped")
		car.drive(0.,0.,0.,false)
		for i in 45:
			await physics_frame
			visor._monitor_road(1./60.)
		check(visor.road_warning.begins_with("Boulder") and not car.terrain_preview.contact.is_empty(),"No loss of contact on pedal release")
		var before:=car.position
		car.drive(-1.,0.,0.,false)
		for i in 180:await physics_frame
		check((before-car.position).dot(ahead)>1.4 and not car.obstacle_stop,"Unassisted backing clearance")
	car.drive(0.,0.,1.,true)

func _recovery()->void:
	var ahead:=await _stage(1)
	car.low_range=true
	car.drive(1.,0.,0.,false)
	for i in 1000:
		await physics_frame
		if car.high_centered:break
	visor._monitor_road(1./60.)
	check(car.high_centered and car.keel_on_rock and visor.road_warning=="Keel on rock","Deliberate crawl shows grounded recovery")
	if not car.high_centered:return
	car.drive(0.,0.,1.,true)
	for i in 82:await physics_frame
	var before:=car.position
	var charge:=w.freight.energy
	check(w.freight.recover()=="" and car.position==before,"Raise with the existing parked recovery command")
	check(is_equal_approx((charge-w.freight.energy)*Freight.PACK_KWH,Freight.JACK_KWH),"Hydraulic operation costs electricity")
	for i in 165:await physics_frame
	visor._monitor_road(1./60.)
	check(car.jacked and visor.road_warning=="Raised suspension","Clearance on raised struts")
	car.drive(-1.,0.,0.,false)
	for i in 370:await physics_frame
	check((before-car.position).dot(ahead)>6. and not car.high_centered,"Crawl off the clast without teleporting")

func _sweep()->void:
	var start:=geo.ground(SITES[1]+Vector2(18.,-4.))
	geo.follow(start)
	await physics_frame
	geo.driving_hazard(start,Vector3.LEFT,8.,0.)
	check(geo.driving_contact().is_empty(),"Do not mark a rock clear of both wheel lines")
	geo.driving_hazard(start,Vector3.LEFT,8.,.25)
	var cue:=geo.driving_contact()
	check(cue.get("id")==ROCKS[1] and cue.turn_only and cue.shift==0.,"A turn-only hazard cannot advise turning into the stone")
	check(cue.is_read_only(),"Sensor publishes a stable readout")
	geo.driving_hazard(start-Vector3.UP*8.,Vector3.LEFT,8.,.25)
	check(geo.driving_contact().is_empty(),"No old contact through a roof")


func _run()->void:
	geo.configure(115810)
	geo.set_quality(0)
	root.add_child(geo)
	root.add_child(w)
	w.add_child(w.freight)
	w.controls.configure()
	w.freight.vehicle=1
	w.freight.rover=car
	w.freight.energy=.7
	visor.w=w
	car.make(0)
	car.terrain_preview.obstacle_scan=geo.driving_hazard
	w.freight.add_child(car)
	car.set_load(182.)
	await _sweep()
	for site in SITES.size():await _drive(site)
	for site in [0,3]:await _drive(site,true)
	await _recovery()
	visor.free()
	w.free()
	geo.free()
	await process_frame
	print("Clearance   ",checks," checks   ",failures," failures")
	quit(int(failures>0))
