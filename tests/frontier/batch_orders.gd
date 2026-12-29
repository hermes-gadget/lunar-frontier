extends SceneTree
const Network:=preload("res://scripts/frontier/industry/network.gd")
const Workshop:=preload("res://scripts/frontier/ui/workshop.gd")
var checks:=0
var failures:=0

func check(value:bool,title:String)->void:
	checks+=1
	if value:return
	failures+=1
	push_error(title)

func factory()->RefCounted:
	var n:=Network.new()
	n.add(1,"depot",Vector3.ZERO,0.)
	n.add(2,"smelter",Vector3(12.,0.,0.),0.)
	n.add(3,"depot",Vector3(26.,0.,0.),0.)
	n.add(4,"solar",Vector3(15.,0.,15.),0.)
	n.add(5,"solar",Vector3(0.,0.,15.),0.)
	for i in [1,2,3,5]:
		check(n.wire(i+10,"power",4,i)=="","Connect plant")
	check(n.wire(19,"belt",1,2,"",3)=="","Inlet")
	check(n.wire(20,"belt",2,3,"",1)=="","Outlet")
	return n

func _init():
	var n:=factory()
	check(n.enqueue(2,"motor",1,2)!="","Reject incompatible process")
	check(n.enqueue(2,"iron",-1,2)!="","Reject negative order")
	check(n.enqueue(2,"iron",3,1)!="","Reject unavailable process")
	check(n.enqueue(2,"iron",3,2)=="","Three runs")
	check(n.enqueue(2,"alloy",4,2)=="","Then four alloy")
	check(n.enqueue(2,"fibre",1,2)=="","Finish on a different raw material")
	check(n.deposit(1,"ore",24)==24 and n.deposit(1,"basalt",4)==4,"Supply raw stock")
	n.step(21.)
	var m:Dictionary=n.machines[2]
	check(m.made.get("iron",0)==1 and m.progress>0.,"Second cycle in progress")
	var hold:Dictionary=n.snapshot()
	var b:=Network.new()
	check(b.restore(bytes_to_var(var_to_bytes(hold))),"Load active finite production")
	var progress:float=m.progress
	n.step(20.,0.)
	b.step(20.,0.)
	check(not m.powered and m.progress==progress,"Preserve work across shadow")
	n.step(200.)
	for i in 12000:b.step(1./60.)
	check(n.snapshot()==b.snapshot(),"Batch save and clock partition invariant")
	check(m.completed==3 and m.jobs.is_empty() and m.status=="Order complete","Stop after final ordered cycle")
	check(n.machines[1].stock=={"ore":17,"basalt":3},"Reserve in-flight material exactly · "+str(n.machines[1].stock))
	check(n.machines[3].stock=={"iron":3,"alloy":4,"fibre":8},"All three outputs arrive · "+str(n.machines[3].stock))
	check(n.links[19].packets.is_empty() and m.stock.is_empty(),"No stale input trapped by tool change")
	n.step(60.)
	check(n.produced=={"iron":3,"alloy":4,"fibre":8},"Idle job never repeats")
	check(n.configure(2,"iron")=="" and not m.limited,"Return to repeat mode")
	n.step(10.)
	check(m.progress>0.,"Continuous process starts")
	check(n.enqueue(2,"alloy",1,2)=="" and m.jobs.size()==2,"Finish work already under way")
	n.step(11.)
	check(m.recipe=="alloy" and m.jobs.size()==1,"Switch tools between cycles")
	var before:int=m.stock.get("ore",0)+m.batch.get("ore",0)
	check(n.cancel_order(2,0)=="" and m.stock.get("ore",0)==before,"Cancellation refunds ingredients once")
	check(n.cancel_order(2,0)!="","Reject stale cancel")
	partial_orders()
	estimates()
	shared_products()
	shared_inputs()
	catalogue_orders()
	rover_plant()
	rover_plant({"plate":2,"wire":2})
	late_parcels()
	first_readout()
	stage_queue()
	stage_future_parts()
	depot_intake()
	send_last_plate()
	send_surplus_water()
	print("Finite workshop orders  %d checks  %d failures"%[checks,failures])
	quit(int(failures>0))

