extends "res://tests/frontier/interface.gd"
## Start beside Hearth after fitting the optics. The local hand samples
## are depleted and the industrial seam is already covered by a miner.

func hold_scan(down:bool)->void:
	var ev:=InputEventJoypadButton.new()
	ev.button_index=JOY_BUTTON_RIGHT_SHOULDER
	ev.pressed=down
	event(ev)

func locate()->bool:
	var cargo:Dictionary=w.pilot.cargo.duplicate()
	var preferred:String=w.pilot.preferred
	var seam:bool=w.wheel.seam
	hold_scan(true)
	await wait(21)
	for step in w.wheel.options.size():
		if w.wheel.options[w.wheel.index]=="ore":break
		await pad(JOY_BUTTON_DPAD_RIGHT)
	if not verify(w.wheel.visible and w.wheel._stock.has("ore"),"Stored iron on scanner"):return false
	await capture("01-scanner")
	await pad(JOY_BUTTON_Y)
	hold_scan(false)
	await wait(8)
	if not verify(w.book.visible and w.book.page=="sources" and w.book.context.item=="ore","Stock search without pulsing"):return false
	if not verify(w.pilot.preferred==preferred and w.wheel.seam==seam and w.wheel.pressed_at<0,"Preserve mineral selection"):return false
	await capture("02-sources")
	var previous:=-1.
	var depot:=0
	var total:=0
	for row in w.book.rows:
		var id:=int(row.id)
		if not verify(id in w.works.sites and row.verb=="Mark on visor","Only mark distant sources"):return false
		var site:Dictionary=w.works.sites[id]
		var distance:float=site.pos.distance_to(w.actor.position)
		print("SOURCE  ",row.name,"  ",row.note,"  ",row.readout)
		if not verify(distance>=previous and distance<300.,"Nearby stock in distance order"):return false
		total+=w.ops.stock(id).get("ore",0)
		if site.kind=="depot":depot=id
		previous=distance
	if not verify(depot and total==w.wheel._stock.ore.qty,"Depot and mine quantities"):return false
	if not await pick(str(depot)):return false
	if not verify(not w.book.visible and w.pilot.cargo==cargo and w.pilot.pin.get("site")==depot,"Mark distant stock without transferring it"):return false
	if not await reload():return false
	if not verify(w.pilot.pin.get("site")==depot and w.pilot.pin.pos==w.works.sites[depot].pos,"Stock pin retained"):return false
	var p:Vector3=w.works.sites[depot].pos
	if w.actor.comfortable and not await exit_hearth():return false
	if not await walk(surface(Vector3(30,0,-20)),.6):return false
	# Kestrel may park either side of the fuel receiver on the ice run.
	# Enter by the south aisle instead of walking through the vehicle bay.
	if not await walk(surface(Vector3(136,0,49)),1.):return false
	if not await walk(surface(Vector3(159,0,49)),.6):return false
	if not await walk(surface(p+Vector3(-6,0,6)),.6):return false
	await tap(KEY_TAB)
	if not await pick("locator"):return false
	await type_query("breccia")
	if not verify(w.book.current().id=="ore","Search stored components by name"):return false
	await capture("03-stored")
	await pad(JOY_BUTTON_A)
	if not await pick(str(depot)):return false
	if not verify(w.book.page=="transfer" and w.book.current().id=="stack/ore","Focus requested stack in physical hold"):return false
	await pad(JOY_BUTTON_A)
	if not verify(w.pilot.cargo.get("ore")==1,"Pick up one ore in person"):return false
	await close_pages()
	key(KEY_G,true)
	await wait(20)
	await tap(KEY_1)
	await tap(KEY_F)
	key(KEY_G,false)
	await wait(8)
	if not verify(w.book.visible and w.book.page=="sources" and w.book.current().id==str(depot),"Keyboard finds nearby hold first"):return false
	await capture("04-hold")
	await close_pages()
	var sample:Dictionary=await survey("ore")
	if not verify(not sample.is_empty() and sample.pos.distance_to(w.actor.position)>3000. and "Find stock" in w.visor.sub,"Mineral returns stay separate, nearby stock hinted"):return false
	await capture("05-minerals")
	await tap(KEY_I)
	for i in w.book.rows.size():
		if w.book.current().id=="stack/ore":break
		await tap(KEY_D)
	if not verify(w.book.current().id=="stack/ore","Select iron in the pack"):return false
	await tap(KEY_X)
	if not verify(w.book.current().aux.begins_with("Confirm"),"Review physical drop"):return false
	await tap(KEY_X)
	await close_pages()
	var cache:int=w.caches.keys().back()
	if not verify(cache in w.caches and w.caches[cache].stock.get("ore")==1,"Drop a physical iron case"):return false
	await tap(KEY_I)
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not await pick("locator"):return false
	await type_query("breccia")
	await pad(JOY_BUTTON_X)
	if not verify(w.book.page=="plan","Plan from stock finder"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await pad(JOY_BUTTON_X)
	if not verify(w.book.page=="sources" and w.book.current().id==str(cache),"Find exact case from component list"):return false
	await pad(JOY_BUTTON_X)
	if not verify(w.pilot.pin.get("id")==cache,"Pin local case"):return false
	hold_scan(true)
	await wait(20)
	await pad(JOY_BUTTON_Y)
	hold_scan(false)
	await wait(8)
	if not await pick(str(cache)):return false
	await pad(JOY_BUTTON_A)
	return verify(w.pilot.pin.is_empty() and not w.caches.has(cache) and w.pilot.cargo.get("ore")==1,"Recover case and clear pin")

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await locate(),false)
