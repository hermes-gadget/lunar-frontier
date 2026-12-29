extends "res://tests/frontier/dewar.gd"
## Diagnostic harness. --blocked opens an unedited save of a congested yard.
const Paths:=preload("res://scripts/frontier/industry/input_trace.gd")
const FacNet:=preload("res://scripts/frontier/industry/network.gd")
const Budget:=preload("res://scripts/frontier/industry/order_budget.gd")

func shared_depot()->void:
	var n:=FacNet.new()
	for kind in ["depot","junction","depot","assembler","press"]:
		var id:=n.machines.size()+1
		n.add(id,kind,Vector3(10.*id,0,0),0.)
		n.machines[id].powered=true
	for link in [[11,1,2],[12,2,3],[13,3,2],[14,3,4],[15,5,3]]:
		verify(n.wire(link[0],"belt",link[1],link[2])=="","Shared depot and return belt")
	verify(n.enqueue(4,"coil",3,8,true)=="" and n.enqueue(5,"wire",1,8,true)=="","Order six wire with four in production")
	var budget:=Budget.new()
	var draws:=[{"id":1,"parts":{"wire":1}}]
	var quote:={"lines":draws,"missing":{}}
	n.deposit(1,"wire",2)
	var before:=n.snapshot()
	var shared:=budget.inspect(n,quote)
	verify(shared.get("item")=="wire" and shared.units==1 and shared.destination==4,"One unit missing after placing a lift")
	verify(before==n.snapshot(),"No stock, orders or routes change during a preview")
	verify(budget.inspect(n,{"lines":draws,"missing":{"plate":1}}).is_empty(),"Construction blocked on plate")
	verify(budget.inspect(n,{"lines":[{"id":9,"parts":{"wire":1}}],"missing":{}}).is_empty(),"Carried stock has no claim on depot wire")
	n.deposit(3,"wire",1)
	verify(Budget._forecast(n,draws).is_empty(),"Spare unit and queued production cover the order")
	n.withdraw(3,"wire",1)
	n.links[11].filter="plate"
	verify(Budget._forecast(n,draws).is_empty(),"Only a compatible path exposes a queue")
	n.links[11].filter=""
	n.set_limit(3,"wire",0)
	verify(Budget._forecast(n,draws).is_empty(),"Stopped intake isolates a downstream order")
	n.set_limit(3,"wire",-1)
	n.links[14].packets.append({"item":"wire"})
	verify(Budget._forecast(n,draws).is_empty(),"A parcel already on its way covers the debit")
	n.links[14].packets.clear()
	n.links[12].packets.append({"item":"wire"})
	verify(Budget._forecast(n,draws).is_empty(),"Count a parcel entering an intermediate depot just once")
	n.links[12].packets.clear()
	n.enqueue(4,"coil",1,8,true)
	verify(budget.inspect(n,quote).get("units")==1,"Report only the extra exposure for a job already short")
	n.links[14].enabled=false
	verify(Budget._forecast(n,draws).is_empty(),"Closed route leaves no live demand")

func shared_and_dedicated()->void:
	var n:=FacNet.new()
	for id in [1,2,3,4]:
		n.add(id,"depot" if id<3 else "assembler",Vector3(10.*id,0,0),0.)
	for pair in [[1,3],[1,4],[2,3]]:
		verify(n.wire(10+n.links.size(),"belt",pair[0],pair[1],"wire")=="","Shared and dedicated feeds")
	for id in [3,4]:
		verify(n.enqueue(id,"coil",1,8,true)=="" and n.deposit(id,"wire",1)==1,"Each station needs one additional wire")
	n.deposit(1,"wire",1)
	n.deposit(2,"wire",2)
	var shared:={"id":1,"parts":{"wire":1}}
	var dedicated:={"id":2,"parts":{"wire":1}}
	var issue:=Budget._forecast(n,[shared])
	verify(issue.get("units")==1 and issue.destination==4,"Surplus at an unreachable depot cannot serve the second buyer")
	verify(not Budget._forecast(n,[dedicated]),"Leave one dedicated wire and reassign the shared wire to the other job")
	issue=Budget._forecast(n,[shared,dedicated])
	verify(issue.get("units")==1 and issue.destination==4,"A combined quote only exposes the additional shortfall")
	n.links[11].enabled=false
	verify(not Budget._forecast(n,[shared,dedicated]),"An already stranded buyer cannot reserve an unrelated surplus")

