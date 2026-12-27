extends "res://tests/frontier/settler.gd"
var seam:Dictionary
var miner:int
var press_id:int
var east:int
var west:int
var storehouse:int

func outfit()->bool:
	if not verify(w.actor.comfortable and w.career.era==1,"Resumed inside Hearth"):return false
	await capture("19-at-home")
	if not await exit_hearth():return false
	if not await harvest("silica",2) or not await craft("glass",1):return false
	if not await harvest("basalt",1) or not await craft("tiles",1):return false
	if not await harvest("ore",8) or not await craft("frame",4):return false
	if not await harvest("ore",4) or not await craft("wire",4):return false
	if not await harvest("ore",4) or not await craft("frame",2):return false
	if not await harvest("ore",4) or not await craft("plate",4):return false
	return true

func survey_site()->bool:
	seam=await survey("ore",true)
	if not verify(seam.get("kind")=="seam","Seam-only pulse"):return false
	print("IRON SEAM ",seam.pos," from ",w.actor.position," sun ",w.lighting.direction)
	await capture("21-field-site")
	if not await walk(seam.pos,9.):return false
	await face(seam.pos)
	await capture("22-outcrop")
	return true

func first_line()->bool:
	var origin:Vector3=seam.pos
	if not await walk(surface(origin+Vector3(5,0,5.5)),.8,false):return false
	if not await place("digger",origin,0,"23-miner"):return false
	miner=last_id
	if not await place("press",surface(origin+Vector3(10,0,0))):return false
	press_id=last_id
	if not await place("solar",surface(origin+Vector3(0,0,12)),0):return false
	west=last_id
	if not await place("solar",surface(origin+Vector3(10,0,12)),0):return false
	east=last_id
	if not await wire("power",west,east,"24-generation"):return false
	if not await wire("power",west,miner):return false
	if not await wire("power",east,press_id):return false
	if not await wire("belt",miner,press_id,"25-sled"):return false
	await tap(KEY_ESCAPE)
	await face(origin+Vector3(5,1.2,0))
	await wait(900)
	await capture("26-production")
	for id in [west,east,miner,press_id]:
		var m:Dictionary=w.net.machines[id]
		print("LINE  ",m.kind,"  ",m.recipe,"  ",m.status," · ",m.stock,"   ",m.generation)
	if not verify(w.net.produced.get("ore",0)>0,"First powered ore"):return false
	if not await reload():return false
	await tap(KEY_TAB)
	if not await pick("shift") or not await pick("5"):return false
	for i in 125:
		await wait(10)
		if w.fast==0:break
	await wait(16)
	print("SHIFT  ",w.net.produced,"  ",w.net.machines[press_id].status,"  ",w.visor.headline," ",w.visor.sub,"  ",w.elapsed)
	await capture("27-first-run")
	return verify(w.net.produced.get("frame",0)>=12,"Twelve automated frames")

func shift()->bool:
	var args:=OS.get_cmdline_user_args()
	if "--from-outcrop" in args:
		seam=await survey("ore",true)
		if not verify(seam.get("kind")=="seam","Existing survey"):return false
	else:
		if not await outfit():return false
		if not await survey_site():return false
		if "--through-outcrop" in args:return true
	return await first_line()

func exercise():
	if not await join_campaign():
		finish()
		return
	await close_leg(await shift())
