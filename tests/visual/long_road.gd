extends "res://tests/visual/provision_board.gd"
## From the inhabited wing, turn the first workshop over to road production,
## supply power to the ice trench and give the crew a working laboratory.
var lab:=0
var near_tower:=0
var far_tower:=0
var exchange:=0
var oxygen_plant:=0


func road_state() -> void:
	if "--resume" in OS.get_cmdline_user_args():await return_to_site()
	else:await check_watch()
	if failed or not game:return
	var y=game.yard
	lab=y.closest("workshop",Vector3.ZERO)
	near_tower=y.closest("pylon",Vector3.ZERO,130.)
	far_tower=y.closest("pylon",game.field.site("Cold Cut"),100.)
	exchange=y.closest("dispatch",Vector3.ZERO,140.)
	oxygen_plant=y.closest("electrolyser",Vector3.ZERO,120.)
	print("Road site ",lab,"  grid ",near_tower," / ",far_tower,"  ice ",ice_miner,"  depot ",cold_depot,"  exchange ",exchange)
	current()


func assemble_kit() -> void:
	if not await open_remote(drill):return
	if not game.yard.units[drill].enabled:await on_row("switch")
	await dismiss()
	if not await job_console():return
	if not await on_row("kits"):return
	capture("kit_list")
	if not await on_row("roadkit"):return
	check(game.workshop.plan.missing.is_empty(),"Reach intermediate parts")
	capture("drive_bill")
	print("Drive kit ",game.workshop.plan.raw,"  time ",game.workshop.plan.duration()," s")
	if not await on_row("start"):return
	check(game.yard.jobs.has(shop),"Assigned Tern production")
	await tick(24)
	current()
	await dismiss()
	await dismiss()


func through_gate() -> void:
	if game.camp.cabin==wing:
		await walk_to(Vector3(17.,.9,-8.))
		if game.camp.cabin!=home:fail("Exit crew quarters "+str(game.actor.position))
	if game.camp.cabin==home:
		await walk_to(Vector3(17.,.45,-23.))
		check(game.camp.zone=="","Clear airlock")
	print("Gate ",game.actor.position,"  ",game.camp.zone,"  ",game.visor.offer)


func from_quarry() -> void:
	await head_to(-62.,-46.)
	await head_to(-32.,-41.)
	await head_to(-3.,-26.)


func quarry_frames() -> void:
	await through_gate()
	if failed:return
	await head_to(-3.,-26.)
	if not failed:await quarry_loop()


func third_room() -> void:
	if not game.yard.jobs.has(shop):await assemble_kit()
	if failed:return
	# A partial pack can survive the earlier build. Walk to the press
	# whenever the new pylon is still out of reach.
	if not near_tower and game.actor.position.distance_to(game.yard.units[press].position)>15.:
		await quarry_frames()
	if failed:return
	if not near_tower:
		near_tower=await build("pylon",-70.,-51.,"transmission")
		if failed:return
		check(game.yard.units[near_tower].bus==game.yard.units[home].bus,"Tower linked to quarry grid")
	await from_quarry()
	if failed:return
	await head_to(11.95,-24.)
	await head_to(11.95,-6.)
	await head_to(10.,6.)
	if failed:return
	lab=await build("workshop",17.,12.,"next_collar")
	if not lab:return
	await tick(386)
	current()
	print("Lab ",game.yard.units[lab].position,"  ",game.yard.units[lab].duty,"  portable ",game.frames)
	check(game.yard.units[lab].parent==wing and game.yard.units[lab].powered,"Working laboratory")
	await focus(lab,3.)
	capture("lab_power")
	await save_session()


func _run() -> void:
	await road_state()
	if not failed and not lab:await third_room()
	print("Laboratory and drive order. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
