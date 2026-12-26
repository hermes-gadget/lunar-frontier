extends RefCounted
## Record the driven track, edit a copy, certify the swept freight corridor.
## No dependencies on the camera, streamed physics patch, fleet or inventory.

const Region := preload("res://scripts/world/region.gd")
const Tracks := preload("res://scripts/routes/tracks.gd")
const Clearance := preload("res://scripts/routes/clearance.gd")
const Alignment := preload("res://scripts/routes/alignment.gd")
const Profile := preload("res://scripts/routes/profile.gd")
const Crossing := preload("res://scripts/sim/crossing.gd")

var last_issue := {}
var proposal := {}
var _field: Region
var _tracks := Tracks.new()
var _drafts:={}
var _clearance := Clearance.new()


func setup(field: Region, geology) -> void:
	_field = field
	_clearance.setup(geology)


func record(position: Vector3) -> void:
	_tracks.record(_xz(position))


func break_trace() -> void:
	_tracks.break_trace()


func select_start(position: Vector3) -> void:
	_tracks.select_start(_xz(position))


func clear_start() -> void:
	_tracks.clear_start()


func armed(at: Vector3) -> bool:
	return _tracks.armed(_xz(at))


func paths() -> Array[PackedVector2Array]:
	return _tracks.paths()


# One editable line per exchange. Keep the real drive with it so
# clearing a rock, taking another trip or saving cannot redraw the line.
# No timetable or certification is stored here.
static func valid_notes(notes:Variant) -> bool:
	if not notes is Dictionary or notes.size()>32:return false
	for key in notes:
		if not key is int or key<=0 or not notes[key] is Dictionary:return false
		var plan:Dictionary=notes[key]
		if not plan.get("stop") is int or plan.stop<=0 or plan.stop==key:return false
		for part in ["handles","drive"]:
			if not plan.get(part) is PackedVector2Array:return false
			var line:PackedVector2Array=plan[part]
			if line.size()<2 or line.size()>Tracks.KEEP+Tracks.PRUNE:return false
			for point in line:
				if not point.is_finite() or maxf(absf(point.x),absf(point.y))>Region.SAFE_LIMIT:return false
		if plan.handles[0].distance_to(plan.drive[0])>Tracks.CAPTURE or plan.handles[-1].distance_to(plan.drive[-1])>Tracks.CAPTURE:
			return false
	return true


func draft_stop(home:int) -> int:
	return _drafts.get(home,{}).get("stop",0)


func save_draft(home:int,stop_id:int,handles:PackedVector3Array,drive:PackedVector2Array) -> bool:
	if not _drafts.has(home) and _drafts.size()>=32:return false
	var entry:={"stop":stop_id,"handles":_flat(handles),"drive":drive.duplicate()}
	if not valid_notes({home:entry}):return false
	_drafts[home]=entry
	return true


func draft(home:int,stop_id:int) -> Dictionary:
	if not _drafts.has(home) or draft_stop(home)!=stop_id:return {}
	var saved:Dictionary=_drafts[home]
	return {"waypoints":_ground(saved.handles),"evidence":saved.drive.duplicate()}


func erase_drafts_at(id:int) -> void:
	_drafts.erase(id)
	for home:int in _drafts.keys():
		if draft_stop(home)==id:_drafts.erase(home)


func snapshot() -> Dictionary:
	var data:=_tracks.snapshot()
	if not _drafts.is_empty():data.drafts=_drafts.duplicate(true)
	return data


func restore(data: Dictionary) -> void:
	_tracks.restore(data)
	_drafts=data.get("drafts",{}).duplicate(true) if valid_notes(data.get("drafts",{})) else {}
	last_issue = {}


func stop(position: Vector3, yaw: float) -> Vector3:
	return _field.ground(_xz(position) - Vector2(sin(yaw), cos(yaw)) * Clearance.APRON)


func suggested_approach(position: Vector3, yaw: float, toward: Vector3) -> Vector3:
	var berth := _xz(stop(position, yaw))
	var axis := Vector2(cos(yaw), -sin(yaw))
	if axis.dot(_xz(toward) - berth) < 0.0:
		axis = -axis
	return _field.ground(berth + axis * 22.0)


