extends "res://tests/frontier/interface.gd"
## Enter the programme at the flight hardware era in an actual colony.
## A colony with a plant links to its grid, one without it to the parts.

func verify_goal()->bool:
	if not verify(w.era()==6 and not w.sandbox,"Industrial Independence campaign"):return false
	await wait(85)
	await tap(KEY_TAB)
	if not await pick("orders"):return false
	var b=w.book
	if not verify(b.page=="orders" and b.current().id=="industry","First operating milestone shows the supply test"):return false
	await capture("01-requirements")
	var plant:Dictionary=w.career.industrial
	print("PLANT  ",plant,"  qualified ",w.career.milestones.get("heavy_grid",false))
	await pad(JOY_BUTTON_A)
	if plant.is_empty():
		if not verify(b.page=="plan" and b.context.get("design")=="cold","Plan the missing cryoplant"):return false
	else:
		if not verify(b.page=="grid" and w.net.machines[int(b.current().id)].bus==plant.grid,"Focus the correct electrical island"):return false
	await capture("02-resolution")
	await pad(JOY_BUTTON_B)
	if not verify(b.page=="orders" and b.current().id=="industry","Restore objective location"):return false
	if not await pick("haul"):return false
	if not verify(b.rows.any(func(r):return r.id=="zircon" and r.readout=="×2"),"Include the first tanker at the mine"):return false
	await capture("03-departure-demand")
	await close_pages()
	return true

func exercise()->void:
	await cold()
	await tap(KEY_ENTER)
	if not await settle():finish();return
	w=shell.world
	starting_time=w.elapsed
	await close_leg(await verify_goal(),false)
