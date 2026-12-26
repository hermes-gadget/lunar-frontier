extends "res://tests/visual/tracking.gd"
## Take the last ordinary freight order to the commissioned laboratory.
## Park outside the wing and use the double lock and two pressure collars.


func lab_bay() -> void:
	if not game.pilot.driving:await board()
	if failed:return
	if not game.pilot.chase:await _chase()
	check(game.visor.guidance.at.distance_to(game.yard.units[lab].position)<2.,"Mark the room until parked")
	# A conveyor from the inside of Harbor to the press now occupies the
	# direct lane. Back the load around the outside of the industrial row.
	var lane:=PackedVector2Array([Vector2(rover.position.x,rover.position.z),
		Vector2(24.,-77.),Vector2(48.,-65.),Vector2(72.,-41.),
		Vector2(60.,-17.),Vector2(24.,19.)])
	rear_button(true,true)
	var arrived:=await drive(lane,"delivery_lane",180,true)
	rear_button(false,true)
	if not arrived:return
	tap(KEY_E)
	await tick(50)
	var gap:float=game.yard.units[lab].position.distance_to(rover.position)
	print("To W03 ",gap," m   suit ",game.actor.position," truck ",rover.position)
	check(not game.pilot.driving and gap<12.,"Park by the field laboratory")
	check(game.visor.guidance.at.distance_to(game.yard.units[home].position)<10.,"Guide to the shared airlock")
	capture("walk_to_hearth")
	if not failed:await save_session()


func to_workshop() -> void:
	if not game.camp.cabin:
		await head_to(24.,-9.)
		if not failed:await head_to(23.5,-21.)
		if not failed:await head_to(17.,-23.)
		if failed:return
		await walk_to(Vector3(17.,.9,-8.))
	if game.camp.cabin==home:await walk_to(Vector3(17.,.9,1.))
	if game.camp.cabin==wing:await walk_to(Vector3(17.,.9,11.))
	print("Room ",game.camp.cabin," W03 ",lab,"  ",game.actor.position)
	check(game.camp.cabin==lab,"Reach W03 through the inhabited wing")
	check(game.visor.guidance.at.distance_to(game.yard.units[lab].position)<2.,"Mark delivery terminal from inside")
	if not failed:await save_session()


func arrive_noor() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await tracking_parts()
	if failed or not game or game.yard.phase>=5:return
	if not game.orders.ready_to_travel():await finish_optics()
	if not game.orders.ready_to_travel() and not failed:await load_optics()
	if failed:return
	if rover.position.distance_to(game.yard.units[lab].position)>12.:
		check(game.chart.unit_id!=shop,"The last depot stop has released the route")
		await lab_bay()
	if failed:return
	await to_workshop()
	if failed:return
	print("Before receipt ",game.orders.requirements(),"   crew ",game.provisions.status()," reserve ",game.provisions.stock)
	if not await open_remote(lab):return
	if not await on_row("deliver"):return
	await tick(60)
	capture("flight_lead")
	print("After receipt ",game.yard.phase," residents ",game.orders.residents,"  ",game.terminal.message,"  ",game.orders.requirements())
	check(game.yard.phase==5 and game.orders.residents==3 and game.orders.history.size()==4,"Noor joins the watch")
	check(game.yard.truck.is_empty() and rover.load_kg==0.,"Workshop took all hardware")
	if game.panel:await dismiss()
	check(game.free_look and not root_app.menu.visible,"Return directly to the watch")
	if failed:return
	await tick(177)
	capture("flight_watch")
	print("Now ",game.orders.guidance(game.actor.position),"   ",game.provisions.status(),"   materials ",game.frames)
	current()
	await save_session()
	var saves=root_app.archive
	var blob:Dictionary=saves.read("quick")
	check(not blob.is_empty() and blob.state.yard.phase==5 and blob.state.orders.crew==3,"Noor retained in newest save")



func _run() -> void:
	await arrive_noor()
	print("Flight director at W03. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
