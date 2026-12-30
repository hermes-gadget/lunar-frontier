extends "res://tests/frontier/relocation.gd"
const Planning:=preload("res://scripts/frontier/industry/parts_forecast.gd")

func price(order:Dictionary)->Dictionary:
	return Planning.plan(w,works.workshop_stock(foundation),order,works.target_items(order))

func account()->void:
	at(42.,15.)
	w.pilot.cargo={"ore":2}
	var request:={"item":"wire","n":4,"portable":true}
	var initial:=price(request)
	verify(initial.runs=={"field_wire":2} and initial.tree.wire.runs==2,"Two hand runs supply four wire")
	verify(initial.tree.wire.children[0].used==2 and not initial.missing,"Trace both ore to the pack")
	verify(w.ops.craft("field_wire",2).begins_with("Fabricating"),"Start a single batch")
	var q:Dictionary=works.workshop_stock(foundation)
	verify(not q.total and q.pending=={"wire":6} and not price(request).runs,"Escrow is unavailable. Count scheduled output once")
	w.ops.step(5./w.ops.craft_rate()+.01)
	q=works.workshop_stock(foundation)
	verify(q.pending=={"wire":3} and q.free=={"wire":3} and q.forecast=={"wire":6},"One completed run isn't counted twice")
	w.ops.cancel_craft()
	q=works.workshop_stock(foundation)
	verify(q.forecast=={"wire":3,"ore":1} and not q.pending,"Return one ore, retain three wire")
	verify(price(request).runs=={"field_wire":1},"Only one more run")
	var order:={"design":"press"}
	var pattern:=price(order)
	verify(pattern.runs.get("field_frame")==2 and pattern.runs.get("field_tiles")==1,"Unbuilt stations don't require themselves")
	var line:={"kind":"belt","a":0,"b":1,"filter":"wire","tier":1,"via":[]}
	var id:=_build([piece("depot"),piece("assembler",Vector3.RIGHT*12.)],[line])
	if not id:return
	var m:Dictionary=w.net.machines[id+1]
	if not verify(w.net.enqueue(id+1,"coil",1,8,true)=="","One coil job"):return
	m.stock={"wire":1}
	var belt:Dictionary=w.net.links[id+2]
	belt.packets=[{"item":"wire","sent":w.net.clock,"duration":belt.transit}]
	var before:=current()
	q=works.workshop_stock(foundation)
	verify(q.inbound=={"wire":1} and q.committed=={"wire":2} and not q.free and not q.total,"Neither buffered nor in-flight inputs are free · "+str(q))
	verify(not w.net.queue_missing(id+1) and q.pending=={"coil":1},"Promised finished component is credited once")
	verify(before==current(),"The forecast is advisory")
	m.stock.wire=2
	q=works.workshop_stock(foundation)
	verify(q.inbound.wire==1 and q.total=={"wire":1} and not q.free,"Third wire is available on arrival, not for spending")
	verify(not works.available(foundation),"Forecast cannot pay for construction")
	m.stock.wire=1
	belt.enabled=false
	q=works.workshop_stock(foundation)
	verify(not q.inbound and not q.pending and q.awaiting=={"wire":1},"Paused belt does not finance a job")
	belt.enabled=true
	belt.packets=[]
	w.net.machines[id].stock={"wire":2}
	q=works.workshop_stock(foundation)
	verify(q.stores.wire==2 and q.free=={"wire":1} and q.committed.wire==2,"One depot wire serves the open job. The other remains free · "+str(q))
	var press:=_build([piece("press",Vector3.LEFT*12.)])
	if not press:return
	var station:Dictionary=w.net.machines[press]
	for state in ["unpowered","tripped","disabled","online"]:
		station.powered=state!="unpowered"
		station.tripped=state=="tripped"
		station.enabled=state!="disabled"
		var plan:=price({"item":"frame","n":1})
		verify(plan.runs.has("field_frame")==(state!="online"),"Choose a usable frame method · "+state)
	shared_workshop(id,press,id+1,belt)