func partial_orders()->void:
	var n:=factory()
	n.enqueue(2,"iron",4,2)
	n.enqueue(2,"steel",2,2)
	n.enqueue(2,"alloy",5,2)
	n.cancel_order(2,2)
	n.links[20].enabled=false
	n.deposit(1,"ore",10)
	n.deposit(1,"basalt",4)
	n.step(125.)
	check(n.machines[2].stock=={"steel":4},"Retain and reuse local intermediates")
	n.links[20].enabled=true
	n.step(25.)
	check(n.machines[3].stock=={"steel":4},"Drain completed work")
	check(n.machines[1].stock=={"ore":6,"basalt":2},"No excess after removing a pending order")

func stage_future_parts()->void:
	var n:=factory()
	var m:Dictionary=n.machines[2]
	check(n.enqueue_list(2,{"fibre":1,"steel":4},3)=="","Queue bulky fibre ahead of steel")
	m.stock={"iron":8,"basalt":1,"ore":m.capacity-9}
	m.dispatch={"iron":8}
	n.deposit(1,"basalt",4)
	n.step(12.)
	check(m.stock.iron==8 and n.queue_window(2).blocked==7,"A one-way outlet cannot take reserved products")
	check(n.wire(21,"belt",3,2,"ore",3)=="","Build a restricted return")
	n.step(12.)
	check(m.stock.iron==8,"A mismatched return filter cannot take the iron")
	n.links[21].filter="iron"
	n.links[21].enabled=false
	n.step(12.)
	check(m.stock.iron==8,"A closed return cannot take the iron")
	n.links[21].enabled=true
	n.step(9.)
	check(m.stock.iron==5 and m.dispatch.iron==5,"Stage three parts at normal belt speed")
	var b:=Network.new()
	check(b.restore(bytes_to_var(var_to_bytes(n.snapshot()))),"Reload while staging to a depot")
	b.step(255.)
	n.step(255.)
	check(n.snapshot()==b.snapshot(),"Identical orders and packets after reload")
	check(m.jobs.is_empty() and m.stock=={"ore":m.capacity-9},"Only unassigned hand stock remains")
	check(n.machines[3].stock=={"fibre":8,"steel":8} and n.links[21].delivered==7,"Exactly seven parts return on the belt")

func stage_queue()->void:
	var n:=factory()
	var m:Dictionary=n.machines[2]
	check(n.enqueue_list(2,{"iron":4,"steel":2,"fibre":1},2)=="","Three stages")
	check(n.queue_missing(2)=={"ore":4,"basalt":3},"Use early products in later work")
	check(n.deliver_manual(2,"basalt",99)==3,"Unload later orders while making iron")
	check(n.deliver_manual(2,"basalt",1)==0 and n.deliver_manual(2,"iron",1)==0,"Do not overfill")
	check(n.deliver_manual(2,"ore",8)==4 and n.queue_missing(2).is_empty(),"Load all orders once")
	n.step(10.)
	check(not m.batch.is_empty() and n.queue_missing(2).is_empty(),"Active inputs already committed")
	check(n.machines[1].stock.is_empty(),"No depot feed")
	n.step(260.)
	check(m.jobs.is_empty() and m.stock.is_empty() and n.machines[3].stock=={"steel":4,"fibre":8},"Retain enough iron even with an outgoing conveyor")
	var line:=factory()
	line.enqueue(2,"iron",4,2)
	line.deposit(1,"ore",4)
	line.step(2.)
	var paid:=int(line.links[19].packets.size())
	check(paid>0 and line.deliver_manual(2,"ore",4)==4-paid,"Respect incoming conveyor reservations")
	line.step(110.)
	check(line.machines[2].stock.is_empty() and line.machines[3].stock=={"iron":4},"No duplicate inputs")
	var big:=factory()
	big.enqueue_list(2,{"iron":2,"fibre":200},2)
	var room:int=big.machines[2].capacity
	check(big.deliver_manual(2,"basalt",room)==room-1 and big.deliver_manual(2,"ore",1)==1,"Preserve a slot for first cycle")
	check(big.cancel_order(2,1)=="" and big.withdraw(2,"basalt",room)==room-1,"Cancelled future inputs recoverable")

