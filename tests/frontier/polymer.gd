extends "res://tests/frontier/cold_storage.gd"
## A small chemical works supplies polymer for the separator films.
const REFINERY:=Vector3(17,0,-36)
func gas_works()->bool:
	rig()
	stack_id=w.works.nearest("electrolyser",origin)
	var wash_id:int=w.works.nearest("purifier",origin)
	if not await pipe_walk(34,-31) or not await stroll(32,-28) or not await stroll(30,-21):return false
	if not await pipe_walk(24,-21.5) or not await order_batch(stack_id,"electrolyser",1):return false
	if not await pipe_walk(18,-21) or not await order_batch(wash_id,"carbon",2):return false
	if not await stroll(14,-21):return false
	if not await cargo(store,"ore",7):return false
	if not await craft("frame",2) or not await craft("plate",3):return false
	if not await cargo(store,"basalt",1) or not await craft("filter",1):return false
	if not await project("chemical",yard(REFINERY)):return false
	await tap(KEY_Q)
	if not await pick("first_recipe") or not await highlight("polymer"):return false
	await capture("73-polymer")
	await pad(JOY_BUTTON_A)
	if not await highlight("first_runs"):return false
	await pad(JOY_BUTTON_DPAD_RIGHT)
	if not verify(w.work.first_runs==1,"Limit carbon intake to one polymer order"):return false
	await capture("73-limit")
	await close_pages()
	await wait(10)
	if not await commit_projection("chemical","73-chemical"):return false
	var chem:=last_id
	if not verify(w.net.machines[chem].recipe=="polymer","Select a production process before placing a station"):return false
	if not verify(w.net.machines[chem].jobs[0].remaining==1,"One cycle in the queue"):return false
	if not await wire("power",store,chem):return false
	await tap(KEY_ESCAPE)
	if not await wire("belt",store,chem) or not await wire("belt",chem,store):return false
	await tap(KEY_ESCAPE)
	# Both pipe ends are behind the purifier from different viewpoints.
	if not await stroll(18,-21):return false
	await tap(KEY_T)
	if not await pick("pipe") or not await target(stack_id):return false
	await tap(KEY_E)
	if not await stroll(14,-21) or not await target(chem):return false
	if not verify(w.work.start==stack_id and w.work.problem=="","Hydrogen pipe from the stack"):return false
	await capture("74-polymer-feed")
	await tap(KEY_E)
	await wait(12)
	await tap(KEY_ESCAPE)
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await gas_works())
