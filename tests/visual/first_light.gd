extends "res://tests/visual/panels.gd"
## A new campaign, no inventory grants, no warps. Controls enter through
## the root window and use the ordinary expedition logic.
var checks:=0
var home:=0
var array_a:=0
var array_b:=0
var battery:=0
var mast:=0
var depot:=0
var miner:=0
var press:=0


func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok: fail(message)


func button(code: MouseButton, held: bool) -> void:
	var m:=InputEventMouseButton.new()
	m.button_index=code
	m.pressed=held
	Input.parse_input_event(m)
	Input.flush_buffered_events()


func click() -> void:
	button(MOUSE_BUTTON_LEFT,true)
	button(MOUSE_BUTTON_LEFT,false)


func aim_ground(x: float,z: float) -> void:
	await face(game.field.ground(Vector2(x,z)))
	await tick(2)


func tool(keycode: Key) -> void:
	tap(KEY_B)
	await tick(3)
	check(game.panel==game.build_book and game.build_book.visible,"Build book open")
	tap(keycode)
	await tick(4)
	check(game.free_look and game.fabricator.mode!="","Site tool equipped")


func place(slot: Key, kind: String, x: float, z: float, label := "") -> int:
	await aim_ground(x,z)
	await tool(slot)
	var tool_state=game.fabricator
	var plan: Dictionary=tool_state.plan
	if plan.is_empty():
		fail("Missing preview at "+kind)
		return 0
	print("Plan ",kind," ",plan.position," / ",tool_state.note," / ",tool_state.detail)
	check(tool_state.mode==kind,"Select "+kind)
	check(tool_state.valid,"Valid "+kind+" "+tool_state.note)
	if label: capture(label)
	var total: int=game.yard.units.size()
	click()
	await tick(5)
	if game.fabricator.mode!="":
		fail("Placement blocked "+kind+" "+game.fabricator.note)
		tap(KEY_ESCAPE)
		return 0
	var id: int=game.fabricator.last_built
	check(game.yard.units.size()==total+1 and game.yard.units.has(id),"Single commit "+kind)
	check(game.yard.units[id].position.distance_to(plan.position)<.03,"Match preview "+kind)
	return id


func setup_colony() -> void:
	await land_and_unload()
	pad(JOY_BUTTON_Y)
	await tick(8)
	check(game.build_book.visible and not game.free_look,"Gamepad catalogue")
	capture("book")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	await tick(4)
	pad(JOY_BUTTON_DPAD_DOWN)
	await tick(4)
	capture("phase_gate")
	pad(JOY_BUTTON_A)
	await tick(3)
	check(game.build_book.visible and game.build_book.message!="","Phase gate")
	pad(JOY_BUTTON_B)
	await tick(3)
	check(game.free_look,"Controller back")
	tap(KEY_B)
	await tick(3)
	tap(KEY_Q)
	await tick(2)
	tap(KEY_6)
	await tick(3)
	await aim_ground(12.,-7.)
	check(game.fabricator.mode=="digger" and not game.fabricator.valid,"No extraction away from veins")
	capture("bad_seam")
	click()
	await tick(3)
	check(game.frames==18 and game.yard.units.is_empty(),"No charge for failed construction")
	tap(KEY_ESCAPE)
	await tick(3)
	check(not root_app.menu.visible and game.fabricator.mode=="","Escape cancels preview before pause")
	await aim_ground(17.,-8.)
	tap(KEY_B)
	await tick(3)
	tap(KEY_1)
	await tick(5)
	check(game.fabricator.valid,"Landing pad fit")
	pad(JOY_BUTTON_DPAD_LEFT)
	await tick(2)
	check(game.fabricator.yaw>.24,"Controller left rotation")
	pad(JOY_BUTTON_DPAD_RIGHT)
	await tick(2)
	check(absf(game.fabricator.yaw)<.001,"Return to datum")
	capture("hearth_ghost")
	pad(JOY_BUTTON_X)
	await tick(4)
	home=game.fabricator.last_built
	check(home>0 and game.frames==14,"Build Hearth")
	if home==0: return
	await tick(136)
	capture("first_module")
	await tool(KEY_1)
	await aim_ground(17.,-8.)
	check(not game.fabricator.valid,"Existing habitat blocks overlap")
	click()
	await tick(3)
	check(game.frames==14,"Do not double charge")
	button(MOUSE_BUTTON_RIGHT,true)
	button(MOUSE_BUTTON_RIGHT,false)
	await tick(3)
	array_a=await place(KEY_2,"solar",29.,-4.,"solar_ghost")
	array_b=await place(KEY_2,"solar",29.,-14.)
	battery=await place(KEY_3,"battery",9.5,-16.)
	for i in 70:
		if game.orders.reserve_online():break
		await tick(4)
	await tick(18)
	check("tool wheel" in game.visor.guidance.note,"Explain the survey wheel before relay deployment")
	capture("mast_hint")
	mast=await place(KEY_4,"mast",9.,-11.)
	await tick(16)
	check("while placing" in game.visor.guidance.note,"Explain view while building")
	capture("build_hint")
	depot=await place(KEY_5,"depot",-3.,-20.)
	await tick(263)
	print("After camp ",game.yard.units.keys()," / ",game.frames," frames")
	check(game.frames==6,"Opening stock leaves miner, press and sled")
	check(game.yard.grid.nets.size()==1,"Automatic harness")
	if not game.yard.units.has(mast): return
	check(game.yard.units[home].powered and game.yard.units[mast].powered,"Primary supply")
	tap(KEY_G)
	await tick(14)
	capture("first_grid")
	await tool(KEY_7)
	pad(JOY_BUTTON_DPAD_DOWN)
	await tick(12)
	check(game.fabricator.aerial==mast,"Use survey camera")
	capture("survey")
	tap(KEY_ESCAPE)
	tap(KEY_ESCAPE)
	await tick(5)
	check(not game.fabricator.operating(),"Return to suit")
	await face(game.yard.units[mast].position+Vector3.UP*1.34)
	await tool(KEY_0)
	check(game.fabricator.target==mast,"Dismantle aim")
	button(MOUSE_BUTTON_LEFT,true)
	await tick(20)
	capture("undo")
	button(MOUSE_BUTTON_LEFT,false)
	await tick(4)
	check(game.yard.units.has(mast) and game.frames==6,"Partial hold cancels")
	button(MOUSE_BUTTON_LEFT,true)
	await tick(53)
	button(MOUSE_BUTTON_LEFT,false)
	await tick(4)
	check(not game.yard.units.has(mast) and game.frames==7,"Recover mast")
	mast=await place(KEY_4,"mast",9.,-11.)
	await tick(213)
	check(game.yard.units.size()==6 and game.frames==6,"Reassemble")
	capture("first_outpost")


func _run() -> void:
	await setup_colony()
	print("Field construction from landing. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
