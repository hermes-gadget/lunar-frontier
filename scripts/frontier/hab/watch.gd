extends Node3D
## Two instrument panels share one 2D rendering surface. This node exists
## only near the observer. The habitat and electrical network own all state.

const TILT := -.24
const WIDTH := 768
const HEIGHT := 240
const PANEL := Vector2(1.676, .524)
const OFFSET := Vector3(0., 1.119, -2.726)
var readings := {}
var _atlas: SubViewport
var _face: Surface
var revisions := 0


static func read(hab, id: int, net = null) -> Dictionary:
	var local: Dictionary = hab.inspect(id)
	var sources: Array = hab._circuit(id).get("sources", [])
	# Count a shared bus once even when it supplies several air plants.
	var buses := {}
	var output := 0.
	var load_kw := 0.
	var stored := 0.
	var capacity := 0.
	var shed := 0
	var supplied := false
	if net != null:
		for source: int in sources:
			var terminal: Dictionary = net.machines.get(source, {})
			if terminal.get("kind") != "consumer": continue
			var bus: Dictionary = net.grid.networks.get(terminal.bus, {})
			if not bus.has("generation") or bus.members.size() < 2: continue
			supplied = supplied or terminal.powered
			if buses.has(bus.id): continue
			buses[bus.id] = true
			output += bus.generation
			load_kw += bus.request
			stored += bus.charge
			capacity += bus.capacity
			shed += bus.shed.size()
	# Quantise before comparing. The viewport needn't refresh every time
	# the simulation consumes a fraction of an air unit or watt-hour.
	return {
		"powered": local.powered, "safe": local.safe, "sealed": local.leak == null,
		"temperature": roundi(local.temperature), "pressure": roundi(100. * local.pressure),
		"oxygen": snappedf(100. * local.oxygen, .1), "reserve": floori(local.reserve),
		"capacity": roundi(local.capacity), "load": snappedf(local.kw, .01),
		"cell": snappedf(local.charge, .01), "plants": sources.size(), "shed": shed,
		"cell_limit": sources.size() * hab.CHARGE_MAX / 3600., "network_known": net != null,
		"grid": buses.size(), "supplied": supplied, "generation": snappedf(output, .1),
		"demand": snappedf(load_kw, .1), "stored": snappedf(stored, .1),
		"storage": snappedf(capacity, .1)
	}


func install() -> void:
	name = "WatchDisplays"
	_atlas = SubViewport.new()
	_atlas.name = "Instruments"
	_atlas.size = Vector2i(WIDTH * 2, HEIGHT)
	_atlas.disable_3d = true
	_atlas.gui_disable_input = true
	_atlas.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_atlas)
	_face = Surface.new()
	_face.size = _atlas.size
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_atlas.add_child(_face)
	for i in 2:
		var screen := MeshInstance3D.new()
		screen.name = "Air" if i == 0 else "Power"
		var glass := QuadMesh.new()
		glass.size = PANEL
		screen.mesh = glass
		screen.rotation.x = TILT
		screen.position = OFFSET + Vector3.RIGHT * (-1.15 if i == 0 else 1.15) + screen.basis.z * .044
		screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		screen.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		var pixels := StandardMaterial3D.new()
		pixels.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pixels.albedo_texture = _atlas.get_texture()
		pixels.uv1_scale = Vector3(.5, 1., 1.)
		pixels.uv1_offset.x = .5 * i
		pixels.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		screen.material_override = pixels
		add_child(screen)


func refresh(hab, id: int, network = null) -> void:
	var next := read(hab, id, network)
	if next == readings: return
	readings = next
	revisions += 1
	_face.panel = next
	_face.queue_redraw()
	_atlas.render_target_update_mode = SubViewport.UPDATE_ONCE


