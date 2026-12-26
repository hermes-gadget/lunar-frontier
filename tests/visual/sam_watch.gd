extends "res://tests/visual/nursery.gd"
## Watch the second arrival from inside C02. Commission the first major
## power upgrade while the new nursery is drawing from the live grid.


func see_sam() -> void:
	var y=game.yard
	var s=game.provisions
	check(game.crew.team.size()==2 and game.orders.residents==2,"Two specialists signed on")
	if failed:return
	var sam=game.crew.team[1]
	await face(y.units[wing].position+Vector3(-.15,2.37,-6.))
	var present:=[]
	var last:=""
	for loop in 620:
		if loop%4==0:
			var lock:Dictionary=y.units[home].lock
			check(lock.inner==0. or lock.outer==0.,"Protected pressure corridor")
		if last!=sam.activity:
			last=sam.activity
			print("Sam ",last," station ",sam.actor.position,"   ",game.channel.current,"   ",y.time)
			present.append(last)
			if last in ["Checking in","Unpacking","Field laboratory"]:
				await face(sam.actor.position+Vector3.UP*1.24)
				capture("sam_"+str(present.size()))
		if sam.actor.position.z> -3.75 and sam.actor.position.z< -3.5 and not "sight" in present:
			present.append("sight")
			capture("corridor")
		if s.aboard==2 and not sam.entering:break
		await tick(5)
	check(s.aboard==2 and not sam.entering,"Sam arrives through the pressure lock")
	if failed:return
	await tick(34)
	await face(sam.actor.position+Vector3.UP*1.29)
	print("Shift ",s.stock,"   ",s.status()," nursery ",s.garden," lamps ",s.lamps,"  crew ",s.aboard)
	capture("new_arrival")
	await save_session()


func make_power_kit() -> void:
	var y=game.yard
	if y.jobs.has(shop):return
	if not await job_console():return
	if not await on_row("kits"):return
	if not await on_row("kit:fission"):return
	var plan=game.workshop.plan
	print("Fission assembly ",plan.raw,"   ",plan.cycles()," cycles    ",game.workshop.projected," peak")
	capture("f40_order")
	if not await on_row("start"):return
	await tick(34)
	check(y.jobs.has(shop) and y.jobs[shop].goal.has("truss"),"Make the radiator set and cradle")
	current()
	await dismiss()
	await dismiss()
	await save_session()


func grow_first_crop() -> void:
	var y=game.yard
	await align_yard()
	if failed:return
	for i in 7:
		if failed or y.jobs[shop].completed:return
		if y.grid.bus_for(shop).solar<.2:
			if game.can_reach(lab) and not y.units[lab].enabled:
				await open_remote(lab)
				await on_row("switch")
				await dismiss()
			await dawn()
		else:
			await shipment_pass(i)
		print("Lamp ",y.time,"    ",game.provisions.status(),"   progress ",game.provisions.garden,"   harvest ",game.provisions.harvests)
		if not y.jobs[shop].raw.is_empty():break


func start_shadow() -> void:
	await deliver_nursery()
	if not game or failed:return
	if game.provisions.aboard<2:await see_sam()
	if failed:return
	await make_power_kit()
	if not failed:await grow_first_crop()


func _run() -> void:
	await start_shadow()
	print("Sam and the first power expansion. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
