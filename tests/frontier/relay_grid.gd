extends "res://tests/frontier/relay_field.gd"
## Manual 05, Landing Bench at 21,601 s or Manual 06, Frost Basin at
## 3,987 s. Only inspect equipment and plans. Leave both sites untouched.
func unpowered()->bool:
	var b=w.book
	var q:=await inspect_relay("14-offline")
	if not verify(q.id==43 and q.issue=="power" and q.action=="loads" and q.depot==14 and not q.stores,"Mast and depot both off, no available stock"):return false
	await pad(JOY_BUTTON_X)
	if not verify(b.page=="loads" and b.current().id=="43","Check the actual mast circuit"):return false
	await capture("15-breaker")
	await pad(JOY_BUTTON_B)
	return verify(b.page=="sites" and b.tab==1 and b.current().id=="43","Return from grid to the same inactive mast")

func distant()->bool:
	var b=w.book
	var q:=await inspect_relay("16-local-only")
	if not verify(q.id==44 and q.action=="local" and q.depot==14 and q.powered and not q.stores,"Outside the 22 m supply radius, inside the 36 m local view"):return false
	await pad(JOY_BUTTON_DPAD_DOWN)
	q=await inspect_relay("17-far")
	if not verify(q.id==48 and q.issue=="depot" and q.powered and q.gap>300. and not q.stock,"Distant powered depot cannot supply a remote camera"):return false
	await pad(JOY_BUTTON_X)
	if not verify(b.page=="plan" and b.context.get("design")=="depot","Review a depot where supply is missing"):return false
	await capture("18-price")
	await pad(JOY_BUTTON_B)
	return verify(b.page=="sites" and b.tab==1 and b.current().id=="48","Return to the unsupplied mast")

func exercise()->void:
	await cold()
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	starting_time=w.elapsed
	var bag:Dictionary=w.pilot.cargo.duplicate()
	var pin:Dictionary=w.pilot.pin.duplicate()
	var sites:int=w.works.sites.size()
	await tap(KEY_TAB)
	if not await pick("sites"):await close_leg(false,false);return
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	var ok:=verify(w.book.page=="sites" and w.book.tab==1 and w.book.rows.size()==2,"Two recorded relays")
	if ok:ok=await unpowered() if w.book.current().id=="43" else await distant()
	verify(not w.work.mast and not w.work.tool and w.pilot.pin==pin and w.pilot.cargo==bag and w.works.sites.size()==sites,"Browsing leaves the camera, pack, pin and sites untouched")
	await close_leg(ok,false)
