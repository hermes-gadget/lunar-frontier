extends "res://tests/frontier/rail_ride.gd"
## Paid sandbox. Supply construction parts and two field packs, then use
## actual station power, service bills, menu actions, reservations and
## passenger controls. --resume can reopen the saved return in a new process.
const Board:=preload("res://scripts/frontier/ui/rail_board.gd")
const Readouts:=preload("res://scripts/frontier/ui/readouts.gd")
var origins:={}
var line_id:int
var train_id:int

func _provision(parts:Dictionary)->bool:
	for key in parts:
		var n:=maxi(0,parts[key]-w.pilot.cargo.get(key,0))
		if not verify(w.pilot.retain(key,n)==n,"Controlled stock · "+key):return false
	return true

func _site(kind:String,p:Vector3)->int:
	var bill:Dictionary=w.works.cards[kind].cost
	if not _provision(bill):return 0
	var id:=site(kind,p)
	if not verify(id>0 and w.works.bills.get(id)==bill,"Receipt for "+kind):return 0
	return id

func _wire(a:int,b:int)->bool:
	var line:={"kind":"power","a":a,"b":b,"tier":1,"via":[]}
	var bill:Dictionary=w.works.line_cost(line)
	var id:int=w.next_id
	return _provision(bill) and connect_feed(a,b) and verify(w.works.bills.get(id)==bill,"Paid cable")

func _works(p:Vector3,name:String,key:String,count:int)->int:
	w.actor.warp(at(p.x+9.,p.z+5.)+Vector3.UP*.1,0.,0.)
	await wait(30)
	var stop:=_site("station",p)
	var supply:=_site("fission",at(p.x,p.z+16.))
	var field:=_site("radiator",at(p.x+12.,p.z+21.))
	var depot:=_site("depot",at(p.x+9.,p.z+11.))
	if not stop or not supply or not field or not depot:return 0
	if not verify(w.works.rename(name,stop)=="","Name the station"):return 0
	for id in [field,stop,depot]:
		if not _wire(supply,id):return 0
	for i in 80:w._simulate(.5)
	if not verify(w.works.power(stop) and w.works.power(depot),"Both service and storage have a live feed"):return 0
	if not _provision({key:count}):return 0
	var moved:String=w.ops.transfer(1,depot,key,count)
	if not verify(w.ops.stock(depot).get(key)==count and not w.pilot.cargo.has(key),"Move the stock from the pack · "+moved):return 0
	origins[stop]=depot
	return stop

func _seek(id:String)->bool:
	for i in w.book.rows.size():
		if w.book.current().get("id")==id:return true
		await pad(JOY_BUTTON_DPAD_DOWN)
	return verify(false,"Missing control "+id)

