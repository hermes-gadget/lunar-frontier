extends RefCounted
## One placement in the deck graph can include calling an empty lift,
## boarding, riding and walking out. Stage and endpoints are kept in the
## existing serialised route. Only the hydraulic drive can change height.
const Lift := preload("res://scripts/frontier/hab/pressure_lift.gd")
enum { CALL, BOARD, RIDE, EXIT }


static func current(p: Dictionary) -> Dictionary:
	return p.route[0] if not p.route.is_empty() and p.route[0].has("shaft") else {}


static func reconcile(h, people: Array) -> void:
	for id: int in h.state:
		if h.pieces[id].kind != "shaft": continue
		var u: Dictionary = h.state[id]
		if u.driver <= 0: continue
		if u.driver > people.size() or current(people[u.driver - 1]).get("shaft", 0) != id:
			Lift.release(u, u.driver)


static func _walk(crew, p: Dictionary, goal: Vector3, dt: float) -> bool:
	if absf(p.pos.y - goal.y) > .016: return false
	var delta: Vector3 = goal - p.pos
	var next: Vector3 = p.pos.move_toward(goal, crew.PACE * dt)
	if not crew._spacing(p, next): return false
	if delta.length() > .01: p.yaw = atan2(-delta.x, -delta.z)
	p.pos = next
	var room: int = crew.w.hab.zone_at(next)
	if room: p.room = room
	return true


static func _replan(crew, ride: Dictionary) -> bool:
	var options: Array = crew._lanes.landings(ride.shaft)
	if options.is_empty(): return false
	var landing: Dictionary = options[0]
	for candidate in options:
		if candidate.room == ride.room:
			landing = candidate
			break
		if candidate.room == ride.origin: landing = candidate
	if landing.room != ride.room or landing.gate != ride.get("gate", -1):
		# If the target disappears under a departing boot, first back
		# away from the edge. The safety beam will not allow a new trip
		# until everybody is clear of the moving doors.
		ride.recentre = true
		ride.stage = RIDE
	ride.merge(landing, true)
	ride.replan = true
	return true


static func recover(crew, p: Dictionary) -> void:
	# Older saves can contain an ordinary walking route on the bottom
	# deck. Leave through a connected collar without resetting position.
	var ride := {"shaft":p.room, "room":0, "origin":0}
	if _replan(crew, ride): p.route = [ride]


static func step(crew, rider: int, p: Dictionary, dt: float) -> bool:
	var h = crew.w.hab
	var leg: Dictionary = p.route[0]
	var shaft: int = leg.shaft
	if not h.pieces.has(shaft) or h.pieces[shaft].kind != "shaft":
		crew._cancel(p)
		return false
	var u: Dictionary = h.state[shaft]
	var car: Vector3 = h.pieces[shaft].pos + Vector3.UP * u.lift
	# Reapply the authoritative carriage height on every simulation step,
	# including brownouts and a pressure stop on the way to a new floor.
	if leg.stage >= RIDE and p.room == shaft and u.driver == rider:
		p.pos.y = car.y
	if not h.lift_online(shaft): return false
	if leg.stage <= BOARD:
		if h.links.get(leg.origin, {}).get(leg.slot) != shaft:
			if p.room == shaft:
				recover(crew, p)
			else:
				Lift.release(u, rider)
				crew._cancel(p)
			return false
		if not h.passage(leg.origin, leg.slot): return false
		var upper: bool = h.pieces[leg.origin].pos.y > h.pieces[shaft].pos.y + 2.
		if leg.stage == CALL:
			if not Lift.reserve(u, rider, upper): return false
			leg.stage = BOARD
		if u.driver != rider or not h.accessible(leg.origin, leg.slot): return false
		var source: Dictionary = h.pieces[leg.origin]
		var axis: Vector3 = h.turn(h.DIRS[leg.slot], source.yaw)
		var goal: Vector3 = car + axis.cross(Vector3.UP) * crew._lanes.LANE
		var moving := _walk(crew, p, goal, dt)
		if p.pos == goal:
			p.room = shaft
			leg.stage = RIDE
			u.aboard = true
		return moving
	if u.driver != rider:
		if u.driver or p.room != shaft or absf(p.pos.y - car.y) > .1: return false
		u.driver = rider
		u.aboard = true
	if p.room == shaft and (leg.get("verify",false) or not h.passage(shaft, leg.gate) or h.links[shaft].get(leg.gate) != leg.room):
		if not _replan(crew, leg): return false
		leg.erase("verify")
	if leg.stage == RIDE:
		if leg.get("recentre",false):
			var across: Vector3 = h.turn(Vector3.RIGHT, h.pieces[shaft].yaw)
			var wait: Vector3 = car + across * clampf(across.dot(p.pos-car), -.5, .5)
			if p.pos.distance_to(wait) > .005: return _walk(crew, p, wait, dt)
			leg.erase("recentre")
		# Face the intended door while the car travels. Recheck both the
		# connection and the air before the operator crosses either sill.
		var exit: Vector3 = h.turn(h.DIRS[leg.gate % 4], h.pieces[shaft].yaw)
		p.yaw = atan2(-exit.x, -exit.z)
		if not h.passage(shaft, leg.gate): return false
		Lift.drive(u, leg.gate >= 4)
		if not h.accessible(shaft, leg.gate): return false
		leg.stage = EXIT
	if not h.accessible(shaft, leg.gate): return false
	var moving := _walk(crew, p, leg.pos, dt)
	if p.pos == leg.pos:
		p.room = leg.room
		Lift.release(u, rider)
		p.route.pop_front()
		if leg.get("replan", false): crew._cancel(p)
	return moving
