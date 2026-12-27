extends "res://tests/frontier/rail_blocks.gd"
## The same metered yard, charge intervals, interlocks and cold reload as
## rail_blocks, with paid services and independent manifests on each leg.
const Carrier:=preload("res://scripts/frontier/sim/carrier_record.gd")
const Board:=preload("res://scripts/frontier/ui/rail_board.gd")
const FleetPage:=preload("res://scripts/frontier/ui/freight_view.gd")
var service:int
var car:int

func _yard(kind:String,item:String,length:=300.)->void:
	_new()
	w.transit=d
	w.unlimited=false
	for i in 2:
		var p:=Vector3.RIGHT*i*length
		station(1+i,kind,p)
		station(3+i,"depot",p+Vector3.BACK*12.)
		station(5+i,"tank",p+Vector3.FORWARD*12.)
		station(101+i,"tracking",p+Vector3.RIGHT*11.)
		for j in [1,3,5]:
			expect(w.net.wire(500+j+i,"power",101+i,j+i)=="","Wire the station and nearby stores")
		feed[1+i]=true
	w.trail.assign([Vector3.ZERO,Vector3.RIGHT*length])
	_tick(6)
	var bill:Dictionary=d.proposal(1,2).cost.duplicate()
	w.pilot.cargo=bill.duplicate()
	expect(d.create(1,2,item)=="","Pay for "+kind)
	service=d.lines.keys()[0]
	car=d.fleet.keys()[0]
	expect(w.pilot.cargo.is_empty() and d.lines[service].paid==bill,"Debit exactly the approved parts")
	expect(not d.lines[service].has("return_item") and Carrier.valid({"transit":d.snapshot()}),"Existing services start one way")

func _until(mode:String,back:=false,limit:=2600)->bool:
	var v:Dictionary=d.fleet[car]
	for i in limit:
		_tick()
		if v.mode==mode and (not back or v.has("return_item")):
			expect(true,"Reach "+mode)
			return true
	expect(false,"Expected %s with return=%s, got %s   %s   %d aboard"%[mode,back,v.mode,v.status,v.load])
	return false

func _save()->void:
	expect(Carrier.valid({"transit":d.snapshot()}),"Save a valid schedule and load")
	_reload()

