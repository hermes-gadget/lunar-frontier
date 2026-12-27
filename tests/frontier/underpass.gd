extends "res://tests/frontier/settler.gd"
## The pilot's separate Manual 05 starts facing the service crossing at
## 162 E, 45 S. Never run against an active profile.
func crossing()->bool:
	await wait(24)
	var start:Vector3=w.actor.position
	var stand:float=w.camera.position.y-start.y
	var cases:int=w.caches.size()
	var groups:Array=w.visor.cargo_groups()
	print("CARGO ",cases,"   ",groups)
	if not verify(groups.size()<=3 and groups.any(func(g):return g.count>=8),"Consolidate the dropped stacks"):return false
	key(KEY_W,true)
	await wait(30)
	key(KEY_W,false)
	await wait(5)
	print("STAND ",w.actor.position,"  ",w.actor.pipe_contact)
	if not verify(w.actor.position.z-start.z<.32 and w.actor.pipe_contact>0.,"Standing pilot meets the real pipe"):return false
	await capture("01-headroom")
	await motion(JOY_AXIS_TRIGGER_LEFT,1.)
	await wait(26)
	if not verify(w.actor.crouched and w.actor.shape.shape.height==w.actor.DUCK_HEIGHT,"Precision lowers the pressure suit"):return false
	key(KEY_W,true)
	await wait(26)
	key(KEY_W,false)
	await wait(24)
	await motion(JOY_AXIS_TRIGGER_LEFT,0.)
	await wait(18)
	print("DUCK ",w.actor.position,"  ",w.actor.crouched," cam ",w.camera.position)
	if not verify(w.actor.crouched and w.camera.position.y-w.actor.position.y<stand-.55,"Cannot stand into the pipe"):return false
	await capture("02-under")
	if not await reload():return false
	await wait(35)
	if not verify(w.actor.crouched and w.caches.size()==cases,"Keep clearance on load without losing dropped parts"):return false
	key(KEY_W,true)
	await wait(110)
	key(KEY_W,false)
	await wait(30)
	print("CLEAR ",w.actor.position,"  ",w.actor.crouched)
	await capture("03-clear")
	if not verify(not w.actor.crouched and w.actor.position.z-start.z>2.5,"Stand when clear of the crossing"):return false
	key(KEY_CTRL,true)
	await wait(30)
	if not verify(w.actor.crouched,"Keyboard Precision works too"):return false
	key(KEY_CTRL,false)
	await wait(32)
	return verify(not w.actor.crouched,"Release in the open")

func motion(axis:JoyAxis,value:float)->void:
	var e:=InputEventJoypadMotion.new()
	e.axis=axis
	e.axis_value=value
	event(e)
	await wait()

func exercise()->void:
	await cold()
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	starting_time=w.elapsed
	await close_leg(await crossing(),false)
