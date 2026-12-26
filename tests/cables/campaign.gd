extends "res://tests/visual/panels.gd"
## Resume only a disposable campaign copy. Inspect the highest-degree
## contacts and the most constrained approach using the real game camera.
const Lead := preload("res://scripts/structures/lead.gd")
var _phase := -1.
var _fork: Lead.Fitting
var _bank: Lead.Fitting
var _nearest: Lead.Fitting
var _gap := INF
var _coverage := {}
var _overlaps := {}


func _rank(end: Lead.Fitting, kind: String, distance: float) -> void:
	if end.high and (not _fork or end.fan.y > _fork.fan.y):
		_fork = end
	if kind == "battery" and (not _bank or end.fan.y > _bank.fan.y):
		_bank = end
	if kind == "pylon" and not end.high and distance < _gap:
		_gap = distance
		_nearest = end


func _tube(id: int, lead: Lead) -> int:
	# Decode the actual generated vertex stream. Every ring has a seam
	# duplicate. Reconstruct the centre by subtracting a radial normal.
	var data := lead.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var uv2: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
	var line := PackedVector3Array()
	for j in range(0, vertices.size(), lead.count+1):
		if uv2[j].y < .625: break
		line.append(vertices[j] - normals[j]*lead.jacket_radius + lead.position)
	if line.size() != lead._seated.size():
		fail("Degenerate segment on cable " + str(id))
	if line[0].distance_to(lead.socket_a.mouth.origin)>.001 or line[-1].distance_to(lead.socket_b.mouth.origin)>.001:
		fail("Unseated end on cable " + str(id))
	var margin := Vector3.ONE * .134
	for i in line.size()-1:
		var a := line[i]
		var b := line[i+1]
		var lo := (a.min(b)-margin).floor()
		var hi := (a.max(b)+margin).floor()
		for j in range(int(lo.x),int(hi.x)+1):
			for k in range(int(lo.z),int(hi.z)+1):
				var cell := Vector2i(j,k)
				if not _coverage.has(cell):_coverage[cell]=[]
				var nearby: Array = _coverage[cell]
				for other: Array in nearby:
					if other[0] == id: continue
					var pair := Geometry3D.get_closest_points_between_segments(a,b,other[1],other[2])
					if pair[0].distance_to(pair[1])+.0006 < lead.jacket_radius+other[3]:
						_overlaps[Vector2i(id,other[0])] = pair[0]
				nearby.append([id,a,b,lead.jacket_radius])
	return vertices.size()


func _inspect() -> void:
	game.set_physics_process(false)
	game.visor.hide()
	game.hands.hide()
	game.lower.hide()
	game.lamp.hide()
	var yard = game.yard
	var rigs: Dictionary = game.camp.rigs
	var total := 0
	var positions := {}
	for w: Dictionary in yard.leads.values():
		if w.mode=="internal": continue
		var a: Dictionary = yard.units[w.a]
		var b: Dictionary = yard.units[w.b]
		var unit: Lead = game.camp.wires[w.id]
		var af := Lead.terminal(rigs[a.id],a.kind,b.position,w.mode=="trunk")
		var bf := Lead.terminal(rigs[b.id],b.kind,a.position,w.mode=="trunk")
		if af.origin!=unit.contact_a or bf.origin!=unit.contact_b: fail("Moved terminal " + str(w.id))
		for p: Vector3 in [af.origin,bf.origin]:
			positions[p] = positions.get(p,0)+1
		var distance := af.origin.distance_to(bf.origin)
		_rank(unit.socket_a,a.kind,distance)
		_rank(unit.socket_b,b.kind,distance)
		total += _tube(w.id,unit)
	var shared := 0
	for count: int in positions.values():
		if count>1: shared += 1
	for pair: Vector2i in _overlaps:
		fail("Jacket overlap between %d and %d near %v" % [pair.x,pair.y,_overlaps[pair]])
	print("Scanned ",game.camp.wires.size()," leads, ",shared," shared contacts, ",total,
		" tube and ferrule vertices, ",_overlaps.size()," jacket overlaps.")
	_coverage.clear()


func _shot(key: String, end: Lead.Fitting, offset: Vector3, target: Vector3, fov: float, phase: float) -> void:
	if not end or (not selection.is_empty() and not key in selection):
		index += 1
		return
	var frame := end.port
	if end.high: frame.basis *= Basis.looking_at(Vector3.LEFT,Vector3.UP).transposed()
	var camera: Camera3D = game.camera
	var eye := frame * offset
	camera.position = eye
	camera.look_at(frame * target)
	camera.fov = fov
	camera.reset_physics_interpolation()
	camera.force_update_transform()
	RenderingServer.camera_set_transform(camera.get_camera_rid(),camera.global_transform)
	game.valley.update_view(eye,eye)
	game.camp.update(0.,eye,game.actor.position)
	var lighting = game.valley.lighting
	lighting.set_phase(_phase if _phase>=0. else phase)
	lighting.rim.observe(game)
	if lighting.contacts.enabled: lighting.contacts.update_camera(camera,lighting.direction,.53)
	await tick(2)
	capture(key)


func _study() -> void:
	var fork := _fork
	var bank := _bank
	var narrow := _nearest
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--phase="): _phase = float(arg.trim_prefix("--phase="))
	await _shot("saddle",fork,Vector3(-2.23,1.26,-2.14),Vector3(-.62,-.24,0.),43.,.417)
	await _shot("tower",fork,Vector3(-8.3,-4.22,4.4),Vector3(1.4,-2.8,0.),53.,.615)
	await _shot("bearing",bank,Vector3(1.5,.61,-1.46),Vector3(0.,-.23,-.48),46.,.19)
	await _shot("bundle",bank,Vector3(-2.54,.67,-3.16),Vector3(.35,-.33,-.75),56.,.163)
	await _shot("short",narrow,Vector3(1.2,1.6,-.92),Vector3(-.44,-.4,-.62),62.,.38)
	await _shot("station",bank,Vector3(8.8,7.12,-8.83),Vector3(-3.,0.,-2.),51.,.17)
	await _shot("route",fork,Vector3(-20.,8.,4.),Vector3(-6.,-4.7,-1.),46.,.247)
	await _shot("tee",fork,Vector3(-2.21,-.29,1.5),Vector3(-.59,-.07,0.),35.,.586)
	await _shot("service",bank,Vector3(.84,.41,-1.22),Vector3(0.,-.14,-.26),43.,.31)


func _run() -> void:
	if "lf-replay-" not in OS.get_user_data_dir():
		fail("Use a copied checkpoint in a disposable lf-replay- profile")
		quit(1)
		return
	await boot()
	if root_app.menu.latest.is_empty():
		fail("No saved yard")
	else:
		tap(KEY_ENTER)
		await wait_game()
		if not game:fail("Failed to restore the yard")
	if game:
		await tick(50)
		await _inspect()
		if captures: await _study()
	print("Harness study. Errors ",failed)
	await root_app.shutdown(int(failed>0))
