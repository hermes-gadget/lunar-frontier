extends "res://tests/visual/roadboard.gd"
## Controller, pointer and keyboard parity in the waypoint editor. The
## default uses the paired terrace test stops. --resume repeats an
## independent player's recorded approach from a copy of the field save.
const MapDetail:=preload("res://scripts/ui/pin_map.gd")


func presses(keys:Array) -> void:
	for k:Key in keys:
		tap(k)
		await tick(4)


func mouse_at(p:Vector2,held:bool,button_code:=MOUSE_BUTTON_LEFT) -> void:
	var evt:=InputEventMouseButton.new()
	evt.button_index=button_code
	evt.position=p
	evt.global_position=p
	evt.pressed=held
	Input.parse_input_event(evt)
	Input.flush_buffered_events()


func inspect_map(view:Control) -> void:
	var pin:int=view._edit
	check(pin>0 and pin<view._pins.size()-1,"Edit an intermediate pin")
	if failed:return
	var track:PackedVector2Array=view._map.proof.duplicate()
	var a:Vector3=view._pins[0]
	var b:Vector3=view._pins[-1]
	check(track.size()>1,"Keep the actual drive for the overlay")
	check(view._map.local(),"Open near the conflict")
	capture("close")
	if captures:
		var before:Vector3=view._pins[pin]
		# Mouse events originate in actual window pixels, before the
		# 1920-wide canvas and the user's chosen interface scale.
		var canvas:=root.get_final_transform()
		var position:Vector2=canvas*(view._plot(view.History._xz(before))*view.units)
		var shift:Vector2=canvas.basis_xform(Vector2.LEFT*view.units*view._zoom*1.5)
		print("Pointer ",position," delta ",shift," canvas ",canvas)
		mouse_at(position,true)
		mouse_at(position,false)
		await tick(1)
		check(not view._map.changed,"Selection is not an edit")
		mouse_at(position,true)
		await tick(1)
		check(view._dragging,"Grab pin")
		var move:=InputEventMouseMotion.new()
		move.position=position+shift
		move.global_position=move.position
		move.button_mask=MOUSE_BUTTON_MASK_LEFT
		move.relative=shift
		Input.parse_input_event(move)
		Input.flush_buffered_events()
		mouse_at(position+shift,false)
		await tick(3)
		check(not view._dragging and absf(view._pins[pin].x-before.x+1.5)<.02,"Drag in measured metres")
		check(view._map.changed,"Mark the previous fit as stale")
		capture("drag")
		pad(JOY_BUTTON_B)
		await tick(4)
		if not await select_row("pins"):return
		check(view._pins[pin]==before,"Cancel restores the original")
		capture("rollback")
		mouse_at(position,true,MOUSE_BUTTON_WHEEL_DOWN)
		mouse_at(position,false,MOUSE_BUTTON_WHEEL_DOWN)
		await tick(2)
		check(view._map.scale==1,"Zoom out over the local map")
		mouse_at(position,true,MOUSE_BUTTON_WHEEL_UP)
		mouse_at(position,false,MOUSE_BUTTON_WHEEL_UP)
		await tick(2)
		check(view._map.scale==0,"Zoom to the selected pin")
	if not await select_row("scale",false):return
	for i in range(1,4):
		pad(JOY_BUTTON_DPAD_RIGHT)
		await tick(3)
		check(view._map.scale==i%3,"Scale transition %d"%i)
		if i==3:break
		capture("district" if i==1 else "whole")
	check(track==view._map.proof and a==view._pins[0] and b==view._pins[-1],"Keep evidence and anchors")
	if not await select_row("index",false):return


