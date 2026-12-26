extends "res://tests/visual/spur.gd"
## Settle the western pit. The truck can take eight dense parcels. Loading
## a ninth must be refused, leaving the rest at the mine.
var pit:=0
var pit_bank:=0
var south_array:=0


func open_pit() -> void:
	var y=game.yard
	if game.pilot.driving:
		tap(KEY_E)
		await tick(52)
	check(not game.pilot.driving,"Dismount at Far Spur")
	if failed:return
	print("New landing ",game.actor.position,"  parked ",rover.position," heading ",-rover.basis.z)
	if not game.lamp.visible:
		tap(KEY_F)
		await tick(3)
	await head_to(-1846.,1726.)
	if failed:return
	var seam:Vector3=game.field.site("Far Spur")
	pit=y.closest("digger",seam,45.)
	pit_bank=y.closest("battery",seam,45.)
	south_array=y.closest("solar",seam,45.)
	if not pit:pit=await build("digger",-1841.,1729.,"pit")
	if not pit or failed:return
	await tick(230)
	check(y.units[pit].mineral=="ilmenite","Strike ilmenite")
	if failed:return
	await save_session()
	if not pit_bank:pit_bank=await build("battery",-1840.,1721.,"buffer")
	if failed:return
	await tick(257)
	if not south_array:south_array=await build("solar",-1848.,1716.,"sundial")
	if failed:return
	await tick(261)
	await head_to(-1847.,1722.)
	if failed:return
	if not await inspect_near(south_array):return
	if not await on_row("align"):return
	await dismiss()
	await tick(18)
	if not failed:await save_session()
	await head_to(-1846.,1726.)
	if failed:return
	var u:Dictionary=y.units[pit]
	check(y.units[pit_bank].bus==u.bus and y.units[south_array].bus==u.bus,"Local surface power")
	print("Solar ",y.units[south_array].sun_kw," kW   ",u.duty,"   buffer ",y.units[pit_bank].energy)
	if not u.powered:
		if not await inspect_near(pit):return
		if not await on_row("rover:1"):return
		await dismiss()
	await focus(pit)
	await tick(36)
	capture("first_cut")
	if failed:return
	for i in 9:
		if y.condition.target==pit:
			if not await inspect_near(pit):return
			if not await on_row("maintain"):return
			await tick(12)
			check(not u.fault and not y.condition.target,"Clean the active cutter at the mine")
			capture("screen")
			await dismiss()
		if u.stock.get("ilmenite",0)>=10:break
		await skip(60)
		print("Pit ",u.stock,"  ",u.powered,"  ",u.duty,"  ",game.provisions.status(),"  ",game.shift.reason)
		if failed:return
	check(u.stock.get("ilmenite",0)>=9,"Retain surplus ore")
	if failed:return
	await save_session()
	if not await inspect_near(pit):return
	await truck_mode()
	if not await on_row("take:ilmenite",false):return
	var row:Dictionary=game.terminal.rows[game.terminal.selected]
	if y.phase==4:
		check("next order estimate" in row.note and game.orders.next_order_loads(u.mineral)==5,"Preview the next flight order while loading the pit")
	capture("stock")
	pad(JOY_BUTTON_A)
	await tick(27)
	print("Manifest ",y.truck,"  ",rover.load_kg,"  ",u.stock,"  ",game.terminal.message)
	check(y.truck.get("ilmenite",0)==8 and rover.load_kg==1008.,"Fill the deck by mass")
	if failed:return
	check(u.stock.has("ilmenite"),"Surplus retained")
	var panel=game.terminal
	check(panel.rows[panel.selected].value.contains("kg short"),"Shortfall visible")
	capture("weight")
	pad(JOY_BUTTON_A)
	await tick(12)
	check(y.truck.ilmenite==8 and u.stock.has("ilmenite"),"Ninth load rejected")
	capture("over_weight")
	await dismiss()
	await face(rover.position+Vector3.UP*1.9)
	await tick(31)
	capture("precious")
	if not failed:await save_session()


func prospect() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await bound_south()
	if not game or failed:return
	check(game.chart.surveyed.has("Far Spur"),"Arrived by road")
	if not failed:await open_pit()


func _run() -> void:
	await prospect()
	print("Titanium prospect. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
