extends "res://tests/frontier/life_support.gd"
## Load local production for the first remote mine. The destination has
## no depot, power line or spare parts until the player delivers them.

func order_batch(id:int,k:String,runs:int,shot:="")->bool:
	if not await inspect_station(id) or not await pick("config"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	for i in runs-1:await tap(KEY_RIGHT)
	var m:Dictionary=w.net.machines[id]
	if not verify(w.book.quantity()==runs and w.book.tab==1,"Set %d × %s"%[runs,k]):return false
	if not await pick(k):return verify(false,"Process available · "+k)
	if shot!="":await capture(shot)
	if not verify(not m.jobs.is_empty() and m.jobs[-1].recipe==k and m.jobs[-1].total>=runs,"Order "+k+"  "+w.book.message):return false
	await close_pages()
	return true

func stockroom()->bool:
	var p:Vector3=w.works.sites[home].pos
	if not await walk(surface(p+Vector3(27,0,16)),.65):return false
	if not await walk(yard(Vector3(-11,0,-13)),.8):return false
	if not await stroll(-7,-10) or not await stroll(6,-10):return false
	return true

func send_frames()->bool:
	if not await stockroom():return false
	if not await walk(yard(Vector3(5,0,-4)),1.5,false):return false
	if not await order_batch(press_id,"press",12,"108-structural"):return false
	if not await stroll(5,-10):return false
	if not await cargo(store,"ore",10):return false
	if not await craft("wire",7) or not await craft("plate",3):return false
	if not await stroll(5,-10) or not await stroll(-8,-10):return false
	if not await walk(surface(Vector3(138,0,18)),.8):return false
	if not await walk(surface(Vector3(45,0,-68)),.8):return false
	if not await harvest("basalt",4) or not await craft("cable",1):return false
	if not await harvest("silica",2) or not await craft("glass",1):return false
	if not await harvest("silica",2) or not await craft("cell",1):return false
	print("SUPPLY  ",w.actor.position,"  ",w.pilot.cargo,"  ",w.pilot.load_kg())
	if not await walk(yard(Vector3(-11,0,6)),.8):return false
	if not await stroll(-11,-10) or not await stroll(6,-10):return false
	if not await cargo(store,"basalt",3,false):return false
	return true

func exchange()->bool:
	for i in 8:
		if w.net.machines[store].stock.get("frame",0)>=12:break
		if not await rest("1"):return false
	account("FRAMES")
	if not await cargo(store,"frame",3):return false
	if not await stroll(-9,-11):return false
	if not await place("terminal",yard(Vector3(-7,0,-25)),0,"109-landing"):return false
	var port_id:=last_id
	print("STOP  ",w.works.sites[port_id].pos," depot spacing ",w.works.sites[port_id].pos.distance_to(w.works.sites[store].pos))
	if not await wire("power",port_id,bank):return false
	await tap(KEY_ESCAPE)
	await wait(45)
	if not await stroll(-9,-18):return false
	if not await inspect_station(port_id):return false
	if not await pick("kit"):return verify(false,"Look up Tern costs before committing")
	await capture("110-drive-kit")
	if not verify(w.book.page=="plan" and w.book.context.item=="hauler","Drive kit before commissioning"):return false
	await close_pages()
	if not await stroll(-9,-11) or not await stroll(6,-10):return false
	if not await cargo(store,"frame",9):return false
	var needs:={"plate":6,"wire":16,"cable":1,"frame":9,"glass":2,"silica":1,"cell":1}
	print("FIELD STOCK  ",w.pilot.cargo,"  kg ",w.pilot.load_kg())
	for k in needs:
		if not verify(w.pilot.cargo.get(k,0)>=needs[k],"Remote mine stock "+k):return false
	if not await stroll(-9,-11):return false
	return await reload()

func exercise():
	if not await join_campaign():finish();return
	rig()
	var args:=OS.get_cmdline_user_args()
	if not "--stocks" in args and not await send_frames():
		await close_leg(false)
		return
	if "--through-stock" in args:await close_leg(true)
	else:await close_leg(await exchange())