func promoted_inputs()->void:
	var n:=FacNet.new()
	n.add(1,"depot",Vector3.ZERO,0.)
	n.add(2,"assembler",Vector3.RIGHT*12.,0.)
	n.add(3,"tracking",Vector3.FORWARD*12.,0.)
	verify(n.wire(4,"belt",1,2,"clean_water")=="" and n.wire(5,"power",3,2)=="","Meter the active order and hold the water feed")
	verify(n.enqueue_list(2,{"life_kit":3,"medical":1},8,true)=="","Three kits followed by medical supplies")
	n.deposit(1,"clean_water",2)
	for part in ["filter","seal","clean_water"]:n.deposit(2,part,1)
	n.step(.5)
	verify(n.machines[2].batch.get("clean_water")==1 and n.move_order(2,2)=="" and n.machines[2].run_next==2,"Promote medicine after a paid kit")
	var before:=n.snapshot()
	var both:=[{"id":1,"parts":{"clean_water":2}}]
	var risk:=Budget.diversions(n,both)
	verify(risk.size()==2 and risk[0].order==2 and risk[0].recipe=="medical" and risk[0].units==1 and risk[1].order==1 and risk[1].units==1,"Exclude the paid cycle and the pre-existing shortfall")
	var single:=Budget.diversions(n,[{"id":1,"parts":{"clean_water":1}}])
	verify(single.size()==1 and single[0].recipe=="life_kit" and single[0].order==1,"The retained unit feeds the promoted job, not the original queue head")
	verify(n.snapshot()==before and n.restore(bytes_to_var(var_to_bytes(before))) and Budget.diversions(n,both)==risk,"Stable jobs and exact prices across reload")

func cryogen_backlog()->void:
	var n:=FacNet.new()
	n.add(1,"electrolyser",Vector3.ZERO,0.)
	n.add(2,"cold",Vector3(10,0,0),0.)
	var cell:Dictionary=n.machines[1]
	var cold:Dictionary=n.machines[2]
	cell.powered=true
	cold.powered=true
	verify(n.wire(3,"pipe",1,2)=="" and n.enqueue(1,"electrolyser",3,8,true)=="","Connect a working gas line")
	verify(n.enqueue_list(2,{"hydrogen_liquid":3,"oxygen_liquid":24},8,true)=="","Schedule chilling hydrogen before oxygen")
	cell.stock={"oxygen":47,"water":1}
	n._prepare(cell)
	n._prepare(cold)
	var snapshot:=n.snapshot()
	var remedy:=Paths.relieve(n,cold)
	verify(remedy.get("helper")==1 and remedy.item=="oxygen" and remedy.input=="hydrogen" and remedy.qty==47,"Identify the later order that can empty the feeder")
	verify(snapshot==n.snapshot(),"Queue guidance does not schedule or consume anything")
	n.links[3].filter="hydrogen"
	verify(Paths.relieve(n,cold).is_empty(),"One filtered gas line cannot carry the suggested product")
	verify(n.wire(4,"pipe",1,2,"oxygen")=="" and not Paths.relieve(n,cold).is_empty(),"A second gas outlet enables the alternative order")
	n.links[4].enabled=false
	verify(Paths.relieve(n,cold).is_empty(),"Ignore a closed release path")
	n.links[4].enabled=true
	n.links[3].packets.append({"item":"hydrogen"})
	verify(Paths.relieve(n,cold).is_empty(),"No reorder if a usable parcel is already in transit")
	n.links[3].packets.clear()
	cell.stock.oxygen-=3
	n._prepare(cell)
	verify(Paths.relieve(n,cold).is_empty(),"A working producer does not need intervention")

func cycle_coverage()->void:
	var n:=FacNet.new()
	n.add(1,"press",Vector3.ZERO,0.)
	n.add(2,"assembler",Vector3(10,0,0),0.)
	n.machines[1].powered=true
	var m:Dictionary=n.machines[2]
	verify(n.wire(3,"belt",1,2)=="" and n.enqueue(2,"oxygen_pack",2,8,true)=="","Frost Basin cartridge line")
	var line:Dictionary=n.links[3]
	line.packets.append({"item":"seal","sent":0.,"duration":2.})
	var report:=Paths.cycle(n,m)
	verify(report.gap=={"oxygen":1,"seal":1} and report.pending=={"seal":1},"Separate missing parts from the first parcel")
	line.enabled=false
	report=Paths.cycle(n,m)
	verify(report.pending.is_empty() and report.gap.seal==2,"A parked parcel cannot finish a job")
	line.packets.clear()
	line.enabled=true
	n.deposit(2,"seal",2)
	var before:=n.snapshot()
	report=Paths.cycle(n,m)
	verify(report.gap=={"oxygen":1} and not report.paid and not report.complete,"Empty press does not block a funded ingredient")
	verify(Paths.find(n,2,"seal").why=="Waiting for cargo" and n.queue_missing(2).seal==2,"Keep next-run replenishment separate from this run")
	verify(before==n.snapshot(),"Cycle reports neither claim parts nor change routing")
	n.deposit(2,"oxygen",1)
	n._run(m)
	m.powered=false
	report=Paths.cycle(n,m)
	verify(report.paid and report.gap.is_empty() and m.batch.seal==2 and not m.stock.has("seal"),"Paid run retains both seals through a blackout")
	verify(n.cancel_order(2,0)=="" and Paths.cycle(n,m).complete,"A finished queue has no open demand")
	verify(n.configure(2,"oxygen_pack")=="" and not Paths.cycle(n,m).complete and Paths.cycle(n,m).gap.is_empty(),"A continuous recipe sees returned stock")
	n.withdraw(2,"seal",1)
	verify(Paths.cycle(n,m).gap=={"seal":1},"Unfunded continuous runs still expose their shortage")

