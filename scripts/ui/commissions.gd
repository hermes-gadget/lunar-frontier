extends "res://scripts/ui/instrument.gd"
## Optional work on the occupied station. All clocks follow the existing
## shift controls and each improvement has an independent switch.
const Board := preload("res://scripts/sim/commissions.gd")
const ROLES := ["Inez   /   Systems", "Sam   /   Biosystems", "Noor   /   Flight dynamics"]
const TINTS := [Color("ff9755"), Color("69dfc5"), Color("c5a5ff")]
const BRIEF := [
	"Send a breaker or tool kit at least 600 m by Tern. Bring three mineral pallets back from equipped stops.",
	"Keep the grow lights on for 60 s with crew supplies, a linked store and 1.50 kWh of heat in reserve.",
	"Run two Meridian receivers at least 1 km apart. Use both feeds for 20 s to serve loads or charge stores."
]
const BENEFIT := [
	"Speed up the empty part of each lift. Loaded pallets still move at the original rate.",
	"Use 0.60 kW less whenever the nursery lights are on. Crops grow at the same rate.",
	"Pass unused satellite time from a full receiver to the others. Each head still takes at most 16 kW."
]
var board: Board
var lead := ""
var live := {}
var routes := []


func open(which := 0) -> void:
	if not orders.postflight or yard.sandbox:
		return
	board = game.yard.commissions
	heading = "Engineering commissions"
	tabs = [Board.TITLES.inez, Board.TITLES.sam, Board.TITLES.noor]
	begin(clampi(which, 0, tabs.size() - 1))


func back() -> void:
	if game.shift.remaining > 0.0:
		game.shift.stop("Returned to normal speed.")
		return
	game.show_panel(game.desk)
	game.desk.show()
	game.desk.refill()
	effect("back")


func jump(index: int) -> void:
	if game.shift.remaining > 0.0:
		game.shift.stop("Returned to normal speed.")
	super.jump(index)


func _mode() -> String:
	if board.done(lead):
		return "Installed" if board.enabled(lead) else "Upgrade ready"
	if board.active(lead):
		return "In progress"
	return "Paused" if board.progress(lead) > 0.0 else "Available"


func populate() -> void:
	lead = Board.LEADS[tab]
	kicker = "AFTER DEPARTURE     /     %d OF 3 COMPLETE" % board.count()
	routes = board.freight(yard) if tab == 0 else []
	if tab == 1:
		live = Board.garden(yard, game.provisions)
	elif tab == 2:
		live = Board.optics(yard)
	var mode := _mode()
	if game.shift.remaining > 0.0:
		entry("stop", "Stop clock", "%d s left" % ceili(game.shift.remaining/game.shift.SPEED), COPPER,
			"Return to ordinary speed. The clock also stops for a commission or a crew alert.")
		return
	if board.done(lead):
		entry("bonus:" + lead, ("Disable " if board.enabled(lead) else "Fit ") + Board.REWARDS[lead].to_lower(),
			mode, OKAY, "Change this setting at any time. Finishing a commission is permanent.")
	elif board.active(lead):
		entry("pause:" + lead, "Pause commission", mode, TINTS[tab],
			"Keep all the work already verified. Other commissions can run at the same time.")
	else:
		entry("start:" + lead, "Resume commission" if mode == "Paused" else "Start commission", mode, TINTS[tab],
			"Use your existing equipment. No supplies leave the colony and there is no deadline.")
	match tab:
		0: _freight()
		1: _garden()
		2: _optics()


func _freight() -> void:
	entry("outbound", "Outward load", "Breaker or tool kit", TEXT,
		"Deliver one piece of hardware by Tern. The outpost keeps it even if you change vehicles.")
	entry("minerals", "Return load", board.label(lead), TEXT,
		"Quarry feed, ice, basalt, silica and ilmenite count on arrival. Several trips can share the work.")
	if routes.is_empty():
		entry("map", "Find a long route", "Region map", WARN,
			"Survey a road of 600 m or more from a road exchange to another exchange or a depot.")
	else:
		for line_data: Dictionary in routes:
			var equipped: bool = line_data.serviced
			var label := "Tern %02d    /    %s" % [line_data.id, distance_text(line_data.distance)]
			entry("route:%d" % line_data.id, label, "Equipped" if equipped else "Needs delivery",
				OKAY if equipped else TEXT, "Review this route. Set a minimum of one for the first delivery. Both terminals need power.")


