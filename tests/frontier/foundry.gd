extends "res://tests/frontier/rover_order.gd"
## Expand the working upper-deck line into a local precision workshop. Keep
## the vertical line in place and build the new production loop on the flat.
var furnace:=0
var mill:=0
var store:=0
var bank:=0
var origin:=Vector3.ZERO

func rest(minutes:String)->bool:
	await tap(KEY_TAB)
	if not await pick("shift") or not await pick(minutes):return verify(false,"Shift "+minutes)
	for i in 500:
		await wait(10)
		if not w.fast:break
	await wait(15)
	print("SHIFT  ",snappedf(w.elapsed,.1),"  ",w.visor.headline," ",w.visor.sub,"  ",w.pilot.reserve)
	return verify(not w.fast,"Shift stopped normally")

func rig()->void:
	var main_press:int=w.works.nearest("press",w.works.sites[home].pos)
	miner=w.works.nearest("digger",w.works.sites[main_press].pos if main_press else w.actor.position)
	origin=w.works.sites[miner].pos
	press_id=w.works.nearest("press",origin)
	storehouse=w.works.nearest("depot",origin+Vector3(23,4,1))
	west=w.works.nearest("solar",origin+Vector3(0,0,12))
	east=w.works.nearest("solar",origin+Vector3(10,0,12))
	furnace=w.works.nearest("smelter",origin)
	mill=w.works.nearest("assembler",origin)
	bank=w.works.nearest("battery",origin)
	store=w.works.nearest("depot",origin+Vector3(12,0,-16))
	if store==storehouse:store=0

func yard(delta:Vector3)->Vector3:return surface(origin+delta)
func stroll(x:float,z:float)->bool:return await walk(yard(Vector3(x,0,z)),.6,false)

func provisions()->bool:
	if not await rest("5"):return false
	print("SUPPLY  ",w.net.machines[storehouse].stock," ore ",w.net.machines[miner].stock)
	if not await cargo(storehouse,"frame",8):return false
	if not await stroll(23,17):return false
	if not await stroll(15,17):return false
	if not await stroll(15,6):return false
	# Prepare the heaviest raw materials first, condensing before the
	# next trip. At no point is the EVA pack allowed to exceed 135 kg.
	var sample:Dictionary=await survey("ore")
	if not verify(not sample.is_empty() and sample.id!=w.works.sites[miner].seam,"Scan skips the covered seam"):return false
	if not await stroll(5,5):return false
	var feed:=0
	for l in w.net.links.values():
		if l.a==miner and l.b==press_id:feed=l.id
	if not await toggle_line(miner,feed):return false
	if not await rest("1"):return false
	if w.net.machines[miner].stock.get("ore",0)<7 and not await rest("1"):return false
	if not await cargo(miner,"ore",7):return false
	if not await craft("wire",6):return false
	if not await craft("plate",1):return false
	if not await harvest("basalt",3):return false
	if not await craft("tiles",2):return false
	if not await craft("cable",1):return false
	if not await harvest("silica",4):return false
	if not await craft("glass",2):return false
	if not await harvest("silica",1):return false
	print("READY  ",w.actor.position," inventory ",w.pilot.cargo,"  ",w.pilot.load_kg())
	return true

func establish()->bool:
	if not w.pilot.lamp:await tap(KEY_F)
	if not await walk(yard(Vector3(-7,0,-8)),.6):return false
	if not await stroll(5,-8):return false
	if not await place("smelter",yard(Vector3(0,0,-16)),0,"50-kiln"):return false
	furnace=last_id
	if not await place("battery",yard(Vector3(0,0,-8))):return false
	bank=last_id
	if not await wire("power",miner,bank):return false
	if not await wire("power",bank,furnace,"51-bus"):return false
	await tap(KEY_ESCAPE)
	if not await stroll(5,-22):return false
	if not await place("solar",yard(Vector3(0,0,-29))):return false
	var a:=last_id
	if not await place("solar",yard(Vector3(10,0,-29))):return false
	var b:=last_id
	if not await wire("power",a,b):return false
	if not await wire("power",a,furnace):return false
	await tap(KEY_ESCAPE)
	if not await stroll(17,-16):return false
	if not await place("assembler",yard(Vector3(24,0,-16)),0,"52-cell"):return false
	mill=last_id
	if not await wire("power",mill,furnace):return false
	await tap(KEY_ESCAPE)
	await wait(65)
	print("PLANT  ",w.daylight.forecast(w,mill),"  ",w.net.machines[bank].charge,"  ",w.pilot.cargo)
	await capture("53-warehouse-site")
	return await reload()

func foundry()->bool:
	if w.career.era<2 and not await in_field():return false
	if w.pilot.checklist.is_empty() and not await inspect_rover():return false
	rig()
	var args:=OS.get_cmdline_user_args()
	if not furnace:
		if "--from-kit" not in args and not await provisions():return false
		if "--through-kit" in args:return true
		if not await establish():return false
	return true

func exercise():
	if not await join_campaign():
		finish()
		return
	await close_leg(await foundry())
