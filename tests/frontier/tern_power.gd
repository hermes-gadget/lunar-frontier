extends "res://tests/frontier/transit.gd"
## Two loaded haulers on one exchange, two independent battery islands.
## Observe exact grid consumption through a blackout and a cold restore.

func tick(seconds:float)->void:
	for i in roundi(seconds*2.):
		w.net.step(.5)
		d.step(.5)

func energy()->float:
	var total:=0.
	for v in d.fleet.values():total+=float(v.get("battery_kj",0.))+float(v.get("used_kj",0.))
	return total

func _run()->void:
	w=Yard.new()
	root.add_child(w)
	w.works.w=w
	d=Dispatch.new()
	w.add_child(d)
	d.setup(w)
	for x in [0,300]:
		var i:=0 if x==0 else 1
		var p:=Vector3(x,0,0)
		station(1+i,"battery",p)
		station(5+i,"depot",p+Vector3(0,0,12))
		station(7+i,"terminal",p+Vector3(10,0,0))
		w.net.machines[1+i].charge=1.4
		expect(w.net.wire(201+i,"power",1+i,7+i)=="","Connect station")
		expect(w.net.wire(203+i,"power",1+i,5+i)=="","Connect depot")
	w.net.deposit(5,"ice",120)
	w.trail.assign([d.stops[7].pos,d.stops[8].pos])
	w.pilot.checklist={"item":"hauler","n":2}
	tick(.5)
	expect(d.create(7,8,"ice")=="","Commission route")
	expect(w.pilot.checklist.get("n")==1,"One more vehicle planned")
	expect(d.add_vehicle(1001)=="","Share socket between vehicles")
	expect(w.pilot.checklist.is_empty(),"Clear only after the second vehicle")
	var line:Dictionary=d.lines[1001]
	line.minimum=100
	var quote:Dictionary=d.running_cost(line,"ice")
	var hill:={"length":310.,"path":PackedVector3Array([Vector3.ZERO,Vector3(144.,55.,0.),Vector3(288.,0.,0.)])}
	var heavy:=d.Traction.price(hill,48,11.,3.6)
	var light:=d.Traction.price(hill,3,11.,3.6)
	var steep:=d.Traction.price({"length":300.,"path":PackedVector3Array([Vector3.ZERO,Vector3(140.,52.,0.),Vector3(280.,0.,0.)])},48,11.,3.6)
	expect(heavy.energy>light.energy and steep.energy>quote.energy,"Mass and terrain change the tariff at equal route length")
	expect(d.Traction.price(hill,48,11.,1.2).rate<heavy.rate,"Rate limit increases turnaround time")
	tick(1.)
	var a:Dictionary=w.net.machines[1]
	var socket:Dictionary=w.net.machines[7]
	var depot:Dictionary=w.net.machines[5]
	expect(d.room(8,"ice")==144 and d.room(8,"ore")==144,"Inbound cargo also occupies space for other materials")
	w.net.set_limit(6,"ice",120)
	expect(d.room(8,"ice")==24,"Subtract inbound ice from its receiving limit")
	w.net.set_limit(6,"ice",-1)
	var before:float=a.charge
	var charged:=energy()
	tick(12.)
	var used:float=(before-a.charge)*3600.
	var expected:float=12.*(socket.kw/(1.-w.net.links[201].loss)+depot.kw/(1.-w.net.links[203].loss))
	expect(absf(used-expected)<.001,"Bill station, both cars, depot and cable losses")
	expect(absf(energy()-charged-3.6*12.*d.Traction.CHARGER)<.001,"Never multiply the available socket power")
	for v:Dictionary in d.fleet.values():
		expect(v.load==48 and v.mode=="home","Reserve 48 ice at origin before charging")
		expect(is_equal_approx(v.plug_kw,1.8),"Divide rate fairly")
	a.enabled=false
	var held:=energy()
	tick(12.)
	expect(not socket.powered and is_equal_approx(energy(),held),"No charge without supply")
	var state:=d.snapshot()
	d.restore(state)
	line=d.lines[1001]
	expect(is_equal_approx(energy(),held),"Power interruption and restore cannot duplicate paid charge")
	a.enabled=true
	d.stops[7].charger_kw=1.2
	tick(1.)
	held=energy()
	tick(5.)
	expect(absf(energy()-held-1.2*5.*d.Traction.CHARGER)<.001,"Rate limit survives charging on a live network")
	d.stops[7].charger_kw=3.6
	for i in 600:
		tick(1.)
		if d.trips>=2:break
	expect(d.trips==2 and d.delivered.get("ice",0)==96,"Both cars complete paid trips")
	expect(d.stock(8,"ice")==96 and d.stock(7,"ice")==24,"Freight conservation")
	d.recall(1001)
	tick(95.)
	for v in d.fleet.values():expect(v.mode=="home" and v.load==0 and v.battery_kj>0.,"Retain unused recall reserve")
	expect(absf(energy()-2.*quote.reserve)<.1,"A second vehicle costs its own energy")
	w.trail.insert(1,Vector3(150,0,180))
	expect(d.reroute(1001)=="" and d.running_cost(line,"ice").energy>quote.energy,"Reroute updates the energy quote")
	w.queue_free()
	await process_frame
	print("%d Tern charging checks · %d failed"%[checks,faults])
	quit(1 if faults else 0)
