extends "res://tests/visual/glass.gd"
## Visit the working frame press in a real campaign, make room for another
## production run and respond to the cutter warning at the desk or in person.


func operate() -> void:
	var y=game.yard
	if y.condition.target:return
	if y.units[press].stock.get("frame",0)>13:await reach_quarry(8)
	if failed:return
	for i in 4:
		await skip(300)
		print("Duty ",y.units[miner].duty," ",y.condition.read(y.units[miner]),"   ",game.shift.reason)
		if failed:return
		if y.condition.target:break
	check(game.shift.reason.contains("field desk"),"Advance stops for inspection")
	check(y.condition.target==miner,"Quarry screen notice")
	if failed:return
	print("Called ",game.channel.current,"   ",game.channel.pending)
	await tick(110)
	capture("call")
	check(game.channel.current=="inez_screen" or game.channel.played.has("inez_screen") or game.channel.pending.has("inez_screen"),"Inez calls the engineer")
	if not failed:await save_session()


func visit() -> void:
	var y=game.yard
	if "--local" in OS.get_cmdline_user_args():
		await head_to(-65.,-47.)
		if not failed:await head_to(-74.,-47.)
		if not failed:await head_to(-74.,-51.)
		if not failed and not await inspect_near(miner):return
	else:
		tap(KEY_TAB)
		await tick(6)
		if not await on_row("view:"+str(miner),false):return
		capture("repair")
		pad(JOY_BUTTON_A)
		await tick(10)
	if failed:return
	check(game.panel==game.terminal,"Inspect from the desk")
	if failed:return
	var site:Dictionary=y.units[miner]
	var distant:bool=game.terminal.remote
	check(distant==("--local" not in OS.get_cmdline_user_args()),"Local and remote choices")
	var before:int=site.stock.get("ore",0)
	print("Inspection ",y.condition.read(site)," from ",game.actor.position," remote ",distant)
	if not await on_row("maintain",false):return
	capture("warning")
	var kit:Dictionary=y.pack.duplicate()
	pad(JOY_BUTTON_A)
	await tick(7)
	if "--double" in OS.get_cmdline_user_args():
		pad(JOY_BUTTON_A)
		await tick(5)
		check(kit==y.pack,"Repeated service must not collect a pallet")
	else:await tick(5)
	var after:Dictionary=y.condition.read(site)
	check(after.status==("test" if distant else "cleared"),"Service "+str(after))
	check(before==site.stock.get("ore",0),"Protect contents")
	print("Service ",after," ",game.terminal.message)
	capture("check")
	await dismiss()
	if failed:return
	if distant:
		await save_session()
		await tick(922)
	check(y.condition.target==0 and not site.fault,"Automatic release")
	check(y.condition.read(site).status=="cleared","Correct the cause")
	var old:int=y.printed.get("ore",0)
	if not failed:await skip(60)
	check(y.printed.get("ore",0)>old,"Resume under load")
	print("Released ",y.condition.read(site)," new loads ",y.printed.get("ore",0)-old)
	if not failed:await save_session()


func _run() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await shipment()
	if game and not failed:await operate()
	if game and not failed:await visit()
	print("Quarry service. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
