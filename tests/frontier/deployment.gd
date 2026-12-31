extends "res://tests/frontier/spaceway.gd"
## The archive must be safe to open and dismiss between live flights. The
## real staging, lift and receipt are handled by the same route as a rider.
const TIMES:={"release-01":.65,"release-02":2.67,"release-03":4.79,
	"release-04":6.96,"release-05":8.46,"release-06":9.07,"release-07":9.89,"release-08":11.78}

func capture(label:String):
	if label.begins_with("release-"):await super.capture(label)

func rollout()->void:
	var replay=carrier.broadcast
	var elapsed:float=w.elapsed
	var history:=carrier.snapshot().duplicate(true) as Dictionary
	var old=w.get_viewport().get_camera_3d()
	w.book.open("orbit",{"id":uid})
	if not choose("downlink"):return
	if not verify(not w.book.visible and is_instance_valid(replay.film),"Open recording"):return
	var last:=-1.
	for key in TIMES:
		replay.step(w,maxf(.001,TIMES[key]-replay.clock))
		var shot=replay.film
		if not verify(shot and shot.eye.current and not shot.shot.is_empty(),"Inspection camera   "+key):return
		verify(shot.pressure+.0001>=last and shot.pressure<=1.,"Pressure rises steadily   "+key)
		verify(shot.core.transform.is_finite() and shot.craft.transform.is_finite(),"Stable separation   "+key)
		last=shot.pressure
		if not "--single-core" in OS.get_cmdline_user_args() or key=="release-08":await capture(key)
	verify(last>.99,"Sealed")
	replay.step(w,.28)
	verify(not replay.film and w.get_viewport().get_camera_3d()==old,"Same field view restored")
	verify(w.elapsed==elapsed and carrier.snapshot()==history,"Watching the recording cannot repeat a delivery")
	w.book.open("orbit",{"id":uid})
	if not choose("downlink"):return
	if not verify(replay.film!=null,"Replay again"):return
	await tap(KEY_E)
	verify(not replay.film and old.current,"One key returns to the field")
	verify(line.stocks(uid).oxygen_liquid==76,"Still charged once")
	account("after replay")

func exercise()->void:
	await cold()
	configure_quality()
	seed(48211)
	if await fresh(1):
		attach_world()
		if await build_site() and await deploy_core():await rollout()
	finish()