func _tern()->void:
	_yard("terminal","wire")
	var line:Dictionary=d.lines[service]
	var old:=d.running_cost(line,"wire")
	expect(d.set_return(service,"wire")!="" and d.set_return(service,"water")!="" and d.set_return(service,"bogus")!="","No circular or incompatible pickup")
	expect(d.set_return(service,"ice")=="","Choose a heavier return")
	var quote:=d.running_cost(line,"wire")
	expect(quote.energy>old.energy and quote.seconds>old.seconds and quote.reserve>=quote.energy*d.Traction.CHARGER-.002,"Price both legs")
	w.net.deposit(4,"ice",48)
	_tick(50)
	var v:Dictionary=d.fleet[car]
	expect(v.mode=="home" and not v.load and not metered,"No extra journey or free cargo")
	w.net.deposit(3,"wire",7)
	_tick(23)
	expect(v.mode=="home" and v.load==7 and v.battery_kj>0. and not v.has("return_order"),"Charge for the actual outward load and reserve before departure")
	_save()
	if not _until("out"):return
	v=d.fleet[car]
	line=d.lines[service]
	var out:float=d.Traction.legs(line,7.).x
	var reserve:float=d.Traction.legs(line,48.*11.).y
	expect(absf(v.used_kj-out)<.002 and v.battery_kj>=reserve-.004,"Fund the heavier return before leaving the plug")
	expect(v.return_order=="ice" and d.stock(2,"ice")==48,"A scheduled pickup is not a cargo debit")
	expect(absf(metered*d.Traction.CHARGER-v.used_kj-v.battery_kj)<.01,"Metered charge conserved")
	var bad:=d.snapshot()
	bad.fleet[car].return_order="plate"
	expect(not Carrier.valid({"transit":bad}),"Reject a stale pickup")
	bad=d.snapshot()
	bad.fleet[car].load=49
	expect(not Carrier.valid({"transit":bad}),"A pending pickup does not enlarge the cargo bay")
	bad=d.snapshot()
	bad.lines[service].item="water"
	expect(not Carrier.valid({"transit":bad}),"Both cargoes must fit the booked vehicle")
	w.net.set_limit(3,"ice",7)
	_save()
	if not _until("away",true):return
	v=d.fleet[car]
	line=d.lines[service]
	expect(v.timer>2. and v.load==7 and v.return_item=="ice" and d.stock(2,"ice")==41,"Pay for a partial load and spend time at the far stop")
	expect(d.stock(2,"wire")==7 and d.delivered=={"wire":7} and d.trips==1,"Unload before returning")
	var booked:=d.cargo_window(2,1,"ice")
	expect(booked.free==0 and booked.booked=={"ice":7},"A loaded return vehicle reserves home intake")
	var summary:=FleetPage._snapshot({"w":w},line)
	expect(summary.split and summary.returning==7 and summary.aboard==7 and not summary.blocked,"Show the homeward load in the service totals")
	var onboard:=FleetPage._snapshot({"w":w},line,car)
	expect(onboard.back and onboard.item=="ice" and onboard.held==7 and not onboard.blocked,"Reserved space is not a blockage")
	expect(d.set_return(service,"plate")=="" and d.set_return(service,"")=="" and v.return_item=="ice","Schedule edits preserve the secured return")
	var handling:float=v.timer
	d.recall(service)
	expect(v.timer==handling,"A recall does not waive loading time")
	_save()
	if not _until("return",true):return
	v=d.fleet[car]
	line=d.lines[service]
	var paid:=out+d.Traction.legs(line,7.*11.).y
	expect(absf(v.used_kj-paid)<.002 and absf(metered*d.Traction.CHARGER-paid-v.battery_kj)<.01,"Charge only actual mass and retain the unused reserve")
	for pair in [["return_item","water"],["return_item","wire"],["return_item","unknown"],["mode","out"],["load",49],["load",0]]:
		bad=d.snapshot()
		bad.fleet[car][pair[0]]=pair[1]
		expect(not Carrier.valid({"transit":bad}),"Reject invalid load   "+str(pair))
	_save()
	w.net.set_limit(3,"ice",2)
	if not _until("home",true):return
	_tick(40)
	v=d.fleet[car]
	expect(v.load==5 and v.return_item=="ice" and d.stock(1,"ice")==2 and d.trips==1,"Late intake change blocks a partial delivery")
	onboard=FleetPage._snapshot({"w":w},d.lines[service],car)
	expect(onboard.back and onboard.held==0 and onboard.aboard==5 and onboard.blocked,"The outstanding balance needs storage")
	expect(d.retire(service).contains("Unload") and w.returned.is_empty(),"Do not refund a blocked load as the outbound item")
	_save()
	w.net.set_limit(3,"ice",7)
	_tick(22)
	v=d.fleet[car]
	line=d.lines[service]
	expect(not v.load and not v.has("return_item") and line.returned=={"ice":7} and line.return_runs==1,"Finish the remainder exactly once")
	expect(d.trips==2 and d.by_mode.terminal==2 and d.delivered=={"wire":7,"ice":7} and is_equal_approx(d.tonnes,.084),"Count actual mass and two completed consignments")
	expect(d.stock(1,"ice")==7 and d.stock(2,"ice")==41 and not d.stock(1,"wire"),"All parcels accounted for")
	expect(d.retire(service)=="" and w.returned=={"hauler":1},"Recover only the paid vehicle")

func _rail()->void:
	_yard("station","water",480.)
	station(7,"tank",Vector3(472,0,-12))
	expect(w.net.wire(507,"power",102,7)=="","Second reservoir at the receiver")
	w.net.deposit(5,"water",54)
	w.net.deposit(6,"brine",40)
	expect(d.set_return(service,"brine")=="","Choose a return fluid")
	var line:Dictionary=d.lines[service]
	var quote:=d.rail_cost(line,"water")
	var old:=d.rail_cost(line,"water","")
	expect(quote.cycle>old.cycle and quote.return_rate>0.,"Include the second load and its dock time")
	w.train=car
	if not _until("away"):return
	var v:Dictionary=d.fleet[car]
	_tick(50)
	expect(v.alight and v.load==54 and not d.trips and Board.reading(w).arrived,"Wait for the seated passenger")
	_save()
	v=d.fleet[car]
	v.alight=false
	if not _until("away",true):return
	expect(v.return_item=="brine" and v.load==40 and d.stock(2,"water")==54 and not d.stock(2,"brine"),"Use separate fluid reservoirs")
	expect(d.room(1,"brine")>0 and d.room(1,"water")==0,"Reserve a compatible tank at home")
	if not _until("return",true):return
	_tick(38)
	var board:=Board.reading(w)
	expect(board.reverse and not board.arrived and board.item=="brine" and board.cargo.contains("40") and board.cargo.contains("brine"),"The passenger board names and illustrates the cargo actually aboard")
	w.net.machines[102].enabled=false
	_tick(12)
	var distance:float=v.s
	_tick(19)
	expect(not v.speed and v.s==distance and v.load==40,"Power loss on the return applies the brakes")
	_save()
	v=d.fleet[car]
	expect(Board.reading(w).cargo==board.cargo,"Restore the passenger and cargo on the same train")
	w.net.machines[102].enabled=true
	if not _until("home",true):return
	_tick(56)
	expect(v.alight and d.lines[service].get("passengers")==2 and not d.stock(1,"brine"),"Wait at home for dismount")
	w.train=0
	_tick(45)
	expect(d.delivered=={"water":54,"brine":40} and d.stock(1,"brine")==40 and not v.load,"Discharge once after dismount")
	expect(absf(metered-v.grid_kj)<.002 and v.grid_kj>0.,"Every acceleration uses the actual metered supply")

