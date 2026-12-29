extends "res://tests/frontier/return_freight.gd"
## Real depots, physical parcels, passenger-capable rail and metered Terns.
const Schedule:=preload("res://scripts/frontier/transit/schedule.gd")


class ShelterYard extends Bridge:
	var closed:=[]
	var caches:={}
	var districts:
		get:return self
	func hold(id:int)->String:return "Refuge" if id in closed else ""


func _new()->void:
	if is_instance_valid(w):w.free()
	w=ShelterYard.new()
	root.add_child(w)
	w.works.w=w
	d=Dispatch.new()
	w.add_child(d)
	d.setup(w)
	metered=0.
	feed={}


func _limits()->void:
	_yard("terminal","wire",120.)
	var line:Dictionary=d.lines[service]
	expect(d.set_policy(service,{"minimum":101})!="" and line.minimum==0,"Do not partially apply malformed policy")
	expect(d.set_policy(service,{"minimum":25,"max_wait":3,"priority":0})=="","Choose high priority partial release")
	expect(d.set_policy(service,{"return_wait":20})!="","No orphan return schedule")
	expect(d.set_policy(service,{"to_store":3})!="" and d.set_policy(service,{"to_store":6})!="","Reject wrong yard and wrong fluid type")
	expect(d.set_policy(service,{"to_store":4})=="","Use specific receiving depot")
	w.net.deposit(3,"wire",5)
	_tick(8)
	var v:Dictionary=d.fleet[car]
	expect(v.mode=="home" and v.load==0 and v.wait_ticks==8 and d.stock(1,"wire")==5,"No debit before limit")
	_save()
	v=d.fleet[car]
	line=d.lines[service]
	_tick(6)
	expect(v.wait_ticks==14 and not v.load,"Queue clock survives reload")
	_tick(2)
	expect(v.load==5 and v.dropoff==4 and not v.has("wait_ticks") and d.stock(1,"wire")==0,"Only available cargo leaves")
	var claims:=d.cargo_window(1,2,"wire",4)
	expect(claims.booked=={"wire":5} and claims.assigned[car]==5,"One claim for one payload")
	expect(d.set_policy(service,{"to_store":0,"minimum":0})=="" and v.dropoff==4,"Schedule edits preserve secured bay")
	var bad:=d.snapshot()
	bad.fleet[car].load=0
	expect(not Carrier.valid({"transit":bad}),"No empty booking")
	bad=d.snapshot()
	bad.fleet[car].load=49
	expect(not Carrier.valid({"transit":bad}),"Reject oversized one-way manifests")
	bad=d.snapshot()
	bad.lines[service].max_wait=-1
	expect(not Carrier.valid({"transit":bad}),"No negative waits")
	_save()
	if not _until("out"):return
	var reading:=d.metering(service)
	expect(reading.units==0 and reading.loaded==5 and reading.slots==48 and is_equal_approx(reading.fill,500./48.),"Count departure, never call it a delivery")
	if not _until("away"):return
	_tick(28)
	reading=d.metering(service)
	expect(reading.units==5 and reading.received=={"wire":5} and reading.kg==5. and reading.rate>0.,"Receipt meter uses delivered quantity and actual mass")
	expect(d._reservations().is_empty(),"Unload releases every booking")
	_save()
	expect(d.metering(service)==reading,"Meter survives reload")
	_tick(306)
	reading=d.metering(service)
	expect(reading.units==0 and not reading.departures and d.delivered=={"wire":5},"Minute history expires without losing receipts")


func _return_limits()->void:
	_yard("station","wire",144.)
	expect(d.set_return(service,"ice")=="" and d.set_policy(service,{"return_minimum":100,"return_wait":5,"home_store":3})=="","Rail return wait and receiving bay")
	w.net.deposit(3,"wire",12)
	w.net.deposit(4,"ice",5)
	if not _until("away"):return
	var v:Dictionary=d.fleet[car]
	for i in 120:
		_tick()
		if v.get("wait_ticks",0)==6:break
	expect(v.has("return_order") and not v.load and v.get("wait_ticks")==6 and d.stock(2,"ice")==5,"Return intent holds no cargo")
	_save()
	if not _until("away",true):return
	v=d.fleet[car]
	expect(v.load==5 and v.dropoff==3 and v.return_item=="ice","At limit load a funded rail return")
	expect(d.set_return(service,"plate")=="" and not d.lines[service].has("return_minimum"),"New commodity clears old thresholds")
	expect(v.load==5 and v.dropoff==3 and v.return_item=="ice","Secured return keeps item and receiver")
	_save()
	if not _until("home",true):return
	_tick(30)
	expect(d.delivered=={"wire":12,"ice":5} and d._reservations().is_empty(),"One debit and one receipt each way")
	_yard("terminal","wire",150.)
	expect(d.set_return(service,"ice")=="" and d.set_policy(service,{"return_minimum":100})=="","Short return without a timed wait")
	w.net.deposit(3,"wire",2)
	w.net.deposit(4,"ice",2)
	if not _until("return"):return
	v=d.fleet[car]
	expect(v.load==0 and v.get("return_skip")=="minimum" and d.stock(2,"ice")==2,"Do not strand an underfilled Tern")


