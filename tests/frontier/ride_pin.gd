extends "res://tests/frontier/settler.gd"
## Replay with the normal campaign checkpoint from rollout. The survey and
## marker are chosen from the actual map while the pilot is on foot.
func run()->bool:
	if not verify(w.freight.driving,"Start seated"):return false
	await tap(KEY_E)
	await wait(40)
	if not verify(not w.freight.riding,"Park at base"):return false
	key(KEY_G,true)
	await wait(20)
	await tap(KEY_1+w.wheel.ORES.find("ice"))
	key(KEY_G,false)
	await wait(10)
	if not verify(w.returns.size()>0 and w.returns[0].item=="ice","Ice survey"):return false
	await tap(KEY_M)
	await wait(6)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	if not verify(not w.pilot.pin.is_empty() and w.pilot.pin.get("item")=="ice","Pin ice"):return false
	await capture("01-map")
	if w.map.visible:await tap(KEY_ESCAPE)
	var rover:int=w.freight.vehicle
	await face(w.works.sites[rover].pos+Vector3.UP*1.5)
	await wait(15)
	await tap(KEY_E)
	if not verify(w.book.visible and w.book.page=="vehicle","Reopen rover"):return false
	if not await pick("board"):return verify(false,"Board rover")
	await wait(70)
	var a:Dictionary=w.visor.route_target()
	if not verify(w.freight.driving and not a.is_empty() and a.range>600.,"Destination in cockpit"):return false
	await capture("02-cockpit")
	await tap(KEY_V)
	await wait(230)
	var b:Dictionary=w.visor.route_target()
	if not verify(absf(b.range-a.range)<.15 and absf(b.bearing-a.bearing)<.1,"Chase camera does not move the target"):return false
	await capture("03-chase")
	await tap(KEY_M)
	await tap(KEY_ESCAPE)
	if not verify(w.visor.route_target().pos==a.pos,"Keep bearing after map roundtrip"):return false
	if not await reload():return false
	await wait(30)
	if not verify(w.visor.route_target().pos==a.pos,"Restore destination during drive"):return false
	await tap(KEY_M)
	await pad(JOY_BUTTON_X)
	await pad(JOY_BUTTON_B)
	return verify(w.visor.route_target().is_empty(),"Clearing map pin removes guidance")

func exercise():
	if not await join_campaign():
		finish()
		return
	await close_leg(await run(),false)
