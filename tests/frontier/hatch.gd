extends "res://tests/frontier/settler.gd"
## Reproduce the approach to a built H01 on the independent pilot's save.
func threshold()->bool:
	home=w.works.nearest("hearth",w.actor.position)
	var p:Dictionary=w.hab.pieces[home]
	var approach:Vector3=w.hab.entry(home)
	var toward:Vector3=w.hab.turn(Vector3.BACK,p.yaw)
	var right:Vector3=w.hab.turn(Vector3.RIGHT,p.yaw)
	print("APPROACH  ",w.actor.position,"  ",p,"  entry ",approach,"   direction ",toward)
	if not await walk(approach-toward*4.+right*3.,1.):return false
	if not await walk(approach-toward*1.8,.35,false):return false
	await face(p.pos+Vector3.UP)
	await wait(24)
	await capture("01-ramp")
	key(KEY_W,true)
	await wait(215)
	key(KEY_W,false)
	await wait(30)
	print("DOOR  ",w.actor.position," ",w.prompt,"   ",w.detail)
	await capture("02-threshold")
	if not verify("Open outer hatch" in w.prompt,"Open even against the closed door"):return false
	await tap(KEY_E)
	await wait(80)
	print("OPEN  ",w.actor.position," ",w.prompt,"   ",w.detail)
	await capture("03-open")
	if not verify(w.hab.state[home].outer>.99,"Door opens against boots"):return false
	if not await walk(p.pos-toward*6.8,.22,false):return false
	await wait(12)
	await capture("04-inside")
	if not verify("Pressurise" in w.prompt,"Chamber command"):return false
	await tap(KEY_E)
	await wait(195)
	if not await walk(p.pos-toward*2.8,.25,false):return false
	await wait(20)
	await capture("05-safe")
	return verify(w.actor.comfortable,"Reach safe habitat through reloaded ramp")

func exercise():
	await cold()
	if not verify(shell.menu.latest!="","Supply saved factory"):finish();return
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	starting_time=w.elapsed
	await close_leg(await threshold(),false)
