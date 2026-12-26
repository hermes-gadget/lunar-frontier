extends RefCounted
## Compare a complete polar cycle from one snapshot. Irradiance, optical
## budgets and occlusion are shared. Dispatch and all stores are independent.
const Grid:=preload("res://scripts/sim/grid.gd")
const Catalog:=preload("res://scripts/sim/catalog.gd")
const Commissions:=preload("res://scripts/sim/commissions.gd")
const RangeSite:=preload("res://scripts/sim/flight_range.gd")
const BINS:=72
const STRIDE:=Grid.CYCLE/BINS
const STEPS:=10
const DT:=STRIDE/STEPS
const EXTRA:=-1
const MACHINES:=["digger","press","purifier","smelter","assembler","electrolyser","cold"]
const TESTS:=["press","smelter","electrolyser","cold"]
var replica:=Grid.new()
var sky:Dictionary
var reference:Dictionary
var cases:Array[Dictionary]=[]
var network:=0
var started:=0.
var elapsed:=0.
var slices:=0
var dark_seconds:=0.
var sun_kwh:=0.
var peak_kw:=0.
var names:={}
var done:bool:
	get:return slices>=BINS*STEPS


func _add(title:String,note:String,key:String,source:Dictionary) -> Dictionary:
	var lead:=Grid.Inverter.new()
	lead.attach(replica.service.station,replica.service.mode)
	lead.charge=replica.service.charge
	var row:={"title":title,"note":note,"key":key,"net":source.duplicate(true),"service":lead,
		"trace":[],"served_kwh":0.,"demand_kwh":0.,"wasted":0.,"loss_kwh":0.,
		"cut":-1.,"first":"","cause":"","total":0.,"longest":0.,"duration":0.,
		"energy":source.charge,"minimum":source.charge,"end":source.charge,
		"tally":0.,"output":0.,"starved":0.,"demand":0.,"peak":0.,"capacity":source.capacity}
	cases.append(row)
	return row


func capture(grid:Grid,bus:Dictionary,time:float,phase:int) -> void:
	started=time
	network=bus.id
	elapsed=0.
	slices=0
	dark_seconds=0.
	sun_kwh=0.
	peak_kw=0.
	names.clear()
	cases.clear()
	replica=Grid.new()
	replica.field=grid.field
	replica.parent=grid.parent.duplicate()
	replica.receivers=grid.receivers.duplicate(true)
	if grid.commissions:
		replica.commissions=Commissions.new()
		replica.commissions.restore(grid.commissions.snapshot().duplicate(true))
	replica.service.attach(grid.service.station,grid.service.mode)
	replica.service.charge=grid.service.charge
	for unit:Dictionary in grid._field_units.values():
		replica._field_units[unit.id]={"id":unit.id,"kind":unit.kind,"position":unit.position,"yaw":unit.yaw}
		names[unit.id]="%s  ·  %02d"%[Catalog.noun(unit.kind),unit.id]
	sky=bus.duplicate(true)
	reference=_add("Current demand","Hold the present loads for a full cycle. No new fuel or cargo arrives.","current",bus)
	var running:=_add("Full production","Run every enabled processor and mine at rated output. Other loads stay where they are.","plant",bus)
	for u:Dictionary in running.net.loads:
		if u.kind in MACHINES:
			var kw:float=Catalog.CARDS[u.kind].kw*(1.+.58*(u.get("multiplier",1.)-1.))
			if u.kind=="electrolyser" and u.get("stack_kw",0.)>0.:
				u.draw+=u.stack_kw
				u.stack_kw=0.
			u.draw=maxf(u.draw,kw)
	var priority:=_add("Essential circuits","Temporarily exclude normal and flexible loads. Uses the priorities on the Power tab.","priority",bus)
	for u:Dictionary in priority.net.loads:
		if u.priority>=2:u.enabled=false
	for kind:String in Grid.CELLS:
		var card:Dictionary=Catalog.CARDS[kind]
		if phase<card.unlock:continue
		var spec:Dictionary=Grid.CELLS[kind]
		var note:="One empty %.2f kWh store on a short lead. It can deliver up to %.1f kW."%[spec.capacity,spec.output]
		var test:=_add("Add "+card.code+" storage",note,kind,bus)
		var bank:={"id":EXTRA,"kind":kind,"enabled":true,"energy":0.,"flow":0.,"powered":false}
		test.net.banks.append(bank)
		# New ordinary store charges last. A protected bank still drains last.
		var index:int=test.net.banks.size()-1
		var place:=0
		for slot:int in test.net.draw_order:
			if test.net.banks[slot].get("protected",false):break
			place+=1
		test.net.draw_order.insert(place,index)
		test.capacity+=spec.capacity
	for kind:String in TESTS:
		var card:Dictionary=Catalog.CARDS[kind]
		if phase<card.unlock:continue
		var title:String="Add "+card.name.to_lower()
		var note:="Continuous +%.2f kW at standard rating. All existing equipment keeps its current draw."%card.kw
		var test:=_add(title,note,kind,bus)
		test.net.loads.append({"id":EXTRA,"kind":kind,"enabled":true,"draw":card.kw,"priority":card.priority,
			"powered":true,"flow":0.})
		test.net.loads.sort_custom(_dispatch_order)
	for u:Dictionary in bus.loads:
		if u.kind!="launch" or not Grid.available(u) or u.get("conditioning",false):continue
		var note:="Run the apron conditioning pumps continuously at +%.0f kW. The launch check needs %.0f s unbroken."%[RangeSite.CHILL_KW,RangeSite.CHECKOUT]
		var test:=_add("Start L01 pumps",note,"launch",bus)
		for load:Dictionary in test.net.loads:
			if load.id==u.id:load.draw+=RangeSite.CHILL_KW
		break


