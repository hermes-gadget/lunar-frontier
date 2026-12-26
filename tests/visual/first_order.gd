extends "res://tests/visual/first_light.gd"
## A continuous fresh expedition. Only key, mouse and pad input.
var cable:=0
var track:=0


func head_to(x: float,z: float) -> void:
	var p: Vector3=game.field.ground(Vector2(x,z))
	await walk_to(p,true)
	var gap:=game.actor.position.distance_to(p) as float
	print("ETA ",p,"  reached ",game.actor.position," gap ",gap)
	check(gap<2.8,"Walk to %.1f, %.1f"%[x,z])


func focus(id: int, y:=1.45) -> void:
	await face(game.yard.units[id].position+Vector3.UP*y)
	await tick(2)


func connect_ends(slot: Key, a: int, b: int, label: String) -> int:
	await focus(a)
	await tool(slot)
	var site=game.fabricator
	check(site.target==a and site.valid,"Select starting port "+label)
	click()
	await tick(4)
	check(site.selected==a,"Selected start port "+label)
	await focus(b)
	print("To ",site.target," wanted ",b,": ",site.note,"  ",site.detail)
	capture(label)
	check(site.target==b and site.valid,"Valid receiving port "+label)
	if not site.valid or site.target!=b:
		tap(KEY_ESCAPE)
		tap(KEY_ESCAPE)
		return 0
	click()
	await tick(4)
	check(not site.operating(),"Leave tool after connection")
	return site.last_built


func power_quarry() -> void:
	await setup_colony()
	await head_to(5.,-18.)
	await head_to(-3.,-26.)
	await head_to(-32.,-41.)
	await head_to(-62.,-46.)
	await aim_ground(-74.,-57.)
	tap(KEY_G)
	await tick(21)
	capture("quarry")
	miner=await place(KEY_6,"digger",-74.,-57.,"miner_snap")
	if not miner: return
	cable=await connect_ends(KEY_8,miner,depot,"wire_from_site")
	press=await place(KEY_7,"press",-65.,-57.,"press_snap")
	if not press: return
	track=await connect_ends(KEY_9,miner,press,"line")
	if not track: return
	await tick(222)
	check(game.frames==0 and game.yard.units.size()==8,"Installation stock fully accounted")
	check(game.yard.units[miner].powered and game.yard.units[press].powered,"Quarry supply")
	await head_to(-64.,-51.)
	await focus(press)
	capture("first_pair")
	check(game.target==press,"Inspect press at EVA range")



func on_row(id: String, activate:=true) -> bool:
	var view=game.panel
	if view==null:
		fail("No open panel for "+id)
		return false
	var index_wanted:=-1
	for i in view.rows.size():
		if view.rows[i].id==id:
			index_wanted=i
			break
	if index_wanted<0:
		fail("Missing "+id+" at "+str(view.rows.map(func(row): return row.id)))
		return false
	for i in view.rows.size():
		if view.selected==index_wanted: break
		tap(KEY_DOWN)
		await tick(1)
	check(view.selected==index_wanted and view.rows[index_wanted].id==id,"Reached "+id)
	if activate:
		tap(KEY_ENTER)
		await tick(4)
	return true


func test_panel() -> void:
	tap(KEY_E)
	await tick(6)
	check(game.panel==game.terminal,"Open actual console")
	if game.panel!=game.terminal: return
	capture("station")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	await tick(5)
	capture("capacity")
	var edge: int=game.yard.adjacent(press,game.yard.leads)[0]
	await on_row("toggle:"+str(edge))
	await tick(26)
	check(not game.yard.units[press].powered,"Breaker opens local circuit")
	capture("isolated")
	pad(JOY_BUTTON_A)
	await tick(31)
	check(game.yard.units[press].powered,"Breaker restores local circuit")
	tap(KEY_E)
	await tick(5)
	capture("links")
	await on_row("toggle:"+str(track))
	await tick(11)
	check(not game.yard.lines[track].enabled,"Disable the sled")
	pad(JOY_BUTTON_A)
	await tick(6)
	check(game.yard.lines[track].enabled,"Restart the sled")
	tap(KEY_E)
	await tick(4)
	pad(JOY_BUTTON_B)
	await tick(2)
	check(game.free_look,"Return to EVA")
	await tick(340)
	capture("quarry_run")