func _selection()->void:
	_yard("terminal","wire",180.)
	station(8,"depot",Vector3(166.,0.,13.))
	expect(w.net.wire(508,"power",102,8)=="","Second receiving bay")
	_tick(4)
	expect(d.set_policy(service,{"to_store":8})=="","Direct manifest to an individual depot")
	expect(w.net.set_limit(8,"wire",3),"Constrain only the selected bay")
	w.net.deposit(3,"wire",10)
	_tick(1)
	var v:Dictionary=d.fleet[car]
	expect(v.load==3 and v.dropoff==8 and d.cargo_window(1,2,"wire",8).free==0,"Ignore space in other stores")
	expect(d._reservations()=={8:{"wire":3}},"Only selected physical store carries claim")
	w.net.set_limit(8,"wire",1)
	if not _until("away"):return
	_tick(30)
	expect(v.load==2 and w.net.machines[8].stock=={"wire":1} and not w.net.machines[4].stock,"Partial delivery cannot leak into a different receiving store")
	_save()
	var line:Dictionary=d.lines[service]
	expect(Schedule.edit(d,line,"release",false)=="","Release current destination only")
	_tick(2)
	expect(not d.fleet[car].load and w.net.machines[4].stock=={"wire":2},"Redirect only remaining parcels")
	expect(line.to_store==8 and d.delivered=={"wire":3},"Keep policy and receipt identities")
	expect(Schedule.edit(d,line,"priority",false)=="" and line.priority==0,"Raise pickup priority")
	expect(Schedule.edit(d,line,"max_wait",false)=="" and line.max_wait==15,"First wait increment")
	expect(Schedule.edit(d,line,"to_store",true)=="" and not line.to_store,"Restore pooled storage")


func _against_belt()->void:
	_yard("terminal","wire",160.)
	station(8,"depot",Vector3(188.,0.,12.))
	expect(w.net.wire(608,"power",102,8)=="","Independent inbound belt feed")
	expect(w.net.wire(609,"belt",8,4,"wire")=="","Share the receiving depot")
	w.net.set_limit(4,"wire",6)
	w.net.deposit(3,"wire",5)
	_tick(1)
	expect(w.net.manual_space(4,"wire")==1,"A nearby operator sees only the one unbooked slot")
	w.net.deposit(8,"wire",5)
	_tick(32)
	var line:Dictionary=w.net.links[609]
	expect(w.net.machines[8].stock.get("wire",0)==4 and line.packets.size()+w.net.machines[4].stock.get("wire",0)==1,"New belt parcels respect the five booked slots")
	expect(w.net.deliver_manual(4,"wire",2)==0,"Manual unloading respects the parcel and five freight slots together")
	if not _until("away"):return
	_tick(35)
	expect(w.net.machines[4].stock=={"wire":6} and d.delivered=={"wire":5},"No reservation counted twice")

func _wire_yard()->void:
	_yard("terminal","wire",160.)
	w.ops.w=w
	station(8,"press",Vector3(148.,0.,12.))
	expect(w.net.wire(608,"power",102,8)=="" and w.net.wire(609,"belt",8,4,"wire")=="","Feed a local press to the receiving store")
	expect(w.net.configure(8,"wire")=="" and w.net.deposit(8,"alloy",1)==1,"One funded batch available")
	expect(d.set_policy(service,{"to_store":4})=="","Bind deliveries to the selected store")
	expect(w.net.deposit(3,"wire",5)==5,"Five physical wires leave the other yard")
	_tick()
	expect(d.fleet[car].load==5 and d._reservations()=={4:{"wire":5}},"One secured five-wire load")
	var rule:={"recipe":"wire","sensor":4,"low":1,"high":5}
	expect(w.net.set_program(8,[rule],8,true)=="","Watch a low of one and a high of five")