func _install()->bool:
	if not verify(w.sandbox and not w.unlimited,"Build with ordinary receipts"):return false
	arrival=await _works(at(-248.,-16.),"Nightingale","ice",15)
	if not arrival:return false
	departure=await _works(at(14.,-16.),"Pioneer Yard","wire",14)
	if not departure:return false
	if not verify(w.net.set_limit(origins[departure],"ice",12),"Set the receiving amount"):return false
	var d=w.freight.transit
	var quote:Dictionary=d.proposal(departure,arrival)
	if not verify(quote.error=="","Route survey · "+quote.error):return false
	if not _provision(quote.cost):return false
	w.book.open("dispatch",{"id":departure})
	if not await pick("new") or not await pick("goods/wire") or not await pick("target/%d"%arrival):return false
	if not verify(w.book.current().id=="confirm","Paid track review"):return false
	await capture("51-review")
	await pad(JOY_BUTTON_A)
	if not verify(d.lines.size()==1 and d.fleet.size()==1,"Commission a single paid service"):return false
	line_id=d.lines.keys()[0]
	train_id=d.fleet.keys()[0]
	var line:Dictionary=d.lines[line_id]
	if not verify(line.paid==quote.cost and not line.has("return_item"),"Pay track and car once, one-way by default"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not await _seek("return"):return false
	await capture("52-empty")
	await pad(JOY_BUTTON_A)
	if not verify(w.book.context.get("stage")=="return" and w.book.current().id=="pickup/","Select a return from Schedule"):return false
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	verify(not w.book.rows.any(func(row):return row.id=="pickup/wire"),"No circular dispatch")
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	verify(w.book.rows.any(func(row):return row.id=="pickup/water"),"Rail can carry a return fluid")
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not await _seek("pickup/ice"):return false
	await capture("53-choice")
	await pad(JOY_BUTTON_A)
	if not verify(w.book.tab==1 and w.book.current().id=="return" and line.get("return_item")=="ice","A commits and returns to the same control"):return false
	verify(Readouts.status(w,3).front().paired,"Bidirectional service on the freight chart")
	verify(d.cargo_window(arrival,departure,"ice").ready==12 and d.stock(arrival,"ice")==15,"Preview respects the intake limit without borrowing cargo")
	await capture("54-schedule")
	await pad(JOY_BUTTON_X)
	if not verify(not line.has("return_item"),"Quick disable"):return false
	await pad(JOY_BUTTON_A)
	if not await _seek("pickup/ice"):return false
	await pad(JOY_BUTTON_A)
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	if not verify(w.book.current().verb=="Board","Board beside the paid train"):return false
	await pad(JOY_BUTTON_A)
	return verify(w.freight.train==train_id,"Ride the freight service")

func _reach(mode:String,toward:=0.)->bool:
	var d=w.freight.transit
	var v:Dictionary=d.fleet[train_id]
	var length:float=d.lines[line_id].length
	for i in 1100:
		if v.mode==mode and (v.s if mode=="out" else length-v.s)>=length*toward:
			await wait(12)
			return true
		w._simulate(.2)
		if i%5==0:await wait()
	return verify(false,"Expected "+mode+"   "+v.mode+"   "+v.status)

func _carry()->bool:
	await wait(180)
	if not await _reach("out",.3):return false
	var d=w.freight.transit
	var v:Dictionary=d.fleet[train_id]
	if not verify(v.return_order=="ice" and v.load==14 and v.grid_kj>0.,"Funded outward load with a pickup order"):return false
	verify(Board.reading(w).item=="wire","Outward freight icon follows the actual cargo")
	await capture("55-outbound")
	if not await _reach("away"):return false
	for i in 40:w._simulate(.2)
	verify(v.alight and d.stock(arrival,"wire")==0 and w.freight.train==train_id,"Wait for the passenger")
	w.book.open("dispatch",{"line":line_id})
	if not verify(w.book.current().verb=="Ride back","Return trip from the far platform"):return false
	await pad(JOY_BUTTON_A)
	if not await _reach("return",.26):return false
	if not verify(v.load==12 and v.get("return_item")=="ice" and d.stock(arrival,"wire")==14 and d.stock(arrival,"ice")==3,"A real transfer and a partial return"):return false
	verify(Board.reading(w).item=="ice","The return icon changes with the load")
	await capture("56-homeward")
	w.book.open("dispatch",{"line":line_id})
	await wait(4)
	await capture("57-loaded")
	await pad(JOY_BUTTON_RIGHT_STICK)
	if not verify(not w.book.visible and w.pilot.pin.get("site")==departure,"Pin the actual destination from the return car"):return false
	w.book.open("dispatch",{"line":line_id})
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not await _seek("return"):return false
	await capture("58-claim")
	await pad(JOY_BUTTON_RIGHT_STICK)
	if not verify(not w.book.visible and w.pilot.pin.get("site")==arrival,"The schedule instead pins the pickup"):return false
	w.book.open("dispatch",{"line":line_id})
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not await _seek("return"):return false
	await pad(JOY_BUTTON_A)
	if not await _seek("pickup/"):return false
	await capture("59-disable")
	await pad(JOY_BUTTON_A)
	verify(not d.lines[line_id].has("return_item") and v.load==12 and v.return_item=="ice","Disable without relabelling the manifest")
	w.book.close()
	await tap(KEY_M)
	for i in 3:await pad(JOY_BUTTON_RIGHT_SHOULDER)
	if not verify(w.map.visible and w.map.layer==3 and w.map.rows.front().name=="Pioneer Yard ↔ Nightingale","Both directions remain on the map while laden"):return false
	await pad(JOY_BUTTON_DPAD_DOWN)
	await capture("59-map")
	await pad(JOY_BUTTON_B)
	await tap(KEY_F5)
	var archive:Dictionary=shell.archive.read("quick").get("state",{}).get("freight",{})
	return verify(archive.get("train")==train_id and archive.transit.fleet[train_id].return_item=="ice","Save the occupied return")

func _receive()->bool:
	var d=w.freight.transit
	if not verify(w.freight.train in d.fleet,"Restore occupied service"):return false
	train_id=w.freight.train
	var v:Dictionary=d.fleet[train_id]
	line_id=v.line
	var line:Dictionary=d.lines[line_id]
	var board:=Board.reading(w)
	print("RETURN  ",v.id,"  ",v.mode,"  ",v.s," m  ",v.grid_kj," kJ  ",board.cargo)
	if not verify(v.mode=="return" and v.return_item=="ice" and not line.has("return_item") and board.reverse and board.cargo.contains(w.item("ice")),"Resume the locked manifest with its passenger"):return false
	verify(board.item=="ice","Restore the cargo icon after disabling the order")
	await tap(KEY_E)
	verify(w.freight.train==train_id,"Moving train interlock")
	await capture("60-reloaded")
	if not await _reach("home"):return false
	await wait(215)
	verify(v.alight and not d.stock(line.a,"ice") and line.passengers==2,"The return waits for dismount")
	await capture("61-arrival")
	await tap(KEY_E)
	await wait(48)
	for i in 38:w._simulate(.2)
	if not verify(not w.freight.riding and w.actor.is_on_floor() and w.actor.position.distance_to(d.stops[line.a].pos)<6.,"Walk out onto the home platform"):return false
	verify(d.stock(line.a,"ice")==12 and d.stock(line.b,"wire")==14 and d.stock(line.b,"ice")==3,"Exact receiving stores")
	verify(d.delivered=={"wire":14,"ice":12} and d.trips==2 and not v.load and not v.has("return_item"),"Two consignments, no phantom stock")
	verify(Readouts.status(w,3).front().name=="Pioneer Yard → Nightingale","Ordinary map arrow after the final return")
	w.book.open("dispatch",{"id":0})
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await capture("62-receipts")
	w.book.close()
	print("DELIVERED  ",d.delivered,"   ",d.tonnes," tonnes   ",v.grid_kj," kJ")
	return true

func exercise():
	await cold()
	var resume:bool="--resume" in OS.get_cmdline_user_args()
	if not resume:
		seed(48211)
		if not await fresh(1):finish();return
		w=shell.world
		if not await _install() or not await _carry():
			if not failures:verify(false,"Service did not complete")
			await capture("failure")
			finish()
			return
		await tap(KEY_F9)
		await tap(KEY_F9)
	else:await tap(KEY_ENTER)
	if await settle():
		w=shell.world
		if not await _receive():await capture("failure")
	finish()