class Surface:
	extends Control
	const TEXT := preload("res://assets/identity/meridian.ttf")
	const NUMBER := preload("res://assets/identity/transit.ttf")
	const INK := Color("09171e")
	const LINE := Color("294450")
	const SOFT := Color("a3bfcb")
	const CLEAR := Color("edf7f4")
	const MINT := Color("59f2cf")
	const AMBER := Color("ffb559")
	const DARK := Color("100e0a")
	const WARN := Color("f08a4f")
	var panel := {}
	var left := 0.


	func bar(x: float, y: float, w: float, h: float, shade: Color) -> void:
		draw_rect(Rect2(x + left, y, w, h), shade)


	func write(text: String, x: float, y: float, height: int, shade: Color, limit := 700, numeric := false) -> void:
		var font := NUMBER if numeric else TEXT
		var fit := mini(height, floori(limit * height / maxf(1., font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x)))
		draw_string(font, Vector2(x + left, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fit, shade)


	func head(title: String, condition: String, accent: Color) -> void:
		var powered: bool = panel.powered
		var dim := Color("605246")
		bar(0, 0, WIDTH, HEIGHT, INK if powered else DARK)
		bar(0, 0, 8, HEIGHT, accent if powered else dim)
		write(title, 28, 42, 31, SOFT if powered else dim, 406)
		bar(453, 12, 291, 42, accent if powered else Color("382015"))
		write(condition, 471, 43, 30, INK if powered else WARN, 263)
		bar(26, 66, 717, 2, LINE if powered else dim)


	func cell(x: int, w: int, title: String, value: String, shade := CLEAR) -> void:
		write(title, x, 105, 27, SOFT, w)
		write(value, x, 171, 66, shade, w, true)


	func strip(label: String, level: float, accent: Color) -> void:
		bar(26, 184, 717, 2, LINE)
		write(label, 26, 225, 26, SOFT, 399)
		for i in 20:
			bar(436 + 15.5 * i, 203, 12, 19, accent if level * 20. > i else LINE)


	func air() -> void:
		left = 0
		var hue := MINT if panel.safe else AMBER
		var condition := "BREATHABLE" if panel.safe else "EVA ONLY"
		if not panel.sealed: condition = "HULL LEAK"
		head("01    CABIN AIR", condition, hue if panel.powered else WARN)
		if not panel.powered:
			write("%d%%   PRESSURE" % panel.pressure, 29, 151, 55, WARN, 680)
			write("AIR LOOP OFFLINE", 30, 209, 28, WARN)
			return
		cell(27, 260, "PRESSURE", "%d%%" % panel.pressure, hue)
		cell(314, 219, "OXYGEN", "%.1f%%" % panel.oxygen if panel.pressure > 0 else "--")
		cell(573, 166, "TEMP C", "%d" % panel.temperature)
		strip("AIR BANK    %d / %d" % [panel.reserve, panel.capacity], float(panel.reserve) / maxf(1., panel.capacity), hue)


	func power() -> void:
		left = WIDTH
		if not panel.powered:
			head("02    POWER", "OFFLINE", WARN)
			write("RESTORE POWER" if panel.plants else "NO AIR SOURCE", 29, 151, 55, WARN, 697)
			write("CONNECT GRID OR CELL" if panel.plants else "CONNECT HEARTH OR AIR PLANT", 30, 209, 28, WARN)
			return
		if panel.grid:
			var tag := "GRID LIVE" if panel.supplied else "ON CELL"
			if panel.supplied and panel.shed > 0: tag = "%d SHED" % panel.shed
			head("02    GRID   kW", tag, MINT if panel.supplied and not panel.shed else AMBER)
			cell(28, 244, "OUTPUT", "%.1f" % panel.generation, MINT)
			cell(290, 218, "DEMAND", "%.1f" % panel.demand, AMBER if panel.generation < panel.demand else CLEAR)
			cell(535, 200, "HAB LOAD", "%.2f" % panel.load)
			if panel.storage > 0.:
				strip("BANK   %.1f / %.1f kWh" % [panel.stored, panel.storage], panel.stored / panel.storage, MINT)
				return
		else:
			head("02    LOCAL POWER", "ON CELL" if panel.network_known else "HAB ONLINE", AMBER)
			cell(28, 270, "LOAD   kW", "%.2f" % panel.load)
			cell(316, 410, "BATTERY   kWh", "%.2f" % panel.cell, AMBER)
		strip("HAB CELL   %.2f kWh" % panel.cell, panel.cell / maxf(1., panel.cell_limit), AMBER)


	func _draw() -> void:
		if panel.is_empty(): return
		air()
		power()