func test_recipes() -> void:
	tap(KEY_E)
	await tick(6)
	if not await on_row("recipe"): return
	check(game.panel==game.processes,"Choose process")
	capture("index")
	await on_row("set:tiles")
	check(game.yard.units[press].recipe=="tiles","Select tile production")
	await on_row("recipe")
	check(game.processes.now=="tiles","Remember active process")
	await on_row("set:pad")
	check(game.panel==game.processes and game.yard.units[press].recipe=="tiles","Locked recipe cannot reset existing process")
	capture("locked_parts")
	await on_row("set:anchor",false)
	tap(KEY_E)
	await tick(4)
	capture("inputs")
	await on_row("see:ceramic:ceramic")
	check(game.processes.now=="ceramic","Ingredient history")
	tap(KEY_X)
	await tick(3)
	check(game.orders.focused=="ceramic","Pin a process")
	tap(KEY_ESCAPE)
	await tick(3)
	check(game.processes.now=="anchor" and game.processes.tab==1,"Follow breadcrumb up")
	tap(KEY_Q)
	await tick(4)
	await on_row("set:press")
	check(game.panel==game.terminal,"Return to machine")
	tap(KEY_ESCAPE)
	await tick(4)
	check(game.free_look,"Return from machine")
	# Save from the visor while a loaded pallet is definitely moving.
	var wait:=0
	while game.yard.lines[track].cars.is_empty() and wait<690:
		await tick(1)
		wait+=1
	check(not game.yard.lines[track].cars.is_empty(),"Sled in motion")
	if wait>=690:return
	var metres:float=game.yard.lines[track].cars[0].s
	tap(KEY_F5)
	await tick(92)
	tap(KEY_F9)
	tap(KEY_F9)
	await tick(2)
	var end:=Time.get_ticks_msec()+60000
	while root_app.loading and Time.get_ticks_msec()<end: await tick(2)
	check(not root_app.loading,"Load timeout")
	game=root_app.world
	await tick(2)
	check(game.yard.lines.has(track) and not game.yard.lines[track].cars.is_empty(),"Cargo persists")
	if not game.yard.lines.has(track) or game.yard.lines[track].cars.is_empty(): return
	check(absf(game.yard.lines[track].cars[0].s-metres)<1.,"Cargo position persists")
	check(game.orders.focused=="ceramic","Recipe pin restored")
	check(game.actor.position.distance_to(game.yard.units[press].position)<10.,"Player can unload after restoring")
	await tick(55)
	capture("restored_quarry")


