extends "res://tests/frontier/tanker_tooling.gd"
## The six yard machines make the dry flight set on their own. Check the
## depot and each station before heading out to commission tank filling.
func shift()->bool:
	rig()
	if not await back_to_air():return false
	if not await work_shift("TANKER",44):
		account("INCOMPLETE")
		for k in ["electrolyser","separator"]:
			var m:Dictionary=w.net.machines[w.works.nearest(k,origin)]
			print("GAS ",k," ",m.stock," ",m.status," ",m.jobs)
		await capture("112-delayed")
		return false
	if not await out_to_work():return false
	if not verify(w.ops.stock(store).get("tanker")==1,"One complete flight set in range"):return false
	if not await inspect_station(store):return false
	await capture("112-assembled")
	await close_pages()
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await shift())