func trace(from: Vector3, to: Vector3, obstacles: Array = []) -> PackedVector3Array:
	last_issue = {}
	proposal = {}
	var a := _xz(from)
	var b := _xz(to)
	var trip := _tracks.between(a, b)
	if trip.size() < 2:
		_missing(a, b)
		return PackedVector3Array()
	# The rover leaves samples on either side of a bump or a steering
	# correction. A single pin spacing can turn that small excursion into a
	# truck-sized obstruction, or cut through a rock the driver avoided.
	# Try a few coarser and finer reductions of the measured trip. Certify
	# each against the same turns, geology and driving evidence. Never apply
	# this step to edited pins or a previously accepted route.
	var raw := Alignment.new().controls(trip, a, b)
	var proof := Tracks.simplify(trip, .65)
	var first := _plan(raw,obstacles,proof,false)
	proposal=first
	if not first.ok and first.code in ["turn","rock","grade","bank","apron","building"]:
		for tolerance: float in [.68,2.3,3.6,.39,1.04,4.8]:
			var reduced := Alignment.new().controls(trip,a,b,tolerance)
			if reduced==raw: continue
			var plan := _plan(reduced,obstacles,proof,false)
			if plan.ok:
				proposal=plan
				return plan.waypoints
	last_issue={}
	return _ground(raw)


func original_track(points:PackedVector3Array, prior:Dictionary) -> PackedVector2Array:
	if prior.has("evidence"):return prior.evidence
	if points.size()<2:return PackedVector2Array()
	return Tracks.simplify(_tracks.between(_xz(points[0]),_xz(points[-1])),.65)


func inspect(window:Rect2, obstacles:Array) -> Array[Clearance.Box]:
	_clearance.buildings(obstacles)
	return _clearance.inspect(window)


func marked_rock(point:Vector3) -> Clearance.Box:
	var at:=_xz(point)
	for box in _clearance.inspect(Rect2(at-Vector2.ONE*.1,Vector2.ONE*.2)):
		if box.rock and box.center.distance_to(at)<.05:
			return box
	return null


func validate(points: PackedVector3Array, obstacles: Array, prior := {}) -> Dictionary:
	return _plan(_flat(points), obstacles, prior.get("evidence", PackedVector2Array()), false)


func correct(points: PackedVector3Array, obstacles: Array, prior := {}) -> Dictionary:
	# Explicitly request a local bend around a minor building. Never authorise
	# arbitrary routes or move the two stops. The caller can preview and reject.
	return _plan(_flat(points), obstacles, prior.get("evidence", PackedVector2Array()), true)


func pack_route(route: Dictionary) -> Dictionary:
	if not route.get("ok", false):
		return {}
	return {"handles": Tracks.pack(_flat(route.waypoints)), "proof": Tracks.pack(route.evidence),
		"corrected": route.corrected}


func restore_route(data: Dictionary, obstacles: Array) -> Dictionary:
	var proof := Tracks.unpack(data.get("proof", []))
	if proof.size() < 2:
		return _fail("history", "Drive between the stops to survey this road.", Vector2.ZERO)
	return _plan(Tracks.unpack(data.get("handles", [])), obstacles, proof, data.get("corrected", false))


func pose(route: Dictionary, time_s: float, reverse := false) -> Transform3D:
	return Profile.sample(route, time_s, reverse, null).get("pose", Transform3D.IDENTITY)


func sample(route: Dictionary, time_s: float, reverse := false) -> Dictionary:
	return Profile.sample(route, time_s, reverse, _field)


func _unrated(problem:Dictionary,line:PackedVector2Array) -> Dictionary:
	# The inspector can show how the failed approach swings around a
	# building. Keep points empty so no truck can claim the failed path.
	if line.size()>1:problem.preview=Tracks.simplify(line,.12)
	return problem


