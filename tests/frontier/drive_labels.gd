extends "res://tests/frontier/ride_pin.gd"
## Use the ordinary rollout checkpoint, LF_FRAMES and a disposable profile.
## Test startup, input switching and non-default controls in an actual cab.
func stick(axis:JoyAxis,force:float)->void:
	var e:=InputEventJoypadMotion.new()
	e.axis=axis
	e.axis_value=force
	event(e)
	await wait(3)

func drawing(label:String)->bool:
	await wait(5)
	await capture(label)
	if not images:return true
	var v=w.visor
	var bounds:=Rect2(Vector2.ZERO,v.span)
	var px:float=v.units*root.get_final_transform().y.length()
	print("PANEL  ",label,"  ",v.size,"   ",v.span,"   physical ratio ",px,"   ",v._windows)
	var found:=false
	for r:Rect2 in v._windows:
		if not r.has_area():continue
		if not verify(bounds.encloses(r),label+" in frame "+str(r)):return false
		if r.end.x<v.span.x-60. or r.size.y<300. or r.position.y<260.:continue
		found=true
		for other:Rect2 in v._windows:
			if r!=other and other.has_area() and not verify(not r.intersects(other),label+" legend avoids "+str(other)):return false
		if not w.freight.chase:verify(r.end.y<v.span.y*.77,"Clear the monitor")
	if not verify(found,"On-screen driver legend"):return false
	if root.size.y==540 and v.interface_scale==1.:verify(px>=.575,"Sub-630-line type floor")
	if root.size.y==720 and v.interface_scale==1.:verify(is_equal_approx(px,2./3.),"Preserve 720p scale")
	return true

func prompts()->bool:
	var c=w.controls
	var f=w.freight
	if not verify(f.driving,"Start in the driver's seat"):return false
	if f.chase:await tap(KEY_V)
	await wait(60)
	var original:Dictionary=c.keys.duplicate()
	var held:Dictionary=c.buttons.duplicate()
	key(KEY_SPACE,true)
	await wait(4)
	var hints:Array=w.shortcuts()
	verify(hints[0].slice(1)==["Drive",c.key_name("north")] and hints[1].slice(1)==["Reverse",c.key_name("south")],"Read actual keys")
	verify(hints[2][2]==c.key_name("west")+"  "+c.key_name("east"),"Both steering keys")
	if not await drawing("10-cab"):return false
	await stick(JOY_AXIS_LEFT_Y,-.96)
	verify(c.pad and is_zero_approx(c.drive_demand()),"Left stick Y cannot accelerate")
	await stick(JOY_AXIS_LEFT_Y,0.)
	await stick(JOY_AXIS_TRIGGER_RIGHT,.86)
	verify(c.drive_demand()>.5 and w.shortcuts()[0][2]=="RT","Right trigger accelerates")
	await stick(JOY_AXIS_TRIGGER_RIGHT,0.)
	await stick(JOY_AXIS_TRIGGER_LEFT,.86)
	verify(c.drive_demand()<-.5 and w.shortcuts()[1][2]=="LT","Left trigger reverses")
	await stick(JOY_AXIS_TRIGGER_LEFT,0.)
	await stick(JOY_AXIS_LEFT_X,.84)
	verify(c.walk().x>.45 and w.shortcuts()[2][2]=="LS","Left stick steers")
	await stick(JOY_AXIS_LEFT_X,0.)
	if not await drawing("11-controller"):return false
	await pad(JOY_BUTTON_DPAD_DOWN)
	await wait(44)
	if not verify(f.chase,"Drive from chase camera"):return false
	if not await drawing("12-chase"):return false
	key(KEY_SPACE,false)
	await wait(4)
	for pair in [["north",KEY_UP],["south",KEY_DOWN],["west",KEY_LEFT],["east",KEY_RIGHT]]:
		c.rebind(pair[0],pair[1],false)
	key(KEY_UP,true)
	await wait(2)
	verify(c.drive_demand()==1. and w.shortcuts()[0][2]==c.key_name("north") and c.keys.north==KEY_UP,"Remapped throttle and hint")
	key(KEY_UP,false)
	key(KEY_DOWN,true)
	await wait(2)
	verify(c.drive_demand()==-1. and w.shortcuts()[1][2]==c.key_name("south") and c.keys.south==KEY_DOWN,"Remapped reverse")
	key(KEY_DOWN,false)
	key(KEY_SPACE,true)
	await wait(4)
	verify(w.shortcuts()[2][2]==c.key_name("west")+"  "+c.key_name("east") and c.keys.west==KEY_LEFT,"Remapped steering")
	w.visor.interface_scale=1.25
	if not await drawing("13-rebound"):return false
	key(KEY_SPACE,false)
	c.configure(original,held)
	c.clear()
	await tap(KEY_V)
	await wait(44)
	if not await drawing("14-large"):return false
	await tap(KEY_E)
	await wait(50)
	if not verify(not f.riding and w.shortcuts().front()[0]!="north","Leaving clears vehicle hints"):return false
	await capture("15-walk")
	return true

func exercise():
	if not await join_campaign():finish();return
	if not await prompts():
		verify(false,"Kestrel controls")
		await capture("failure")
	finish()
