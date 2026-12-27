extends "res://tests/frontier/west_line.gd"
## From a real ore delivery, commission the second and third automated
## turnarounds. All production uses the existing machines and their queues.

func home_platform()->bool:
	if not await stroll(-37,-7) or not await stroll(-29,-8):return false
	if not await stroll(-25,-16) or not await stroll(-14,-13):return false
	if not await stroll(-4,-14) or not await stroll(-2,-10):return false
	return await pipe_walk(4,-12) and await stroll(8,-12)

func retool()->bool:
	rig()
	var m:Dictionary=w.port.manifests[w.works.nearest("pad",origin)]
	if not verify(m.automatic and not m.reloaded,"Ready for an automated turnaround"):return false
	if w.port.flights==1:
		if not await home_platform():return false
	elif not await out_to_work():return false
	for item in ["plate","wire"]:
		var held:int=w.pilot.cargo.get(item,0)
		if held and not await cargo(store,item,held,false):return false
	return await load_workstations()

func filter_return(demonstrate:=false)->bool:
	rig()
	var wash:int=w.works.nearest("purifier",origin)
	if not await walk(yard(Vector3(9,0,-21)),1.25,false) or not await walk(yard(Vector3(8,0,-13)),1.25,false):return false
	if not await stroll(6,-10):return false
	var need:int=w.net.link_cost("lift",storehouse,wash).plate
	print("LIFT  ",need," plates and 1 wire to supply the wash")
	# The tanker was already quoted against all wire held by the two depots.
	if not await cargo(store,"ore",need+1) or not await craft("plate",need):return false
	if not demonstrate and not await craft("wire",1):return false
	if not await stroll(3,-12) or not await pipe_walk(3,-7) or not await stroll(4,-4):return false
	if not await stroll(5,5) or not await stroll(15,7):return false
	await tap(KEY_T)
	if not await pick("lift") or not await target(storehouse):return false
	await tap(KEY_E)
	if not verify(w.work.start==storehouse,"Start at upper store"):return false
	if not await stroll(5,5) or not await stroll(4,-4):return false
	if not await stroll(3,-7) or not await pipe_walk(3,-12):return false
	if not await stroll(10,-11) or not await stroll(18,-12) or not await stroll(18,-21):return false
	if not await target(wash):return false
	await capture("143-shared" if demonstrate else "143-feed")
	if not verify(w.work.problem=="","Return filters from deck    "+w.work.problem):return false
	if demonstrate:
		var warning:Dictionary=w.work.shared_parts
		print("SHARED  ",warning)
		if not verify(warning.get("item")=="wire" and warning.destination==mill and warning.units==1,"Detect the exact downstream shortage"):return false
		if not verify(w.shortcuts().back()[1]=="Clear source","One Back hint for a selected start"):return false
		var n:int=w.net.links.size()
		await tap(KEY_ESCAPE)
		return verify(w.net.links.size()==n and not w.work.shared_parts and w.work.start==0,"Dismiss the warning without placing")
	if not verify(w.work.shared_parts.is_empty(),"Handmade wire protects queued work"):return false
	await tap(KEY_E)
	await tap(KEY_ESCAPE)
	var line:Dictionary=w.net.links.values().back()
	if not verify(line.a==storehouse and line.b==wash,"Direct return path to water plant"):return false
	return await reload()

func dry()->bool:
	rig()
	if not await back_to_air():return false
	var m:Dictionary=w.port.manifests[w.works.nearest("pad",origin)]
	var stalled:=0
	var seen:={}
	for i in 42:
		print("TURN ",i,"    ",w.pilot.reserve,"    ",m.stock)
		if m.stock.get("tanker",0)==1:break
		# An unrelated mine can keep increasing global totals indefinitely.
		var current:={}
		for id in w.net.machines:
			var machine:Dictionary=w.net.machines[id]
			if machine.jobs:current[id]=[machine.jobs.front().id,machine.jobs.front().remaining,machine.progress,machine.stock.duplicate()]
		stalled=stalled+1 if current==seen else 0
		if stalled>=4:break
		seen=current
		if not await rest("5"):return false
		machine_report()
	if not m.stock.has("tanker"):
		account("ORDER BLOCK")
		for id in w.net.machines:
			var machine:Dictionary=w.net.machines[id]
			if not machine.jobs.is_empty():print("AWAIT ",id,"  ",machine.jobs.front(),"  ",machine.status,"   ",w.net.queue_window(id))
		return verify(false,"Tanker reaches the pad automatically")
	if not verify(m.paid.get("tanker")==1 and w.ops.stock(store).get("tanker",0)==0,"Ground crew transfer debits physical hardware"):return false
	if not await out_to_work():return false
	await tap(KEY_TAB)
	if not await pick("port"):return false
	await capture("144-tanker")
	await close_pages()
	return await reload()

func refuel()->bool:
	rig()
	var id:int=w.works.nearest("pad",origin)
	var pad:Dictionary=w.port.manifests[id]
	var pairs:=0
	for key in ["oxygen_liquid","hydrogen_liquid"]:
		var ready:int=pad.stock.get(key,0)
		for source in w.port._sources(id):ready+=int(source.stock.get(key,0))
		pairs=maxi(pairs,int(w.port.PARTS[key])-ready)
	print("NEW FUEL  ",pairs," pairs   on pad ",pad.stock)
	if not verify(pairs>0,"Make fresh propellants for the next flight"):return false
	return await liquid_order(pairs,true)

func mars_departure()->bool:
	if not await fly(3):return false
	var port=w.port
	if not verify(w.career.era==9 and w.career.contract==0 and port.flights==3,"Return to the same settlement in Free play"):return false
	for receipt in port.history:
		if not verify(receipt.spent==port.PARTS,"Every orbital delivery has a paid manifest"):return false
	await tap(KEY_TAB)
	if not await pick("orders"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(w.book.tab==1 and w.career.outstanding()=={"steel":20,"chassis":1},"Independent work is available after Mars"):return false
	await capture("145-independent")
	await close_pages()
	return true

func exercise()->void:
	if not await join_campaign():finish();return
	var args:=OS.get_cmdline_user_args()
	if "--advisory" in args:await close_leg(await filter_return(true),false)
	elif "--filters" in args:await close_leg(await filter_return())
	elif "--dry" in args:await close_leg(await dry())
	elif "--fuel" in args:await close_leg(await refuel())
	elif "--second" in args:await close_leg(await fly(2))
	elif "--third" in args:await close_leg(await mars_departure())
	else:await close_leg(await retool())
