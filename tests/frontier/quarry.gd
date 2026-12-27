extends "res://tests/frontier/intertie.gd"
## Install a long, metered ore line using a pair of powered junctions.
## All three spans are walked both ways. A physical belt returns the rock.
const BASALT_PIT:=Vector3(-184.,0.,157.)
const PIT_SWING:=Vector3(-60.,0.,132.5)
const YARD_SWING:=Vector3(61.,0.,88.)

func quarry_kit()->bool:
	rig()
	var centre:Vector3=w.works.sites[home].pos
	if not await rest("1") or not await exit_hearth():return false
	if not await walk(surface(centre+Vector3(27,0,16)),.65):return false
	if not await walk(yard(Vector3(-22,0,-8)),.85) or not await stroll(-6,-11):return false
	if not await pipe_walk(4,-12):return false
	for item in ["silica","controller","truss"]:
		var n:int=w.pilot.cargo.get(item,0)
		if n>0 and not await cargo(store,item,n,false):return false
	if not await intake("basalt",16) or not await intake("silica",12):return false
	if not await cargo(store,"ore",8):return false
	if not await craft("frame",2) or not await craft("wire",4):return false
	if not await cargo(store,"ore",11) or not await craft("plate",11):return false
	print("QUARRY   ",w.pilot.cargo,"  ",w.pilot.load_kg()," kg")
	await tap(KEY_I)
	await capture("49-field-kit")
	await close_pages()
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await quarry_kit())