func estimates()->void:
	var n:=Network.new()
	var stock:={"motor":2,"steel":1,"ore":6}
	var plan:=n.plan_bundle({"chassis":1,"motor":2,"traction":1},2,stock)
	check(stock=={"motor":2,"steel":1,"ore":6},"Estimate does not mutate real stock")
	check(not plan.runs.has("motor") and plan.used==stock,"Local products and materials credited once")
	var alt:=n.plan_bundle({"plate":4,"wire":3,"seal":2},2,{}, {},false,true)
	check(alt.runs=={"field_plate":2,"field_wire":1,"field_seal":1},"Portable substitutions")
	check(alt.missing=={"ore":3,"silica":1,"basalt":1},"Substitutions adjust the shopping list")

func shared_products()->void:
	# The first steel order precedes titanium in the shopping list.
	# Its second batch needs a bloom released by the titanium process.
	var n:=factory()
	var supplies:={"ore":3,"basalt":2,"ilmenite":1,"hydrogen":1}
	var plan:Dictionary=n.plan_bundle({"tube":6,"titanium":2,"plate":4},6,supplies)
	check(plan.missing.is_empty() and plan.runs.get("iron")==3 and plan.runs.get("steel")==2,"Price a shared byproduct exactly once")
	var queue:={}
	for key in plan.runs:
		if n.recipes[key].maker=="smelter":queue[key]=plan.runs[key]
	check(queue.keys().find("titanium")<queue.keys().find("steel"),"Release titanium's byproduct before both steel runs")
	check(n.add(6,"tank",Vector3(10.,0.,-10.),0.),"Add hydrogen reservoir")
	check(n.wire(21,"pipe",6,2)=="" and n.wire(22,"power",4,6)=="","Connect reservoir")
	check(n.enqueue_list(2,queue,6)=="","Apply tracked furnace list")
	for key in supplies:
		check(n.deposit(6 if key=="hydrogen" else 1,key,supplies[key])==supplies[key],"Charge "+key)
	n.step(360.)
	check(n.machines[2].jobs.is_empty() and n.machines[3].stock=={"titanium":2,"steel":4},"All six billets reach the output depot")

func shared_inputs()->void:
	# Both stations want two wire. If the press starts with mesh, the
	# belts split the only pair and neither machine can finish a cycle.
	var n:=Network.new()
	var stock:={"wire":2,"alloy":1}
	var bill:=n.plan_bundle({"mesh":2,"coil":1},2,stock)
	check(not bill.missing and bill.runs=={"wire":1,"mesh":1,"coil":1},"Quote exactly one extra wire batch")
	n.add(1,"depot",Vector3.ZERO,0.)
	n.add(2,"press",Vector3.RIGHT*14.,0.)
	n.add(3,"assembler",Vector3.LEFT*14.,0.)
	n.add(4,"solar",Vector3.BACK*15.,0.)
	n.add(5,"solar",Vector3.FORWARD*15.,0.)
	n.add(6,"solar",Vector3(15.,0.,-15.),0.)
	for id in [2,3,4,5,6]:check(n.wire(id+20,"power",1,id)=="","Power shared workshop")
	for id in [3,2]:
		check(n.wire(id+10,"belt",1,id)=="" and n.wire(id+30,"belt",id,1)=="","Share the depot")
		var steps:={}
		for key in bill.runs:
			if n.recipes[key].maker==n.machines[id].kind:steps[key]=bill.runs[key]
		check(n.enqueue_list(id,steps,2)=="","Confirm local order at station %d"%id)
	for item in stock:check(n.deposit(1,item,stock[item])==stock[item],"Supply "+item)
	n.step(140.)
	check(n.machines[1].stock=={"mesh":2,"coil":1,"wire":2},"Concurrent orders finish with two surplus wire")
	check(n.machines[2].jobs.is_empty() and n.machines[3].jobs.is_empty(),"No stalled press or assembler")

	# A press can spend the last billet before a furnace starts
	# superalloy. Queue its replacement before either consumer.
	var before:=n.snapshot()
	var supplies:={"titanium":1,"ilmenite":1,"hydrogen":1,"nickel_bar":1,"argon":1}
	var flight:=n.plan_bundle({"superalloy":2,"clad":2},6,supplies)
	check(not flight.missing and flight.runs=={"superalloy":1,"clad":1,"titanium":1},"Count one reduction for shared titanium")
	check(flight.runs.keys()[0]=="titanium","Supply both furnace and press before competing for a billet")
	var loop:=n.plan_bundle({"water":1},3,{"drum":1},{"water":"open_water"})
	check("water" in loop.unavailable and loop.runs=={"bottled_water":1,"open_water":1},"Keep an unfunded bottling loop visible")
	check(n.snapshot()==before,"Quoting a different order leaves the factory alone")

