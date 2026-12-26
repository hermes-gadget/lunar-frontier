extends "res://tests/vehicles/drive.gd"
## Bring basalt home. From a settled loaded reverse, make an emergency
## stop. Compare the body up vector to the road normal throughout the stop.
var ramp:StaticBody3D
var samples:=0


func stop(kg:float,grade:float,steer:=0.,reverse:=true,demand:=0.) -> void:
	var incline:=Basis(Vector3.RIGHT,atan(grade))
	ramp.transform=Transform3D(incline,-incline.y)
	await _reset(kg,Transform3D(incline,Vector3.ZERO))
	var sign_dir:float=-1. if reverse else 1.
	for i in 800:
		if car.forward_mps*sign_dir>=5.32:break
		car.drive(sign_dir,0.,0.,false)
		await physics_frame
	var v:=car.forward_mps
	var p:=car.position
	var up:=1.
	var worst:=0.
	var angle:=0.
	var axle:=0
	var distance:=0.
	var zero:=0.
	for i in 452:
		car.drive(demand,steer,1. if demand==0. else 0.,false)
		await physics_frame
		samples+=1
		var lean:=incline.y.dot(car.basis.y)
		if lean<up:
			up=lean
			angle=rad_to_deg(acos(clampf(up,-1.,1.)))
		worst=maxf(worst,absf(car.angular_velocity.dot(car.basis.x)))
		if car.grounded_wheels<3:axle+=1
		if zero==0.:
			distance=maxf(distance,car.position.distance_to(p))
			if car.forward_mps*sign_dir<.06:
				zero=(i+1.)/60.
		if lean<-.98:break
	var label:="%.0f kg  %+.0f%%  steer %+.1f  input %.1f  %.2f m/s"%[kg,grade*100.,steer,demand,v]
	print(label,"  stop %.1f m / %.2fs  lean %.1f°  spin %.2f  <3 contacts %d frames"%[distance,zero,angle,worst,axle])
	check(v*sign_dir>3.8 and v*sign_dir<7.,"Reach braking speed  "+label)
	check(up>.85,"Stay upright  "+label)
	check(zero>0. and zero<6. and distance<18.,"Halt without coasting off the ramp  "+label)
	if demand==0.:
		check(car.grounded_wheels==6 and car.linear_velocity.length()<.13,"Rest on all six tyres  "+label)


func traverse(kg:float,grade:float,reverse:bool) -> void:
	var incline:=Basis(Vector3.RIGHT,atan(grade))
	ramp.transform=Transform3D(incline,-incline.y)
	await _reset(kg,Transform3D(incline,Vector3.ZERO))
	car.low_range=true
	var target:=car.LOW_REVERSE if reverse else car.LOW_FORWARD
	var sign_dir:float=-1. if reverse else 1.
	var peak:=0.
	var worst:=1.
	for i in 780:
		car.drive(sign_dir,0.,0.,false)
		await physics_frame
		peak=maxf(peak,car.speed_mps)
		worst=minf(worst,car.basis.y.dot(incline.y))
	var s:="Low range %.0f kg  %+.0f%% grade   target %.1f m/s   peak %.2f m/s"%[kg,grade*100.,target,peak]
	print(s)
	check(peak>target*.75 and peak<target*1.14,"Governed drive  "+s)
	check(car.forward_mps*sign_dir>target*.7 and worst>.94,"Climb with contact  "+s)
	await _step(TICKS*5,0.,0.,1.)
	check(car.speed_mps<.1 and car.grounded_wheels==6,"Hold slope  "+s)
	car.low_range=false


func _run() -> void:
	ramp=_box(Vector3(320,2,320),Vector3.DOWN)
	car=Rover.new()
	car.make(0)
	root.add_child(car)
	await physics_frame
	for grade in [0.,.07,.17,-.07]:
		await stop(1066.,grade)
	if "--quick" not in OS.get_cmdline_user_args():
		for mass_kg in [0.,385.,815.,1050.,1100.]:
			for slope in [0.,.12,-.11]:
				await stop(mass_kg,slope)
				await stop(mass_kg,slope,0.,false)
			for stick in [-1.,1.]:
				await stop(mass_kg,.07,stick)
				await stop(mass_kg,.07,stick,true,1.)
		for mass_kg in [0.,1100.]:
			for slope in [-.18,0.,.18]:
				await traverse(mass_kg,slope,false)
				await traverse(mass_kg,slope,true)
	print("Kestrel loaded braking. Samples ",samples,"  Checks ",checks,"  Errors ",errors)
	quit(int(errors>0))
