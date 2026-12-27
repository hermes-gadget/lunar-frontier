extends "res://tests/frontier/shadow_shift.gd"
## Build a hauler out of the same yard used to manufacture Kestrel. Every
## station takes its queue from the drive kit pinned on the Freight page.
var local_stop:=0
var far_stop:=0

func stations()->bool:
	rig()
	local_stop=w.works.nearest("terminal",w.freight.trail.front())
	far_stop=w.works.nearest("terminal",w.freight.trail.back())
	return verify(local_stop and far_stop and local_stop!=far_stop,"Find both exchanges on a saved survey")

func track_kit()->bool:
	if not await stroll(18,-10):return false
	for k in ["plate","seal"]:
		if w.pilot.cargo.get(k,0)>0 and not await cargo(store,k,w.pilot.cargo[k],false):return false
	await tap(KEY_TAB)
	if not await pick("dispatch") or not await pick("stop/"+str(local_stop)):return false
	if not await pick("kit"):return false
	await capture("142-remote-drive")
	if not await pick("bill"):return false
	var target:Dictionary=w.works.target_items(w.pilot.checklist)
	if not verify(target=={"hauler":1},"Pin single Tern kit"):return false
	await close_pages()
	var stock:Dictionary=w.works.workshop_stock(w.actor.position)
	var plan:Dictionary=w.net.plan_bundle(target,w.era(),stock.total)
	print("TERN  ",stock.total,"  NEED ",plan.missing,"  PLAN ",plan.runs)
	return true

func schedule()->bool:
	if not await stroll(5,-10) or not await queue_at(furnace,"143-metals"):return false
	if not await stroll(5,-6) or not await queue_at(press_id,"144-stock"):return false
	if not await stroll(18,-10) or not await queue_at(mill,"145-drive"):return false
	account("DRIVE KIT")
	return await reload()

func make_drive()->bool:
	for i in 8:
		if not await rest("5"):return false
		account("RUN")
		if w.ops.stock(store).get("hauler",0)>0:break
		if w.pilot.reserve<=735.:break
	return verify(w.ops.stock(store).get("hauler",0)==1,"Completed drive kit on the belt")

func exercise():
	if not await join_campaign() or not stations():finish();return
	var args:=OS.get_cmdline_user_args()
	if not "--scheduled" in args and (not await track_kit() or not await schedule()):
		await close_leg(false);return
	await close_leg("--quote" in args or await make_drive())
