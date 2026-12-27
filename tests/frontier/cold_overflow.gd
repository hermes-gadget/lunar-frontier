extends "res://tests/frontier/orbital_works.gd"
## The early elevated depot has been idle since the original press lift
## was isolated. Divert the overstock of solid ice up there so that the
## electronics line can discharge into the shared ground-floor hub.
func ice_lift()->bool:
	rig()
	if not await stroll(18,-12):return false
	if not await cargo(store,"ore",1) or not await craft("plate",1):return false
	if not await stroll(10,-11):return false
	if not await tap_filter("belt","ice"):return false
	if not await wire("belt",store,storehouse,"98-upper"):return false
	var line:Dictionary=w.net.links.values().back()
	if not verify(line.filter=="ice","Upper deck accepts only the solid ice overflow"):return false
	await tap(KEY_ESCAPE)
	var stock:Dictionary=w.ops.stock(store)
	var upper:Dictionary=w.ops.stock(storehouse)
	for i in 4:
		if upper.get("ice",0)>=32:break
		if not await rest("1"):return false
		print("ICE  ",stock.get("ice"),"   reserve ",upper,"   ",line.status,"   ",w.pilot.reserve)
	if not verify(upper.size()==1 and upper.get("ice",0)>=32,"Storage capacity available for pressure seals"):return false
	if not await toggle_line(store,line.id):return false
	if not await stroll(18,-12) or not await stroll(18,-21):return false
	return await reload()

func tap_filter(line:String,key:String)->bool:
	await tap(KEY_T)
	if not await pick(line):return false
	await tap(KEY_Q)
	if not await pick("filter") or not await pick(key):return false
	await close_pages()
	return verify(w.work.filter==key,"Choose a line filter")

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await ice_lift())