func shared_workshop(depot:int,press:int,cell:int,feed:Dictionary)->void:
	# A 24 m factory around a common depot. Neither console is within the
	# other's 22 m collection radius. Each needs the other for a harness.
	var d:Dictionary=w.net.machines[depot]
	var a:Dictionary=w.net.machines[press]
	var b:Dictionary=w.net.machines[cell]
	var link:={"kind":"belt","a":press,"b":depot,"filter":"","tier":1,"via":[]}
	w.pilot.cargo=works.line_cost(link)
	var return_id:int=w.next_id
	var error:String=works.connect_line(link)
	if not verify(error=="","Connect the press output to the common depot · "+error):return
	var belt:Dictionary=w.net.links[return_id]
	d.powered=true
	b.powered=true
	d.stock={"wire":20,"fibre":4}
	feed.filter=""
	b.stock={"cable":7}
	a.stock={"rope":9}
	var before:=current()
	var left:Dictionary=works.workshop_stock(a.pos)
	var right:Dictionary=works.workshop_stock(b.pos)
	var bill:={"cable":3}
	var plan:=Planning.plan(w,left,{},bill)
	var steps:=Planning.plan(w,right,{},{"cable":10})
	print("SHARED WORKSHOP   ",plan.runs," / ",steps.runs)
	verify(left.ready.has("assembler") and plan.runs.get("cable")==3,"Keep the linked cell available at the press")
	verify(right.ready.has("press") and steps.runs.get("rope")==6,"Include the linked press in the cell's stranded cable estimate")
	verify(not left.forecast.has("cable") and not right.forecast.has("rope"),"Linked machinery does not extend stock reach")
	verify(not works.available(a.pos).has("cable") and not works.available(b.pos).has("rope"),"No construction credit for remote stock")
	verify(Planning.plan(w,right,{"portable":true},{"cable":10}).runs.has("field_cable"),"Honour a deliberate hand process")
	verify(before==current(),"Workshop planning spends nothing")
	feed.enabled=false
	verify(not works.workshop_stock(a.pos).ready.has("assembler"),"A disabled feed cannot add a remote method")
	feed.enabled=true
	belt.enabled=false
	verify(not works.workshop_stock(b.pos).ready.has("press"),"Disconnecting the return removes the press")
	belt.enabled=true
	d.powered=false
	verify(not works.workshop_stock(b.pos).ready.has("press"),"No extension from an idle depot")
	d.powered=true
	a.tripped=true
	verify(not works.workshop_stock(b.pos).ready.has("press"),"Heat trips disable linked methods too")
	a.tripped=false
	verify(not works.workshop_stock(b.pos+Vector3.RIGHT*13.).ready.has("press"),"Stand beyond the depot and only local methods remain")
	relay_claims(press,depot,cell,return_id,feed.id)

func _wire_reading(label:String,committed:int,spare:int)->void:
	var before:=current()
	var q:Dictionary=works.workshop_stock(foundation)
	var quote:=price({"item":"wire","n":1})
	print("RELAY ",label," · committed ",q.committed.get("wire",0)," · spare ",q.forecast.get("wire",0)," · inbound ",q.inbound.get("wire",0))
	verify(q.committed.get("wire",0)==committed and q.forecast.get("wire",0)==spare,"No duplicate wire · "+label)
	verify(quote.tree.wire.required==int(spare==0),"Order tree uses only spare wire · "+label)
	verify(before==current(),"No charge or job change · "+label)

