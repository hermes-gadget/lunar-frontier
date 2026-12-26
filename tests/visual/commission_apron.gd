extends "res://tests/visual/power_stop.gd"
## Follow the outbound supply line to the terrace, plug into the range,
## contract for the first pad and deliver the dry components in person.
const RangePlan:=preload("res://scripts/sim/flight_range.gd")
const EAST_CONTACT:=Vector3(1397,42,834)
var apron_id:=0
var east_end:=0
var apron_rig


func east_network() -> void:
	var y=game.yard
	junction_east=y.closest("pylon",MIDWAY,50.)
	east_end=y.closest("pylon",EAST_CONTACT,30.)
	if game.pilot.driving:
		tap(KEY_E)
		await tick(63)
	if not game.lamp.visible:
		tap(KEY_F)
		await tick(3)
	print("Parking ",game.actor.position,"   ",rover.position,"  ",junction_east,"   ",east_end,"   ",game.frames)
	check(junction_east>0 and not game.pilot.driving,"Midpoint terminal")
	if failed:return
	if not east_end:
		await head_to(1385.,827.)
		if failed:return
		east_end=await build("pylon",EAST_CONTACT.x,EAST_CONTACT.z,"last_contact")
		if failed:return
		await tick(320)
	if y.units[east_end].bus!=y.units[junction_east].bus:
		await head_to(1393.,830.)
		if failed:return
		await extend_line(east_end,junction_east,"terrace")
		if failed:return
	print("Connected  ",y.units[east_end].bus,"   ",y.grid.bus_for(east_end).trunk,"   ",game.frames)
	if not failed:await save_session()


## Optional player-input regression using the actual loaded first convoy.
func stand_guide(p:Vector3) -> void:
	await aim_ground(p.x,p.z)
	await select_build("launch")
	if failed:return
	var site=game.fabricator
	var yard=game.yard
	var before:Dictionary=yard.truck.duplicate()
	var found:=false
	for turn in 24:
		tap(KEY_R)
		await tick(3)
		var d:float=site.plan.receiving.distance_to(rover.position)
		if d<=yard.DOCK_RADIUS or site.valid:continue
		if "Kestrel" not in site.note and not site.note.begins_with("Bring "):continue
		print("Parked kit  ",d,"   ",site.note,"   ",site.detail)
		capture("stand_beyond")
		check("stand" in site.note and "Kestrel" in site.note,"Distant kit needs parking advice, not a shopping list")
		check("12 m" in site.detail and "%.1f"%game.orders.dock_distance(d) in site.detail,"Show Kestrel distance to the rotated receiving stand")
		found=true
		break
	check(found,"Rotate the stand out of reach")
	if failed:return
	for turn in 24:
		tap(KEY_Z)
		await tick(3)
		if not site.valid:continue
		var d:float=site.plan.receiving.distance_to(rover.position)
		check(d<=yard.DOCK_RADIUS and "%.1f"%game.orders.dock_distance(d) in site.detail,"Rotating back updates the actual stand distance")
		check("289 kg" in site.detail,"Show the real kit mass")
		capture("stand_reached")
		break
	check(site.valid and yard.truck==before,"Previewing the rotated apron preserves the kit")
	tap(KEY_ESCAPE)
	await tick(4)


func raise_apron() -> void:
	var y=game.yard
	var p:=game.field.site(RangePlan.SITE) as Vector3
	apron_id=y.closest("launch",p)
	if not apron_id:
		await head_to(1365.,826.)
		if failed:return
		var bill:Dictionary=y.from_rover("launch",p)
		print("Kit ",bill,"   reach ",y.Catalog.receiving("launch",p,0.).distance_to(rover.position),"  ",game.frames)
		check(bill==y.Catalog.CARDS.launch.parts,"Parked by the ramp")
		if failed:return
		if "--check-stand" in OS.get_cmdline_user_args():
			await stand_guide(p)
			if failed:return
		apron_id=await build("launch",p.x,p.z,"build_apron")
		if failed:return
		await face(p+Vector3.UP*7.)
		await tick(370)
		capture("lay_pad")
		await tick(465)
	var u:Dictionary=y.units[apron_id]
	apron_rig=game.camp.rigs[apron_id]
	print("L01 ",u.position,"  ",u.yaw,"  ",u.powered,"  ",u.flow," kW   ",u.bus,"   ",rover.load_kg,"   ",game.frames)
	check(y.units[east_end].bus==u.bus and u.powered,"3.6 kW from the live network")
	check(rover.load_kg==729. and u.parts==y.Catalog.CARDS.launch.parts,"Arrival with one intact kit")
	capture("first_contact")
	if not failed:await save_session()