static func _dispatch_order(a:Dictionary,b:Dictionary) -> bool:
	if a.priority!=b.priority:return a.priority<b.priority
	# The proposed machine would have the newest installation ID.
	if a.id==EXTRA:return false
	if b.id==EXTRA:return true
	return a.id<b.id


func _sky(ray:Vector3,at:float) -> void:
	var light:=0.
	for panel:Dictionary in sky.arrays:
		if not Grid.available(panel):continue
		panel.sun_kw=replica.panel_at(panel.position,panel.yaw,at,panel.id).kw*panel.get("multiplier",1.)
		light+=panel.sun_kw
	light*=1.-sky.loss
	sun_kwh+=light*DT/3600.
	peak_kw=maxf(peak_kw,light)
	if light<.000001:dark_seconds+=DT
	for dish:Dictionary in sky.dishes:
		if Grid.available(dish):Grid.Iris.illuminate(dish,ray,replica._blocker)
	replica._project_receivers(sky,started,at-started)


func _integrate(row:Dictionary,ray:Vector3) -> void:
	var net:Dictionary=row.net
	for i in net.arrays.size():net.arrays[i].sun_kw=sky.arrays[i].sun_kw
	for i in net.dishes.size():net.dishes[i].sun_kw=sky.dishes[i].sun_kw
	for i in net.receivers.size():net.receivers[i].optical_kw=sky.receivers[i].optical_kw
	replica._supply(net,DT,ray,row.service)
	var demand:float=net.request+minf(0.,net.rover)
	row.peak=maxf(row.peak,demand)
	row.tally+=demand
	row.output+=net.generation
	row.minimum=minf(row.minimum,net.charge)
	row.end=net.charge
	row.loss_kwh+=net.absent*DT/3600.
	row.served_kwh+=(demand-net.absent)*DT/3600.
	row.demand_kwh+=demand*DT/3600.
	row.wasted+=net.waste*DT/3600.
	if net.absent>.0001:
		row.starved+=DT
		row.total+=DT
		row.duration+=DT
		row.longest=maxf(row.longest,row.duration)
		if row.cut<0.:
			row.cut=elapsed
			var id:int=net.shed.front() if not net.shed.is_empty() else EXTRA
			row.first=names.get(id,row.title.trim_prefix("Add ").capitalize())
			if demand<=net.available_kw+.0001:
				row.cause="Restart delay"
			elif demand<=net.charged_kw+.0001:
				row.cause="Low charge"
			elif row.service.mode==Grid.Inverter.SOURCE and replica.parent.get(row.service.station,0)==net.id and row.service.charge<Grid.Inverter.PROTECTED+.003:
				row.cause="Rover reserve"
			elif net.available_kw<.001:
				row.cause="No supply"
			else:
				row.cause="Output limit"
	else:row.duration=0.
	if (slices+1)%STEPS==0:
		row.trace.append({"demand":row.tally/STEPS,"power":row.output/STEPS,
			"charge":row.end,"shed":row.starved})
		row.tally=0.
		row.output=0.
		row.starved=0.


func advance(budget_usec:int=2700) -> void:
	# A campaign keeps moving while the engineer reads the field desk.
	# Yield after a small number of terrain marches, even on a large grid.
	var until:=Time.get_ticks_usec()+budget_usec
	while not done:
		var at:=started+elapsed+DT*.5
		var ray:=Grid.sun(at)
		_sky(ray,at)
		for row:Dictionary in cases:_integrate(row,ray)
		slices+=1
		elapsed=slices*DT
		if budget_usec>0 and Time.get_ticks_usec()>=until:break