func _garden() -> void:
	entry("crew", "Lab and grow lights", "On watch" if live.live else "Check life support",
		OKAY if live.live else WARN, "Keep the three specialists supplied in a working crew wing. A full pantry can still qualify.")
	entry("crew", "Automatic restocking", "Store %02d" % live.store if live.store else "Link a store",
		OKAY if live.store else WARN, "Link a powered store within 12 m of a crew room. Finish any workshop order there.")
	var packed: bool = live.water >= 2 and live.oxygen >= 2
	entry("crew", "Water and oxygen", "%d water   /   %d oxygen" % [live.water, live.oxygen],
		OKAY if packed else WARN, "Hold at least two of each across the pantry and its linked stores. The crew keep their supplies.")
	entry("crew", "Nutrient or growing tray", "Ready" if live.nutrient else "Needed",
		OKAY if live.nutrient else WARN, "Store one nutrient kit or grow a tray of plants in the lab.")
	entry("bank:%d" % live.bank, "Thermal reserve", "%.2f / 1.50 kWh" % live.kwh,
		OKAY if live.kwh >= Board.RESERVE else WARN, "Charge a P07 thermal store on the lab circuit. A battery alone cannot hold heat.")
	if board.active(lead) and live.ready:
		entry("advance", "Run the trial", "24×", COPPER, "Advance up to 60 s. Any time on reserve counts toward the trial.")


func _optics() -> void:
	entry("map", "Receiver separation", distance_text(live.spacing) if live.count >= 2 else "Fit two O11s",
		OKAY if live.spacing >= Board.SEPARATION else WARN, "Choose two sites at least 1 km apart on the map. Give each receiver a clear sky.")
	entry("feeds", "Feeds serving the grid", "%d of %d" % [live.working, live.count],
		OKAY if live.working >= 2 else TEXT, "Connect a load or storage with room to charge. Unused power cannot prove a working link.")
	var listed := {}
	for serial: int in [live.a, live.b, live.blocked]:
		if serial == 0 or listed.has(serial) or not yard.units.has(serial):
			continue
		listed[serial] = true
		var receiver: Dictionary = yard.units[serial]
		var state := Grid.Meridian.status_label(receiver)
		var output: float = receiver.get("optical_kw", 0.0)
		if output > 0.05:
			state = "%.1f kW" % output
		elif receiver.get("blind", "") != "":
			state = receiver.blind
		entry("receiver:%d" % serial, "Meridian %02d" % serial, state,
			OKAY if output > 0.05 else TEXT, "Inspect the tracking head in range or mark this receiver on the visor.")
	if board.enabled(lead):
		entry("gain", "Recovered output", "+%.2f kW" % live.extra, OKAY,
			"A priority receiver can return unused time once its share reaches 16 kW.")
	if board.active(lead) and live.count >= 2:
		if live.ready:
			entry("advance", "Run the trial", "24×", COPPER, "Advance up to 20 s. Broken contact pauses the proof.")
		elif live.a and live.spacing >= Board.SEPARATION and not live.working:
			entry("pass:%d" % live.a, "Wait for contact", "24×", COPPER, "Run the shift clock until this head acquires the satellite.")


func _station(id: int) -> void:
	if not yard.units.has(id):
		game.desk.open(game.desk.SUPPLY)
		return
	if game.can_reach(id):
		game.inspect(id)
		return
	var u: Dictionary = yard.units[id]
	game.chart.set_marker(game.fabricator.tag(id), u.position, id)
	game.close_panel()


func activate(key: String) -> void:
	if not orders.postflight or yard.sandbox:
		return
	var serial := key.get_slice(":", 1).to_int()
	match key.get_slice(":", 0):
		"start", "pause", "bonus":
			board.toggle(lead)
			if board.done(lead):
				yard.grid.invalidate_forecast()
				if lead == "sam":
					game.provisions.set_lights(game.provisions.lamps)
				elif lead == "noor":
					yard._balance(0.0)
			effect("submit")
			tip(Board.TITLES[lead] + "    /    " + _mode())
		"stop": game.shift.stop("Returned to normal speed.")
		"advance": game.shift.start(Board.NIGHT if tab == 1 else Board.CONCURRENT)
		"pass": game.shift.wait_for_pass(serial)
		"crew":
			if game.provisions.lab and game.can_reach(game.provisions.lab):
				game.household.open(game.provisions.lab, game.household.STORES)
			else:
				_station(game.provisions.lab)
		"bank", "receiver": _station(serial)
		"route":
			if yard.fleet.lines.has(serial):
				var task: Dictionary = yard.fleet.lines[serial]
				if game.can_reach(task.a) or game.can_reach(task.b):
					game.dispatch.open(task.a)
				else:
					game.atlas.road_overview(serial, task.a)
		"map": game.open_screen("map")
		"outbound": game.open_recipe(0, "toolkit")
		_:
			if selected < rows.size():
				tip(rows[selected].note, 5.0)


