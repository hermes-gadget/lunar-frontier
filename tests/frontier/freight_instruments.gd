extends "res://tests/frontier/drive_stretch.gd"
## Exercise ledger rows and diagram data without a vehicle renderer.
const View:=preload("res://scripts/frontier/ui/freight_view.gd")
const Schedule:=preload("res://scripts/frontier/transit/schedule.gd")
const Goal:=preload("res://scripts/frontier/ui/freight_goal.gd")

func _run()->void:
	w=RoadYard.new()
	root.add_child(w)
	w.works.w=w
	var f:Freight=w.freight
	w.add_child(f)
	f.setup(w)
	d=f.transit
	f.vehicle=9
	f.rover=Freight.Vehicle.new()
	f.driving=true
	var panel:=Sheet.new()
	panel.w=w
	for i in 2:
		station(5+i,"depot",Vector3(70*i,0,10))
		station(7+i,"terminal",Vector3(70*i,0,0))
	var pin:Dictionary=w.pilot.pin.duplicate(true)
	w.net.machines[8].powered=false
	var next_stop:=Goal.report(w)
	expect(next_stop.get("focus_stop")==8 and "Power Tern 8." in next_stop.message,"Name the one unpowered exchange")
	w.works.sites[8].label="North Cut"
	expect("Power North Cut." in Goal.report(w).message,"Resolve a renamed destination from its live site")
	w.net.machines[7].powered=false
	expect(not Goal.report(w).has("focus_stop"),"Two dark exchanges leave the route choice open")
	w.net.machines[8].powered=true
	expect(Goal.report(w).get("focus_stop")==7,"Follow the actual outage when it moves")
	w.net.machines[7].powered=true
	w.works.sites[8].erase("label")
	expect(not Goal.report(w).has("focus_stop") and w.pilot.pin==pin,"Power restoration clears advice without moving a pin")
	w.net.deposit(5,"ice",8)
	w.net.deposit(6,"ice",40)
	# Check the same quantities used for the detail drawing. A dark
	# warehouse remains discoverable but cannot supply an order.
	w.net.machines[5].powered=false
	d._menu._builder(panel,{"id":7,"stage":"goods"})
	var ice:Array=panel.rows.filter(func(row):return row.id=="goods/ice")
	expect(ice.size()==1 and ice[0].details.offline==8 and ice[0].details.available==0,"Hold offline ice out of the ready count")
	panel.context={"id":7,"stage":"goods"}
	expect(View.picture(panel,"goods/ice")==["item","ice"] and View.picture(panel,"goods/")==["mark","crew"],"Identify freight and passenger rows at selection")
	panel.rows.clear()
	panel.context={"id":7,"stage":"stops","item":"ice"}
	d._menu._builder(panel,panel.context)
	var quote:Dictionary=panel.rows[0]
	expect(View.picture(panel,quote.id)==["design","terminal"] and quote.details.from_id==7 and quote.details.to_id==8,"Show the actual destination type")
	expect(quote.details.available==0 and quote.details.free>0 and quote.details.ready==0 and "Pickup offline" in quote.details.issue,"Destination sheet uses the same outage as the manifest")
	expect("Kestrel" in quote.description and "signal waypoint" not in quote.description,"A rover route asks for a recording, not rail signals")
	w.net.machines[5].powered=true
	panel.rows.clear()
	d._menu._builder(panel,panel.context)
	expect(panel.rows[0].details.ready==8 and quote.details.ready==0,"Power recovery updates the next quote without changing the open row snapshot")
	panel.context={}
	panel.rows.clear()
	f.energy=.5
	w.pilot.cargo={"cell":1}
	panel.open("vehicle",{"id":9})
	expect(panel.pick("trip"),"Open the actual trip rows")
	expect("9.00 / 18 kWh" in panel.rows[0].description and "kg free" in panel.rows[0].description,"Report traction and remaining payload separately")
	expect(panel.rows[1].readout=="Pack only" and "0.94 kWh" in panel.rows[1].description,"Stored cell is separate from traction charge")
	expect(panel.rows[2].readout=="Depot only" and "8 depot" in panel.rows[2].note and f.cargo.is_empty(),"Exclude distant stores and leave deck empty")
	panel.back()
	f.record()
	for i in range(1,11):f.trace.survey(Vector3.RIGHT*i*7.)
	f.rover.position=Vector3.RIGHT*70.
	f.record()
	expect(d.create(7,8,"ice")=="","Commission an independent Tern road")
	var line:Dictionary=d.lines[1001]
	var car:Dictionary=d.fleet[1002]
	w.net.deposit(6,"frame",2)
	w.net.machines[6].powered=false
	var preview:Dictionary=d.cargo_window(8,7,"frame")
	var issue:=View.Waybill._advice(panel,line,"frame",preview,true)
	expect("power at depot 006" in issue and "2 stored" in issue and preview.available==0,"Return detail identifies stranded goods without counting them")
	w.net.machines[6].powered=true
	w.net.withdraw(6,"frame",2)
	var path:PackedVector3Array=line.path.duplicate()
	w.ridge=true
	Drive.inspect(panel)
	expect("inside selected" in panel.rows[0].description and panel.rows[0].readout=="CHECK","Locate grade fault by odometer")
	expect(panel.pick("stretch_last") and panel.pick("anchor/2"),"Move end before grade change")
	expect("outside selected" in panel.rows[0].description and line.path==path,"A different interval cannot claim the same fault")
	panel.back()
	f.stretch.clear()
	w.ridge=false
	var original:=f.trail.duplicate()
	f.trail.assign([Vector3(7993,0,0),Vector3(7999,0,0),Vector3(8001,0,0)])
	f.trace.load_path(f.trail)
	Drive.inspect(panel)
	expect(panel.context.point==f.trail.back() and panel.rows[0].readout=="CHECK","Catch a final sample just outside the survey")
	panel.back()
	f.trail.assign(original)
	f.trace.load_path(f.trail)
	line.minimum=50
	var data:=View._snapshot(panel,line,car.id)
	expect(data.required==24 and data.blocked and "8 available" in data.hold,"Nonzero origin stock can miss the dispatch minimum")
	w.net.deposit(5,"ice",20)
	w.net.set_limit(6,"ice",45)
	data=View._snapshot(panel,line,car.id)
	expect(data.blocked and "5 free" in data.hold,"Nonzero receiving room can also be short")
	w.net.set_limit(6,"ice",-1)
	car.load=24
	data=View._snapshot(panel,line,car.id)
	expect("Wh" in data.hold and data.held==24,"Charging hold is distinct from reserved cargo room")
	expect(not data.blocked,"An energized Tern is charging normally")
	w.net.machines[line.a].powered=false
	expect(View._snapshot(panel,line,car.id).blocked,"A loaded Tern needs a live charging exchange")
	var history:Dictionary=panel.context
	var old_tab:int=panel.tab
	panel.context={"line":line.id}
	panel.tab=0
	panel.rows.clear()
	d._menu._control(panel,line)
	var offline:Dictionary=panel.rows.front()
	expect(offline.id=="car/1002" and offline.aux=="Power forecast" and offline.details.feed==line.a,"Open the exact charger grid from the immobilized vehicle")
	expect("Cargo secured" in offline.description and "Need +0 Wh" not in offline.description,"Dispatch distinguishes cargo waiting for charge from empty storage")
	panel.rows.clear()
	d._menu._power_row(panel,line)
	var supply:Dictionary=panel.rows.front()
	expect(supply.note=="Origin offline" and supply.verb=="Origin" and supply.aux=="Destination","Check either end without moving a marker")
	w.net.machines[line.a].powered=true
	w.net.machines[line.b].powered=false
	panel.rows.clear()
	d._menu._power_row(panel,line)
	expect(panel.rows.front().note=="Destination offline","Name the receiving outage separately")
	car.mode="away"
	panel.rows.clear()
	d._menu._control(panel,line)
	expect(panel.rows.front().details.feed==line.b and offline.details.feed==line.a,"An arrived Tern leads to the unloading site. An open origin row keeps its original action.")
	w.net.machines[line.b].powered=true
	car.mode="home"
	panel.rows.clear()
	panel.context=history
	panel.tab=old_tab
	expect(Schedule.receipts({"delivered":1,"arrivals":0})=="Line total   ·   1 unit   ·   0 deliveries","A partial unload is not a completed trip")
	expect("1 delivery" in Schedule.receipts({"delivered":2,"arrivals":1}),"Single completed load")
	expect("5 units   ·   2 deliveries" in Schedule.receipts({"delivered":2,"arrivals":1,"returned":{"frame":2,"wire":1},"return_runs":1}),"Count the units on both legs")
	car.load=0
	car.mode="return"
	car.road_hold="Kestrel"
	car.status="Move Kestrel off the road"
	expect(View._snapshot(panel,line).hold==car.status,"Road hazard is visible on line summary")
	car.erase("road_hold")
	w.net.withdraw(5,"ice",28)
	expect(not View._snapshot(panel,line,car.id).blocked,"Empty return needs no outward minimum")
	car.load=3
	car.return_item="wire"
	data=View._snapshot(panel,line,car.id)
	expect(data.roles==["Receiver","Pickup"] and data.item=="wire","Physical return load sets endpoint roles")
	car.erase("return_item")
	car.mode="away"
	d.recall(line.id)
	var before:=d.snapshot()
	data=View._snapshot(panel,line,car.id)
	var goal:=Goal.report(w)
	expect(data.recalled and data.roles==["Home","Turnaround"],"Recall is not a second pickup")
	expect(goal.target==d.label(line.a) and "Recalled" in goal.message,"Objective points to actual receiving store before departure")
	expect(d.snapshot()==before,"Inspection leaves service and cargo intact")
	panel.free()
	f.rover.free()
	w.queue_free()
	await process_frame
	print("%d freight instrument checks · %d failed"%[checks,faults])
	quit(int(faults>0))
