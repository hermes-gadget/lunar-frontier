extends "res://tests/visual/third_watch.gd"
## Turn the working Long Shadow line over to construction for the final order.
## Nothing leaves Harbor until Kestrel has actually returned to loading range.


func prepare_kit(kind:String) -> void:
	var y=game.yard
	if y.jobs.has(shop):return
	if not await job_console():return
	if not await on_row("kits"):return
	if not await on_row("kit:"+kind):return
	var plan=game.workshop.plan
	print("Parts for ",kind,"   ",plan.raw,"  feed  ",plan.cycles()," cycles   ",plan.duration()," s    ",game.workshop.projected," peak slots   stock ",y.units[shop].stock)
	capture(kind+"_bill")
	if not await on_row("start"):return
	await tick(20)
	check(y.jobs.has(shop) and y.jobs[shop].goal==y.Catalog.CARDS[kind].parts,"Request installation parts for "+kind)
	current()
	if failed:return
	await dismiss()
	await dismiss()
	await save_session()


func handover() -> void:
	if not await job_console():return
	capture("installation_ready")
	if not await on_row("release"):return
	await dismiss()
	await dismiss()
	check(not game.yard.jobs.has(shop),"Release workshop")
	if not failed:await save_session()


func machine_parts(kind:String) -> void:
	var y=game.yard
	await prepare_kit(kind)
	if failed:return
	var job:Dictionary=y.jobs[shop]
	if not job.completed:await align_yard()
	if failed:return
	for i in 15:
		if job.completed:break
		var start:float=y.time
		await shipment_pass(i)
		if failed:return
		if job.completed:break
		print("Tools ",job.status,"   ",job.turns," / ",job.total,"  ",job.raw,"  duty ",game.orders.steady)
		if y.time<start+2.:
			if job.get("stall","")=="power":
				await align_yard()
			else:break
	check(job.completed,"Prepare "+kind+" in the campaign workshop")
	if failed:return
	print("Kit ready ",kind,"   ",job.turns," operations   ",job.transfers," transfers   ",y.time,"   actual stock ",y.units[shop].stock)
	await handover()


func cold_parts() -> void:
	await run_watch()
	if failed or not game:return
	await machine_parts("cold")


func _run() -> void:
	await cold_parts()
	print("Tanker works. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
