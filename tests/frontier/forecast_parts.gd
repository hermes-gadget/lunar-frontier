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

func exercise()->void:
	await cold()
	seed(48211)
	if not await fresh(1):finish();return
	w=shell.world
	works=w.works
	w.pilot.load_limit=600.
	account()
	finish()