func expedition_log() -> void:
	tap(KEY_TAB)
	await tick(7)
	check(game.panel==game.desk,"Field desk")
	tap(KEY_TAB)
	await tick(3)
	check(game.panel==null and game.free_look,"Tab toggles the desk closed")
	pad(JOY_BUTTON_BACK)
	await tick(3)
	check(game.panel==game.desk,"View opens the desk")
	pad(JOY_BUTTON_BACK)
	await tick(3)
	check(game.panel==null and game.free_look,"View toggles the desk closed")
	tap(KEY_TAB)
	await tick(3)
	capture("manifest")
	await on_row("need")
	check(game.panel==game.processes and game.processes.whole,"Full bill")
	check(game.processes.bill.raw.get("ore",0)>0,"Net requirement")
	capture("need")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	await tick(4)
	capture("cycles")
	pad(JOY_BUTTON_B)
	await tick(3)
	check(game.panel==game.desk,"Order navigation")
	tap(KEY_E)
	await tick(3)
	capture("relays")
	check(game.can_reach(home),"Reach habitat via connected relay")
	await on_row("view:"+str(home))
	check(game.terminal.unit_id==home,"Remote station")
	await on_row("deliver")
	check(game.orders.delivered.is_empty() and not game.pilot.unlocked,"Remote delivery forbidden")
	tap(KEY_ESCAPE)
	await tick(4)
	tap(KEY_TAB)
	await tick(3)
	tap(KEY_Q)
	tap(KEY_Q)
	await tick(4)
	capture("forecast")
	tap(KEY_E)
	await tick(4)
	capture("clock")
	await on_row("time:30")
	await tick(21)
	check(game.shift.remaining>0. and game.shift.remaining<30.,"Advance clock")
	pad(JOY_BUTTON_B)
	await tick(5)
	check(game.shift.remaining==0. and game.panel==game.desk,"Interrupt wait")
	for cycle in 2:
		var made:int=game.yard.printed.get("frame",0)
		if made>=12:break
		var goal:=3 if made<3 else 12
		if not await on_row("until:"+str(goal)): return
		var ticks:=0
		while game.shift.remaining>0. and ticks<920:
			await tick(2)
			ticks+=2
			if ticks==44: capture("advancing_"+str(goal))
		print("Waiting ",ticks," ticks. Stopped ",game.shift.reason,"  ",game.yard.time," total ",game.yard.printed)
		check(game.yard.printed.get("frame",0)==goal,"Interrupt at %d frames"%goal)
		# The press ends the wait in physics. Let the next display frame
		# repopulate the desk before reading its rows.
		await tick(1)
		check(game.desk.rows[0].id!="stop","Clock controls restored on next display frame")
	check(game.yard.printed.get("frame",0)>=12,"Printed twelve frames")
	check(game.shift.remaining==0.,"Resume on production")
	tap(KEY_ESCAPE)
	await tick(3)


func delivery() -> void:
	await focus(press)
	tap(KEY_E)
	await tick(4)
	capture("finished")
	if not await on_row("take:frame"):return
	check(game.yard.frames>=12,"Collect pressed frames")
	tap(KEY_ESCAPE)
	await tick(6)
	await head_to(-62.,-46.)
	await head_to(-32.,-41.)
	await head_to(-3.,-26.)
	await head_to(17.,-23.)
	await walk_to(Vector3(17.,.9,-8.))
	check(game.camp.cabin==home and game.camp.zone=="habitat","Deliver inside the pressure station")
	await face(game.yard.units[home].position+Vector3(2.5,2.18,2.14))
	check("3" in game.visor.guidance.note and "12" in game.visor.guidance.note,"Explain early unlock and order total")
	capture("homebound")
	print("Delivery target ",game.target," / ",home," at ",game.actor.position)
	check(game.target==home or game.camp.cabin==home,"Arrive at terminal")
	tap(KEY_E)
	await tick(6)
	var row:Dictionary=game.terminal.rows[0]
	check(row.id=="deliver" and "12 / 12" in row.value,"Offer the whole delivery")
	check("3" in row.note and "12" in row.note,"Same targets at Hearth")
	capture("first_delivery")
	if not await on_row("deliver"):return
	await tick(43)
	capture("phase_two")
	check(game.pilot.unlocked,"Release transport lock")
	check(game.yard.phase==2 and game.orders.history.size()==1,"Second order and permanent receipt")
	check(game.orders.history[0].goods.frame==12,"Consume twelve delivered frames")
	check(game.orders.delivered.is_empty(),"Next order empty")
	tap(KEY_F5)
	await tick(10)


func complete_order() -> void:
	await power_quarry()
	if not failed: await test_panel()
	if not failed: await test_recipes()
	if not failed: await expedition_log()
	if not failed: await delivery()


func _run() -> void:
	await complete_order()
	print("First Light from a fresh campaign. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
