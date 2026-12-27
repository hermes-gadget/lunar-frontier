extends "res://tests/frontier/pit.gd"
## These are ordinary links placed by hand at ground level. Keep the cable
## parallel but walk clear of the item carriers on the return trip.

func span(kind:String,a:int,b:int,stops:Array,shot:="",floor_length:=100.)->bool:
	var before:int=w.net.links.size()
	await tap(KEY_T)
	if not await pick(kind) or not await target(a):return false
	await tap(KEY_E)
	if not verify(w.work.start==a,"Select the source of the long "+kind):return false
	for p:Vector3 in stops:
		if not await walk(surface(p),1.25):return false
	if not await target(b):return false
	if not verify(w.work.problem=="","Span from %d to %d   "%[a,b]+w.work.problem):return false
	if shot!="":await capture(shot)
	await tap(KEY_E)
	await tap(KEY_ESCAPE)
	await wait(12)
	if not verify(w.net.links.size()==before+1 and w.work.tool=="","Build and release "+kind):return false
	var line:Dictionary=w.net.links.values().back()
	print("SPAN   ",kind,"   ",a," → ",b,"   %.2f m   "%line.length,w.pilot.cargo)
	return verify(line.kind==kind and line.a==a and line.b==b and line.length>floor_length,"Delivered span")

func conveyor()->bool:
	rig()
	var pit:int=w.works.nearest("digger",BASALT_PIT)
	var split:int=w.works.nearest("junction",PIT_SWING)
	var merge:int=w.works.nearest("junction",YARD_SWING)
	if not verify(pit!=miner and split!=merge,"New production site"):return false
	if not await span("belt",pit,split,[PIT_SWING+Vector3.BACK*7.],"53-long-haul"):return false
	if not await span("belt",split,merge,[YARD_SWING+Vector3.BACK*7.]):return false
	if not await span("belt",merge,store,[Vector3(140,0,66),Vector3(154,0,50),yard(Vector3(-2,0,-10))],"54-intake"):return false
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await conveyor())
