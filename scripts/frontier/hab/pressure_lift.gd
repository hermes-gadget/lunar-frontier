extends RefCounted
## Two-stop enclosed lift. Heights are metres above the shaft datum.
## The whole drive state lives in the room record, alongside hatch state.
## Pilot calls queue behind an active crew journey. An occupied threshold
## prevents the doors closing and a stopped car stays at its actual height.
const HEIGHT := 4.
const RATE := 1.4
const MOTOR_KW := .8
const SEAL_TIME := .32
const SETTLE := .15
const DWELL := 4.
const PILOT := -1
const HALL := -2


static func initialise(u: Dictionary) -> void:
	u.merge({"driver":0, "aboard":false, "hall":-1, "dwell":0., "interlock":0.,
		"settle":0., "blocked":false, "passengers":0, "sill":false})


static func target(u: Dictionary) -> float:
	return HEIGHT if u.open else 0.


static func docked(u: Dictionary, upper: bool) -> bool:
	return u.lift == (HEIGHT if upper else 0.) and u.settle <= 0. and (u.blocked or u.open == upper)


static func _unsafe(u: Dictionary) -> bool:
	# An empty call cannot collect an unsuspecting rider. Once an
	# operator boards, that one passenger may leave the landing.
	if u.lift != 0. and u.lift != HEIGHT: return false
	var limit := 1 if u.driver == PILOT or u.aboard else 0
	return u.sill or u.passengers > limit


static func drive(u: Dictionary, upper: bool) -> void:
	if u.open == upper: return
	u.open = upper
	u.interlock = SEAL_TIME
	u.blocked = _unsafe(u)


static func reserve(u: Dictionary, slot: int, upper: bool) -> bool:
	if u.driver == slot: return true
	if u.driver or u.hall >= 0 or u.dwell > 0. or u.sill or u.passengers: return false
	u.driver = slot
	u.aboard = false
	drive(u, upper)
	return true


static func release(u: Dictionary, slot: int) -> void:
	if u.driver != slot: return
	u.driver = 0
	u.aboard = false


static func step(h, id: int, dt: float, occupants: Array) -> void:
	var u: Dictionary = h.state[id]
	var p: Dictionary = h.pieces[id]
	var passengers := 0
	var doorway := false
	for point: Vector3 in occupants:
		var at: Vector3 = h.turn(point - p.pos, -p.yaw)
		if at.y < u.lift - .64 or at.y > u.lift + 2.45 or absf(at.x) > 1.95: continue
		if absf(at.z) <= 1.95: passengers += 1
		if absf(at.x) < 1.35 and absf(absf(at.z) - 2.) < .68: doorway = true
	u.sill = doorway
	u.passengers = passengers
	if not h.lift_online(id):
		# A mechanically landed car still has a walkable floor. Keep the
		# pressure collar available for egress if power fails on departure.
		if u.lift == 0. or u.lift == HEIGHT:
			u.blocked = true
			u.settle = 0.
		return
	u.blocked = false
	u.dwell = maxf(0., u.dwell - dt)
	if not u.driver and u.hall >= 0 and u.dwell == 0. and not doorway and not passengers:
		u.driver = HALL
		drive(u, u.hall == 1)
		u.hall = -1
	if u.lift != target(u):
		u.blocked = _unsafe(u)
		if u.blocked:
			u.interlock = SEAL_TIME
			return
		var usable := maxf(0., dt - u.interlock)
		u.interlock = maxf(0., u.interlock - dt)
		var travel := absf(target(u) - u.lift) / RATE
		u.lift = move_toward(u.lift, target(u), RATE * usable)
		if u.lift != target(u): return
		u.settle = SETTLE
		dt = maxf(0., usable - travel)
	u.settle = maxf(0., u.settle - dt)
	if u.settle == 0. and u.driver < 0:
		u.driver = 0
		u.dwell = DWELL


static func control(h, id: int, feet: Vector3, apply := false) -> String:
	var u: Dictionary = h.state[id]
	var p: Dictionary = h.pieces[id]
	var at: Vector3 = h.turn(feet - p.pos, -p.yaw)
	var onboard := absf(at.z) < 1.95 and absf(at.x) < 1.95 and absf(at.y - u.lift) < .5
	var upper := at.y > HEIGHT * .5
	var name := "upper" if upper else "lower"
	if not h._circuit(id).get("active", false): return "Lift stopped · restore habitat power"
	if not h.lift_online(id): return "Lift sealed · check cabin air"
	if onboard:
		if u.driver > 0: return "Crew lift · step clear to let the operator depart"
		if u.lift != target(u) and not u.blocked: return "Travelling to the " + ("upper" if u.open else "lower") + " deck"
		if absf(at.z) > 1.31 or u.blocked: return "Stand clear of lift doors"
		if not h.lift_landing(id, not upper): return "No safe landing on the other deck"
		if apply:
			u.driver = PILOT
			u.hall = -1
			drive(u, not upper)
		return "Ride to the " + ("lower" if upper else "upper") + " deck"
	if h.zone_at(feet) not in h.links[id].values(): return "Call from a pressure landing"
	if not h.lift_landing(id, upper): return "Lift landing sealed"
	if u.blocked: return "Stand clear of lift doors"
	if u.driver > 0 or not docked(u, upper) and (u.passengers or u.sill):
		if u.hall == int(upper): return "Lift called · waiting for passengers"
		if apply: u.hall = int(upper)
		return "Call lift after current trip"
	if u.driver < 0:
		if u.open == upper: return "Lift arriving · " + name + " deck"
		if apply: u.hall = int(upper)
		return "Recall lift after current trip"
	if docked(u, upper):
		if apply: u.dwell = DWELL
		return "Board lift · use the panel inside"
	if apply:
		u.driver = HALL
		u.hall = -1
		drive(u, upper)
	return "Call lift to the " + name + " deck"
