extends "res://tests/frontier/interface.gd"
## Live campaign inspectors. Start with a disposable copy of a chapter
## recorded after first_service. --blocked uses a save at a full queued
## machine instead. The shortcuts inspect first and never apply a transfer.

func _sample(label:String):
	await wait(3)
	await capture(label)
	var b=w.book
	var bounds:=Rect2(Vector2.ZERO,b.span)
	for a in b.areas:
		verify(bounds.encloses(a.rect),label+" visible "+a.id)
		if a.id in ["review_path","apply","aux"]:
			verify(a.rect.size.x>=143. and a.rect.size.y>=56.,label+" full control "+a.id)

func _focus_row(id:String)->bool:
	for step in w.book.rows.size():
		if w.book.current().id==id:return true
		await pad(JOY_BUTTON_DPAD_DOWN)
	return verify(false,"Missing panel entry "+id)

func _route()->bool:
	var b=w.book
	var d=w.freight.transit
	if not verify(not d.lines.is_empty(),"Use a chapter with a running freight line"):return false
	var first:Dictionary=d.lines.values()[0]
	b.open("dispatch")
	if not await _focus_row("stop/"+str(first.a)):return false
	await _sample("10-route")
	await tap(KEY_P)
	if not verify(b.page=="dispatch" and b.context.get("line",0)==first.id and b.tab==0,"Direct fleet shortcut"):return false
	await _sample("11-fleet")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await _sample("12-schedule")
	await pad(JOY_BUTTON_B)
	verify(b.current().id=="stop/"+str(first.a),"Return to selected origin")
	await tap(KEY_P)
	await pad(JOY_BUTTON_RIGHT_STICK)
	if not verify(not b.visible and w.pilot.pin.get("pos")==d.stops[first.b].pos,"Stick click pins receiving stop"):return false
	b.open("dispatch")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not await _focus_row("line/"+str(first.id)):return false
	await _sample("13-service")
	if not await click("review_path"):return false
	verify(not b.visible and w.pilot.pin.get("pos")==d.stops[first.b].pos,"Mouse pins the same receiving stop")
	b.close()
	return true

func _science()->void:
	var b=w.book
	b.open("research")
	await _sample("20-research")
	var entry:Dictionary=b.current()
	verify(entry.id.begins_with("tech/") and entry.details.has("terms"),"Technology display comes from the installation check")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await _sample("21-method")
	var method:Dictionary=b.current()
	if method.id.begins_with("method/"):
		var other:String=method.details.standard
		if other!="":
			var a:Dictionary=w.net.recipes[method.id.get_slice("/",1)]
			var base:Dictionary=w.net.recipes[other]
			verify(base.outputs.keys()[0]==a.outputs.keys()[0],"Compare the same product")
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	b.close()

func _grid()->void:
	var b=w.book
	b.open("grid")
	var largest:=0
	var meters:=""
	for row in b.rows:
		var bus:Dictionary=w.net.grid.networks[w.net.machines[int(row.id)].bus]
		if bus.members.size()>largest:
			largest=bus.members.size()
			meters=row.id
	if not await _focus_row(meters):return
	await _sample("30-forecast")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await _sample("31-cycle")
	await pad(JOY_BUTTON_A)
	if not verify(b.page=="loads" and b.rows.size()>0,"Inspect the grid"):return
	for i in 4:
		await _sample("32-equipment-"+str(i))
		await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await pad(JOY_BUTTON_B)
	verify(b.page=="grid" and b.current().id==meters and b.tab==1,"Retain forecast range")
	b.close()

func _blocked()->void:
	var id:=0
	for uid in w.net.machines:
		var m:Dictionary=w.net.machines[uid]
		if m.get("jobs",[]).is_empty() or m.pos.distance_to(w.actor.position)>22.:continue
		var window:Dictionary=w.net.queue_window(uid)
		if window.get("blocked",0)>0 and not window.gap.is_empty():
			id=uid
			break
	if not verify(id>0,"Use a save near a machine blocked by later inputs"):return
	var b=w.book
	var machine:Dictionary=w.net.machines[id]
	var previous:Dictionary=machine.stock.duplicate()
	var pack:Dictionary=w.pilot.cargo.duplicate()
	var count:int=machine.jobs.size()
	b.open("configure",{"id":id})
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	await _sample("40-queue")
	if not verify(b.tab==3 and b.current().id.begins_with("job/"),"Active queue first"):return
	await pad(JOY_BUTTON_RIGHT_STICK)
	if not verify(b.page=="transfer" and b.tab==1 and b.current().id=="make_room","Review space opens the relief quote"):return
	await _sample("41-quote")
	await pad(JOY_BUTTON_B)
	verify(b.page=="configure" and b.tab==3,"Return from relief to the same queue")
	await pad(JOY_BUTTON_A)
	verify(b.context.has("cancel") and count==machine.jobs.size(),"First cancel input is a request only")
	await _sample("42-confirm")
	verify(not find_box("review_path").has_area(),"Hide movement shortcuts while cancelling")
	await pad(JOY_BUTTON_X)
	verify(b.page=="transfer" and b.tab==1,"Existing queue input control")
	await pad(JOY_BUTTON_B)
	await _sample("43-return")
	if not await click("review_path"):return
	verify(b.page=="transfer" and b.current().id=="make_room","Mouse opens the same relief quote")
	verify(pack==w.pilot.cargo and previous==machine.stock and count==machine.jobs.size(),"Inspection leaves stock and orders intact")
	if b.current().get("quote",{}).is_empty():return
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_B)
	await _sample("44-space")
	await tap(KEY_P)
	verify(b.page=="inputs" and not b.rows.is_empty(),"With space made, inspect missing inputs for one order")

func exercise():
	if not images or not OS.get_environment("LF_PROFILE").begins_with("/tmp/lf-"):
		printerr("Run graphically with a disposable copy of a campaign under /tmp/lf-")
		quit(2)
		return
	await cold()
	if not verify(shell.menu.latest!="","Copy an existing chapter to quick.lfc"):finish();return
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	await wait(120)
	if "--blocked" in OS.get_cmdline_user_args():await _blocked()
	elif await _route():
		await _science()
		await _grid()
	finish()
