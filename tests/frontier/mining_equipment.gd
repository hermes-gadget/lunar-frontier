extends "res://tests/frontier/seam_trip.gd"
## Public clean-profile coverage for the planner. All returns are obtained
## through the scanner. No campaign saves or inventory fixtures needed.
func check_return(key:String)->bool:
	var d:=await survey(key,true)
	if not verify(d.kind=="seam" and d.item==key,"Permanent "+key):return false
	await tap(KEY_M)
	await pad(JOY_BUTTON_DPAD_DOWN)
	var m=w.map
	var b=w.book
	if not verify(m.visible and m.survey_item()==key and m.rows.front().method==b.Seam.method(w,key),"Read the correct extraction method"):return false
	if key=="zircon":await capture("10-lens")
	if not await _map_kit():return false
	var expected:="gallery" if w.net.extractor_for(key)=="bore" else "portable"
	if not verify(b.page=="seam" and b.current().id=="kit/"+expected,"Loadout for "+key):return false
	var price:Dictionary=b.current().details.quote
	verify(price.ready and price.kg>0. and price.packed<=price.kg,"Real load weight")
	if key=="zircon":
		await _sheet("11-borer")
		if not verify(price.spec["design/battery"]==2 and price.unit.pace==75 and price.unit.kw<price.max_kw,"Price slower drive with dual power"):return false
		await pad(JOY_BUTTON_X)
		if not verify(b.page=="plan" and b.current().details.goals==price.parts,"Real parts list"):return false
		await pad(JOY_BUTTON_A)
		await pad(JOY_BUTTON_B)
		await pad(JOY_BUTTON_A)
		if not verify(b.page=="packing" and w.pilot.packing==price.combined,"Use the gallery kit"):return false
		await pad(JOY_BUTTON_B)
	elif key=="ore":
		await _sheet("12-manual")
		if not verify(price.unit.hand and m.rows[0].method=="Hand mining","Can mine without a machine"):return false
	await pad(JOY_BUTTON_B)
	if not verify(m.visible and m.cursor==0,"Map selection preserved"):return false
	await pad(JOY_BUTTON_B)
	return true

func manual_start()->bool:
	var carry:Dictionary=w.pilot.cargo.duplicate()
	var count:int=w.net.machines.size()
	for ore in ["ore","silica","basalt","ice","sulphur","ilmenite","nickel","zircon"]:
		if not await check_return(ore):return false
	if not verify(w.pilot.cargo==carry and count==w.net.machines.size(),"No paid goods or installed machines during preview"):return false
	var tracked:Dictionary=w.works.target_items(w.pilot.checklist)
	if not verify(tracked==w.works.packing_bill(w.pilot.packing) and tracked.has("controller"),"Kit plan unpacks the right recipes"):return false
	if not await reload():return false
	return verify(w.works.target_items(w.pilot.checklist)==tracked and w.works.packing_bill(w.pilot.packing)==tracked,"Keep combined parts after quick restore")

func exercise():
	await cold()
	seed(48211)
	if not await fresh(1):finish();return
	w=shell.world
	w.book.interface_scale=1.25
	if not await manual_start():
		print("KIT    ",w.book.page,"  ",w.book.current().get("id"),"   ",w.pilot.packing)
		await capture("failure")
		verify(false,"Survey all eight in paid sandbox")
	finish()