func _wire_count(label:String,stored:int,due:int)->void:
	var n=w.net
	var press:Dictionary=n.machines[8]
	var before:Dictionary=n.snapshot()
	var dispatch:Dictionary=d.snapshot()
	var sensor:Dictionary=n.Sequence.read(n,press,press.program[0])
	var room:Dictionary=w.ops.depot_room(4,"wire",6)
	var local:Dictionary=w.works.workshop_stock(n.machines[4].pos)
	print("FREIGHT ",label," · stored ",n.machines[4].stock.get("wire",0)," · booked ",room.arriving," · sensor ",sensor.count," · forecast ",local.forecast.get("wire",0))
	expect(room.arriving==due and n.machines[4].stock.get("wire",0)==stored,"Physical and booked units · "+label)
	expect(sensor.pending==due and sensor.count==stored+due,"Thresholds use secured reservations once · "+label)
	expect(local.inbound.get("wire",0)==due and local.forecast.get("wire",0)==stored+due,"Forecast and transfer agree · "+label)
	expect(local.stores.get("wire",0)==stored and w.works.bill(n.machines[4].pos,{"wire":stored+1}).missing=={"wire":1},"A booking cannot pay for a build · "+label)
	expect(before==n.snapshot() and dispatch==d.snapshot(),"Readings spend nothing · "+label)

func _incoming_supply()->void:
	_wire_yard()
	_wire_count("secured",0,5)
	_tick(8)
	var press:Dictionary=w.net.machines[8]
	expect(not press.batch and not press.progress and press.stock=={"alloy":1},"No avoidable production on the next grid ticks")
	_save()
	_wire_count("secured, restored",0,5)
	if not _until("away"):return
	w.net.set_limit(4,"wire",2)
	_tick(30)
	expect(d.fleet[car].load==3 and d.delivered=={"wire":2},"Only two units fit the changed intake limit")
	_wire_count("partial",2,0)
	_save()
	_wire_count("partial, restored",2,0)
	w.net.set_limit(4,"wire",5)
	_wire_count("reopened",2,3)
	d.recall(service)
	_wire_count("recalled",2,0)
	expect(w.works.workshop_stock(w.net.machines[3].pos).arriving=={"wire":3},"The remainder now belongs only to the home yard")
	_save()
	_wire_count("recalled, restored",2,0)
	if not _until("home"):return
	_tick(30)
	expect(d.stock(1,"wire")==3 and d.stock(2,"wire")==2 and not d._reservations(),"Exactly five wires, no lingering reservations")
	expect(not w.net.machines[8].made and not w.net.machines[8].batch,"A partial unload above the low mark keeps the press idle")
	w.net.withdraw(4,"wire",1)
	_tick(4)
	expect(w.net.machines[8].batch=={"alloy":1},"A real low reading calls for one batch")

	_wire_yard()
	w.net.machines[4].enabled=false
	_tick(5)
	_wire_count("receiver isolated",0,0)
	_save()
	_wire_count("isolated, restored",0,0)
	w.net.machines[4].enabled=true
	_tick(5)
	_wire_count("receiver powered",0,5)
	w.net.unwire(504)
	_tick(7)
	_wire_count("supply lost",0,0)
	expect(not w.net.machines[8].batch and not w.net.machines[4].powered,"An offline sensor cannot call for a replacement")
	expect(w.net.wire(504,"power",102,4)=="","Restore the interrupted depot feed")
	_tick(7)
	_wire_count("supply restored",0,5)
	if not _until("away"):return
	_tick(30)
	_wire_count("unloaded",5,0)
	expect(d.delivered=={"wire":5} and not d._reservations() and not w.net.machines[8].batch,"One receipt without a phantom replacement")

