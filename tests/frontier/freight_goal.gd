extends "res://tests/frontier/return_freight.gd"
## Real paid dispatch on the same metered yard as the two-way cargo tests.
const Report:=preload("res://scripts/frontier/ui/freight_goal.gd")
const Kits:=preload("res://scripts/frontier/ui/packing.gd")

func _price(mode:String,key:String,distance:float)->void:
	var kit:Dictionary=Kits.EXAMPLES[key][3]
	var parts:Dictionary={}
	for item in kit:
		if item.begins_with("item/"):parts[item.substr(5)]=kit[item]
	expect(parts==d.bill(mode,distance),"Kit funds one vehicle and advertised track")
	expect(kit.get("design/"+mode)==2 and kit.get("design/depot")==2,"Two stops and two solid cargo stores")
	expect(Kits.EXAMPLES[key][0]==d.cards[mode].era,"Price and machine unlock in the same era")

func _cargo()->void:
	_yard("terminal","wire",150.)
	_price("terminal","tern",150.)
	_price("station","rail",180.)
	_tick(24)
	var meta:=Report.report(w)
	expect(meta.line==service and meta.kind=="terminal" and not meta.trips and meta.carried==0,"Locate a paid line before dispatch")
	expect(meta.origin==d.label(1) and meta.target==d.label(2) and "Stock" in meta.message,"Display the actual loading stops")
	w.net.deposit(3,"wire",7)
	if not _until("out"):return
	w.net.set_limit(4,"wire",2)
	if not _until("away"):return
	for i in 70:
		_tick()
		if d.stock(2,"wire"):break
	meta=Report.report(w)
	print("ARRIVAL   ",meta.status,"   ",meta.carried," aboard   ",d.stock(2,"wire")," unloaded")
	expect(meta.trips==0 and meta.carried==5 and "Blocked" in meta.status and d.stock(2,"wire")==2,"Partial unload cannot complete the objective")
	_save()
	expect(Report.report(w)==meta,"Delivery condition survives a reload")
	w.net.set_limit(4,"wire",7)
	_tick(20)
	meta=Report.report(w)
	expect(meta.trips==1 and meta.title=="1 completed delivery" and not meta.carried and d.stock(2,"wire")==7,"Seven parcels make one completed run")
	if not _until("return"):return
	meta=Report.report(w)
	expect(meta.origin==d.label(2) and meta.target==d.label(1) and not meta.carried,"Empty Tern is heading back to the origin")
	var before:=d.snapshot()
	Report.report(w)
	expect(d.snapshot()==before,"Viewing the report cannot order, recall or pay for freight")

func _passengers()->void:
	_yard("station","",160.)
	w.train=car
	if not _until("away"):return
	w.train=0
	_tick(10)
	var logbook:=Report.report(w)
	expect(logbook.trips==0 and not logbook.line and logbook.kind=="station","Passenger-only train doesn't count")
	expect("Passenger" in logbook.message,"Explain the difference between a ride and a shipment")

func _run():
	_cargo()
	_passengers()
	w.free()
	print("Freight objectives   ",checks," checks   ",faults," failures")
	quit(int(faults>0))