func loops()->void:
	var n:=FacNet.new()
	for i in 4:
		n.add(1+i,"depot" if i!=2 else "junction",Vector3(i*10.,0,0),0.)
		n.machines[i+1].powered=true
	n.add(5,"press",Vector3(44,0,0),0.)
	n.configure(5,"press")
	for edge in [[10,1,2],[11,2,3],[12,3,2],[13,3,5]]:
		verify(n.wire(edge[0],"belt",edge[1],edge[2])=="","Real directed loop")
	verify(Paths.find(n,5,"ore").why=="Waiting for cargo","Empty loop terminates without a false supplier")
	n.deposit(1,"ore",8)
	var before:Dictionary=n.snapshot()
	var trace:=Paths.find(n,5,"ore")
	verify(trace.source==1 and trace.path==[10,11,13] and trace.count==8,"Trace the connected route once")
	verify(before==n.snapshot(),"Diagnostic leaves the network untouched")
	n.links[11].enabled=false
	verify(Paths.find(n,5,"ore").why=="Line closed","Identify a closed link")
	n.links[11].enabled=true
	n.links[11].filter="basalt"
	verify(Paths.find(n,5,"ore").why=="Filter excludes input","Respect a filter")
	n.links[11].filter=""
	n.set_limit(2,"ore",0)
	trace=Paths.find(n,5,"ore")
	verify(trace.why=="Intake limit" and trace.focus==2,"Mark the limiting station")
	n.set_limit(2,"ore",-1)
	n.deposit(2,"ice",240)
	trace=Paths.find(n,5,"ore")
	verify(trace.why=="Depot full" and trace.focus==2,"Disambiguate a full depot")
	verify(n.wire(14,"belt",4,5)=="","Independent feeder")
	n.deposit(4,"ore",1)
	verify(Paths.find(n,5,"ore").source==4,"Prefer an open route with stock")
	n.machines[4].powered=false
	verify(Paths.find(n,5,"ore").why=="Source offline","An unpowered supplier cannot dispatch")
	n.machines[4].powered=true
	n._move()
	verify(Paths.find(n,5,"ore").why=="On the way","A paid moving packet has priority")
	var b:=FacNet.new()
	b.add(1,"tank",Vector3.ZERO,0.)
	b.add(2,"electrolyser",Vector3(12,25,0),0.)
	b.configure(2,"electrolyser")
	verify(b.wire(3,"pipe",1,2)=="" and b.deposit(1,"water",3)==3,"Fit the wet incline")
	verify(Paths.find(b,2,"water").why=="Insufficient head","An uphill run needs a pump")
	verify(Paths.find(b,2,"ore").source==0,"Solids cannot take a pipe")

func in_yard()->bool:
	rig()
	var m:Dictionary=w.net.machines[mill]
	for i in 8:
		if m.recipe=="assembler" and w.ops.stock(press_id).get("plate",0)>0 and w.net.total(w.ops.stock(store))>=240:break
		if not await rest("5"):return false
	if not await inspect_station(mill) or not await pick("trace"):return false
	if not await highlight("plate"):return false
	var note:Dictionary=w.book.current()
	print("TRACE  ",note.description)
	if not verify(note.readout=="DEPOT FULL" and w.book.context.targets.plate==store,"Trace the actual plate blockage"):return false
	await capture("01-depot")
	await pad(JOY_BUTTON_X)
	if not verify(w.book.page=="sources","Inspect the matching stock locations"):return false
	await pad(JOY_BUTTON_B)
	if not verify(w.book.page=="trace" and w.book.current().id=="plate","Return to the ingredient"):return false
	await pad(JOY_BUTTON_A)
	if not verify(not w.book.visible and w.pilot.pin.get("site")==store,"Mark the fault without transferring cargo remotely"):return false
	await capture("02-marker")
	return true

func exercise()->void:
	cycle_coverage()
	loops()
	shared_depot()
	shared_and_dedicated()
	promoted_inputs()
	cryogen_backlog()
	if "--blocked" in OS.get_cmdline_user_args() and await join_campaign():
		await close_leg(await in_yard(),false)
		return
	if shell:finish()
	else:
		print("Supply trace   ",checks," checks   ",failures," failures")
		quit(int(failures>0))
