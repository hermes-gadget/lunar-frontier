extends "res://tests/frontier/field_drawings.gd"
## Private, unmodified Frost Basin Manual 06. At 1943 seconds this is
## the stranded pilot at the ice. At 2144 seconds it is Water and Air
## back at home. Exercise the actual scanner, atlas and programme.
var unlocked:=false

func _map_kit()->bool:
	if not images:
		await tap(KEY_K)
		return true
	await wait(4)
	var area:=Rect2()
	for zone in w.map.areas:
		if zone.id=="mining":area=zone.rect
	if not verify(area.has_area(),"Visible kit action"):return false
	for rect in w.map.areas:
		if rect.id!="mining" and not verify(not area.intersects(rect.rect),"Kit clear of "+rect.id):return false
	for down in [true,false]:
		var event_mouse:=InputEventMouseButton.new()
		event_mouse.button_index=MOUSE_BUTTON_LEFT
		event_mouse.position=root.get_final_transform()*(area.get_center()*w.map.units)
		event_mouse.global_position=event_mouse.position
		event_mouse.pressed=down
		event_mouse.factor=1.
		event(event_mouse)
		await wait(3)
	return true

# A field job is still running in the post-arrival save. Compare the
# submitted parts and all of its owed outputs across the live review.
func inventory()->Dictionary:
	var result:Dictionary=w.pilot.cargo.duplicate()
	if not w.ops.forge.is_empty():
		var job:Dictionary=w.ops.forge
		w.works.Supply.add(result,w.net.recipes[job.key].outputs,job.remaining)
	return result

func at_ice()->bool:
	if not verify(w._resource.get("item")=="ice" and w._resource.kind=="seam","Looking at the ice seam"):return false
	await capture("01-ice")
	if not verify("Mining kit" in w.prompt and "Surface miner" in w.detail and "04" in w.detail,"Machine and era at the seam"):return false
	var prior:Dictionary=w.pilot.cargo.duplicate()
	await pad(JOY_BUTTON_X)
	if not verify(w.book.page=="seam" and w.book.visible and w.book.current().verb=="See unlock","Interact opens the correct kit"):return false
	await _sheet("02-gated")
	await pad(JOY_BUTTON_A)
	if not verify(w.book.page=="orders" and w.book.tab==2 and w.book.current().id=="3","Point to Water and Air"):return false
	await close_pages()
	return verify(not w.book.visible and w.pilot.cargo==prior and w.mining_t==0.,"No time spent drilling with the wrong tool")

func haul()->bool:
	var b=w.book
	var seen:Dictionary=w.pilot.visited.duplicate()
	var cargo:=inventory()
	var list:Dictionary=w.pilot.packing.duplicate()
	await tap(KEY_TAB)
	if not await pick("orders"):return false
	for i in 2:await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not await pick("3") or not await _row("ice"):return false
	if not verify(b.page=="haul" and b.current().verb=="Scan seams" and b.current().aux=="Mining kit","Survey or prepare, before travelling"):return false
	var price:Dictionary=b.current().details.haul
	print("ICE   ",price.unit,"   Requested    ",price.qty)
	verify(price.unit.era==3 and not price.unit.hand and "Surface miner" in b.current().note,"Declare method before travelling")
	verify(("Era 04" in b.current().note)!=unlocked,"Show the unlock only when required")
	await _sheet("10-price")
	await pad(JOY_BUTTON_X)
	if not verify(b.page=="seam" and b.current().id=="kit/portable","Open short shift from estimate"):return false
	var q:Dictionary=b.current().details.quote
	verify(q.parts=={"plate":3,"wire":5,"frame":2,"silica":1,"cell":1},"One miner, bank, cable and charged cell")
	verify(q.ready==unlocked and q.reserve>0.9 and q.unit.kw<q.max_kw,"Powered bill, gated by machine era")
	await _sheet("11-short")
	if not await click("aux"):return false
	if not verify(b.page=="plan" and not b.has_amount() and b.current().details.goals==q.parts,"Complete parts and no quantity multiplier"):return false
	await capture("12-price")
	await pad(JOY_BUTTON_B)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await _sheet("13-mine")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await _sheet("14-grid")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await _sheet("15-machine")
	if not verify(w.pilot.packing==list,"Review leaves the saved packing list alone"):return false
	if not verify(inventory()==cargo,"Review transfers no materials"):return false
	if not verify(w.pilot.visited==seen,"Review charts no sites"):return false
	await pad(JOY_BUTTON_B)
	if not verify(b.page=="haul" and b.current().id=="ice","Return to original material"):return false
	await pad(JOY_BUTTON_A)
	await wait(25)
	return verify(not b.visible and w.pulse>0. and w.wheel.seam and w.returns.front().item=="ice","Real industrial survey")

func atlas()->bool:
	var m=w.map
	var b=w.book
	await capture("20-signal")
	await tap(KEY_M)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await pad(JOY_BUTTON_A)
	var pin:Dictionary=w.pilot.pin.duplicate()
	var center:Vector2=m.origin
	if not verify(m.visible and m.layer==0 and m.cursor==0 and m.survey_item()=="ice","Select seam on the map"):return false
	verify("Surface miner" in m.rows[0].method and ("04" in m.rows[0].method)!=unlocked,"Method follows current era")
	await capture("21-map")
	await pad(JOY_BUTTON_LEFT_STICK)
	if not verify(b.visible and b.page=="seam" and not m.visible,"Controller opens map kit"):return false
	await pad(JOY_BUTTON_B)
	if not verify(m.visible and m.cursor==0 and m.origin==center and w.pilot.pin==pin and not b.visible,"Return to same selected pin and camera"):return false
	if not await _map_kit():return false
	if not verify(b.visible and b.page=="seam","Open kit from the same pin"):return false
	if unlocked:
		var req:Dictionary=b.current().details.quote.combined
		var pack:=inventory()
		await pad(JOY_BUTTON_A)
		if not verify(b.page=="packing" and w.pilot.packing==req and inventory()==pack,"Only the list changes"):return false
		await capture("22-list")
		await pad(JOY_BUTTON_B)
		if not verify(b.current().verb=="Open list","Already packed plans are reusable"):return false
		await pad(JOY_BUTTON_A)
		verify(w.pilot.packing==req,"Opening again adds no duplicate")
		await pad(JOY_BUTTON_B)
		if not await _row("install"):return false
		await pad(JOY_BUTTON_A)
		if not verify(not b.visible and not m.visible and w.work.kind=="digger","Start the actual projection"):return false
		await capture("23-project")
		await tap(KEY_ESCAPE)
		if not await reload():return false
		if not verify(w.pilot.packing==req and w.pilot.pin.get("id")==pin.id,"Persist packing and pin"):return false
	else:
		await pad(JOY_BUTTON_B)
		await pad(JOY_BUTTON_B)
	key(KEY_G,true)
	await wait(23)
	await capture("24-wheel")
	key(KEY_G,false)
	await wait(8)
	return true

func exercise():
	await cold()
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	unlocked=w.career.era==3
	if not verify(w.world_seed==798855 and w.career.era in [2,3],"Pilot Water and Air checkpoints"):finish();return
	w.book.interface_scale=1.25 if OS.get_cmdline_user_args().has("--large") else 1.10
	await wait(56)
	if (not unlocked and not await at_ice()) or not await haul() or not await atlas():
		print("SEAM   ",w.book.page,"   ",w.book.tab,"   ",w.book.current().get("id"),"   ",w._resource.get("item"),"  ",w.prompt)
		await capture("failure")
		verify(false,"Complete the mining trip")
	finish()
