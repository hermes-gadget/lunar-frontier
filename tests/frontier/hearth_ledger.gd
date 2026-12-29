extends "res://tests/frontier/field_drawings.gd"
## Paid sandbox. Seed the kit and corridor once, then check the gas, not
## just the parts list, across a move, an extension and a saved receipt.
const H01:=preload("res://tests/frontier/commission.gd").H01
const BRIDGE:={"kind":"corridor","pos":Vector3(0.,1.5,-45.),"yaw":0,"color":0}
var kit:Dictionary

func _install_home()->bool:
	var id:int=w.next_id
	var issue:String=w.works.place([H01])
	if not verify(not issue,"Install in sandbox   "+issue):return false
	home=id
	await wait(31)
	return verify(w.hab.seal_stage(home)==4 and not w.commission.pending,"Sandbox skips the installation steps")

func _quote(complete:bool)->void:
	var plan:Dictionary=w.works.salvage_plan([home])
	var amt:float=w.hab.zones[home].air+w.hab.state[home].reserve+w.hab.state[home].chamber
	print("H01   ",amt," u     parts ",plan.cost,"     stored ",plan.stock)
	verify(plan.error.is_empty() and not plan.cost.has("cartridge"),"No second cartridge in the shell bill")
	verify(plan.stock.get("cartridge",0)==int(complete),"Only complete paid gas is recoverable")
	verify(is_equal_approx(plan.hearth_vent,0. if complete else amt),"Exact notice of unrecoverable air")

func _service()->bool:
	await face(H01.pos+Vector3.UP)
	await wait(6)
	if not verify(w._dock==home,"At the ramp console"):return false
	for value in [1.,0.]:
		var ev:=InputEventJoypadMotion.new()
		ev.axis=JOY_AXIS_TRIGGER_RIGHT
		ev.axis_value=value
		event(ev)
		await wait(5)
	if not verify(w.book.visible and w.book.subject()==home,"Inspect Hearth with the right trigger"):return false
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	return await _row("remove")

func _review(label:String,keep:=false)->bool:
	w.work.select("selection")
	if not await target(home):return false
	await tap(KEY_E)
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(w.book.visible and w.book.current().id=="delete" and w.work.selection==[home],"Review the shell alone"):return false
	verify(w.book.current().note=="1 piece","Singular salvage caption")
	verify((w.book.current().readout=="AIR LOSS")==keep,"Clear advance notice in selection")
	await _sheet(label)
	if keep:
		await close_pages()
		if w.work.tool!="":await tap(KEY_ESCAPE)
		return true
	await pad(JOY_BUTTON_A)
	if not verify(w.book.page=="change" and w.book.current().id=="cancel","Review the recovered cartridge safely"):return false
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await pad(JOY_BUTTON_A)
	await wait(35)
	if w.work.tool!="":await tap(KEY_ESCAPE)
	return verify(not w.works.sites.has(home),"Recover the selected shell")

func _instant()->bool:
	w.work.select("dismantle")
	if not await target(home):return false
	verify(w.work.title.contains("Vent 236.0"),"Instant dismantle warns before the trigger")
	await capture("12b-dismantle")
	await tap(KEY_Q)
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not await _row("undo"):return false
	verify(w.book.current().details.ids==[home],"The last paid shell selected for Undo")
	await _sheet("12c-undo")
	await close_pages()
	if w.work.tool!="":await tap(KEY_ESCAPE)
	return true

