extends "res://tests/vehicles/polar.gd"
## Local sweeps at surveyed positions from a Low playthrough. Start near
## the measured wheel marks, exercise several timings around the bend.
## Nothing adjusts the pose after launch.
const Geology:=preload("res://scripts/world/geology.gd")
var gravel:=Geology.new()
var count:=0


func pass_at(p:Vector2,heading:float,speed:float,turn:float,delay:int,frames:int,label:String,turn_until:=9999) -> void:
	var start:=region.ground(p)
	var normal:=region.up(p.x,p.y,1.66)
	var fwd:=Vector3.FORWARD.rotated(Vector3.UP,-deg_to_rad(heading)).slide(normal).normalized()
	var pose:=Transform3D(Basis.looking_at(fwd,normal),start+normal*.035)
	surface.follow(start,start)
	gravel.refresh(start)
	car.set_load(1066.)
	car.recover(pose)
	for i in 128:
		car.drive(0.,0.,1.,false)
		await physics_frame
	var min_up:=1.
	var max_roll:=0.
	var peak:=0.
	var apex:=Vector3.ZERO
	var lifted:=0
	var warning_at:=-1
	var bank_at:=-1
	var limit:=16.
	car.linear_velocity=fwd*speed
	car._brake=0.
	for i in frames:
		var s:=1. if speed>0. else -1.
		var halt:=i>=delay if speed<0. else i>=frames-280
		car.drive(0. if halt else s,turn if ((i>=delay and i<turn_until) if speed>0. else not halt) else 0.,1. if halt else 0.,false)
		await physics_frame
		var roll:=absf(car.basis.x.y)
		if car.warning_range()>=0. and warning_at<0:warning_at=i
		if absf(car.roll_angle())>deg_to_rad(13.) and bank_at<0:bank_at=i
		if "--telemetry" in OS.get_cmdline_user_args() and turn_until==44 and i%30==0:
			print("POSE %d   %.1f m/s    tilt %.0f,%.0f   approach %.2f   contacts %d   %v"%[i,car.forward_mps,car.rotation_degrees.x,car.rotation_degrees.z,car.terrain_limit_mps,car.grounded_wheels,car.position])
		min_up=minf(min_up,car.basis.y.y)
		if car.grounded_wheels<3:lifted+=1
		if roll>max_roll:
			max_roll=roll
			apex=car.position
		peak=maxf(peak,car.speed_mps)
		limit=minf(limit,car.terrain_limit_mps)
		if min_up<-.23:break
	print("%s %d ticks   roll %.1f°  min up %.2f   speed %.2f   lift %d   ceiling %.1f   at %v"%[label,turn_until if label=="Lip" else delay,rad_to_deg(asin(max_roll)),min_up,peak,lifted,limit,apex])
	print("Warning ",warning_at," lean ",bank_at)
	if bank_at>0 and (warning_at<0 or warning_at>bank_at-25):_fail("Late warning before %s"%label)
	if speed<0. and lifted>12:_fail("Reverse stop raised the nose on the %s section"%label)
	if min_up<.70:_fail("Unstable %s start +%d"%[label,delay])
	count+=1


func _run() -> void:
	if not region.read():
		quit(1)
		return
	root.add_child(surface)
	surface.setup(region,0)
	root.add_child(gravel)
	gravel.prepare(region,0)
	car=Rover.new()
	car.make(0)
	root.add_child(car)
	for delay in [90,117]:
		await pass_at(Vector2(-792.8233,-464.722),69.,4.9,-1.,delay,588,"Crater")
	for steer in [44,50,56,62]:
		await pass_at(Vector2(-779.7486,-496.8173),-3.6,4.4,1.,0,647,"Lip",steer)
	await pass_at(Vector2(-711.1017,-604.2915),139.7,-4.8,1.,153,583,"Switch")
	await pass_at(Vector2(-529.6,-644.2),-102.2,-5.4,0.,0,475,"Return")
	print("Kestrel basalt turns ",count,"  Errors ",errors)
	quit(int(errors>0))
