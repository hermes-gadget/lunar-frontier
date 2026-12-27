extends "res://tests/frontier/rail_parts.gd"
const Board:=preload("res://scripts/frontier/ui/rail_board.gd")
## Commission a real mine express with the carried stock. Ride the loaded
## consist and verify the receiving conveyor respects the workshop limit.

func commission()->bool:
	rig()
	var a:int=w.works.nearest("station",LOADER)
	var b:int=w.works.nearest("station",DELIVERY)
	var signal_id:int=w.works.nearest("signal",PASS)
	var d=w.freight.transit
	var old:int=d.lines.size()
	var freight:int=d.stock(a,"ilmenite")
	var full:="--full" in OS.get_cmdline_user_args()
	var quote:Dictionary=d.cargo_window(a,b,"ilmenite")
	if not verify(freight>0 and signal_id>0,"Cargo at the western landing"):return false
	if not verify(quote.free==d.room(b,"ilmenite") and quote.available==freight,"Same capacity as dispatch"):return false
	if full:
		if not verify(quote.free==0 and quote.booked.get("ice",0)>0,"An inbound ice route holds the last slots"):return false
	elif not verify(quote.ready>0,"Leave slots for ore after ice reservations"):return false
	if not await inspect_station(a):return false
	print("PLATFORM ",w.book.title,"   ",w.book.current().id,"   ",w.book.current().verb)
	if not await pick("new") or not await pick("goods/ilmenite"):return verify(false,"Select the mine output")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not await pick("via/%d"%signal_id):return verify(false,"Append the summit signal")
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not await pick("target/%d"%b):return verify(false,"Set the workshop destination")
	print("SURVEY  ",w.book.current().description)
	if full and not verify("Already reserved" in w.book.current().description,"Show the existing reservation before payment"):return false
	await capture("136-grade")
	if not await pick("confirm"):return verify(false,"Accept electric railway estimate")
	if not verify(d.lines.size()==old+1,"New line commissioned   "+w.book.message):return false
	var train:Dictionary=d.fleet.values().back()
	var route:Dictionary=d.lines[train.line]
	print("MANIFEST ",route.item,"  ",d.stock(a,route.item)," units   ",d.room(b,route.item)," slots   ",d.stores(b,route.item))
	print("MINE EXPRESS  ",route.id,"  ",route.length," m   ",route.paid,"   ",w.book.current().verb)
	if not verify(route.a==a and route.b==b and route.via==[signal_id] and route.length>2600.,"One pass signal and both endpoints"):return false
	if not verify(route.paid==route.cost and not w.pilot.cargo.has("motor"),"Pay for the consist from the local cargo"):return false
	if not verify(w.book.current().verb=="Board","Board the freight train"):return false
	await pad(JOY_BUTTON_A)
	if not verify(w.freight.train==train.id,"Travel on the maiden ore delivery"):return false
	if full:
		await wait(700)
		return verify(train.s>0. and train.load==0 and d.stock(a,"ilmenite")==freight,"Permit the passenger trip without taking stranded ore")
	for i in 13000:
		await wait()
		if train.s>=1510.:break
		if i==90:await capture("137-west-mine")
		if i==2600:await capture("138-overlook")
		if i%1800==0:print("ASCENT ",train.s,"    ",train.speed,"  ",train.load,"   ",train.status)
	if not verify(train.s>=1510. and train.load==quote.ready and train.mode=="out","Loaded and over the pass   "+train.status):return false
	await capture("139-express")
	# close_leg saves the moving train for a cold process restart.
	return true

func receiving_ore()->bool:
	rig()
	var d=w.freight.transit
	if not verify(w.freight.train in d.fleet,"Resume as a passenger"):return false
	var train:Dictionary=d.fleet[w.freight.train]
	var route:Dictionary=d.lines[train.line]
	var start:Vector3=w.actor.position
	var paid:float=train.grid_kj
	var amount:int=train.load
	var previous:=start
	var jump:=0.
	var sign:=Board.reading(w)
	if not verify(sign.left>900. and sign.ratio>0. and not sign.platform and sign.number==train.line,"Read the moving line on the passenger display"):return false
	if not verify(sign.cargo.begins_with(str(amount)) and sign.speed>0.,"Indicate the actual ore load and speed"):return false
	await capture("139-aboard")
	for i in 11000:
		await wait()
		jump=maxf(jump,w.actor.position.distance_to(previous))
		previous=w.actor.position
		if i==1040:await capture("140-valley")
		if train.mode=="away":break
	await wait(400)
	print("DELIVERY ",train.s," m    step ",jump,"    ",route.delivered," of ",amount,"   ",train.status)
	if not verify(train.mode=="away" and train.alight and train.grid_kj>paid,"Wait for the passenger at the receiving station"):return false
	var arrival:=Board.reading(w)
	if not verify(arrival.platform and arrival.arrived and arrival.left<.1 and arrival.end==sign.end,"Stay oriented towards the arrival platform"):return false
	if not verify(jump<1. and start.distance_to(w.actor.position)>900.,"No camera jumps on approach"):return false
	await capture("141-homecoming")
	await tap(KEY_E)
	await wait(60)
	if not verify(not w.freight.riding and w.actor.is_on_floor(),"Step off on the platform"):return false
	if not verify(Board.reading(w).is_empty(),"Clear the journey panel on foot"):return false
	await wait(1500)
	var buffer:int=w.works.nearest("depot",Vector3(145,0,49))
	var supply:int=w.ops.stock(store).get("ilmenite",0)
	print("STORES  ",w.ops.stock(buffer),"   workshop ",supply,"   delivery ",route.delivered,"   reserve ",w.pilot.reserve,"   ",w.actor.position)
	if not verify(route.delivered==amount and supply>5 and supply<=24,"Ore crosses the station and intake belt"):return false
	await face(w.works.sites[buffer].pos+Vector3.UP*1.1)
	await capture("142-terminal")
	return await reload()

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await receiving_ore() if "--arrive" in OS.get_cmdline_user_args() else await commission())