func _mixed()->void:
	_yard("station","wire",188.)
	expect(d.set_return(service,"instrument")!="","Serialised finds stay with their owner")
	expect(d.set_return(service,"water")=="","A dry outward load can return a sealed liquid")
	w.net.deposit(3,"wire",5)
	w.net.deposit(6,"water",22)
	if not _until("away",true):return
	expect(d.set_return(service,"frame")=="","Book solid cargo for the next crossing")
	w.net.deposit(3,"wire",3)
	w.net.deposit(4,"frame",7)
	expect(w.net.deposit(5,"brine",1)==1,"A different liquid enters the receiving tank after pickup")
	if not _until("home",true):return
	_tick(46)
	var v:Dictionary=d.fleet[car]
	expect(v.load==22 and v.return_item=="water" and not d.stock(1,"water"),"Never mix liquids to make a delivery")
	expect(d.stock(1,"wire")==3 and d.stock(2,"frame")==7 and d.trips==1,"Do not start a second cycle with cargo aboard")
	_save()
	expect(w.net.withdraw(5,"brine",1)==1,"Release the compatible tank")
	if not _until("away",true):return
	v=d.fleet[car]
	expect(v.return_item=="frame" and v.load==7 and d.stock(1,"water")==22 and d.stock(2,"wire")==8,"Change manifests only on the next run")
	_save()
	if not _until("home",true):return
	_tick(45)
	var line:Dictionary=d.lines[service]
	expect(line.returned=={"water":22,"frame":7} and line.return_runs==2 and d.trips==4,"Keep receipts under their original products")
	expect(d.stock(1,"frame")==7 and not d.stock(2,"water") and not d.stock(2,"frame"),"One owner per parcel after reload")
	_save()

func _turns()->void:
	_yard("terminal","wire",114.)
	var line:Dictionary=d.lines[service]
	var v:Dictionary=d.fleet[car]
	line.minimum=25
	expect(d.set_return(service,"ice")=="","Schedule a pickup before delivery")
	w.net.deposit(3,"wire",11)
	_tick(60)
	expect(not v.load,"Keep the outward minimum")
	w.net.deposit(3,"wire",1)
	if not _until("return"):return
	expect(not v.load and v.get("return_skip")=="stock","Do not wait at an empty pickup")
	if not _until("home"):return
	w.net.deposit(4,"ice",6)
	w.net.deposit(3,"wire",12)
	w.net.set_limit(3,"ice",0)
	if not _until("return"):return
	expect(not v.load and v.get("return_skip")=="space" and d.stock(2,"ice")==6,"Do not debit a shipment with no room at home")
	if not _until("home"):return
	w.net.set_limit(3,"ice",-1)
	w.net.deposit(3,"wire",12)
	w.net.deposit(4,"plate",8)
	if not _until("out"):return
	expect(d.set_return(service,"plate")=="" and not v.has("return_order"),"Cancel the pending pickup when the order changes")
	if not _until("return"):return
	expect(not v.load and d.stock(2,"plate")==8 and d.stock(2,"ice")==6,"No unauthorised substitute for an in-flight order")
	if not _until("home"):return
	w.net.deposit(3,"wire",12)
	if not _until("out"):return
	line.enabled=false
	if not _until("return"):return
	expect(not v.load and d.stock(2,"plate")==8,"A pause prevents the uncollected pickup")
	if not _until("home"):return
	line.enabled=true
	w.net.deposit(3,"wire",12)
	if not _until("out"):return
	d.recall(service)
	if not _until("return"):return
	expect(v.load==12 and not v.has("return_item") and not v.has("return_order"),"Recall brings the original cargo home")
	var notice:=FleetPage._snapshot({"w":w},line,car)
	expect(notice.recalled and notice.item=="wire" and notice.held==12,"Distinguish a recalled parcel from a new pickup")
	_save()
	if not _until("home"):return
	_tick(45)
	expect(d.stock(1,"wire")==12 and d.stock(2,"wire")==48 and d.delivered=={"wire":48},"Reloaded recall makes no new delivery")
	d.lines[service].enabled=true
	if not _until("away",true):return
	expect(d.fleet[car].return_item=="plate" and d.fleet[car].load==8,"Collect below the outward minimum")
	d.lines[service].enabled=false
	if not _until("home",true):return
	_tick(42)
	expect(d.delivered=={"wire":60,"plate":8} and d.stock(1,"plate")==8 and d.stock(2,"ice")==6,"A secured shipment survives a schedule pause")

