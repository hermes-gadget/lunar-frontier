extends "res://tests/frontier/rail_ride.gd"
## The power instruments are the same service pages used in the field.
## Isolated fixture purchases in the ordinary sandbox all go through the
## normal building, cable and commissioning path.
const Regional:=preload("res://scripts/frontier/industry/utilities.gd")

func fitted(kind:String,x:float,z:float)->int:
	for offset in [Vector2.ZERO,Vector2(3.,0.),Vector2(-3.,0.),Vector2(0.,3.),Vector2(0.,-3.)]:
		var piece:Dictionary=w.works.snap(kind,at(x+offset.x,z+offset.y),0,true,0)
		var id:int=w.next_id
		if not w.works.place([piece]):return id
	verify(false,"No candidate site for "+kind)
	return 0

func advance_shift()->bool:
	await tap(KEY_TAB)
	if not await pick("shift") or not await pick("1"):return false
	await wait(92)
	return true

func stand(p:Vector3,target:Vector3):
	w.actor.warp(p+Vector3.UP*.04)
	await wait(28)
	await face(target)
	await wait(4)

func yard()->bool:
	var tower:=fitted("solar_tower",0.,-33.)
	var limit:=fitted("substation",15.,-27.)
	var dish:=fitted("beam_dish",15.,-13.)
	var receiver:=fitted("rectenna",81.,-32.)
	var workshop:=fitted("district_heat",69.,-34.)
	var generator:=fitted("reactor_hall",-28.,-39.)
	var pod:=fitted("reactor_pod",-37.,-26.)
	var sink:=fitted("radiator",-29.,-24.)
	if failures:return false
	for x in [-14.,-4.,6.,16.]:
		var unit:=fitted("heliostat",x,-55.)
		if not unit or not connect_feed(unit,tower):return false
	for pair_data in [[tower,limit],[limit,dish],[generator,pod],[generator,sink],[generator,tower],[receiver,workshop]]:
		if not connect_feed(pair_data[0],pair_data[1]):return false
	if not await advance_shift():return false
	var m:Dictionary=w.net.machines[dish]
	var r:Dictionary=w.net.machines[receiver]
	verify(w.net.machines[generator].generation>0.,"Hall ready")
	verify(w.net.machines[tower].get("modules",0)==4,"Assigned bank")
	await stand(at(28.,12.),Vector3(-5.,7.8,-38.))
	await capture("solstice")
	await stand(at(-28.,-7.),Vector3(-31.,3.8,-33.))
	await capture("fission")
	await stand(at(m.pos.x,m.pos.z+4.3),m.pos+Vector3.UP*3.)
	await capture("dish")
	w.inspect(dish)
	await wait(3)
	var wanted:="utility/"+str(receiver)
	var b=w.book
	var ix:int=b.rows.find_custom(func(row):return row.id==wanted)
	if not verify(ix>=0,"Aim control on Operation   "+str(b.page)+"   "+str(b.rows.map(func(row):return row.id))):return false
	b.choose(ix)
	await capture("choose")
	if not await pick(wanted):return false
	await wait(92)
	if not verify(m.get("target")==receiver and r.get("received_kj",0.)>0.,"Paid power beamed to second circuit   "+m.status):return false
	await capture("coupled")
	await close_pages()
	await stand(at(92.,-12.),r.pos+Vector3.UP*3.)
	await capture("receiving")
	if not verify(w.works.power(workshop),"Rectenna powers return pump"):return false
	if not await reload():return false
	verify(w.net.machines[dish].target==receiver and w.net.machines[receiver].get("received_kj",0.)>0.,"Cold route")
	return true

func exercise():
	await cold()
	seed(48211)
	if await fresh(2):
		w=shell.world
		await yard()
	finish()