func describe(r: Rect2) -> void:
	var p := r.position
	var w := r.size.x
	var hue: Color = TINTS[tab]
	header(p, w, ROLES[tab], Board.TITLES[lead], hue)
	var h := minf(180.0, r.size.y - 460.0)
	var figure := Rect2(p + Vector2.DOWN*128, Vector2(w, h))
	_plate(figure, hue)
	paragraph(p + Vector2.DOWN*(h + 162.), BRIEF[tab], 22, w, TEXT, null, 1.23)
	var level := p + Vector2.DOWN*(r.size.y - 172.)
	strip(level, w, _mode(), board.label(lead), hue)
	bar(level + Vector2.DOWN*30, w, board.progress(lead), hue)
	copy(level + Vector2.DOWN*72, Board.REWARDS[lead].to_upper(), 19, hue, SMALL)
	paragraph(level + Vector2.DOWN*108, BENEFIT[tab], 21, w, PAPER, null, 1.20)


func _plate(r: Rect2, hue: Color) -> void:
	draw_rect(r, Color("081a24"))
	for i in range(1, 15):
		var p := r.position + Vector2.RIGHT*r.size.x*i/15.0
		line(p, p + Vector2.DOWN*r.size.y, Color(BORDER, 0.15), 1.)
	for i in range(1, 5):
		var p := r.position + Vector2.DOWN*r.size.y*i/5.0
		line(p, p + Vector2.RIGHT*r.size.x, Color(BORDER, 0.15), 1.)
	var c := r.get_center()
	match tab:
		0:
			var dx := r.size.x*0.355
			for sign_x: float in [-1.0, 1.0]:
				var d := Vector2(sign_x,0.)
				var start := c - d*dx
				var end := c + d*dx
				var offset := Vector2(0., -13.*sign_x)
				line(start + offset + d*19., end + offset - d*19., hue, 2.)
				chevron(end + offset - d*25., d, 8., hue, 3.)
				var store := Rect2(end - Vector2(19,24), Vector2(38,48))
				draw_rect(store, INK)
				draw_rect(store, hue, false, 2.)
				for j in 3:
					line(end + Vector2(-10., j*10.-10.), end + Vector2(10., j*10.-10.), SUB, 2.)
			copy(c + Vector2.UP*39., "SERVICE KIT", 18, hue, SMALL, .5)
			copy(c + Vector2.DOWN*39., "MINERALS", 18, hue, SMALL, .5)
			for i in 3:
				var box := Rect2(c + Vector2(i*28.-36.,5.), Vector2(16,16))
				draw_rect(box, INK)
				if i < int(board.progress(lead)*4.)-1:
					draw_rect(box, hue)
				else:
					draw_rect(box, hue, false, 2.)
		1:
			for i in 3:
				var pot := c + Vector2((i-1)*95., 37.)
				var leaf := pot - Vector2.DOWN*27.
				var ink := hue if live.live else FAINT
				line(pot, leaf - Vector2.DOWN*15., ink, 2.)
				for s: float in [-1., 1.]:
					var side := Vector2(s,0.)
					var base := leaf + Vector2.DOWN*(7.*s)
					var tip_point := base + side*25. + Vector2.UP*19.
					var edge := PackedVector2Array([base, base + side*19., tip_point, base + Vector2.UP*17., base])
					draw_polyline(edge, ink, 2., true)
					line(base, tip_point, ink, 1.)
				line(pot + Vector2.LEFT*28., pot + Vector2.RIGHT*28., ink, 4.)
				var lamp := c + Vector2((i-1)*95., -42.)
				line(lamp + Vector2.LEFT*33., lamp + Vector2.RIGHT*33., ink, 4.)
				for j in 5:
					var origin := lamp + Vector2((j-2)*14., 5.)
					line(origin, origin + Vector2((j-2)*5., 17.), Color(ink,.6), 1.4)
			for s: float in [-1., 1.]:
				var pin := c + Vector2(s*r.size.x*.387, 0)
				draw_rect(Rect2(pin - Vector2(8.,32.), Vector2(16,64)), SUB, false, 1.6)
				var extent := 54.*clampf(float(live.kwh)/Board.RESERVE, 0., 1.)
				draw_rect(Rect2(pin + Vector2(-4.,27.-extent), Vector2(8.,extent)), hue)
		2:
			var relay := c + Vector2.UP*36.
			draw_rect(Rect2(relay - Vector2(8.,9.), Vector2(16.,18.)), hue, false, 2.)
			for s: float in [-1., 1.]:
				var panel := relay + Vector2.RIGHT*(s*30.)
				draw_rect(Rect2(panel - Vector2(15.,6.), Vector2(30.,12.)), hue, false, 2.)
				line(relay + Vector2.RIGHT*s*8., panel, hue, 1.6)
				var tower := c + Vector2(s*r.size.x*.31, 26.)
				var ink := hue if live.working >= 2 else SUB
				draw_dashed_line(relay, tower, ink, 2., 6., true)
				var dish := Vector2(12., -s*12.)
				line(tower - dish, tower + dish, ink, 4.)
				line(tower, tower + Vector2.DOWN*21., ink, 3.)
				line(tower + Vector2(-20.,21.), tower + Vector2(20.,21.), ink, 2.)
			copy(c + Vector2.DOWN*34., distance_text(live.spacing) if live.b else "1 KM", 20, hue, SMALL, .5)
