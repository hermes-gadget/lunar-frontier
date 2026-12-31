extends "res://tests/frontier/port.gd"
## A launch can carry any ordinary solid without substituting it for fuel.
## The rehearsal, an aborted departure and loading a save must not pay twice.

func run()->void:
	var w:=Fixture.new()
	root.add_child(w)
	var n:=w.net
	var p:=w.port
	var m:Dictionary=n.machines[1]
	var plan:Dictionary=p.manifests[1]
	# The station keeps the last kilogrammes for a pending watch.
	p.freight.stock={"ore":899}
	var last:={"send":{"ore":1},"collect":{}}
	m.stock={"ore":1}
	check(p.freight.quote(n,1,plan).issue=="","A full rack may reach its certified mass")
	p.freight.reserve=func():return {"meal":3,"life_kit":1}
	check("full" in p.freight.quote(n,1,plan).issue and not p.freight.receive(n,1,last),"Both ends protect a pending watch refund")
	check(m.stock==last.send and p.freight.stock=={"ore":899},"No partial handoff on orbital refusal")
	p.freight.reserve=Callable()
	p.freight.stock={}
	m.stock={}
	check(n.has_port(1,"belt",true) and n.has_port(1,"belt",false),"Pad has an inbound and an outbound conveyor")
	check(n.add(15,"digger",Vector3(23.45,0.,23.),0.,"ore"),"Miner")
	check(n.wire(111,"belt",15,1,"ore")=="","Direct miner to cargo lock")
	n.machines[15].stock={"ore":3}
	n.machines[15].powered=true
	n._index()
	n.links[111].credit=1.
	n._send(n.machines[15],[n.links[111]])
	check(n.incoming(1)=={"ore":1},"Ordinary belt commits a slot")
	n.clock+=80.
	n._arrive(m,[n.links[111]]) # actual intake from the in-flight belt
	check(m.stock=={"ore":1},"Ore reaches launch apron")
	check(n.deposit(1,"wire",121)==121 and n.deliver_manual(1,"basalt",6)==6,"Manual top up")
	check(n.deposit(1,"hydrogen_liquid",3)==0,"No loose fluids in dry cargo")
	plan.loading=true
	p.step(24.)
	var first:Dictionary=m.stock.duplicate()
	check(p.loaded() and p.freight.stock.is_empty() and m.stock==first and plan.paid==Port.PARTS,"Tanker uses separate propulsion")
	plan.ship=false
	check(p.freight.quote(n,1,plan).send.is_empty(),"Hold a load on the surface")
	plan.ship=true
	check(p.launch(1)=="" and n.withdraw(1,"basalt",1)==0 and n.deposit(1,"wire",1)==0,"Launch locks the exact manifest")
	p._abort()
	check(not p.in_flight() and m.stock==first and plan.paid==Port.PARTS and p.freight.stock.is_empty(),"No spend on abort")
	await process_frame
	check(p.launch(1)=="","Relaunch")
	p.step(10.)
	var snap:Dictionary=bytes_to_var(var_to_bytes(p.snapshot()))
	check(Port.Payload.valid(n.snapshot(),snap),"Mid-flight saved bill valid")
	var tampered:=snap.duplicate(true)
	tampered.voyage.freight.send.ore=5000
	check(not Port.Payload.valid(n.snapshot(),tampered),"Reject overmass manifest")
	p.restore(snap)
	p.skip()
	check(p.freight.stock==first and m.stock.is_empty() and p.history[0].sent==first and p.history[0].spent==Port.PARTS,"One real handoff")
	check(Port.Payload.valid(n.snapshot(),p.snapshot()),"Restored delivery validates")
	await process_frame
	check(p.launch(1,true,1)=="","Replay")
	p.skip()
	check(p.history.size()==1 and p.freight.stock==first,"A replay cannot create goods")
	await process_frame
	w.career.era=8
	plan=p.manifests[1]
	plan.automatic=true
	p.step(24.)
	plan.collect={"wire":81,"ore":1}
	check(n.deposit(1,"ore",900)==300,"Maximum 2,400 kg")
	plan.ship=false
	check(p.launch(1).contains("room"),"Weight limit on the return")
	plan.ship=true
	check(p.launch(1)=="","Send and receive on one rotation")
	p.skip()
	check(p.freight.stock=={"basalt":6,"wire":40,"ore":300} and m.stock=={"wire":81,"ore":1},"Both accounts conserved")
	check(p.history.size()==2 and p.history[1].received==m.stock and not plan.has("collect"),"Return order clears exactly once")
	p.restore(p.snapshot())
	check(p.freight.stock.ore==300 and m.stock.wire==81,"Persistent orbital stores")
	await process_frame
	w.free()
	print("Pad freight    ",checks," checks    ",failed," failures")
	quit(int(failed>0))
