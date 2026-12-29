extends "res://tests/visual/mirrors.gd"
## Initialise actual stores in an isolated sandbox. Every move thereafter
## uses the same mouse, keyboard, gamepad and persistence paths as the player.
var view:Control


func find_area(id:String) -> Vector2:
	for region in view.areas:
		if region.id==id:return root.get_final_transform()*(region.rect.get_center()*view.units)
	fail("Missing inventory action "+id)
	return Vector2.ZERO


func point_at(p:Vector2,pressed:bool,quick:=false) -> void:
	var e:=InputEventMouseButton.new()
	e.position=p
	e.global_position=p
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=pressed
	e.shift_pressed=quick
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func carry() -> void:
	await boot()
	root_app._start("unlimited")
	await wait_game()
	if not game:return
	rover=game.pilot.rover
	var yard=game.yard
	var spare:int=yard.construct("depot",Vector3(26.,0.,2.),0.)
	check(spare>0,"Install store")
	if failed:return
	var bin:Dictionary=yard.units[spare]
	bin.stock={"oxygen":2,"water":2,"lenses":3,"ilmenite":3}
	yard.frames=18
	yard.pack={"hydrogen":3,"water":1,"oxygen":1,"tiles":2}
	yard.truck={"ice":2,"glass":3,"basalt":1,"ore":1,"ilmenite":1,"lenses":1,"silica":1,"titanium":1}
	yard.changed.emit("transfer",0)
	game.actor.warp(rover.art.entry.global_position-rover.basis.x*1.12+Vector3.UP*.15)
	await tick(65)
	tap(KEY_I)
	await tick(5)
	view=game.inventory
	check(game.panel==view and view.partner==view.ROVER,"I opens the parked vehicle")
	# Goods are sorted by their displayed name. Navigate to Structural
	# frame explicitly, keeping the actual keyboard selection path.
	var rack_slot:int=view.lists[0].find("frame")
	check(rack_slot>=0 and view.side==0 and view.product==view.lists[0][0],"Open at the first labelled item in the pack")
	if failed:return
	for step in rack_slot/view.COLS:
		tap(KEY_DOWN)
		await tick(4)
	for step in rack_slot%view.COLS:
		tap(KEY_RIGHT)
		await tick(4)
	check(view.product=="frame" and view.stock(0).frame==18,"Frames on separate rack")
	check(view.fits()==2,"Pack shows the exact 422 kg of remaining deck space as two cassettes")
	tap(KEY_F)
	await tick(3)
	check(view.amount==18 and view.fits()==2,"Warn before moving a partial stack")
	capture("capacity")
	tap(KEY_F)
	await tick(3)
	capture("holds")
	if failed:return
	var kg:float=rover.load_kg
	tap(KEY_EQUAL)
	tap(KEY_ENTER)
	await tick(8)
	check(yard.frames==16 and yard.truck.frame==2 and is_equal_approx(rover.load_kg,kg+284.),"Split two and update physical load")
	check(view.fits()==0 and "142.0 kg" in view.destination_note(0) and "138.0 kg free" in view.destination_note(0),"Compare the next frame with the exact free mass")
	check("Moved 2" in view.message and "Kestrel S6" in view.message,"Receipt identifies the destination")
	capture("split")
	if failed:return
	tap(KEY_X)
	await tick(3)
	check(game.panel==game.processes,"Trace a frame to the press")
	tap(KEY_ESCAPE)
	await tick(4)
	check(game.panel==view,"Recipe returns to inventory")
	if captures:
		capture("pointer")
		var rack:=find_area("slot/1/frame")
		point_at(rack,true,true)
		point_at(rack,false,true)
		await tick(4)
		check(yard.frames==18 and not yard.truck.has("frame"),"Shift-click restores the rack")
		capture("restored")
		var p:=find_area("slot/0/hydrogen")
		point_at(p,true)
		var destination:Vector2=root.get_final_transform()*(view.panels[1].get_center()*view.units)
		var e:=InputEventMouseMotion.new()
		e.position=destination
		e.global_position=destination
		e.button_mask=MOUSE_BUTTON_MASK_LEFT
		e.relative=destination-p
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await tick(3)
		check(view.product=="hydrogen" and view._drag=="hydrogen","Preview exactly the grabbed stack")
		capture("drag")
		point_at(destination,false)
		await tick(5)
		check(yard.pack.hydrogen==2 and yard.truck.hydrogen==1,"Drop moves the selected quantity")
	tap(KEY_I)
	await tick(4)
	check(not game.panel,"Close with I")
	game.actor.warp(bin.position+Vector3(0,1.,4.))
	await tick(76)
	pad(JOY_BUTTON_DPAD_RIGHT)
	await tick(6)
	check(game.panel==view and view.partner==spare,"Open depot inventory by controller")
	if failed:return
	var target:int=view.lists[0].find("tiles")
	for i in 6:
		var at:int=view.lists[0].find(view.product)
		if at==target:break
		pad(JOY_BUTTON_DPAD_RIGHT if at<target else JOY_BUTTON_DPAD_LEFT)
		await tick(2)
	check(view.product=="tiles","Controller selects cargo")
	pad(JOY_BUTTON_Y)
	await tick(4)
	check(view.amount==2,"Controller selects whole stack")
	pad(JOY_BUTTON_A)
	await tick(4)
	check(not yard.pack.has("tiles") and bin.stock.tiles==2,"Deposit in the local store")
	var deposited:Dictionary=bin.stock.duplicate()
	var receipt:String=view.message
	pad(JOY_BUTTON_A)
	await tick(4)
	check(bin.stock==deposited and view.message==receipt,"Rapid confirm must not move a newly focused stack")
	capture("depot")
	pad(JOY_BUTTON_B)
	await tick(4)
	tap(KEY_F5)
	await tick(88)
	tap(KEY_F9)
	tap(KEY_F9)
	await wait_game()
	var y=game.yard
	check(y.units[spare].stock.tiles==2 and not y.pack.has("tiles"),"Persist depot transaction once")
	check(y.truck.get("hydrogen",0)+y.pack.hydrogen==3,"Pack and truck conserve inventory on restore")
	check(y.frames+y.truck.get("frame",0)==18,"No duplicated frames")
	game.actor.warp(Vector3(112.,game.field.height(112.,12.)+1.,12.))
	await tick(65)
	tap(KEY_I)
	await tick(3)
	check(not game.inventory.partner,"No access outside loading range")
	var before:Dictionary=y.pack.duplicate()
	tap(KEY_ENTER)
	await tick(4)
	check(before==y.pack,"No lost cargo at a distant depot")
	capture("isolated")
	tap(KEY_I)
	await tick(4)
	var plant:int=y.construct("cell",Vector3(26.,0.,-8.),0.)
	check(plant>0,"Place an empty standalone fuel cell")
	if failed:return
	var cell:Dictionary=y.units[plant]
	game.actor.warp(cell.position+Vector3(0,1.,-5.))
	await tick(86)
	tap(KEY_I)
	await tick(4)
	var pack=game.inventory
	check(cell.stock.is_empty() and pack.partner==plant,"Offer an empty machine that accepts carried feed")
	if failed:return
	for i in 5:
		if pack.product=="hydrogen":break
		var dir:=KEY_LEFT if pack.lists[0].find(pack.product)>pack.lists[0].find("hydrogen") else KEY_RIGHT
		tap(dir)
		await tick(2)
	check(pack.product=="hydrogen" and pack.fits()>0,"Preview the first load")
	if failed:return
	tap(KEY_ENTER)
	await tick(4)
	check(cell.stock.get("hydrogen",0)==1 and y.pack.hydrogen==before.hydrogen-1,"Supply the unpowered fuel cell once")
	capture("feed")


func _run() -> void:
	await carry()
	print("Pack. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
