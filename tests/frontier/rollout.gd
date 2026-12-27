extends "res://tests/frontier/assembly.gd"
## Finish fabrication and assemble the first surface vehicle from depot goods.

func finish_smelting()->bool:
	# Reusing existing plate can save an entire batch of metal. Read the
	# production count independently of the vehicle parts already on hand.
	var need:int=10-w.net.produced.get("iron",0)
	if need<=0:return true
	var cycles:=ceili(float(need)/w.net.recipes.iron.outputs.iron)
	print("SMELT  left ",need,"  additional runs ",cycles)
	if not await stroll(5,-11) or not await inspect_station(furnace):return false
	if not await pick("config"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	for i in cycles-1:await tap(KEY_RIGHT)
	if not await pick("iron"):return false
	if not verify(not w.net.machines[furnace].jobs.is_empty(),"Place additional iron batch"):return false
	await capture("71-iron")
	await close_pages()
	for i in 5:
		if not await rest("1"):return false
		if w.net.produced.get("iron",0)>=10:break
	return await stroll(6,-10)

func delivery()->bool:
	rig()
	account("BEFORE")
	await face_cell()
	await capture("70-working")
	for i in 6:
		if not await rest("15"):return false
		account("AFTER")
		var stock:Dictionary=w.net.machines[store].stock
		if stock.get("chassis",0)>=1 and stock.get("traction",0)>=1 and stock.get("motor",0)>=2:break
		if w.pilot.reserve<730.:return verify(false,"Return to Hearth for another shift")
	await capture("71-complete")
	if not await finish_smelting():return false
	if not await inspect_station(store):return false
	await capture("72-stock")
	await close_pages()
	if not verify(w.career.era==2 and w.net.produced.get("iron",0)>=10,"Iron smelting target met"):return false
	if not verify(w.net.produced.get("motor",0)>=2 and w.net.produced.get("traction",0)>=1 and w.net.produced.get("chassis",0)>=1,"Fabricated a complete Kestrel"):return false
	return await reload()

func face_cell():
	await face(w.works.sites[store].pos+Vector3.UP*1.2)
	await wait(15)

func bay()->bool:
	rig()
	for k in ["chassis","traction","motor"]:
		if not await cargo(store,k,2 if k=="motor" else 1):return false
	if not await stroll(-8,-10):return false
	if not await place("kestrel",yard(Vector3(-15,0,-10)),0,"73-bay"):return false
	var rover:int=last_id
	await wait(140)
	await face(w.freight.rover.position+Vector3.UP*1.6)
	await capture("74-rover")
	print("BAY  ",w.actor.position,"  ",w.freight.rover.position,"  ",w.career.objective(w),"  ",w.prompt)
	if not verify(w.freight.vehicle==rover and w.pilot.cargo.get("motor",0)==0,"Real vehicle paid for"):return false
	if not await inspect_station(rover):return false
	await capture("75-vehicle")
	if not verify(w.book.page=="vehicle","Vehicle service menu"):return false
	if not await pick("board"):return false
	await wait(75)
	await capture("76-driver")
	if not verify(w.freight.driving,"Board Kestrel"):return false
	return true

func exercise():
	if not await join_campaign():
		finish()
		return
	if "--from-parts" not in OS.get_cmdline_user_args() and not await delivery():
		await close_leg(false)
		return
	await close_leg(await bay())