func relay_claims(press:int,depot:int,cell:int,first:int,last:int)->void:
	var n=w.net
	var saved:Dictionary=n.snapshot()
	var gen:int=w.next_id
	verify(n.add(gen,"tracking",foundation+Vector3.FORWARD*10.,0.),"Metered supply for both belts")
	for id in [press,depot]:verify(n.wire(gen+id,"power",gen,id)=="","Supply the sender")
	verify(n.configure(press,"wire")=="","Use the actual wire outlet")
	n.machines[press].stock={"wire":1}
	n.machines[depot].stock={}
	n.machines[depot].enabled=false
	n.machines[cell].stock={"wire":1}
	n.links[first].filter="wire"
	var setup:Dictionary=n.snapshot()
	n.machines[press].stock={}
	verify(n.enqueue(press,"wire",1,8,true)=="","Schedule one wire batch")
	n.deposit(depot,"wire",1)
	_wire_reading("unfunded order cannot release depot stock",2,0)
	verify(n.deposit(press,"alloy",1)==1,"Fund the scheduled batch")
	_wire_reading("four funded, one stored, one needed",2,4)
	var ready:Dictionary=works.workshop_stock(foundation)
	verify(ready.immediate.get("wire")==1 and ready.pending.get("wire")==3,"Use one promised unit, leaving the depot wire physically available")
	verify(n.restore(setup,works.sites),"Resume the single-parcel line")
	_wire_reading("press outlet",2,0)
	n.step(.5)
	if not verify(n.incoming(depot)=={"wire":1} and not n.machines[depot].stock,"One wire moving to an empty depot"):return
	for stage in ["before depot","at depot","last belt","cell"]:
		_wire_reading(stage,2,0)
		verify(n.restore(bytes_to_var(var_to_bytes(n.snapshot())),works.sites),"Reload · "+stage)
		_wire_reading(stage+" restored",2,0)
		n.deposit(depot,"wire",1)
		_wire_reading(stage+" plus one",2,1)
		n.withdraw(depot,"wire",1)
		match stage:
			"before depot":
				verify(works.bill(foundation,{"wire":1}).missing=={"wire":1},"A travelling wire cannot fund construction")
				n.links[last].enabled=false
				_wire_reading("closed final belt",1,1)
				n.links[last].enabled=true
				_shared_branch(depot,gen)
				n.step(n.links[first].transit+.5)
				verify(n.machines[depot].stock=={"wire":1} and not n.incoming(depot),"Hold the same parcel at the unpowered depot")
			"at depot":
				n.machines[depot].enabled=true
				n.step(.5)
				verify(n.incoming(cell)=={"wire":1} and not n.machines[depot].stock,"Reopening moves one wire onto the final belt")
			"last belt":
				n.step(n.links[last].transit+.5)
				verify(n.machines[cell].stock=={"wire":2} and not n.incoming(cell),"Two physical wire at the cell")
	verify(n.restore(saved,works.sites),"Restore workshop fixture")

func _shared_branch(depot:int,gen:int)->void:
	var n=w.net
	var branch:=gen+1
	verify(n.add(branch,"assembler",foundation+Vector3.BACK*12.,0.),"A second buyer")
	var error:String=n.wire(gen+20,"belt",depot,branch,"wire")
	verify(error=="" and n.enqueue(branch,"coil",1,8,true)=="","Share the same upstream packet between two queues · "+error)
	n.machines[branch].stock={"wire":1}
	_wire_reading("one packet, two buyers",3,0)
	n.deposit(depot,"wire",2)
	_wire_reading("two buyers, one spare",4,1)
	verify(n.restore(bytes_to_var(var_to_bytes(n.snapshot())),works.sites),"Reload split supply")
	_wire_reading("two buyers restored",4,1)
	n.withdraw(depot,"wire",2)
	n.remove(branch)

