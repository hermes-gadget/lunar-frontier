extends "res://tests/frontier/room_desk.gd"
## Controlled pressure fault and a second independent supply path in
## the furnished sandbox. Only the opening gas levels and test inventory
## are seeded. The operator pays through the real station interface.
const Support:=preload("res://scripts/frontier/ui/crew_support.gd")

func interrupt_air()->void:
	var current:Dictionary=w.hab.zones[room]
	var plant:Dictionary=w.hab.state[home]
	w.hab.vented+=plant.reserve+current.air-50.
	plant.reserve=0.
	current.air=50.
	w.career.refresh(w,true)

func open_service()->bool:
	await tap(KEY_TAB)
	if not await pick("orders"):return false
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	for i in w.book.rows.size():
		if w.book.current().id=="design/bunk":return true
		await pad(JOY_BUTTON_DPAD_DOWN)
	return verify(false,"Berth in the crew list")

func circulate()->void:
	var h:Dictionary=w.hab.inspect(room)
	print("SUPPLY  ",h.fill_time," s plus commissioning check   ·   reserve ",h.reserve,"   ·   lock allowance ",h.lock_air)
	await wait(ceili(h.fill_time*60.)+160)

func exercise_supply()->bool:
	var b=w.book
	interrupt_air()
	w.pilot.cargo={"oxygen_pack":1}
	w.actor.warp(w.works.sites[home].pos+Vector3(18.,3.,0.))
	await wait(38)
	if not verify(w.career.housing.blocked_at.get("bunk")==berth and not w.career.staff_ok,"Find this room’s existing furniture"):return false
	if not await open_service():return false
	var state:Dictionary=b.current()
	if not verify(state.verb=="Plan gas" and state.aux=="Mark Hearth" and state.details.count==0,"An oxygen cartridge cannot fill a pressure circuit"):return false
	await pad(JOY_BUTTON_X)
	if not verify(not b.visible and w.pilot.pin.get("site")==home and w.pilot.pin.pos==w.hab.entry(home),"Point to the ramp without granting remote access"):return false
	w.actor.warp(w.hab.inside(home),0.,0.)
	w.pilot.cargo.cartridge=1
	await wait(40)
	if not await open_service():return false
	if not verify(b.current().verb=="Air reserve","Use the spare at the local station"):return false
	await pad(JOY_BUTTON_A)
	if not verify(b.page=="station" and b.subject()==home and b.current().id=="air" and b.current().aux=="Use cartridge","Focus reserve at the correct Hearth"):return false
	await pad(JOY_BUTTON_X)
	if not verify(w.pilot.cargo=={"oxygen_pack":1} and w.hab.state[home].reserve>0.,"Spend only the gas cartridge"):return false
	var moving:=Support.condition(w,"bunk")
	verify(moving.get("filling",false) and not moving.plan,"No repeat order during filling")
	await close_pages()
	await circulate()
	verify(w.career.staff_ok and Support.condition(w,"bunk").is_empty(),"Retire the alert after pressure recovers")
	interrupt_air()
	var at:Vector3=w.works.sites[home].pos+Vector3.RIGHT*13.
	var pump:int=w.works._install({"kind":"tank","pos":at,"yaw":0,"color":0})
	verify(w.net.deposit(pump,"air",2)==2,"Charge a partial reservoir")
	var partial:=Support.condition(w,"bunk")
	verify(partial.get("pump")==pump and partial.needed==1 and partial.plan,"A 200 unit tank alone cannot cover a 224 unit shortfall")
	verify(w.net.deposit(pump,"air",1)==1,"Supply the balance")
	await wait(28)
	if not await open_service():return false
	if not verify(b.current().verb=="Air reserve" and b.current().details.get("pump")==pump,"Prefer the charged tank already on site"):return false
	await pad(JOY_BUTTON_A)
	if not verify(b.current().verb=="Pump air","Direct fill from the site tank"):return false
	await pad(JOY_BUTTON_A)
	await close_pages()
	await circulate()
	verify(w.career.staff_ok and not w.net.machines[pump].stock.has("air") and w.pilot.cargo=={"oxygen_pack":1},"Second recovery pays with tank contents")
	return true

func exercise():
	await cold()
	seed(48211)
	if await fresh(2):
		w=shell.world
		if not await build_house() or not await exercise_supply():
			print("STOP  ",w.book.page," ",w.book.current().get("id")," ",w.career.housing.blocked," ",w.hab.inspect(home))
			verify(false,"Use both reserve options")
	finish()
