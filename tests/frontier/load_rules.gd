extends "res://tests/frontier/grid_cost.gd"
## Tests direct dispatch in isolation, then the real production and archive.
const Rule:=preload("res://scripts/frontier/industry/load_rules.gd")
const Forecast:=preload("res://scripts/frontier/industry/outlook.gd")

func conserved(n:Net,bank:Dictionary,before:float,dt:float)->void:
	var bus:Dictionary=n.grid.networks[bank.bus]
	var debit:float=(before-bank.charge)*3600./dt
	var incoming:float=bus.bank_in*Net.Grid.STORAGE[bank.kind][3]
	check(absf(bus.served+bus.loss+bus.accessory+bus.bank_in-bus.generation-debit-incoming)<.00001,"Complete dispatch balance")

func real_batches()->void:
	var n:=Net.new()
	var press:=unit(n,1,"press")
	var bank:=unit(n,2,"battery")
	# About four seconds of work above the 50% reserve, half an eight-second die cycle.
	bank.charge=.703
	check(n.wire(9,"power",1,2)=="","Wire real press")
	check(n.enqueue(1,"press",1,1)=="" and Rule.set_rule(press,50,false),"Start one protected frame")
	press.stock.ore=2
	n.step(.5,0.)
	check(press.running and press.batch=={"ore":2} and press.stock=={},"Inputs reserved once")
	for i in 80:
		n.step(.5,0.)
		if not press.running:break
	check(press.progress>0. and press.progress<1. and press.hold_reason=="reserve","Stop inside a live batch")
	check(bank.charge>=.70 and bank.charge<.701,"No half-second overdraw")
	var bus:Dictionary=n.grid.networks[press.bus]
	check(bus.standby==[1] and bus.shed==[] and bus.request==0. and bus.deferred_kw>0.,"Planned load excluded from outage")
	var progress:float=press.progress
	bank.charge=.74
	n.step(1.,0.)
	check(not press.running and bank.charge==.74 and press.progress==progress,"Hold until the restart margin is met")
	check(Rule.set_rule(press,50,true) and press.hold_reason=="reserve","Thermal toggle cannot bypass reserve recovery")
	n.step(.5,0.)
	check(bank.charge==.74 and press.progress==progress,"Guard toggle does not wake the drive")
	var data:=n.snapshot()
	var copy:=Net.new()
	check(copy.restore(data),"Restore interrupted process")
	if not copy.machines.has(1):return
	copy.step(.5,0.)
	check(copy.machines[1].hold_reason=="reserve" and copy.machines[1].progress==progress,"Restart margin persists")
	copy.machines[2].charge=.80
	copy.step(20.,0.)
	check(copy.produced=={"frame":1} and copy.machines[1].batch.is_empty(),"Exactly one output after recharge")
	check(copy.machines[1].stock=={"frame":1} and copy.machines[1].jobs.is_empty(),"Order terminates normally")
	for bad in [-5,1,20,50.,null,"50",101]:
		data.machines[1].power_floor=bad
		check(not Net.new().restore(data),"Reject bad reserve setting")
	data.machines[1].power_floor=50
	data.machines[1].erase("hold_reason")
	check(not Net.new().restore(data),"Reject partial protection record")
	check(not Rule.set_rule(bank,50,false),"Never automatically disconnect a reserve bank")

func reserve_limits()->void:
	for size in [.5,1.,8.]:
		for floor_pct in [25,50,75]:
			var n:=Net.new()
			var a:=unit(n,1,"press",4.,0)
			var b:=unit(n,2,"cold",4.,1)
			var bank:=unit(n,3,"battery")
			var emergency:=unit(n,4,"fuel_cell")
			var essential:=unit(n,5,"pump",1.,3)
			var target:float=1.4*floor_pct/100.
			var start:float=target+5.7*size/3600.
			bank.charge=start
			emergency.fuel=60.
			wire(n,10,3,1,.1)
			wire(n,11,3,2,.1)
			wire(n,12,3,5)
			wire(n,13,3,4)
			Rule.set_rule(a,floor_pct,false)
			Rule.set_rule(b,floor_pct,false)
			n.grid.evaluate(n,size,0.)
			check(essential.powered and a.powered and not b.powered,"Firm first, then priority between protected circuits")
			check(bank.charge>=target and b.hold_reason=="reserve","Shared per-bank floor")
			check(emergency.fuel==60. and n.links[11].flow==0.,"No fuel or rolled-back wire debit")
			conserved(n,bank,start,size)
			essential.kw=5.
			n.grid.evaluate(n,size,0.)
			check(essential.powered and bank.charge<target,"A firm load can use the remaining reserve")

