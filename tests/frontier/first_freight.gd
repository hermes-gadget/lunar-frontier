extends "res://tests/frontier/field_drawings.gd"
## Frost Basin pilot Manual 06 at 3,391 s, before building either stop.
## Use --service with the standard journey's service checkpoint.
func _inspect()->bool:
	var b=w.book
	var pack:Dictionary=w.pilot.cargo.duplicate()
	var list:Dictionary=w.pilot.packing.duplicate()
	await tap(KEY_TAB)
	if not await pick("orders") or not await _row("freight"):return false
	var e:Dictionary=b.current()
	print("FREIGHT   ",e.details)
	await _sheet("10-qualification")
	if "--service" in OS.get_cmdline_user_args():
		if not verify(e.details.line>0 and e.details.trips>0 and e.readout=="DONE","Actual first freight receipt"):return false
		var dispatcher=w.freight.transit
		var vehicle:Dictionary=dispatcher.vehicles(e.details.line)[0]
		var run:Dictionary=dispatcher.lines[e.details.line]
		if not verify(e.details.origin==dispatcher.label(run.b if vehicle.mode=="return" else run.a),"Match the first Tern's direction"):return false
		await pad(JOY_BUTTON_A)
		await _sheet("11-line")
		if not verify(b.page=="dispatch" and b.context.get("line")==e.details.line,"Existing service opens directly"):return false
		await pad(JOY_BUTTON_B)
		return verify(b.current().id=="freight","Back to qualification")
	if not verify(e.verb=="Route kits" and e.aux=="Tern guide","Offer both a bill and a recorded drive"):return false
	await pad(JOY_BUTTON_X)
	if not verify(b.page=="reference" and b.current().id=="tern","Read the Tern article"):return false
	await _sheet("12-tern")
	await pad(JOY_BUTTON_A)
	await _sheet("13-recorder")
	await pad(JOY_BUTTON_B)
	if not verify(b.current().id=="freight","Back to the same objective"):return false
	await pad(JOY_BUTTON_DPAD_UP)
	if not verify(b.current().id=="crew/1" and "Control room" in b.current().description,"Laboratory lists real interiors"):return false
	await _sheet("14-sam")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	if not verify(b.page=="dispatch" and b.current().id=="kitlist/terminal","Tern starter on the Freight desk"):return false
	await _sheet("15-first-service")
	await pad(JOY_BUTTON_DPAD_DOWN)
	if not verify(b.current().id=="kitlist/station","Rail path alongside recorded roads"):return false
	await _sheet("16-rail")
	await pad(JOY_BUTTON_X)
	if not verify(b.page=="reference" and b.current().id=="rail","Open the rail article from the kit"):return false
	await pad(JOY_BUTTON_B)
	await pad(JOY_BUTTON_A)
	if not verify(b.page=="packing" and b.current().id=="example/rail","See the rail bill"):return false
	await _sheet("17-first-track")
	await pad(JOY_BUTTON_B)
	await pad(JOY_BUTTON_DPAD_UP)
	await pad(JOY_BUTTON_A)
	if not verify(b.page=="packing" and b.current().id=="example/tern","See the Tern bill"):return false
	await _sheet("18-first-trip")
	if not verify(list==w.pilot.packing and w.pilot.cargo==pack,"All previews leave list and cargo alone"):return false
	await pad(JOY_BUTTON_A)
	await _sheet("19-packing")
	if not verify(w.pilot.packing.get("design/terminal",0)>=2 and w.pilot.packing.get("design/depot",0)>=2 and w.pilot.packing.get("item/hauler",0)>=1,"Reserve two loaded stops and a drive kit"):return false
	var actual:Dictionary=w.pilot.packing.duplicate()
	await pad(JOY_BUTTON_B)
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_A)
	if not verify(actual==w.pilot.packing and w.pilot.cargo==pack and b.page=="packing","Open list without duplication"):return false
	await close_pages()
	if not await reload():return false
	return verify(actual==w.pilot.packing and w.pilot.cargo==pack,"Packing list survives save")

func exercise():
	await cold()
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	w.book.interface_scale=1.25 if "--large" in OS.get_cmdline_user_args() else 1.1
	await wait(30)
	if not await _inspect():
		print("LEDGER   ",w.book.page,"  ",w.book.current().get("id"),"   ",w.career.era,"   ",w.freight.transit.trips)
		await capture("failure")
		verify(false,"First freight checklist")
	finish()