func _busy_yard()->void:
	_wire_yard()
	var n=w.net
	for i in 16:
		var id:=200+4*i
		var p:=Vector3(36.*(i%4),0.,50.+30.*floori(i/4.))
		station(id,"tracking",p+Vector3.FORWARD*10.)
		station(id+1,"press",p+Vector3.LEFT*12.)
		station(id+2,"depot",p)
		station(id+3,"assembler",p+Vector3.RIGHT*12.)
		var line:=10000+5*i
		for j in 3:expect(n.wire(line+j,"power",id,id+1+j)=="","Power the loaded yard")
		expect(n.wire(line+3,"belt",id+1,id+2,"wire")=="" and n.wire(line+4,"belt",id+2,id+3,"wire")=="","Two-hop workshop")
		expect(n.set_program(id+1,[{"recipe":"wire","sensor":id+2,"low":1,"high":5}],8,true)=="","Watch the local depot")
		expect(n.enqueue(id+3,"coil",5,8,true)=="" and n.deposit(id+2,"wire",5)==5,"Independent finite demand")
	# Count actual manifest reads independently of host speed. Keep the
	# laden Tern stationary while timing just the industrial grid ticks.
	var calls:=[0]
	n.freight_claims=func():
		calls[0]+=1
		return d._reservations()
	var steps:=20
	var started:=Time.get_ticks_usec()
	n.step(.5*steps)
	var elapsed:=Time.get_ticks_usec()-started
	expect(calls[0]==2*steps,"One fleet scan for every rule together, another after power and arrival")
	expect(n.machines[8].stock=={"alloy":1} and not n.machines[8].batch,"The connected sensor still sees its five-wire manifest")
	calls[0]=0
	started=Time.get_ticks_usec()
	var local:Dictionary
	for i in steps:local=w.works.workshop_stock(n.machines[202].pos)
	var planning:=Time.get_ticks_usec()-started
	expect(calls[0]==steps,"One manifest projection per entire workshop quote")
	expect(local.committed.get("wire",0)>0 and not local.forecast.has("wire"),"Only reachable jobs receive the local depot's stock")
	print("SUPPLY SCALE ",n.machines.size()," sites · ",n.links.size()," links · 17 rules · ",steps," samples · ",elapsed/float(steps)," µs/grid tick, ",planning/float(steps)," µs/quote")
	n.freight_claims=d._reservations

func _queued_freight()->void:
	_wire_yard()
	station(9,"assembler",Vector3(172.,0.,12.))
	var n=w.net
	expect(n.wire(610,"belt",4,9,"wire")=="" and n.enqueue(9,"coil",3,8,true)=="","A receiver feeding a six-wire job")
	n.deposit(9,"wire",1)
	n.deposit(4,"wire",1)
	var at:Vector3=n.machines[4].pos
	var draw:=[{"id":4,"parts":{"wire":1}}]
	var budget:=preload("res://scripts/frontier/industry/order_budget.gd")
	var nearby:Dictionary=w.works.workshop_stock(at)
	expect(nearby.inbound=={"wire":5} and nearby.committed=={"wire":6} and not nearby.arriving and nearby.immediate=={"wire":1},"One in the cell, five inbound and one spendable unit")
	expect(not budget.diversions(n,draw),"Booked supply covers the local job")
	_save()
	expect(w.works.workshop_stock(at).committed==nearby.committed,"One reservation serves the same order on reload")
	d.recall(service)
	nearby=w.works.workshop_stock(at)
	expect(nearby.committed=={"wire":2} and nearby.awaiting=={"wire":4} and not nearby.forecast.has("wire"),"The remaining local unit is needed again on recall")
	var risk:=budget.diversions(w.net,draw)
	expect(risk.size()==1 and risk[0].units==1 and risk[0].destination==9,"Warn only for the extra shortfall caused by a diversion")


func _priority()->void:
	_yard("terminal","wire",120.)
	w.pilot.cargo={"hauler":1}
	if d.create(1,2,"wire")!="":
		expect(false,"Competing service at same exchange")
		return
	var later:int=d.lines.keys().back()
	var second:int=d.fleet.keys().back()
	expect(d.set_policy(later,{"priority":0})=="","Elevate newer service")
	w.net.deposit(3,"wire",3)
	_tick(1)
	expect(d.fleet[second].load==3 and not d.fleet[car].load,"Priority arbitrates simultaneous requests")
	d.set_policy(later,{"priority":2})
	d.set_policy(service,{"priority":0})
	_tick(4)
	expect(d.fleet[second].load==3 and d._reservations()=={4:{"wire":3}},"No preemption of an existing load")
	d.recall(later)
	_tick(26)
	expect(d.stock(1,"wire")+d.fleet[car].load==3 and not d.fleet[second].load,"Recall releases old claim, cargo remains physical")


