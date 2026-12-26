class_name LandingSequence
extends RefCounted
## Cargo and hatch phases are functions of elapsed time so an interrupted
## operation resumes without repeating an award or losing a load.
const Lander := preload("res://scripts/structures/lander.gd")
const Mix := preload("res://scripts/audio/mix.gd")

const HATCH_TIME := 3.25
const LANDS := [5.5,18.]
const STORED := [7.1,19.85]
const STARTER_COSTS := [10,8]
const UNLOADING_ZONE := Rect2(4.12,-1.83,5.59,3.85)
const TOE := Vector3(0,.18,-13.38)
const WINCH := Vector3(3.56,6.14,.105)
const HOIST_LOOKOUT := Vector3(11.6,.42,-10.)

signal announce(title: String, note: String)
signal kit_received(quantity: int)
signal first_steps

var vessel: Lander
var mix: Mix
var hatch := -1.
var hoist := -1.
var opened := 0
var visited := false
var blocked := false
var at_winch := false
var sandbox := false


func make(unit: Lander, audio: Mix, creative: bool) -> void:
	vessel = unit
	mix = audio
	sandbox = creative
	if sandbox:
		hatch = HATCH_TIME
		hoist = vessel.TRANSFER_SECONDS
		opened = 3
	sync()


func record() -> Dictionary:
	return {"hatch":hatch,"hoist":hoist,"opened":opened,"visited":visited}


func restore(data: Dictionary) -> void:
	hatch = data.hatch
	hoist = data.hoist
	opened = data.opened
	visited = data.visited
	sync()


func sync() -> void:
	vessel.set_hatch(smoothstep(.83,2.81,hatch))
	vessel.pose_crane(hoist,opened)


func on_deck(feet: Vector3) -> bool:
	return absf(feet.x)<1.35 and feet.z>-5.35 and feet.z<3.16 and feet.y>2.12 and feet.y<4.94


func deployed() -> bool:
	return opened==3


func unloading() -> bool:
	return hoist>=0 and hoist<vessel.TRANSFER_SECONDS


func nearby_box(feet: Vector3) -> int:
	var best := 3.2
	var selected := -1
	for i in 2:
		if hoist < STORED[i] or (opened & (1<<i))!=0: continue
		var d := feet.distance_to(vessel.crates[i].global_position)
		if d < best:
			best = d
			selected = i
	return selected


func offer(feet: Vector3) -> String:
	if hatch<0 and on_deck(feet):
		return "Cycle departure hatch"
	if visited and hoist<0 and at_winch:
		return "Lower field supplies"
	var close := nearby_box(feet)
	if close>=0:
		return "Unpack crate %s  ·  +%d build frames" % [("A" if close==0 else "B"),STARTER_COSTS[close]]
	return ""


func operate(feet: Vector3) -> bool:
	if hatch < 0 and on_deck(feet):
		hatch = 0.
		mix.one("pressure_release")
		return true
	if visited and hoist<0 and at_winch:
		hoist = 0.
		mix.one("submit","Interface")
		mix.one("crane","Machinery",2.)
		return true
	var i := nearby_box(feet)
	if i<0: return false
	opened |= (1<<i)
	vessel.pose_crane(hoist,opened)
	mix.one("latch")
	kit_received.emit(STARTER_COSTS[i])
	if deployed():
		announce.emit("Manifest complete","Both crates accounted for. Deploy Hearth on level ground.")
	else:
		announce.emit("Crate %s open" % ("A" if i==0 else "B"),"Collect the second crate to activate the field pack.")
	return true


func advance(dt: float, feet: Vector3) -> void:
	at_winch = feet.distance_to(HOIST_LOOKOUT)<5.6 or (feet.x>8.9 and feet.z<0 and feet.z> -12. and feet.x<14.9)
	if hatch>=0. and hatch<HATCH_TIME:
		var prev := hatch
		hatch = minf(hatch+dt,HATCH_TIME)
		vessel.set_hatch(smoothstep(.83,2.81,hatch))
		if prev<.69 and hatch>=.69: mix.one("regulator","Suit",-3.)
		if prev<2.85 and hatch>=2.85: mix.one("latch","Machinery",-5.,.87)
	if not visited and hatch>=2.5 and feet.y<.135:
		visited = true
		first_steps.emit()
	if not unloading(): return
	var in_zone := UNLOADING_ZONE.has_point(Vector2(feet.x,feet.z))
	var unsafe := (hoist<5.5 or (hoist>12.5 and hoist<18.))
	# Separate the landing pads. An engineer unpacking A can stay on its
	# west side while the second pallet descends to the east.
	blocked = in_zone and unsafe and (hoist<5.5 or feet.x>6.36)
	if blocked: return
	var last := hoist
	hoist = minf(hoist+dt,vessel.TRANSFER_SECONDS)
	vessel.pose_crane(hoist,opened)
	if last<12.5 and hoist>=12.5: mix.one("crane","Machinery",-4.,.97)
	for t: float in LANDS:
		if last<t and hoist>=t:
			mix.one("lock","Machinery",-5.,.74)
			mix.one("scan","Interface",-5.,.8)


func guidance() -> Dictionary:
	if hatch<0.:
		return {"title":"Leave Shearwater","note":"Vent the cabin and release the forward seal.","at":vessel.DOOR}
	if hatch<2.82:
		return {"title":"Equalising pressure","note":"Suit sealed. Stand clear of the hatch.","at":vessel.DOOR}
	if not visited:
		return {"title":"Step onto the Moon","note":"Descend the forward ramp to Landing Bench.","at":TOE}
	if hoist<0.:
		if at_winch:
			return {"title":"Unload Shearwater","note":"Face the crane and start the winch from your suit.","at":WINCH}
		return {"title":"Find the crane","note":"Turn right. Reach the clear ground beside the landing leg.","at":HOIST_LOOKOUT}
	if blocked:
		return {"title":"Clear the winch","note":"Step out from under the pallet. The crane will resume.","at":Vector3(7,0,-4)}
	for i in 2:
		if (opened & (1<<i))!=0: continue
		var crate := vessel.crates[i].global_position+Vector3.UP
		if hoist<STORED[i]:
			return {"title":"Lowering crate %s" % ("A" if i==0 else "B"),
				"note":"Keep clear of the load  ·  %d s" % ceili(STORED[i]-hoist),"at":crate}
		return {"title":"Collect both supply crates","note":"%d / 2 collected     ·     Unpack the striped crate." % int(opened!=0),"at":crate}
	return {}