func _plan(line: PackedVector2Array, obstacles: Array, proof: PackedVector2Array,
		fix_buildings: bool) -> Dictionary:
	last_issue = {}
	if line.size() < 2:
		return _fail("history", "Drive between the stops to survey this road.", Vector2.ZERO)
	var length := 0.0
	var clean := PackedVector2Array()
	for p in line:
		if not p.is_finite() or maxf(absf(p.x), absf(p.y)) > Region.SAFE_LIMIT - 5.0:
			return _fail("edge", "Stay inside the survey boundary.", p if p.is_finite() else Vector2.ZERO)
		if not clean.is_empty():
			var step := p.distance_to(clean[-1])
			if step < 0.15:
				continue
			length += step
			if length > 36000.0:
				return _fail("distance", "Split this road at a second depot.", p)
		clean.append(p)
	line = clean
	if line.size() < 2 or line[0].distance_to(line[-1]) < 9.0:
		return _fail("short", "Space the stops at least 9 m apart.", line[0])
	if proof.is_empty():
		proof = Tracks.simplify(_tracks.between(line[0], line[-1]), 0.65)
	if proof.size() < 2:
		return _missing(line[0], line[-1])
	if line[0].distance_to(proof[0]) > Tracks.CAPTURE or line[-1].distance_to(proof[-1]) > Tracks.CAPTURE:
		return _fail("history", "Move this stop closer to the driven track.",
			line[0] if line[0].distance_to(proof[0]) > Tracks.CAPTURE else line[-1])
	var issue := _outside(line, proof, "Pins")
	if not issue.is_empty():
		return issue
	_clearance.buildings(obstacles)
	var road := Alignment.new()
	if not road.build(line.duplicate(), _clearance, fix_buildings):
		return _unrated(_fail(road.issue.code,road.issue.message,road.issue.at,road.issue.id),road.path)
	var sampled := Tracks.simplify(road.path, 0.5)
	issue = _outside(sampled, proof)
	if issue.is_empty():
		issue = _outside(proof, sampled, "Drive")
	if not issue.is_empty():
		return _unrated(issue,road.path)
	var result := Profile.build(road.path, _field)
	if not result.ok:
		return _unrated(_fail(result.code,result.message,result.at),road.path)
	for part: Dictionary in obstacles:
		if not part.has("passage"):
			continue
		for i in road.path.size():
			if Crossing.blocked(result, i, part.passage):
				var stop := i == 0 or i + 1 == road.path.size()
				var note := "Keep loading stops out of the crossing." if stop else "Line up squarely with the crossing."
				return _unrated(_fail("building",note,road.path[i],part.id),road.path)
	result.merge({"code": "", "message": "", "at": result.points[0], "id": 0,
		"waypoints": _ground(line), "evidence": proof, "corrections": road.corrections,
		"corrected": fix_buildings})
	return result


func _outside(line: PackedVector2Array, proof: PackedVector2Array, origin := "Tern") -> Dictionary:
	# Advance along both lines in order. This catches a waypoint dragged
	# across a loop, and shortcuts over an unsurveyed ridge between two pins.
	var cursor := 0
	for i in range(1, line.size()):
		var n := maxi(1, ceili(line[i - 1].distance_to(line[i]) / 3.0))
		for j in range(1, n + 1):
			var p := line[i - 1].lerp(line[i], float(j) / n)
			var end_gap := minf(p.distance_to(line[0]), p.distance_to(line[-1]))
			var radius := maxf(Alignment.EDIT_RADIUS, Tracks.CAPTURE + 1.0 - 0.48 * end_gap)
			var best := INF
			var nearest := p
			for k in range(maxi(0, cursor - 2), mini(proof.size() - 1, cursor + 9)):
				var q := Geometry2D.get_closest_point_to_segment(p, proof[k], proof[k + 1])
				var distance := q.distance_squared_to(p)
				if distance < best:
					cursor = k
					best = distance
					nearest = q
			if best > radius * radius:
				var what := "Drive misses road" if origin=="Drive" else origin+" off track"
				var delta := sqrt(best)
				var note := "%s by %.1f m. Limit here %.1f m." % [what,delta,radius]
				var error := _fail("corridor",note,p)
				error.merge({"nearest":nearest,"offset":delta,"allowance":radius})
				return error
	return {}


func _missing(a: Vector2, b: Vector2) -> Dictionary:
	var radius := floori(minf(Tracks.CAPTURE, a.distance_to(b) * 0.34))
	if _tracks.saw_a and not _tracks.saw_b:
		return _fail("history", "Drive within %d m of the second stop." % radius, b)
	if _tracks.saw_b and not _tracks.saw_a:
		return _fail("history", "Drive within %d m of the first stop." % radius, a)
	return _fail("history", "Drive the Kestrel between both stops in one trip.", b)


func _fail(code: String, message: String, at: Vector2, id := 0) -> Dictionary:
	last_issue = {"ok": false, "message": message, "code": code, "at": _field.ground(at), "id": id,
		"distance": 0.0, "seconds": 0.0, "points": PackedVector3Array()}
	return last_issue


func _ground(flat: PackedVector2Array) -> PackedVector3Array:
	var points := PackedVector3Array()
	for p in flat:
		points.append(_field.ground(p))
	return points


static func _flat(points: PackedVector3Array) -> PackedVector2Array:
	var flat := PackedVector2Array()
	for p in points:
		flat.append(_xz(p))
	return flat


static func _xz(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)