func catalogue_orders()->void:
	# Each combination gets the quoted delivery and a partially stocked
	# workshop. Replay the grouped batches in the displayed order.
	var n:=Network.new()
	var keys:=n.items.keys()
	for i in keys.size():
		var goals:={keys[i]:2}
		goals[keys[(i*5+7)%keys.size()]]=3
		goals[keys[(i*17+3)%keys.size()]]=2
		var stock:={"steel":1,"tube":2,"wire":3,"water":1,"basalt":1}
		var plan:Dictionary=n.plan_bundle(goals,9,stock)
		if not plan.unavailable.is_empty():continue
		Network.merge(stock,plan.missing)
		var error:=""
		for key in plan.runs:
			var r:Dictionary=n.recipes[key]
			for item in r.inputs:
				var count:int=r.inputs[item]*plan.runs[key]
				if Network.take(stock,item,count)!=count:
					error="%s before %s"%[key,item]
					break
			if error!="":break
			for item in r.outputs:stock[item]=int(stock.get(item,0))+r.outputs[item]*plan.runs[key]
		if error=="":
			for item in goals:
				if stock.get(item,0)<goals[item]:error="Missing "+item
		check(error=="","Tracked order %s   "%str(goals)+error)

func depot_intake()->void:
	var n:=Network.new()
	for i in 3:n.add(i+1,"depot",Vector3(i*14.,0,0),0.)
	n.add(4,"solar",Vector3(14.,0.,14.),0.)
	for i in [1,2,3]:check(n.wire(i+4,"power",i,4)=="","Depot power")
	check(n.wire(8,"belt",1,2,"",3)=="","First incoming line")
	check(n.wire(9,"belt",3,2,"",3)=="","Second incoming line")
	for i in [1,3]:n.deposit(i,"ore",12)
	check(not n.set_limit(2,"water",1) and not n.set_limit(2,"ore",241) and not n.set_limit(4,"ore",1),"Reject fluid, excess, non-depot")
	check(n.set_limit(2,"ore",5),"Five ore per depot")
	n.step(12.)
	var d:Dictionary=n.machines[2]
	check(d.stock=={"ore":5} and n.incoming(2).is_empty(),"Parallel intakes respect one limit")
	check(n.links[8].status.contains("intake limit"),"Conveyor shows limit")
	check(n.deliver_manual(2,"ore",1)==0 and n.deposit(2,"basalt",2)==2,"Only ore intake stops")
	check(n.set_limit(2,"ore",10),"Raise ceiling")
	n.step(1.)
	var at_limit:int=n.incoming(2).get("ore",0)
	check(at_limit>0,"Parcels moving")
	check(n.set_limit(2,"ore",0),"Close receiving")
	n.step(10.)
	check(d.stock.ore==5+at_limit and n.incoming(2).is_empty(),"Allow committed goods through")
	var data:=n.snapshot()
	var next:=Network.new()
	check(next.restore(data) and next.machines[2].limits=={"ore":0},"Persist stopped intake")
	check(next.set_limit(2,"ore",-1),"Lift restriction")
	next.step(40.)
	check(next.machines[2].stock=={"ore":24,"basalt":2},"Resume without loss")
	data.machines[2].limits.ore=-2
	check(not n.restore(data),"Reject invalid negative setting")

