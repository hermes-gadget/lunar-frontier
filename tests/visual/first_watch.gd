extends "res://tests/visual/second_order.gd"
## Resume the final delivery, then meet the first specialist through the
## actual airlock. The runner observes transforms and sends camera input.

func receive_guest() -> void:
	if "--resume" in OS.get_cmdline_user_args():await return_to_site()
	else:
		await loaded()
		if not failed and game.pilot.driving:await final_leg()
	if failed:return
	var observe:bool=game.yard.phase==2
	if observe:await present_cargo()
	if failed:return
	check(game.crew.team.size()==1 and game.orders.residents==1,"One specialist assigned")
	if failed:return
	var member=game.crew.team[0]
	if observe:
		check(game.channel.current=="inez_ramp" and game.visor.speaker.begins_with("Inez"),"Hear the arrival")
		capture("call_ramp")
	var hall:Vector3=game.yard.units[home].position
	await face(hall+Vector3(.28,2.4,-5.))
	var latest:=""
	var previous:Vector3=member.actor.position
	var visited:=[]
	var shot:=0
	var seal_call:=false
	for i in range(0,60*57,6):
		var duty:String=member.activity
		var guest:Vector3=member.actor.position
		var lock:Dictionary=game.yard.units[home].lock
		if guest.distance_to(previous)>.49:
			fail("Arrival discontinuity %s to %s"%[previous,guest])
			return
		previous=guest
		check(lock.inner==0. or lock.outer==0.,"Two occupied hatches never open together")
		if latest!=duty:
			print("At %.2f "%(i/60.),duty," ",guest," ",member.actor.inside," ",member.actor.activity,
				"  hatch ",lock.inner," ",lock.outer)
			latest=duty
			visited.append(latest)
		if not seal_call and game.channel.current=="inez_seals":
			seal_call=true
			capture("call_seal")
		if guest.z-hall.z> -4.6 and shot==0:
			shot=1
			capture("first_arrival")
		if guest.z-hall.z> -2.2 and shot==1:
			shot=2
			capture("inez_entry")
		if guest.z-hall.z>1.2 and shot==2:
			shot=3
			await face(hall+Vector3(0.,2.4,6.5))
		if guest.z-hall.z>5. and shot==3:
			shot=4
			capture("through_link")
			await walk_to(hall+Vector3(.0,.9,7.55))
			await face(guest+Vector3(1.7,1.45,3.8))
			previous=member.actor.position
			check(game.camp.cabin==wing,"Follow Inez to quarters")
			if failed:return
			capture("check_in")
		if duty=="Off duty" and shot==4:
			shot=5
			await face(guest+Vector3.UP*1.46)
			await tick(73)
			previous=member.actor.position
			check(member.focused,"Notice a visitor")
			check(game.colleague==member,"Identify colleague across the aisle")
			check((-member.actor.global_basis.z).dot(guest.direction_to(game.camera.position))>.54,"Turn into the aisle")
			capture("acknowledge")
		if member.at_desk and duty!="Sitting down":
			await face(guest+Vector3.UP*1.12)
			await tick(24)
			capture("desk_work")
			break
		await tick(6)
	check(member.at_desk,"Complete walk to desk")
	if observe:check(seal_call and game.channel.played.has("inez_seals"),"Hear the full seal call")
	check("Waiting for pressure" in visited or "Changing suit" in visited,"Suit and pressure cycle")
	check(member.actor.inside and member.actor.activity==&"seated","Change out of pressure gear")
	if failed:return
	var chair:Vector3=member.actor.position
	await save_session()
	tap(KEY_F9)
	tap(KEY_F9)
	await wait_game()
	await tick(10)
	check(game.crew.team.size()==1,"Restore active watch")
	if observe:check(game.channel.played.has("inez_ramp") and game.channel.current=="","Remember completed transmission")
	if failed:return
	member=game.crew.team[0]
	check(member.actor.position.distance_to(chair)<.01 and member.actor.activity==&"seated","Restore action and station")
	capture("watch_restored")
	await save_session()


func _run() -> void:
	await receive_guest()
	print("First specialist. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
