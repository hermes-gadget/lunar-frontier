extends "res://tests/frontier/packing.gd"
## Choose on the fabrication ghost, place a line, reload and sample one
## using the same controls a player would use on the shop floor.
func batch()->bool:
	var land:=surface(Vector3(167,0,60))
	w.actor.warp(land+Vector3.UP*.15)
	w.geo.follow(land,land)
	await wait(80)
	if not await project("chemical",surface(land+Vector3(-5,0,-7))):return false
	if not verify(w.work.first_recipe=="graphite","Stock chemical works"):return false
	await tap(KEY_Q)
	if not await highlight("first_recipe"):return false
	await pad(JOY_BUTTON_DPAD_RIGHT)
	if not verify(w.work.first_recipe!=w.work.recipes.front(),"Cycle recipe on the tools page"):return false
	await pad(JOY_BUTTON_X)
	if not verify(w.work.first_recipe=="graphite","Reset recipe"):return false
	await pad(JOY_BUTTON_A)
	if not await highlight("polymer"):return false
	await capture("03-recipe")
	await pad(JOY_BUTTON_A)
	if not await highlight("first_runs"):return false
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_DPAD_RIGHT)
	if not verify(w.work.first_runs==2,"Use the button or the direction pad to choose cycles"):return false
	await pad(JOY_BUTTON_X)
	if not verify(w.work.first_runs==0,"Restore continuous production"):return false
	await pad(JOY_BUTTON_DPAD_RIGHT)
	await capture("03-quantity")
	if not await highlight("repeat"):return false
	await pad(JOY_BUTTON_A)
	if not verify(w.work.repeat_build,"Opt in to continuing the series"):return false
	await close_pages()
	await wait(10)
	if not verify(w.work.first_recipe=="polymer" and w.work._active[0].get("recipe")=="polymer","Project the chosen process"):return false
	if not verify(w.work.problem=="","Valid chemical works   "+w.work.problem):return false
	await tap(KEY_E)
	await wait(10)
	if not verify(w.works.count("chemical")==1 and w.work.tool=="place","Continue series"):return false
	var plant:int=w.works.sites.keys().back()
	var other:=surface(land+Vector3(5,0,-7))
	await face(other)
	await wait(10)
	if not verify(w.work._point.distance_to(other)<.08,"Surface resolved along shared triangle edge"):return false
	if not await commit_projection("chemical","04-series"):return false
	if not await reload():return false
	for id in [plant,last_id]:
		var m:Dictionary=w.net.machines[id]
		if not verify(m.recipe=="polymer" and m.limited and m.jobs.size()==1 and m.jobs.front().remaining==1,"Both stations retain one polymer order after save"):return false
		if not verify(not w.works.sites[id].has("start_runs"),"The order is not part of a design"):return false
	await tap(KEY_B)
	for i in w.book.tabs.size():
		if w.book.tabs[w.book.tab]=="Utilities":break
		await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not await highlight("sample"):return false
	await pad(JOY_BUTTON_A)
	if not verify(w.work.tool=="sample","Sample tool"):return false
	if not await target(plant):return false
	await tap(KEY_E)
	await wait(10)
	if not verify(w.work.kind=="chemical" and w.work.first_recipe=="polymer" and not w.work.first_runs,"Sample actual plant recipe without copying its order"):return false
	await face(surface(land+Vector3(-4,0,7)))
	await wait(10)
	if not await commit_projection("chemical","05-copy"):return false
	if not verify(w.net.machines[last_id].recipe=="polymer" and not w.net.machines[last_id].limited,"Sample starts the same process"):return false
	if not await catalogue("chemical"):return false
	if not verify(w.work.first_recipe=="graphite","New catalogue pick starts with default"):return false
	await tap(KEY_ESCAPE)
	if not await catalogue("digger"):return false
	return verify(w.work.first_recipe=="" and w.work.recipes.is_empty(),"Excavation still follows the seam")

func exercise()->void:
	await cold()
	seed(48211)
	if await fresh(2):
		w=shell.world
		await close_leg(await batch(),false)
	else:finish()