func send_last_plate()->void:
	# A finished fastener order still displays the die that uses plates.
	# The last surplus plate must be released for motor housings.
	var n:=Network.new()
	n.add(1,"press",Vector3.ZERO,0.)
	n.add(2,"depot",Vector3.RIGHT*14.,0.)
	n.add(3,"solar",Vector3.FORWARD*10.,0.)
	n.wire(4,"belt",1,2)
	n.wire(5,"power",1,3)
	n.wire(6,"power",2,3)
	n.enqueue_list(1,{"plate":1,"fasteners":1},2)
	for k in n.queue_missing(1):n.deliver_manual(1,k,n.queue_missing(1)[k])
	n.step(100.)
	check(n.machines[1].jobs.is_empty() and n.machines[1].stock.is_empty(),"Plate does not stay on idle press")
	check(n.machines[2].stock=={"plate":1,"fasteners":4},"Receive spare plate along with fasteners")

func send_surplus_water()->void:
	# Six units are on the product side when the die changes. Two clean
	# water runs and one later resin run require three. The other three
	# can supply the electrolyser even while we wait for porous filters.
	var n:=Network.new()
	n.add(1,"purifier",Vector3.ZERO,0.)
	n.add(2,"electrolyser",Vector3.RIGHT*14.,0.)
	for i in 5:
		n.add(10+i,"solar",Vector3(i*6.,0.,-12.),0.)
		n.wire(30+i,"power",1,10+i)
	n.wire(40,"power",1,2)
	check(n.enqueue_list(1,{"purifier":3,"clean_water":2,"resin":1},8)=="","Queue water, sterile water and resin")
	check(n.enqueue(2,"electrolyser",5,8)=="","Prepare electrolysis")
	check(n.deliver_manual(1,"ice",3)==3,"Deliver three ice")
	n.step(120.)
	check(n.machines[1].stock=={"water":6} and n.machines[1].recipe=="clean_water","Hold six units through the tool change")
	check(n.wire(41,"pipe",1,2,"water")=="","Connect the waiting electrolyser")
	check(n.outbound_stock(n.machines[1],"water","water")==3,"Trace quotes the free part of the tank")
	n.step(130.)
	var stack:Dictionary=n.machines[2]
	var taken:int=stack.stock.get("hydrogen",0)+stack.batch.get("water",0)+stack.stock.get("water",0)
	check(n.machines[1].stock.get("water",0)==3 and taken==3,"Release only the three surplus units")
	var next:=Network.new()
	check(next.restore(n.snapshot()),"Restore a partially fulfilled chemical chain")
	next.step(60.)
	check(next.machines[1].stock.get("water",0)==3,"Protect the active and later inputs after restore")
	check(next.outbound_stock(next.machines[1],"water","water")==0,"Reserved water is not advertised a second time")
	check(next.machines[2].stock=={"oxygen":3,"hydrogen":3},"Finish the paid electrolysis cycle once")
	next.deliver_manual(1,"filter",2)
	next.deliver_manual(1,"carbon",2)
	next.step(90.)
	check(next.machines[1].jobs.is_empty() and next.machines[1].stock=={"clean_water":6,"resin":4},"Finish both local orders from the reserved water")