func surplus()->void:
	var n:=Net.new()
	var optional:=unit(n,11,"smelter",3.5,0)
	var station:=unit(n,12,"pump",1.2,3)
	var bank:=unit(n,21,"battery")
	var cell:=unit(n,22,"fuel_cell")
	var panel:=unit(n,23,"solar")
	cell.fuel=180.
	bank.charge=1.4
	for i in [11,12,22,23]:wire(n,100+i,i,21)
	Rule.set_rule(optional,100,false)
	n.grid.evaluate(n,.5,1.)
	var bus:Dictionary=n.grid.networks[optional.bus]
	check(station.powered and not optional.powered and optional.hold_reason=="surplus","Insufficient surplus")
	check(bus.shortfall.is_empty() and bus.shed.is_empty() and bus.standby==[11],"No false outage report")
	check(bank.charge==1.4 and cell.fuel==180. and n.links[111].flow==0.,"Rollback and no backup supply")
	optional.kw=3.3
	n.grid.evaluate(n,.5,1.)
	check(optional.powered and optional.hold_reason=="" and bus.served==4.5,"Resume from direct power")
	panel.enabled=false
	n.grid.evaluate(n,.5,1.)
	check(station.powered and not optional.powered and bank.charge<1.4,"Clouded panel preserves priority demand")
	var saved:=n.snapshot()
	var result:=Forecast.sample(n,11,0.,96)
	check(result.shortfall<0. and n.snapshot()==saved,"Forecast does not shed on planned holds or mutate the plant")
	station.kw=26.
	n.grid.evaluate(n,.5,0.)
	check(not station.powered and optional.hold_reason=="supply" and bus.shed==[12],"Report a real supply fault")
	check(Rule.set_rule(optional,0,false) and not optional.has("power_floor"),"Manual override")
	n.grid.evaluate(n,.5,0.)
	check(optional.powered,"Manual operation can draw storage")

func thermal()->void:
	var n:=Net.new()
	check(n.add(2,"bore",Vector3(10,0,0),0.,"nickel"),"Set up deep drill")
	var drill:Dictionary=n.machines[2]
	# Two tracking arrays supply the full 12 kW. An uncooled core would
	# trip itself first, hiding the drill's thermal behaviour.
	unit(n,3,"tracking")
	unit(n,4,"tracking")
	check(n.wire(9,"power",2,3)=="" and n.wire(10,"power",2,4)=="","Supply drill")
	Rule.set_rule(drill,0,true)
	var rests:=0
	var first:=false
	var held:=false
	var work:=0
	for i in 650:
		n.step(.5)
		check(not drill.tripped and drill.heat<76.,"Thermal guard intervenes before a trip")
		if drill.hold_reason=="heat":
			check(not drill.powered and not drill.running,"Coast without energy use")
			if not held:
				rests+=1
				check(drill.heat>74.,"Pause at the high threshold")
				Rule.set_rule(drill,25,true)
				check(drill.hold_reason=="heat","Changing power policy leaves cool-down intact")
			held=true
			first=true
		else:
			if held:check(drill.heat<56.,"Restart at the low threshold")
			held=false
			if drill.running:work+=1
	print("Borer   ",rests," rests   ",work," work ticks   ",n.produced,"   ",drill.status,"   ",drill.heat," °C  ",drill.kw," kW   line ",n.links[9].limit)
	check(first and rests>=2 and work>130 and n.produced.get("nickel",0)>0,"Repeated protected hot operation")
	drill.heat=91.
	drill.tripped=true
	n.step(.5)
	check(not drill.powered and drill.hold_reason=="" and drill.tripped,"Real thermal trip takes precedence")

func forecast_curve()->void:
	var n:=Net.new()
	check(n.add(1,"bore",Vector3(10,0,0),0.,"nickel"),"Place a hot industrial load")
	var drive:Dictionary=n.machines[1]
	unit(n,2,"tracking")
	unit(n,3,"tracking")
	for uid in [2,3]:check(n.wire(uid+10,"power",1,uid)=="","Wire drill and tracking array")
	n.step(.5)
	var saved:=n.snapshot().duplicate(true)
	var plan:=Forecast.sample(n,1,1.,360)
	check(plan.trip_id==1 and plan.trip>0. and plan.hold<0. and plan.peak_heat>=90.,"Predict unguarded trip, not a planned pause")
	check(n.snapshot()==saved,"Outlook leaves coolant, charge and temperature unchanged")
	var elapsed:=0.
	while not drive.tripped and elapsed<200.:
		n.step(.5)
		elapsed+=.5
	check(absf(plan.trip-elapsed)<=Forecast.SLOT,"Predicted trip within one chart interval")
	print("TRIP  ",plan.trip," s forecast   ",elapsed," s observed")
	var fresh:=Net.new()
	if not check_restore(fresh,saved):return
	drive=fresh.machines[1]
	Rule.set_rule(drive,0,true)
	fresh.step(.5)
	var guarded:=Forecast.sample(fresh,1,1.,360)
	check(guarded.trip<0. and guarded.hold>0. and guarded.shortfall<0.,"Guarded pauses without fault")
	check(guarded.demand.has(0.) and Array(guarded.demand).max()>=12. and guarded.deferred.has(12.),"Requested power responds to the controller")
	elapsed=0.
	while drive.hold_reason=="" and elapsed<200.:
		fresh.step(.5)
		elapsed+=.5
	check(absf(guarded.hold-elapsed)<=Forecast.SLOT,"Predicted pause within one chart interval")
	print("HOLD  ",guarded.hold," s forecast   ",elapsed," s observed")
	var cooled:=Net.new()
	if not check_restore(cooled,saved):return
	cooled.machines[1].stock.coolant=10
	cooled.step(.5)
	var trial:=cooled.snapshot().duplicate(true)
	var safe:=Forecast.sample(cooled,1,1.,360)
	check(safe.trip<0. and safe.peak_heat<90.,"Forecast includes finite local coolant")
	check(cooled.snapshot()==trial,"No coolant consumed by chart inspection")

func check_restore(n:Net,snapshot:Dictionary)->bool:
	var ok:=n.restore(snapshot.duplicate(true))
	check(ok,"Restore the hot drive with the same wiring")
	return ok

func _initialize()->void:
	real_batches()
	reserve_limits()
	surplus()
	thermal()
	forecast_curve()
	print("POWER RULES   %d checks   %d failed"%[checks,failures])
	quit(int(failures>0))
