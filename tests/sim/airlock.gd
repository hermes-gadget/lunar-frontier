extends SceneTree
## Sweep the overlap between a pressure-suited visitor and a departing player.
const Seal:=preload("res://scripts/sim/pressure.gd")
var checks:=0
var failed:=0


func ensure(value:bool, note:String) -> void:
	checks+=1
	if not value:
		if failed<8:push_error(note)
		failed+=1


static func transit(z:float,step:float,lock:Dictionary) -> float:
	var result:=z+step
	for sill:float in [Seal.OUTER,Seal.INNER]:
		var aperture:float=lock.inner if sill==Seal.INNER else lock.outer
		var from:float=z-sill
		if aperture<Seal.SAFE and from*step<0. and absf(result-sill)<.64:return z
	return result


func trial(off:bool,offset:int) -> void:
	var h:={"kind":"hearth","position":Vector3(40,0,20),"deploy":0.,"pressure":1.,"powered":not off}
	Seal.prime(h)
	var engineer:=-1.0
	var guest:=-12.5
	var tick:=1./60.
	var sample:=0
	while sample<2200:
		var suit:=Vector3(-.38, .9,engineer)
		Seal.cycle(h,suit,true,tick,false,guest)
		var lock:Dictionary=h.lock
		ensure(minf(lock.outer,lock.inner)<=0.,"Both airlock hatches opened")
		ensure(lock.outer==0. or lock.chamber<.01,"Exposed cabin")
		ensure(lock.inner==0. or lock.chamber>.99,"Empty inner chamber")
		for z:float in [guest,engineer]:
			if absf(z-Seal.INNER)<.49:ensure(lock.inner>=Seal.SAFE,"Closed on inner passenger")
			if absf(z-Seal.OUTER)<.49:ensure(lock.outer>=Seal.SAFE,"Closed on outer passenger")
		if sample>offset:engineer=transit(engineer,-2.35*tick,lock)
		if sample>-offset:guest=transit(guest,1.15*tick,lock)
		sample+=1
		if engineer< -12.5 and guest> -2.5:break
	ensure(sample<2200,"Blocked at %d. Crew %.2f, engineer %.2f, manual %s"%[offset,guest,engineer,off])


func _init() -> void:
	var priming:={"kind":"hearth","position":Vector3.ZERO,"deploy":0.,"pressure":.52,"powered":true}
	Seal.prime(priming)
	for i in 720:
		Seal.step_room(priming,1./60.)
		Seal.cycle(priming,Vector3(5.,1.,0.),true,1./60.,false,-6.6)
	ensure(priming.lock.inner==1. and priming.lock.chamber==1.,"Continue filling the opened lock")
	for n in range(-600,770,11):
		trial(false,n)
		trial(true,n)
	print("Two-way airlock. Checks ",checks,"  Errors ",failed)
	quit(int(failed>0))