func recovery()->void:
	# Stand within the purifier's radius but out of reach of the press.
	var id:=_build([piece("purifier",Vector3.FORWARD*14.)])
	if not id:return
	w.net.machines[id].powered=true
	w.sandbox=false
	w.career.era=3
	var local:Dictionary=works.workshop_stock(foundation+Vector3.FORWARD*30.)
	verify(local.ready.has("purifier") and not local.ready.has("press") and not local.forecast,"First kits before crew arrive")
	var order:={"item":"life_kit","n":3}
	var kits:Dictionary=works.target_items(order)
	var before:=current()
	var bill:=Planning.plan(w,local,order,kits)
	verify(not bill.unavailable and bill.missing=={"ice":1,"basalt":4,"silica":2},"Fresh filters for clean water and all three kits")
	verify(bill.runs.get("field_filter")==2 and bill.runs.get("purifier")==1,"Keep the working purifier in the bill")
	var manual:=Planning.configure(order,"filter","kit_recovery")
	var forced:=Planning.plan(w,local,manual,kits)
	verify(forced.runs.get("kit_recovery")==4 and forced.missing.get("spent_kit")==4,"Show the missing shells for an explicit recovery order")
	local.forecast={"spent_kit":3,"mineral_fines":8}
	var fines:=Planning.plan(w,local,order,kits)
	verify(not fines.unavailable and fines.used=={"mineral_fines":8},"Use a funded local alternative when three shells cannot supply four filters")
	verify(Planning.methods(w,local,order).get("filter")=="fines_filter","Automatic comparison agrees with the complete bill")
	local.forecast={"spent_kit":4}
	var funded:=Planning.plan(w,local,order,kits)
	verify(not funded.unavailable and funded.used=={"spent_kit":4} and funded.runs.get("kit_recovery")==4,"Recondition four actual shells")
	var reserved:=Planning.plan(w,local,{},{"life_kit":3,"spent_kit":1})
	verify(not reserved.unavailable and reserved.used=={"spent_kit":1} and reserved.runs.get("field_filter")==2,"Reserved shells cannot fund another order")
	verify(Planning.plan(w,local,{"portable":true},kits).runs.get("field_filter")==2,"Field priority still wins over stocked recovery")
	verify(current()==before and local.forecast=={"spent_kit":4},"Pricing never spends local or forecast stock")
	var rack:int=w.next_id+100
	var pos:=foundation+Vector3.FORWARD*30.
	w.net.consumer(rack,pos,1.,0,Vector3(8,4,18),{"kind":"hearth","yaw":0})
	var supplies:={"spent_kit":4,"life_kit":1,"water":1}
	w.net.machines[rack].stock=supplies.duplicate()
	var near:Dictionary=works.workshop_stock(pos)
	verify(near.held=={"spent_kit":4} and near.forecast==near.held,"Only spent cases leave the occupied rack")
	verify(not near.immediate and not near.stores and not near.ready.has("consumer"),"Cases still need collection or a belt")
	verify(Planning.plan(w,near,order,kits).runs.get("kit_recovery")==4,"Recondition the four cases in the drawer")
	verify(not works.workshop_stock(pos+Vector3.LEFT*23.).forecast.has("spent_kit"),"A remote rack stays out of local quotes")
	verify(w.net.machines[rack].stock==supplies,"Reading the plan preserves life support and returned cases")
	w.net.remove(rack)

func first_industry()->void:
	var era:int=w.career.era
	var sandbox:bool=w.sandbox
	w.career.era=2
	w.sandbox=false
	var local:={"ready":{"press":true},"forecast":{}}
	var home:={"design":"smelter"}
	var payment:Dictionary=works.target_items(home)
	var before:=current()
	var furnace:=Planning.plan(w,local,home,payment)
	print("SHOP furnace ",furnace.runs," needs ",furnace.missing)
	verify(furnace.runs=={"press":3,"tiles":2,"field_wire":1} and furnace.missing=={"ore":9},"Build the first furnace without using a furnace")
	verify(Planning.methods(w,local,home).get("wire")=="field_wire","Comparison and furnace bill agree")
	var forced:=Planning.plan(w,local,Planning.configure(home,"wire","wire"),payment)
	verify(forced.runs.get("wire")==1 and forced.runs.has("alloy"),"Preserve an explicit future wire line")
	var local_only:=Planning.plan(w,local,{"portable":true},payment)
	verify(local_only.runs=={"field_frame":3,"field_tiles":2,"field_wire":1},"Field priority still prices everything by hand")
	for item in ["fasteners","pin","mesh","rope","tube"]:
		var path:=Planning.plan(w,local,{}, {item:1})
		print("SHOP ",item," ",path.runs," needs ",path.missing)
		if item=="tube":
			verify(path.runs.has("steel") and path.runs.has("tube"),"An industrial-only steel part retains the furnace step")
		elif item in ["fasteners","pin"]:
			verify(path.runs.has("method_pressed_section") and path.runs.get(item)==1 and not path.runs.has("steel"),"Use a working local plate die for "+item)
			var by_hand:=Planning.plan(w,local,Planning.configure({},"plate","field_plate"),{item:1})
			verify(by_hand.runs.get("field_plate")==1 and by_hand.runs.get(item)==1 and by_hand.missing=={"ore":1},"Keep a manually chosen plate for "+item)
		else:
			verify(path.runs.get("field_wire")==1 and path.runs.get(item)==1 and path.missing=={"ore":1},"Keep the press working on "+item)
	local.forecast={"alloy":1}
	var buffered:=Planning.plan(w,local,home,payment)
	verify(buffered.used=={"alloy":1} and buffered.runs.get("wire")==1,"Stocked aluminium keeps the powered press useful")
	var combined:=Planning.plan(w,local,{},{"alloy":1,"wire":3})
	verify(combined.used=={"alloy":1} and combined.runs=={"field_wire":1},"Aluminium due for handover cannot fund the next wire run")
	var partial:=Planning.plan(w,local,{},{"wire":6})
	verify(partial.runs=={"field_wire":2} and not partial.used,"One bar does not fund two industrial batches")
	var cell:={"design":"assembler"}
	var cost:Dictionary=works.target_items(cell)
	local.forecast={}
	var start:=Planning.plan(w,local,cell,cost)
	print("SHOP first cell ",start.runs," needs ",start.missing)
	verify(start.runs=={"press":3,"method_glass_anneal":1,"shard":1,"field_wire":1,"field_cable":1},"Resolve the cable subassembly down to the wire")
	local.ready.smelter=true
	var supplied:=Planning.plan(w,local,cell,cost)
	print("SHOP pre-cell ",supplied.runs," needs ",supplied.missing)
	verify(supplied.runs.get("field_cable")==1 and supplied.runs.get("wire")==1 and supplied.runs.get("glass")==1 and not supplied.runs.has("harness"),"Build the first precision cell without a precision cell")
	verify(supplied.missing=={"ore":8,"basalt":1,"silica":1},"Preserve the working lines for the precision cell")
	verify(Planning.methods(w,local,cell).get("cable")=="field_cable","Offer the same method in the comparison")
	local.ready.assembler=true
	var mature:=Planning.plan(w,local,cell,cost)
	verify(mature.runs.has("cable") and not mature.runs.has("field_cable"),"Once the cell works the factory route returns")
	verify(current()==before and local.forecast=={},"Method selection never spends components")
	w.sandbox=sandbox
	w.career.era=era

