extends SceneTree
## Isolated desk rendering with known station states and real navigation.
const Board := preload("res://scripts/sim/commissions.gd")
const Ledger := preload("res://scripts/ui/commissions.gd")
const Yard := preload("res://scripts/sim/yard.gd")
const Orders := preload("res://scripts/session/orders.gd")
const Inputs := preload("res://scripts/input/bindings.gd")
const Pantry := preload("res://scripts/sim/provisions.gd")
var game := Watch.new()
var screen := Ledger.new()
var checks := 0
var errors := 0
var args := OS.get_cmdline_user_args()


class Watch:
	extends Node
	var yard := Yard.new()
	var orders := Orders.new()
	var inputs := Inputs.new()
	var audio
	var provisions := Pantry.new()
	var shift := {"remaining":0.0}
	var visor := {"interface_scale":1.0}
	var panel: Control

	func show_panel(control: Control) -> void:
		panel = control


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, issue: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(issue)


func hold() -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw


func capture(label: String) -> void:
	await hold()
	var image := root.get_texture().get_image()
	var path := args[0].path_join(args[1] + label + ".png")
	expect(not image.is_empty() and image.save_png(path) == OK, "Failed capture " + path)


func keyboard(k: Key) -> void:
	game.inputs.pad = false
	var event := InputEventKey.new()
	event.keycode = k
	event.pressed = true
	screen.feed(event)


func button(index: JoyButton) -> void:
	game.inputs.pad = true
	var event := InputEventJoypadButton.new()
	event.button_index = index
	event.pressed = true
	screen.feed(event)


func click(id: String) -> void:
	game.inputs.pad = false
	for zone in screen.areas:
		if zone.id == id:
			var event := InputEventMouseButton.new()
			event.position = zone.rect.get_center() * screen.units
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = true
			screen.feed(event)
			return
	expect(false, "Missing clickable control " + id)


func _run() -> void:
	root.add_child(game)
	root.add_child(screen)
	game.orders.setup(game.yard)
	game.orders.postflight = true
	game.provisions.setup(game.yard)
	game.provisions.lab = 5
	game.provisions.operational = true
	game.provisions.enrolled = 3
	game.provisions.supplied = true
	game.provisions.stores = {6:true}
	game.provisions.stock = {"nutrient":2,"water":6,"oxygen":4,"meals":12}
	game.yard.units = {5:{"kind":"workshop","powered":true,"position":Vector3.ZERO,"bus":1},
		6:{"kind":"depot","powered":true,"position":Vector3.LEFT*9.,"stock":{}},
		7:{"id":7,"kind":"thermal","energy":2.16,"powered":true}}
	game.yard.grid.nets = {1:{"banks":[game.yard.units[7]], "orbital":28., "waste":0.,
		"served":24.8, "storage_flow":-3.2}}
	for i in 2:
		var receiver := {"id":20+i,"kind":"receiver","bus":1,"powered":true,"link":2,
			"blind":"", "optical_kw":16.-i*4., "enabled":true,"deploy":0., "position":Vector3(1100,0,540)*i,
			"recovered_kw":i*8./3.}
		game.yard.units[receiver.id] = receiver
		game.yard.grid.receivers.append(receiver)
	var task := {"a":2, "b":3, "id":27, "journeys":4, "paid":true, "road":{"ok":true, "distance":962.0}}
	game.yard.fleet.lines[task.id] = task
	screen.setup(game)
	screen.open()
	var board: Board = screen.board
	await capture("offer")
	keyboard(KEY_ENTER)
	expect(board.active("inez"), "Keyboard start")
	board.receive(task, task.b, {"breaker":1})
	task.journeys += 1
	board.receive(task, task.a, {"ice":2})
	screen.message = ""
	await capture("freight")
	button(JOY_BUTTON_RIGHT_SHOULDER)
	button(JOY_BUTTON_A)
	expect(board.active("sam"), "Gamepad start")
	board.advance(game.yard,game.provisions,34.5)
	screen.message = ""
	await capture("nursery")
	button(JOY_BUTTON_DPAD_DOWN)
	expect(screen.selected == 1, "D-pad focus")
	button(JOY_BUTTON_RIGHT_SHOULDER)
	await hold()
	click("start:noor")
	expect(board.active("noor"), "Pointer activation")
	board.advance(game.yard,game.provisions,12.25)
	screen.message = ""
	await capture("pair")
	task.journeys += 1
	board.receive(task, task.a, {"ice":1})
	board.advance(game.yard,game.provisions,25.0)
	board.toggle("noor")
	game.visor.interface_scale = 1.4
	root.size = Vector2i(1024,768)
	await capture("upgrade")
	expect(board.count() == 3, "All three completions")
	click("tab:0")
	await hold()
	click("bonus:inez")
	expect(board.enabled("inez"), "Mouse upgrade")
	button(JOY_BUTTON_A)
	expect(not board.enabled("inez") and board.done("inez"), "Pad disable")
	await capture("toggle")
	root.size = Vector2i(800,600)
	keyboard(KEY_E)
	await capture("small")
	expect(screen.tab == 1, "Keyboard tab")
	if not errors:
		print("Commission checks passed ", checks, " on keyboard, synthetic controller and pointer UI")
	quit(int(errors > 0))
