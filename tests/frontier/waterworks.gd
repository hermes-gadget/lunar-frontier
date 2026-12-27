extends "res://tests/frontier/treatment.gd"
## Real fluid ports in the mixed press yard. Keep local wash water for
## bottling, then pipe the excess into electrolysis and the precision cell.
var wash:=0
var stack_id:=0

func build_station()->bool:
	if not await stroll(6,-22) or not await stroll(18,-21):return false
	if not await place("purifier",yard(Vector3(18,0,-27)),0,"130-wash"):return false
	wash=last_id
	if not await place("electrolyser",yard(Vector3(27,0,-27)),0,"131-stack"):return false
	stack_id=last_id
	if not await wire("power",store,wash) or not await wire("power",wash,stack_id):return false
	await tap(KEY_ESCAPE)
	if not await order_batch(wash,"purifier",2) or not await order_batch(wash,"clean_water",2):return false
	if not await stroll(24,-21.5):return false
	if not await order_batch(stack_id,"electrolyser",1):return false
	if not await order_batch(mill,"oxygen_pack",1,"132-bottle"):return false
	if not await wire("pipe",wash,stack_id,"133-water") or not await wire("pipe",stack_id,mill,"134-oxygen"):return false
	await tap(KEY_ESCAPE)
	if not await wire("belt",store,wash):return false
	await tap(KEY_ESCAPE)
	return await reload()

func trace_process()->void:
	for id in [wash,stack_id,mill]:
		var device:Dictionary=w.net.machines[id]
		print("CELL ",id,"  ",device.status,"  ",device.recipe,"  ",device.stock,"  heat ",snappedf(device.heat,.1))
	for l in w.net.links.values():
		if l.kind=="pipe":print("FLOW ",l.id,"  ",l.a," → ",l.b,"  ",l.status,"  ",l.delivered,"  head ",snappedf(l.head,.1))

func run_station()->bool:
	wash=w.works.nearest("purifier",origin)
	stack_id=w.works.nearest("electrolyser",origin)
	var depart:=false
	for i in 8:
		if not await rest("1"):return false
		trace_process()
		if not depart and w.net.machines[wash].recipe=="clean_water":
			if not await wire("belt",wash,store,"135-packing"):return false
			await tap(KEY_ESCAPE)
			depart=true
		var goods:Dictionary=w.ops.stock(store)
		if goods.get("clean_water",0)>=6 and goods.get("oxygen_pack",0)>=3:break
	print("RECEIPT ",w.ops.stock(store),"   produced ",w.net.produced)
	await face(w.works.sites[stack_id].pos+Vector3.UP*2.)
	await capture("136-air")
	if not verify(w.works.power(wash) and w.net.produced.get("oxygen_pack",0)>=4 and w.net.produced.get("clean_water",0)>=6,"Both products made on site"):return false
	if not verify(w.net.machines[wash].stock.get("water")==1 and w.net.machines[stack_id].stock.get("hydrogen")==1,"Water and hydrogen retained after bottling"):return false
	return verify(w.ops.stock(store).get("clean_water")==6 and w.ops.stock(store).get("oxygen_pack")==4,"Both solid shipments reach the depot")

func supply_crew()->bool:
	if not await stroll(18,-21):return false
	await tap(KEY_TAB)
	if not await pick("orders"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await wait(6)
	await capture("137-consignment")
	if not verify(w.book.current().readout=="READY","All goods already at the desk"):return false
	if not await pick("deliver"):return false
	await wait(90)
	await close_pages()
	if not verify(w.career.era==4 and w.career.receipts.back().delivered=={"oxygen_pack":3,"clean_water":6},"Connected Settlements by actual delivery"):return false
	if not verify(w.ops.stock(store).get("oxygen_pack")==1 and not w.ops.stock(store).has("clean_water"),"Retain surplus emergency air"):return false
	await capture("138-linked")
	print("LINKED ",w.career.checks(w),"   ",w.daylight.forecast(w,store),"  grid ",w.net.forecast(store,0.,w.sunlight))
	return await reload()

func exercise():
	if not await join_campaign():finish();return
	rig()
	if not w.works.count("purifier") and not await build_station():
		await close_leg(false);return
	var args:=OS.get_cmdline_user_args()
	if "--connected" in args:await close_leg(true);return
	if "--loaded" not in args and not await run_station():
		await close_leg(false);return
	await close_leg(await supply_crew())