func _shelter()->void:
	_yard("terminal","wire",160.)
	w.closed=[1]
	expect(d.set_return(service,"ice")=="" and d.set_policy(service,{"minimum":50,"max_wait":4,"to_store":4})=="","Prepare sheltered freight")
	w.net.deposit(3,"wire",3)
	w.net.deposit(4,"ice",4)
	_tick(30)
	var v:Dictionary=d.fleet[car]
	expect(not v.load and not v.has("wait_ticks") and v.status=="Refuge" and d.stock(1,"wire")==3,"No missing stock or elapsed departures in refuge")
	w.closed.clear()
	_tick(22)
	expect(v.load==3 and d._reservations()=={4:{"wire":3}},"Single secured shipment on reopening")
	w.closed=[1]
	_tick(100)
	expect(v.mode=="home" and v.load==3 and v.status=="Refuge","Secure but do not dispatch during shelter")
	_save()
	expect(d._reservations()=={4:{"wire":3}},"Reload leaves one reservation")
	w.closed=[2]
	if not _until("return"):return
	_tick()
	v=d.fleet[car]
	expect(v.get("return_skip")=="refuge" and v.status.contains("refuge"),"Return empty with a shelter explanation")
	expect(d.stock(2,"wire")==3 and d.stock(2,"ice")==4 and d.delivered=={"wire":3},"Allow inbound supplies and stop new outbound cargo")
	expect(not d._reservations(),"No stale freight claims after delivery")


func _secured_refuge(kind:String)->void:
	_yard(kind,"wire",160.)
	expect(d.set_return(service,"ice")=="" and d.set_policy(service,{"home_store":3})=="","Set a dedicated receiver for the return")
	w.net.deposit(3,"wire",3)
	w.net.deposit(4,"ice",4)
	if not _until("away",true):return
	var v:Dictionary=d.fleet[car]
	expect(v.timer>0. and v.load==4 and v.dropoff==3 and d.delivered=={"wire":3},"Close after pickup, while return cargo is secured")
	var charge:=float(v.get("battery_kj",0.))
	w.closed=[2]
	_tick(70)
	expect(v.mode=="away" and v.status=="Refuge" and v.load==4,"%s must not dispatch the paid return during refuge · %s / %s / %d aboard"%[kind,v.mode,v.status,v.load])
	expect(is_equal_approx(charge,float(v.get("battery_kj",0.))),"Held return spends no departure charge")
	expect(d._reservations()=={3:{"ice":4}} and d.stock(2,"ice")==0,"One paid claim remains until departure")
	if v.mode!="away":return
	_save()
	v=d.fleet[car]
	_tick(20)
	expect(v.mode=="away" and v.status=="Refuge" and d._reservations()=={3:{"ice":4}},"Reload keeps the hold and one claim")
	w.closed.clear()
	if not _until("return",true):return
	w.closed=[1,2]
	if not _until("home",true):return
	_tick(35)
	expect(d.delivered=={"wire":3,"ice":4} and d._reservations().is_empty() and d.stock(1,"ice")==4,"Arrivals and unloading stay live with both yards shut")
	_save()
	_tick(30)
	expect(d.delivered=={"wire":3,"ice":4} and d.lines[service].get("return_runs")==1,"No duplicate receipt on restart")

func _controls()->void:
	_yard("terminal","wire",120.)
	var review:=preload("res://scripts/frontier/ui/ledger.gd").new()
	review.context={"line":service}
	review.tab=1
	d.populate(review)
	var keys:=review.rows.map(func(e):return e.id)
	expect(keys.has("minimum") and keys.has("priority") and keys.has("max_wait") and keys.has("to_store"),"Schedule exposes stock, wait, priority and receiving yard")
	expect(not keys.has("return_minimum"),"Hide return controls until a pickup exists")
	review.visible=false
	d.invoke(review,"priority",false)
	d.invoke(review,"max_wait",false)
	d.invoke(review,"to_store",false)
	var line:Dictionary=d.lines[service]
	expect(line.priority==0 and line.max_wait==15 and line.to_store==4,"Dispatch actions use the live policy")
	d.set_return(service,"ice")
	review.rows=[]
	d.populate(review)
	keys=review.rows.map(func(e):return e.id)
	expect(keys.has("return_minimum") and keys.has("return_wait") and keys.has("home_store"),"Configure return leg independently")
	d.invoke(review,"return_minimum",false)
	d.invoke(review,"return_wait",false)
	d.invoke(review,"home_store",false)
	expect(line.return_minimum==25 and line.return_wait==15 and line.home_store==3,"Apply return parameters")
	review.tab=0
	review.rows=[]
	d.populate(review)
	expect(review.rows.any(func(e):return e.id=="meter"),"See actual freight performance alongside vehicles")
	review.free()


func _run():
	_limits()
	_return_limits()
	_selection()
	_against_belt()
	_incoming_supply()
	_busy_yard()
	_queued_freight()
	_priority()
	_shelter()
	_secured_refuge("terminal")
	_secured_refuge("station")
	_controls()
	w.free()
	print("Freight schedules and claims   ",checks," checks   ",faults," failures")
	quit(int(faults>0))