func rover_plant(on_hand:Dictionary={})->void:
	# Dedicated routes in both directions. Each station chooses its own
	# finite orders. The depot is the shared pool of raw and finished stock.
	var n:=Network.new()
	var plan:=n.plan_bundle({"chassis":1,"motor":2,"traction":1},2,on_hand)
	n.add(1,"depot",Vector3.ZERO,0.)
	var stations:={"smelter":2,"press":3,"assembler":4}
	for kind in stations:
		var uid:int=stations[kind]
		n.add(uid,kind,Vector3(15.,0.,(uid-3)*13.),0.)
		check(n.wire(uid+10,"belt",1,uid)=="","Supply "+kind)
		check(n.wire(uid+20,"belt",uid,1)=="","Receive from "+kind)
		check(n.wire(uid+30,"power",1,uid)=="","Power "+kind)
	for uid in range(5,9):
		n.add(uid,"solar",Vector3(-15.,0.,(uid-6)*13.),0.)
		check(n.wire(uid+30,"power",1,uid)=="","Solar bus")
	for k in plan.runs:
		var maker:String=n.recipes[k].maker
		check(n.enqueue(stations[maker],k,plan.runs[k],2)=="","Order "+k)
	for k in plan.missing:check(n.deposit(1,k,plan.missing[k])==plan.missing[k],"Use quoted "+k)
	for k in on_hand:check(n.deposit(1,k,on_hand[k])==on_hand[k],"Use existing "+k)
	n.step(165.)
	var copy:=Network.new()
	check(copy.restore(bytes_to_var(var_to_bytes(n.snapshot()))),"Restore running three-machine plant")
	n.step(1700.)
	for i in 340:copy.step(5.)
	check(n.snapshot()==copy.snapshot(),"Restored plant delivers identical results")
	var stock:Dictionary=n.machines[1].stock
	for k in ["chassis","motor","traction"]:
		check(stock.get(k,0)==(2 if k=="motor" else 1),"Depot receives "+k+"  "+str(stock))
	for uid in stations.values():
		var m:Dictionary=n.machines[uid]
		check(m.jobs.is_empty() and m.stock.is_empty(),"No unfinished orders at "+m.kind+" · "+m.status+" · "+m.recipe+" "+str(m.stock))
	for line in n.links.values():check(line.packets.is_empty(),"All packets delivered")

func first_readout()->void:
	var n:=Network.new()
	n.add(1,"assembler",Vector3.ZERO,0.)
	n.add(2,"depot",Vector3(12.,0.,0.),0.)
	check(n.wire(3,"belt",2,1)=="","Wire delivery line")
	check(n.enqueue_list(1,{"coil":4,"winding":2},2)=="","First precision cell order")
	var cell:Dictionary=n.machines[1]
	var initial:=cell.duplicate(true)
	check(Workshop.head_state(n,cell)=="Needs 2 × Aluminium wire","First readout asks for one cycle, not eight wire")
	check(cell==initial,"Reading the queue leaves the dispatch untouched")
	var line:Dictionary=n.links[3]
	line.packets.append({"item":"wire","sent":n.clock,"duration":line.transit})
	check(Workshop.head_state(n,cell)=="Needs 1 × Aluminium wire","Incoming wire covers half the first cycle")
	cell.stock.wire=1
	check(Workshop.head_state(n,cell)=="Inputs en route","One wire in the tray and one in transit")
	line.enabled=false
	check(Workshop.head_state(n,cell)=="Needs 1 × Aluminium wire","Isolated belts do not promise wire")
	line.packets.clear()
	cell.stock.wire=2
	check(Workshop.head_state(n,cell)=="Waiting for power","Loaded but unpowered")
	cell.powered=true
	check(Workshop.head_state(n,cell)=="Ready","First powered cycle is fully supplied")
	cell.enabled=false
	check(Workshop.head_state(n,cell)=="Isolated","Stopped station")
	cell.enabled=true
	cell.stock.clear()
	cell.batch={"wire":2}
	cell.progress=.3
	check(Workshop.head_state(n,cell)=="In process","A paid run does not need its next cycle's inputs")
	cell.status="Power deficit • check circuit"
	check(Workshop.head_state(n,cell)==cell.status,"Live grid alarms override the initial quote")

func late_parcels()->void:
	var n:=factory()
	var m:Dictionary=n.machines[2]
	var original:Dictionary=m.duplicate(true)
	check(n.enqueue_list(2,{"iron":1,"motor":1},2)!="" and m==original,"An incompatible last step leaves the whole list unchanged")
	n.enqueue(2,"iron",2,2)
	n.enqueue(2,"fibre",1,2)
	n.deposit(1,"ore",2)
	n.deposit(1,"basalt",1)
	n.step(2.)
	var paid:int=n.links[19].packets.size()
	check(paid>0,"Parcel left the stockroom")
	check(n.cancel_order(2,0)=="" and n.deposit(2,"ore",1)==0,"No new deliveries for the cancelled order")
	n.step(80.)
	check(m.jobs.is_empty() and n.machines[3].stock.get("fibre",0)==8,"The late parcel did not block the next order")
	check(n.withdraw(2,"ore",9)==paid and n.machines[1].stock.get("ore",0)==2-paid,"Recover paid stock once without manufacturing surplus")