func _paid()->bool:
	var quote:Dictionary=w.works.proposal([H01,BRIDGE])
	if not verify(not quote.error and not w.unlimited,"Paid H01 and extension   "+quote.error):return false
	kit=quote.cost.duplicate()
	w.pilot.cargo=kit.duplicate()
	if not await _install_home():return false
	_quote(true)
	if not await _review("10-full"):return false
	verify(w.pilot.cargo==kit and is_zero_approx(w.hab.vented),"Unspent kit and gas returned once")
	if not await _install_home():return false
	var tube:int=w.next_id
	var issue:String=w.works.place([BRIDGE])
	if not verify(not issue and not w.pilot.cargo,"Pay the corridor from the same pack   "+issue):return false
	if not await _service():return false
	verify(w.book.current().description.contains("bottle 300"),"Full reserve when the job is quoted")
	await _sheet("11-service")
	await pad(JOY_BUTTON_A)
	await wait(600)
	if not verify(w.hab.zones[tube].air==64. and w.hab.inspect(home).safe,"Fill the empty extension with real gas"):return false
	await pad(JOY_BUTTON_A)
	if not verify(w.works.sites.has(home) and w.book.page=="change" and w.book.current().id=="cancel" and w.book.rows[1].name=="Confirm venting","A changing recovery quote cannot bypass the warning"):return false
	verify(w.book.message==w.book.Change.AIR_CHANGED and str(w.book.context.summary).contains("236"),"Explain the new amount before the next choice")
	await capture("12-changed")
	await close_pages()
	if not verify(not w.works.dismantle(tube),"Take down the empty extension"):return false
	await wait(22)
	_quote(false)
	if not await _instant():return false
	# Earlier instant commissioning left the startup pack in the bill.
	w.works.bills[home].cartridge=1
	if not await reload():return false
	if "--large" in OS.get_cmdline_user_args():w.book.interface_scale=1.25
	_quote(false)
	if not await _review("13-partial",true) or not await _service():return false
	if not await click("apply"):return false
	if not verify(w.works.sites.has(home) and w.book.page=="change" and str(w.book.context.summary).contains("vent 236.0"),"Review exact gas loss before confirming"):return false
	verify(w.book.current().id=="cancel" and w.book.rows[1].name=="Confirm venting","Safe default on the fresh estimate")
	await wait(5)
	await capture("14-vent")
	if images:
		var cancel:=find_box("row/cancel")
		var confirm:=find_box("row/confirm")
		var screen:=Rect2(Vector2.ZERO,w.book.span)
		verify(cancel.has_area() and confirm.has_area() and not cancel.intersects(confirm) and screen.encloses(cancel) and screen.encloses(confirm),"Both distinct choices fit in view")
	if not await click("row/confirm"):return false
	await wait(35)
	if not verify(not w.works.sites.has(home),"Mouse confirmation on Service"):return false
	var total:float=w.hab.vented+w.pilot.cargo.get("cartridge",0)*w.hab.START_AIR
	print("After decommissioning   ",w.hab.vented," vented  ",w.pilot.cargo.get("cartridge",0)," cartridge(s)   ",total," u accounted for")
	verify(not w.pilot.cargo.has("cartridge") and is_equal_approx(total,w.hab.START_AIR),"The spent pack cannot be refunded on an old save")
	var before:Dictionary=w.pilot.cargo.duplicate()
	var id:int=w.next_id
	verify(w.works.place([H01]).contains("Need") and before==w.pilot.cargo and id==w.next_id,"A fresh pack is needed for another home")
	return true

func _free()->bool:
	# Defensively change the mode flag around a restore, as in the refit
	# tests. A paid kit cannot be created by salvaging a free installation.
	var before:Dictionary=w.pilot.cargo.duplicate()
	w.unlimited=true
	if not await _install_home():return false
	w.unlimited=false
	if not await reload():return false
	_quote(false)
	return verify(not w.works.dismantle(home) and before==w.pilot.cargo,"No material or bottled gas from a free build")

func exercise()->void:
	await cold()
	seed(48211)
	if not await fresh(1):finish();return
	w=shell.world
	if "--large" in OS.get_cmdline_user_args():w.book.interface_scale=1.25
	w.actor.warp(Vector3(0.,.1,-22.9),0.,0.)
	await wait(120)
	if not await _paid() or not await _free():
		verify(false,"Finish the H01 receipt check   "+w.prompt+"   "+w.book.message)
		await capture("failed")
	finish()
