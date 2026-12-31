extends SceneTree
## Pure frame checks. No camera, station, clock or physics server required.
const Spin := preload("res://scripts/frontier/orbit/spin.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
var checks := 0
var errors := 0


func _init() -> void:
	var w := Spin.rpm_to_rad(1.92)
	check(absf(w*31.25-TAU) < .000001,"Wheel period")
	var g := Spin.acceleration(X*40.,Vector3.ZERO,w)
	check(g.distance_to(X*1.617036) < .00001,"Lunar-equivalent acceleration")
	check(Spin.acceleration(X*.1+Z*52.,Z*3.,w).length() < .0041,"Gentle axle")
	check(Spin.acceleration(Z,X,w).distance_to(-Y*2.*w) < .00001,"Across axis")
	check(Spin.acceleration(X*40.,Y,w).x > g.x,"Prograde Coriolis")
	check(Spin.acceleration(X*40.,-Y,w).x < g.x,"Retrograde Coriolis")
	check(Spin.floor_basis(Z*7.) == Basis.IDENTITY,"No singular hub frame")
	check(Spin.to_world_velocity(X*40.,Vector3.ZERO,PI*.5,w).distance_to(-X*40.*w)
		< .00001,"Hand-off retains tangential velocity")
	for i in 96:_panel(i,w)
	for rate: float in [0.,w,-w]:_drift(rate)
	_boots(w)
	print("Spin   %d checks   %d failures"%[checks,errors])
	quit(int(errors > 0))


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		if errors <= 8:push_error(label)


func _panel(i: int, w: float) -> void:
	var flat := Basis(Z,(i+.5)*TAU/96.)
	var p := flat.x*40.+Z*2.
	var basis := Spin.floor_basis(p)
	check(basis.x.distance_to(flat.y) < .00001 and basis.y.distance_to(-flat.x) < .00001
		and basis.z == Z,"Tangent and inward axes")
	for s: float in [-1.,1.]:
		var corner := p+flat.y*(s*40.*tan(PI/96.))
		check(Spin.is_deck(corner,-flat.x),"Support reaches seam")
	check(not Spin.is_deck(p,flat.x) and not Spin.is_deck(p,Z),"Reject reverse face and wall")
	check(not Spin.is_deck(flat.x*34.8,-flat.x),"Reject overhead")
	var phase := i*.357-12.
	var relative := basis*Vector3(-1.8,1.3,.67)
	var world := Spin.to_world_velocity(p,relative,phase,w)
	var round_trip := Spin.from_world_velocity(p,world,phase,w)
	check(round_trip.distance_to(relative) < .00001,"Velocity round trip")


func _drift(w: float) -> void:
	var p := Vector3(14.,7.,1.)
	var v := Vector3(-1.,.3,.1)
	var u := v+Vector3(-p.y,p.x,0.)*w
	var q := p
	var speed := v
	var step := .025
	for i in 160:
		var sample := Spin.free_flight(q,speed,w,step)
		q = sample.position
		speed = sample.velocity
		var t := (i+1)*step
		var rotation := Basis(Z,w*t)
		check((rotation*q).distance_to(p+u*t) < .001,"Inertial position")
		check(Spin.to_world_velocity(q,speed,w*t,w).distance_to(u) < .001,"Inertial velocity")
	var end := Spin.free_flight(p,v,w,4.)
	check(q.distance_to(end.position) < .001,"Split steps")
	var snap := Spin.free_flight(p,v,w,.001)
	var change: Vector3 = (snap.velocity-v)/.001
	check(change.distance_to(Spin.acceleration(p,v,w)) < .002,"Derivative")


func _boots(w: float) -> void:
	var arrive := Vector3(1.2,2.,-.4)
	var at_rest := Vector3.ZERO
	var slide := Spin.ground_velocity(arrive,at_rest,-X,.1,0.)
	check(slide.distance_to(Vector3(0.,2.,-.4)) < .00001,"Land without losing lateral speed")
	var walk := Spin.ground_velocity(slide,-Y*2.,-X,.1,3.)
	check(absf(walk.distance_to(slide)-.3) < .00001,"Bounded braking")
	var jump := Spin.ground_velocity(at_rest,at_rest,-X,.1,3.,2.)
	check(jump == -2.*X,"Jump inward")
	check(Spin.ground_velocity(jump,Y,-X,.1,3.,2.) == jump,"No jump on separation")
	check(Spin.ground_velocity(arrive,Y,at_rest,.1,3.) == arrive,"Missing contact")
	check(Spin.free_flight(X,Y,w,0.).position == X,"Pause")
	# Independent line/circle intersection for an ideal 40 m cylinder.
	var duration := 160./(4.+1600.*w*w)
	var mid: Vector3 = Spin.free_flight(X*40.,jump,w,duration*.5).position
	var end := Spin.free_flight(X*40.,jump,w,duration)
	var landing: Vector3 = end.position
	check(mid.length() < 39. and mid.y > 0.,"Coriolis deflection during jump")
	check(absf(landing.length()-40.) < .00002 and landing.dot(end.velocity) > 0.,
		"Return to rim with closing velocity")