func route() -> void:
	var view=game.dispatch
	fleet=game.yard.fleet
	for i in 36:
		fleet.history.record(base+Vector3(-1.2+2.8*sin(PI*i/35.),0.,15.-i))
	tap(KEY_E)
	await tick(5)
	if not await select_row("dispatch"):return
	if not await select_row("plan:"+str(depot)):return
	print("Fixture ",view.survey.message," pins ",view.survey.get("waypoints"))
	if not await select_row("pins"):return
	await inspect_map(view)
	if failed:return
	if not await select_row("east",false):return
	var prior:Vector3=view._pins[view._edit]
	pad(JOY_BUTTON_DPAD_LEFT)
	await tick(3)
	check(is_equal_approx(view._pins[view._edit].x,prior.x-2.),"Gamepad uses the shown scale")
	if not await select_row("test"):return
	check(view.survey.ok and view._edit==-1,"Approve the shifted road")
	capture("certified")


func independent() -> void:
	await boot()
	tap(KEY_ENTER)
	await wait_game()
	if not game:
		fail("No saved colony")
		quit(1)
		return
	await tick(60)
	await presses([KEY_TAB,KEY_E,KEY_W,KEY_ENTER,KEY_S,KEY_ENTER,KEY_S,KEY_ENTER])
	var v=game.dispatch
	if game.panel!=v or v.survey.is_empty():
		fail("Expected a saved A04 on the home bench")
		return
	check(v.survey.id==43 and "miner" in v.survey.message,"Identify surface miner in the first conflict")
	print("Original ",v.survey.message," ",v.survey.at)
	capture("fault")
	if not await select_row("pins"):return
	check(v._edit==2,"Focus nearest pin instead of first pin")
	await inspect_map(v)
	if failed:return
	await presses([KEY_S,KEY_S,KEY_A,KEY_A,KEY_A,KEY_A,KEY_A,KEY_S,KEY_S,KEY_ENTER])
	var error:Dictionary=v.survey
	print("Edited ",error.message," ",error.id," ",error.at)
	check(not error.ok and error.id==-10045,"Actual conveyor obstruction")
	check("M01 / 43" in error.message and "D01 / 08" in error.message and "-10045" not in error.message,"Name the endpoints")
	check(error.points.is_empty() and error.preview.size()>1,"An unrated curve is visible but not certified")
	capture("name")
	pad(JOY_BUTTON_B)
	await tick(4)
	if not await select_row("pins"):return
	await presses([KEY_S,KEY_S,KEY_D,KEY_S,KEY_S,KEY_ENTER])
	check(not v.survey.ok and v.survey.code=="corridor" and v._edit>=15,"Inspect arrival turn on the other side")
	check(v.survey.offset>v.survey.allowance and v.survey.has("nearest"),"Measured gap to the actual tracks")
	capture("arrival")
	if not await select_row("index",false):return
	for i in 16:
		if v._edit==8:break
		pad(JOY_BUTTON_DPAD_LEFT)
		await tick(2)
	capture("rim")
	check(v._edit==8 and v._map.local(),"Follow the next section of the route")
	pad(JOY_BUTTON_B)
	await tick(4)
	check(v.survey.id==43 and v._edit==-1,"Discard failed edits")


func _run() -> void:
	var r:=Rect2(-6.,-3.,12.,6.)
	check(MapDetail.clipped(Vector2(-29.,0.),Vector2(19.,0.),r)==PackedVector2Array([Vector2(-6,0),Vector2(6,0)]),"Clip across both edges")
	check(MapDetail.clipped(Vector2.ZERO,Vector2.ZERO,r).is_empty(),"Ignore coincident vertices")
	check(MapDetail.clipped(Vector2(-7.,-21.),Vector2(-7.,16.),r).is_empty(),"Reject parallel segment outside")
	check(MapDetail.clipped(Vector2(0.,-8.),Vector2(0.,0.),r).size()==2,"Clip vertical segment")
	if "--resume" not in OS.get_cmdline_user_args():
		await super._run()
		return
	await independent()
	print("Road inspector. Checks ",checks,"  Errors ",failed)
	if root_app:await root_app.shutdown(int(failed>0))
