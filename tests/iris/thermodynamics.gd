extends SceneTree
## Algebraic accounting of the C16 optical and thermal paths. Shortage and
## spill are artificial here. tests/iris/grid.gd supplies a live load.
const Heat:=preload("res://scripts/sim/concentrator.gd")
var checks:=0
var failures:=0


func require(value:bool,message:String) -> void:
	checks+=1
	if not value:
		failures+=1
		if failures<6:push_error(message)


func unit() -> Dictionary:
	var u:={"position":Vector3.ZERO,"id":55,"shaft":0.,"sun_kw":0.}
	Heat.commission(u)
	return u


func _rock(p:Vector3,_ray:Vector3,subject:int) -> String:
	require(subject==55,"Skip collector as blocker")
	return "Rim" if p.y<6.85 else ""


func _initialize() -> void:
	var u:=unit()
	Heat.illuminate(u,Vector3.FORWARD,_rock)
	require(is_equal_approx(u.aperture,.625) and u.light_note=="Rim","Three lower sectors in shadow")
	var valid:=Heat.valid(u)
	require(valid,"Cold start")
	for bad in [-1.,NAN,INF,2.,"",1]:
		u.hot_kwh=bad
		require(not Heat.valid(u),"Reject malformed heat store")
	u=unit()
	u.sun_kw=Heat.CLEAR
	var direct:=Heat.start(u,true,60.)
	require(direct==16. and u.limit==0.,"Full sun")
	Heat.discharge(u,100.,60.)
	require(u.draw_kw==0.,"Do not overload a single engine")
	var divert:=Heat.finish(u,10.,60.)
	require(is_equal_approx(divert,10.) and is_equal_approx(u.flow,6.),"Reclaim unused output")
	require(is_equal_approx(u.hot_kwh,12.5*Heat.EFFICIENCY/60.),"Conversion efficiency")
	u.heat_first=true
	require(Heat.start(u,true,60.)==9. and u.limit==0.,"Conserve heat for the following shadow")
	Heat.discharge(u,10.,60.)
	Heat.finish(u,0.,60.)
	require(is_equal_approx(u.capture_kw,9.5*Heat.EFFICIENCY),"Prioritise storage")
	for i in 8:
		Heat.start(u,true,60.)
		Heat.discharge(u,0.,60.)
		Heat.finish(u,100.,60.)
	require(u.hot_kwh==Heat.CAPACITY,"Never overfill")
	u.sun_kw=0.
	for i in 5:
		Heat.start(u,true,60.)
		require(is_equal_approx(Heat.discharge(u,16.,60.),16.),"Bridge five minutes of shadow")
		Heat.finish(u,6.,60.)
		require(u.capture_kw==0.,"Heat cannot be recycled")
	Heat.start(u,true,60.)
	var last:=Heat.discharge(u,16.,60.)
	require(last>0. and last<5.,"Consume last thermal reserve")
	require(u.hot_kwh<1.e-7,"Heat exhausted")
	u.sun_kw=Heat.CLEAR/8.
	u.heat_first=true
	u.hot_kwh=.24
	Heat.start(u,true,1.)
	require(is_zero_approx(u.flow),"Dawn starts with the core selected")
	require(is_equal_approx(Heat.direct(u,.14),.14),"Recover one relay's daylight draw")
	require(is_equal_approx(Heat.discharge(u,0.,1.),0.),"No heat spent during restored daylight")
	Heat.finish(u,0.,1.)
	require(u.capture_kw>0.,"Continue filling the core with remaining light")
	var rng:=RandomNumberGenerator.new()
	rng.seed=462729
	# Vary shadow, store headroom, priority, step length and load.
	for i in 4096:
		var dt:=rng.randf_range(.01,84.)
		var h:=dt/3600.
		var prior:=rng.randf_range(0.,Heat.CAPACITY)
		u.hot_kwh=prior
		u.heat_first=bool(i&1)
		u.sun_kw=Heat.CLEAR*rng.randi_range(0,8)/8.
		var online:=i%11!=0
		var wanted:=rng.randf_range(.0,22.)
		var light:float=u.sun_kw if online else 0.
		var base:=Heat.start(u,online,dt)
		base+=Heat.direct(u,wanted-base)
		var bridge:=Heat.discharge(u,wanted-base,dt)
		require(not online or absf(base+bridge-minf(wanted,minf(Heat.RATING,light+maxf(0.,prior-Heat.LEAK*h)/h)))<1.e-6 or base>wanted,"Heat priority cannot starve reachable load")
		var reduced:=Heat.finish(u,maxf(base-wanted,0.),dt)
		require(is_equal_approx(u.flow,base+bridge-reduced),"No hidden output")
		require(Heat.valid(u) and u.flow>=0. and u.flow<=Heat.RATING+.000001,"Respect limits")
		require(u.draw_kw*u.capture_kw==0.,"No loop")
		var after_leak:=maxf(0.,prior-Heat.LEAK*h)
		var delta:float=u.hot_kwh-after_leak
		require(absf(delta-(u.capture_kw-u.draw_kw)*h)<1.e-6,"Every stored kWh accounted")
		require(u.flow*h+delta<=light*h+1.e-7,"Never create energy")
	print("C16 checks ",checks,"   failures ",failures)
	quit(int(failures>0))
