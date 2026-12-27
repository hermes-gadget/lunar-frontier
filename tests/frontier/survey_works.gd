extends "res://tests/frontier/field_supply.gd"
## Divide an expedition order between the field tool and three stations.
## Keep the gas, cells, bank materials and spare wire in the suit.
func bench_supplies()->bool:
	rig()
	if not await stroll(-9,-10) or not await stroll(6,-10):return false
	if not await craft("seal",1) or not await craft("cable",1):return false
	if not await cargo(store,"basalt",4,false) or not await cargo(store,"silica",3,false):return false
	if not await cargo(store,"cable",2,false) or not await cargo(store,"ore",10):return false
	if not await craft("cartridge",2) or not await craft("plate",6):return false
	if not await cargo(store,"ore",6) or not await craft("wire",6):return false
	if not await craft("cell",3):return false
	if not await cargo(store,"wire",3,false) or not await cargo(store,"plate",5,false):return false
	var due:Dictionary=w.career.Supply.shortfall(GALLERY,w.pilot.cargo)
	print("DUE ",due," field load ",w.pilot.cargo)
	if not verify(due=={"truss":1,"controller":1,"motor":1},"Only the gallery borer needs factory parts"):return false
	return await reload()

func outfit()->bool:
	rig()
	var local:Dictionary=w.works.workshop_stock(w.actor.position)
	var plan:Dictionary=w.net.plan_bundle(GALLERY,w.era(),local.total,{},false,true)
	print("BILL ",plan.missing,"   ",plan.runs)
	if not verify(plan.missing.is_empty(),"Factory supplied"):return false
	if not await stroll(5,-10) or not await queue_at(furnace,"10-metals"):return false
	if not await stroll(5,-6) or not await queue_at(press_id,"11-tools"):return false
	if not await stroll(6,-10) or not await stroll(18,-10):return false
	if not await stroll(18,-21) or not await stroll(24,-21):return false
	if not await queue_at(mill,"12-drive"):return false
	account("DRIVE")
	if not await stroll(18,-21) or not await stroll(18,-10) or not await stroll(6,-10):return false
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	var args:=OS.get_cmdline_user_args()
	if not "--factory" in args and not await bench_supplies():await close_leg(false);return
	if "--prep" in args:await close_leg(true)
	else:await close_leg(await outfit())