func fluids()->void:
	var local:={"ready":{"chemical":true},"forecast":{}}
	var order:={"shipment":3}
	var shipment:Dictionary=works.target_items(order)
	var bill:=Planning.plan(w,local,order,shipment)
	verify(not bill.unavailable and bill.missing=={"ice":2,"basalt":2,"silica":1},"A chemical works cannot bottle and unpack its own water, gas or drum")
	local.forecast={"bottled_water":2}
	var unpack:=Planning.plan(w,local,{},{"water":2,"drum":2})
	verify(not unpack.missing and unpack.runs=={"open_water":2},"Unpack real bottles and count the returned drums once")
	var short:=Planning.plan(w,local,{},{"water":3})
	verify(not short.unavailable and short.runs=={"purifier":2},"Two filled bottles cannot cover three unpacking runs")
	local={"ready":{"radiator":true,"heat_exchanger":true},"forecast":{}}
	var cold:=Planning.plan(w,local,{},{"water":1,"distillate":3,"coolant":3})
	verify(not cold.unavailable and cold.missing.keys()==["ice"],"Fresh water, distillate and coolant without a return loop")
	local.forecast={"warm_water":1}
	var shared:=Planning.plan(w,local,{},{"water":1,"distillate":3})
	verify(not shared.unavailable and shared.used=={"warm_water":1},"A single return parcel cannot pay both recovery methods")
	w.career.era=6
	local={"ready":{"chemical":true},"forecast":{}}
	var flight:={"tanker":1,"hydrogen_liquid":24,"oxygen_liquid":24}
	verify(Planning.plan(w,local,{},flight).unavailable==["tanker"],"The actual Gateway unlock still matters")
	w.career.era=7
	var launch:=Planning.plan(w,local,{},flight)
	verify(not launch.unavailable and launch.runs.get("hydrogen_liquid")==24 and launch.runs.get("oxygen_liquid")==24,"Make both cryogens from source gases")

func exercise()->void:
	await cold()
	seed(48211)
	if not await fresh(1):finish();return
	w=shell.world
	works=w.works
	w.pilot.load_limit=600.
	account()
	first_industry()
	recovery()
	fluids()
	finish()