func step_at(x:float,z:float,height:float) -> void:
	var p:Vector3=apron_rig.to_global(Vector3(x,height,z))
	await walk_to(p)
	print("Apron  ",apron_rig.to_local(game.actor.position),"   ",game.visor.offer)
	check(game.actor.position.distance_to(p)<.65,"Inspection platform at %.2f, %.2f"%[x,z])


func inspect_apron(cold:bool) -> void:
	if not apron_rig:apron_rig=game.camp.rigs[apron_id]
	var pos:Vector3=apron_rig.to_local(game.actor.position)
	if pos.z< -13.:
		if cold:
			if not game.lamp.visible:
				tap(KEY_F)
				await tick(4)
			await head_to(1367.,830.)
			if failed:return
			await head_to(1366.,836.)
			if failed:return
			await head_to(1361.,837.2)
		else:
			await head_to(1357.,828.)
			if failed:return
			await head_to(1360.5,836.)
		if failed:return
		await step_at(-8.75,-10.82,.045)
		if failed:return
		await step_at(-3.17,-10.82,.9)
		if failed:return
		await step_at(-3.17,-9.15,.9)
		if failed:return
		await step_at(-5.83,-9.22,.9)
		if failed:return
	await face(apron_rig.socket("OperatorPanel"))
	await tick(12)
	print("Desk range ",game.camp.face_distance,"    lamp ",game.lamp.light_energy)
	check(game.lamp.light_energy<3.8 and game.lamp.visible,"Near-field illumination")
	var tag:="liquid" if cold else "dry"
	capture("desk_"+tag)
	check(game.target==apron_id,"Find the operator panel")
	if failed:return
	tap(KEY_E)
	await tick(4)
	if not await on_row("deliver",false):return
	capture("load_"+tag)
	pad(JOY_BUTTON_A)
	await tick(30)
	print("Receipt ",game.terminal.message,"  ",game.orders.delivered,"   ",rover.load_kg,"  ",game.yard.truck,"  ",apron_rig.tanker.built)
	capture("receipt_"+tag)
	check(game.free_look,"Panel closed on receipt")
	if failed:return
	await tick(10)
	await face(apron_rig.socket("TankerAim"))
	capture("rated_"+tag)
	check(apron_rig.tanker.built.Engine,"Engine attached")
	check(rover.load_kg==(0. if cold else 127.),"Remaining mass")
	if not failed:await save_session()


func shelf_navigation() -> void:
	tap(KEY_TAB)
	await tick(8)
	if not await on_row("shelf",false):return
	var guide:Dictionary=game.desk._guidance
	if not guide.has("shelf") or not guide.has("at"):
		fail("No named viewing point")
		return
	check(game.desk.rows[game.desk.selected].label=="Track "+guide.shelf,"The order and the shortcut agree on a shelf")
	capture("track_gallery")
	pad(JOY_BUTTON_A)
	await tick(6)
	var chart=game.chart
	print("Tracking ",chart.waypoint,"   ",chart.point)
	check(game.free_look and chart.waypoint==guide.shelf and chart.point.is_equal_approx(guide.at),"Pin the real gallery position")
	tap(KEY_M)
	await tick(5)
	var atlas=game.atlas
	check(game.panel==atlas and atlas._list[atlas.selected].label==guide.shelf,"Topography reveals the tracked observation shelf")
	capture("shelf_pin")
	tap(KEY_ESCAPE)
	await tick(4)


func commission_pad() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await east_finish()
	if not game or failed:return
	await east_network()
	if failed or "--reel" in OS.get_cmdline_user_args():return
	await raise_apron()
	if failed or "--install" in OS.get_cmdline_user_args():return
	await inspect_apron(false)
	if not failed and "--check-stand" in OS.get_cmdline_user_args():await shelf_navigation()


func _run() -> void:
	await commission_pad()
	print("Field departure apron. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
