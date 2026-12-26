extends "res://tests/visual/noor.gd"
## Staff the last empty seat, inspect the control room and run a full
## flight-readiness watch on the same network that made the tracking kit.


func reception() -> void:
	var y=game.yard
	var s=game.provisions
	check(game.crew.team.size()==3 and game.orders.residents==3,"Three signed on")
	if failed:return
	var noor=game.crew.team[2]
	await face(y.units[wing].position+Vector3(-.3,1.74,0.))
	var step:=""
	var duties:=[]
	var queue:=[]
	for loop in 870:
		if loop%5==0:
			var lock:Dictionary=y.units[home].lock
			check(lock.inner==0. or lock.outer==0.,"Pressure lock interlock")
		var voice:String=game.channel.current
		if voice and not voice in queue:
			queue.append(voice)
			print("Radio ",voice)
		if step!=noor.activity:
			step=noor.activity
			print("Noor ",step,"  ",noor.actor.position,"   ",y.time)
			duties.append(step)
			if noor.actor.visible and noor.actor.position.z>1.:
				await face(noor.actor.position+Vector3.UP*1.25)
				if noor.actor.position.z>5.:capture("noor_"+str(duties.size()))
		if s.aboard==3 and not noor.entering and noor.actor.visible and noor.actor.position.z>6.9:break
		await tick(6)
	check(s.aboard==3 and not noor.entering,"Finish pressure cycle and sign in")
	if failed:return
	await tick(50)
	await face(noor.actor.position+Vector3.UP*1.24)
	capture("flight_room")
	print("Crew ",s.aboard,"   ",s.status(),"  garden ",s.harvests,"   now ",game.orders.steady)
	for person in game.crew.team:
		print("On shift ",person.call_name,"   ",person.actor.position,"   ",person.activity)
	await save_session()


func sustain() -> void:
	var s=game.provisions
	for n in 4:
		if game.orders.steady>=180. or failed:break
		await skip(180)
		print("Duty ",game.orders.steady," s  ",s.status()," rations ",s.stock)
		current()
		if game.shift.reason:print("Wait ",game.shift.reason)
	check(game.orders.steady==180. and game.orders.continuous(),"Three-minute crew watch")
	var bill:Array=game.orders.requirements()
	check(s.harvests>=1 and bill.has(["Harvest a nursery crop",true]),"Nursery signed off")
	check(bill.any(func(r:Array)->bool:return r[0].begins_with("Sustain all crew") and r[1]),"Crew watch signed off")
	check(not game.orders.qualified(),"No launch without hardware")
	if failed:return
	await tick(25)
	capture("ready_room")
	await save_session()


func run_watch() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await arrive_noor()
	if failed or not game:return
	if game.provisions.aboard<3:await reception()
	if not failed:await sustain()


func _run() -> void:
	await run_watch()
	print("Flight readiness. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