func _convoy()->void:
	_yard("terminal","wire",480.)
	w.pilot.cargo={"hauler":1}
	expect(d.add_vehicle(service)=="" and not w.pilot.cargo,"Pay for a second Tern")
	expect(d.set_return(service,"ice")=="","Shared pickup order")
	w.net.deposit(3,"wire",96)
	w.net.deposit(4,"ice",120)
	w.net.set_limit(3,"ice",62)
	var both:=false
	for i in 3500:
		_tick()
		if d.fleet.values().all(func(v):return v.has("return_item")):
			both=true
			break
	expect(both,"Two loaded Terns on the return")
	if not both:return
	var seats:=d.cargo_window(2,1,"ice")
	var loads:Array=d.fleet.values().map(func(v):return v.load)
	loads.sort()
	expect(loads==[14,48] and seats.free==0 and seats.booked=={"ice":62},"Reserve the shared intake only once")
	for v:Dictionary in d.fleet.values():expect(seats.assigned[v.id]==v.load,"Identify each hold in the convoy")
	_save()
	# A late deposit can use the physical space. Neither Tern is allowed
	# to discard the remainder, and neither can leave with a mixed load.
	var late:int=w.net.machines[3].capacity-5
	expect(w.net.deposit(3,"plate",late)==late,"Late local delivery")
	for i in 800:
		_tick()
		if d.fleet.values().all(func(v):return v.mode=="home"):break
	_tick(45)
	var waiting:=0
	for v:Dictionary in d.fleet.values():
		waiting+=v.load
		expect(v.mode=="home" and v.has("return_item") and "Blocked" in v.status,"Keep each unpaid balance aboard")
	expect(waiting==57 and d.stock(1,"ice")==5 and d.trips==2,"The depot never exceeds its physical capacity")
	_save()
	w.net.withdraw(3,"plate",late)
	_tick(55)
	expect(d.trips==4 and d.stock(1,"ice")==62 and d.stock(2,"ice")==58,"Two complete cycles after releasing the berth")
	expect(d.delivered=={"wire":96,"ice":62} and is_equal_approx(d.tonnes,.778),"No double receipts")
	var used:=0.
	for v:Dictionary in d.fleet.values():used+=v.used_kj+v.battery_kj
	expect(absf(used-metered*d.Traction.CHARGER)<.02,"The fleet shares a single paid charger")

func _feeders()->void:
	_yard("station","ore")
	station(8,"depot",Vector3(-25,0,12))
	station(9,"tracking",Vector3(-28,0,18))
	expect(w.net.wire(601,"power",9,8)=="","Independent feeder")
	expect(w.net.wire(602,"belt",8,3,"ice")=="","A belt feeds the same depot")
	w.net.set_limit(3,"ice",2)
	w.net.deposit(8,"ice",2)
	for i in 30:
		_tick()
		if w.net.incoming(3):break
	var approaching:int=w.net.incoming(3).get("ice",0)
	expect(approaching>0 and d.room(1,"ice")==2-approaching,"Do not sell a belt reservation to a freight service")
	_tick(130)
	expect(d.stock(1,"ice")==2 and not d.room(1,"ice"),"A parcel releases its slot only on receipt")
	_yard("station","")
	expect(d.set_return(service,"frame")!="" and not d.lines[service].has("return_item"),"Passenger shuttles keep their seat-only call behaviour")
	_yard("hopper","plate")
	expect(d.set_return(service,"wire")!="" and not d.lines[service].has("return_item"),"A Skipjack keeps its prepaid flight profile")

func _run():
	_tern()
	_rail()
	_mixed()
	_turns()
	_convoy()
	_feeders()
	w.free()
	print("Return freight   ",checks," checks   ",faults," failures")
	quit(int(faults>0))
