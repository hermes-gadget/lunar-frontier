extends "res://tests/frontier/port.gd"
## Exercise the same network, thermal gate and one-second port clock
## as the campaign. Explicit fixtures for faults and competing feeds.
const Watch=preload("res://scripts/frontier/port/service_watch.gd")
class Yard extends Fixture:
	func site_name(id:int)->String:return net.machines[id].kind.capitalize()

func _cargo(w:Yard)->void:
	var port=w.port
	var watch:=Watch.new()
	var m:Dictionary=port.manifests[1]
	check(Watch.stage(port,1)=="controls" and not watch.begin(port,1,"tanker"),"Service must already be active")
	var before:=port.snapshot()
	var items:=Watch.manifest(port,1)
	for key:String in port.PARTS:
		check(items[key].installed==0 and items[key].ready==port.PARTS[key]*4,"Only nearby powered cargo "+key)
		check(items[key].missing==0 and items[key].offline==0,"No shortages for "+key)
	check(port.snapshot()==before,"Review writes nothing to paid stock")
	w.net.add(7,"tank",Vector3(100,0,20),0.)
	w.net.add(8,"tank",Vector3(125.1,0,0),0.)
	w.net.add(9,"depot",Vector3(125.,0,0),0.)
	for id in [7,8,9]:w.net.machines[id].powered=true
	w.net.deposit(8,"oxygen_liquid",40)
	w.net.deposit(9,"tanker",2)
	w.net.machines[5].powered=false
	items=Watch.manifest(port,1)
	check(items.tanker.ready==6,"Include a store at exactly 110 m")
	var oxy:Dictionary=items.oxygen_liquid
	check(oxy.ready==0 and oxy.offline==96 and oxy.missing==24 and oxy.focus==5,"Exclude distant tank and identify unpowered stock")
	w.net.machines[5].powered=true
	m.loading=true
	check(watch.begin(port,1,"tanker"),"Track the selected pad")
	w.obstruction=12
	check("tower" in watch.check(port) and not m.paid,"An obstruction interrupts before withdrawal")
	w.obstruction=0
	check(watch.begin(port,1,"tanker"),"Restart after clearing the sky")
	w.elapsed+=1.
	port.step(1.)
	check(watch.check(port)=="Installed" and m.paid=={"tanker":1,"oxygen_liquid":1,"hydrogen_liquid":1},"Simultaneous first transfer is physically paid")
	check(not watch.begin(port,1,"tanker") and not watch.begin(port,93,"fuel"),"Reject stale confirmation and missing pad")
	check(watch.begin(port,1,"fuel"),"Watch the cryogens")
	port.step(11.)
	w.elapsed+=11.
	check(watch.check(port)=="" and m.stock.oxygen_liquid==12 and m.stock.hydrogen_liquid==12,"Partial fill continues")
	w.net.machines[2].powered=false
	w.elapsed+=6.
	port.step(6.)
	check("Hall" in watch.check(port) and m.paid.oxygen_liquid==12,"Stop on hall failure without draining tanks")
	w.net.machines[2].powered=true
	check(watch.begin(port,1,"fuel"),"Resume same pad")
	w.elapsed+=12.
	port.step(12.)
	check(watch.check(port)=="Loaded" and m.stock==port.PARTS and m.paid==port.PARTS,"Stop on the paid load")
	check(Watch.stage(port,1)=="ready" and not port.in_flight() and port.history.is_empty(),"Only the launch control can dispatch")
	port.flights=1
	w.career.era=8
	check(Watch.stage(port,1)=="controls","A preloaded second flight requires an automatic check")
	m.automatic=true
	check(watch.begin(port,1,"verify"),"Acknowledge a preloaded second flight")
	port.step(1.)
	check(watch.check(port)=="Cleared" and m.paid==port.PARTS,"No duplicate charge")
	port.flights=2
	w.career.staff_ok=false
	check(Watch.stage(port,1)=="support","Do not wait through a staff shortage")
	w.career.staff_ok=true
	w.career.stable=299.
	check(watch.begin(port,1,"crew") and watch.check(port)=="","Keep all crew supplied")
	w.career.stable+=1.
	check(watch.check(port)=="Cleared" and not port.in_flight(),"Crew countdown cannot launch")
	check(port.remove(1)==port.PARTS and watch.check(port)=="Selected pad removed","Handle decommission without retargeting")

func _routes(w:Yard)->void:
	var net=w.net
	var port=w.port
	var watch:=Watch.new()
	var depot:Dictionary=net.machines[4]
	net.withdraw(4,"tanker",4)
	check(net.add(7,"depot",Vector3(60,0,14),0.),"Alternate store")
	check(net.add(8,"assembler",Vector3(48,0,14),0.),"Assembly cell")
	for id in [7,8]:net.machines[id].powered=true
	check(net.wire(9,"belt",8,7)=="","Belt to nearby store")
	check(net.wire(10,"belt",7,4)=="","Shared route")
	check(net.enqueue(8,"tanker",1,8)=="","Order in real queue")
	net.links[10].enabled=false
	var hold:Dictionary=net.machines[7]
	var cell:Dictionary=net.machines[8]
	net.deposit(7,"ore",hold.capacity)
	port.manifests[1].automatic=true
	var item:Dictionary=Watch.manifest(port,1).tanker
	check(item.sink==7 and item.trace.why=="Depot full","A full direct delivery takes precedence over a closed branch")
	check(watch.begin(port,1,"tanker"),"Start with backpressure")
	for i in 5:
		w.elapsed+=41.
		cell.progress+=.035
		check(watch.check(port)=="","Live upstream work resets the stall timer")
	net.withdraw(7,"ore",hold.capacity)
	w.elapsed+=5.
	check(watch.check(port)=="","Freed depot")
	net.links[9].enabled=false
	w.elapsed+=5.
	check(watch.check(port)=="","Disconnected feeder first observation")
	for i in 2:
		w.elapsed+=44.
		cell.progress+=.1
		depot.completed+=1
		check(watch.check(port)=="","Allow momentary interruptions")
	w.elapsed+=5.
	check("90 s" in watch.check(port),"Closed branch and unrelated production cannot mask a stall")
	check(not port.manifests[1].stock and not port.history,"No progress requires no stock")
	w.unlimited=true
	check(watch.begin(port,1,"tanker"),"Sandbox still needs real facilities")
	port.step(1.)
	check(watch.check(port)=="Installed" and port.manifests[1].paid.is_empty(),"Unlimited install has no paid receipt")
	check(port.remove(1).is_empty(),"Unlimited cargo refunds nothing")

func run()->void:
	for i in 2:
		var yard:=Yard.new()
		root.add_child(yard)
		if i==0:_cargo(yard)
		else:_routes(yard)
		yard.queue_free()
		await process_frame
	print("Service watch   %d checks   %d failures"%[checks,failed])
	quit(int(failed>0))
