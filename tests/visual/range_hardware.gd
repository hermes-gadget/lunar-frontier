extends "res://tests/visual/backstock.gd"
## Reserve the launch motor alongside the one inside G01's air loop.
## Build the dry hardware at the same time and collect the first shipment.


func prepare_kit(kind:String) -> void:
	if kind not in ["range","flight","cryogens"]:
		await super.prepare_kit(kind)
		return
	var y=game.yard
	if y.jobs.has(shop):return
	if not await job_console():return
	if kind=="range" and not await on_row("kits"):return
	if not await on_row(kind,false):return
	capture(kind+"_request")
	pad(JOY_BUTTON_A)
	await tick(6)
	var order=game.workshop
	print("Request ",kind,"   ",order.requested,"    ",order.plan.raw,"  ",order.plan.cycles()," cycles  ",order.projected," peak")
	check(order.plan.missing.is_empty(),"All processed products reachable")
	var expected:float={"range":416.,"flight":1018.,"cryogens":864.}[kind]
	if not game.orders.delivered:check(y.Line.mass(order.requested)==expected,"Rated weight %.0f kg"%expected)
	capture(kind+"_bill")
	if failed or "--estimate" in OS.get_cmdline_user_args():return
	if not await on_row("start"):return
	await tick(15)
	check(y.jobs.has(shop) and y.jobs[shop].goal==order.requested,"Accept flight task")
	if not failed:
		await dismiss()
		await dismiss()
		await save_session()


func field_service() -> void:
	var y=game.yard
	var id:int=y.condition.target
	if not id:return
	if not await open_remote(id):return
	var u:Dictionary=y.units[id]
	var active:Dictionary=u.batch.duplicate()
	print("Inspection ",y.condition.read(u),"   ",active)
	if not await on_row("maintain",false):return
	capture("frost")
	pad(JOY_BUTTON_A)
	await tick(6)
	check(y.condition.read(u).status=="test" and active==u.batch,"Service protects the batch")
	print("Test ",y.condition.read(u))
	capture("defrost")
	await dismiss()
	if failed:return
	await tick(915)
	check(not y.condition.target and not u.fault,"Frost cleared")


## The ore and ice belt is shared by both loads. Leave the sleds in
## place during the frame run, then reconnect them for liquefaction.
func supply_belt(enable:bool,remote:bool) -> void:
	var y=game.yard
	for line:int in y.adjacent(shop,y.lines):
		var feed:Dictionary=y.lines[line]
		if feed.b!=shop or feed.enabled==enable:continue
		if remote:
			if not await open_remote(shop):return
		elif not await inspect_near(shop):return
		pad(JOY_BUTTON_LEFT_SHOULDER)
		await tick(5)
		if not await on_row("toggle:"+str(line)):return
		check(feed.enabled==enable,"Restart incoming feed" if enable else "Leave room for returns")
		await dismiss()


func shipment_pass(epoch:int) -> void:
	await super.shipment_pass(epoch)
	if failed:return
	if game.yard.condition.target:await field_service()
	if failed:return
	var y=game.yard
	if game.pilot.driving:
		if y.Line.room(y.units[shop],"ice")<7:await stow_ice()
		return
	# The later cryogenic run is supervised over the radio in Hearth.
	if game.camp.cabin:return
	if epoch==0 and y.units[shop].level==3:
		await supply_belt(false,false)
		if failed:return
	if y.units[shop].stock.get("frame",0)>=12:
		if not await inspect_near(shop):return
		tap(KEY_X)
		await tick(4)
		if not await on_row("take:frame"):return
		await tick(23)
		check(y.frames>=32,"Room for the last returning tools")
		capture("collect_frames")
		await dismiss()
		# From the loading kiosk the far door is behind the wheel track.
		# Walk round the tail and up the port flank.
		if game.actor.position.distance_to(rover.art.entry.global_position)>2.8:
			var side:Vector3=rover.position+rover.basis.z*5.45-rover.basis.x*3.12
			await head_to(side.x,side.z)
			var door:Vector3=rover.art.entry.global_position-rover.basis.x*1.4
			if not failed:await head_to(door.x,door.z)
		if not failed:await board()


func stow_ice() -> void:
	var y=game.yard
	var spare:int=y.closest("depot",Vector3(-3,0,-20),6.)
	# Once the remaining bill is covered a full ten-pallet deck can
	# leave the packed workshop, even with fewer than 15 ice in store.
	var needed:int=y.jobs.get(shop,{}).get("raw",{}).get("ice",0)
	if y.units[shop].stock.get("ice",0)<10+needed:return
	if y.Line.room(y.units[spare],"ice")<10:
		if y.units[spare].level>1:return
		if not await open_remote(spare):return
		if not await on_row("boost"):return
		await tick(122)
		print("Racks ",game.terminal.message," ",y.units[spare].level,"  ",y.frames)
		check(y.units[spare].level==2,"Expand reserve depot")
		if failed:return
		await dismiss()
	if not await open_remote(shop):return
	await truck_mode()
	if not await on_row("take:ice"):return
	await tick(29)
	check(y.truck.get("ice",0)==10,"Collect ten loads of spare ice")
	if failed:return
	await dismiss()
	if not await open_remote(spare):return
	await truck_mode()
	if not await on_row("put:ice"):return
	await tick(27)
	print("Spare ",y.units[spare].stock,"    ",game.terminal.message)
	check(y.truck.is_empty(),"Temporary cold storage")
	capture("overflow")
	await dismiss()
	if not failed:await save_session()


func range_hardware() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await make_space()
	if not game or failed:return
	var y=game.yard
	if game.pilot.driving and y.jobs.has(shop) and y.Line.room(y.units[shop],"ice")<8:
		await stow_ice()
	if failed:return
	# The fast return can arrive with the ore shuttle already unloaded.
	# In this case the small depot still has its original two rack levels.
	# Expand before queuing the full 1,018 kg order. Keep the feeder
	# running until the first shift covers the ore for the spare frames.
	if not y.jobs.has(shop) and not game.pilot.driving and y.units[shop].level<3:
		if not await inspect_near(shop):return
		if not await on_row("boost"):return
		await tick(138)
		check(y.units[shop].level==3,"Third level for flight stores")
		if failed:return
		await dismiss()
		await save_session()
	var both:bool="--paired" in OS.get_cmdline_user_args()
	var key:="range" if both else "flight"
	if "--estimate" in OS.get_cmdline_user_args():
		await prepare_kit(key)
		return
	var complete:Dictionary=game.orders.range_parts(false) if both else game.orders.flight_load(false)
	if not y.Line.has_all(y.units[shop].stock,complete) or y.jobs.has(shop):await machine_parts(key)
	if failed:return
	check(y.Line.has_all(y.units[shop].stock,complete),"Complete kits and shipment in storage")
	if failed or "--hold" in OS.get_cmdline_user_args():return
	if game.pilot.driving:
		tap(KEY_E)
		await tick(40)
		await head_to(-4.,-27.)
		if failed:return
	if not await inspect_near(shop):return
	await truck_mode()
	if not await on_row("pickkit:launch",false):return
	capture("range_kit")
	if not await on_row("pickkit:gallery",false):return
	capture("cabin_kit")
	await dismiss()
	if not failed:await save_session()


func _run() -> void:
	await range_hardware()
	print("Launch hardware. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
