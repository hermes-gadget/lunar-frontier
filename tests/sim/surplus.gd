extends "res://tests/sim/work_orders.gd"
## A P06 is allowed to intercept discarded electricity only. Force incident
## light on an isolated district, then use the real dispatch and batch code.
const Study:=preload("res://scripts/sim/shift_study.gd")
const IDLE:=Line.MIN_IDLE
const RATED:=8.-IDLE
var island:=Grid.new()
var fixtures:={}
var spans:={}
var bus:Dictionary
var sun:Dictionary
var stack:Dictionary


func add(kind:String) -> Dictionary:
	var i:=fixtures.size()+1
	var item:={"id":i,"kind":kind,"position":Vector3(0.,0.,i*51.),"yaw":0.,
		"enabled":true,"fault":false,"deploy":0.,"powered":false,"flow":0.,"draw":0.,
		"stock":{},"batch":{},"multiplier":1.,"energy":0.,"phase":0.,"shaft":0.,"batches":0,
		"in_process":false,"running":false,"priority":Catalog.CARDS[kind].priority}
	if kind=="electrolyser":
		item.surplus=true
		item.stock.water=4
	if kind=="iris":Grid.Iris.commission(item)
	if i>1:spans[i]={"a":i-1,"b":i,"closed":true}
	fixtures[i]=item
	island.rebuild(fixtures,spans)
	bus=island.bus_for(i)
	return item


func district() -> void:
	island=Grid.new()
	island.field=terrain
	fixtures={}
	spans={}
	sun=add("solar")
	stack=add("electrolyser")


func step_light(kw:float,dt:=.25) -> void:
	sun.sun_kw=kw/(1.-bus.loss)
	for u:Dictionary in bus.loads:
		if u.kind=="electrolyser":Line.want(u)
	island._supply(bus,dt,Vector3.UP,island.service)
	if dt>0.:
		for u:Dictionary in bus.loads:
			if u.kind=="electrolyser":Line.step(u,dt,bus)
	var outgoing:float=bus.served+bus.waste
	check(absf(bus.generation+bus.storage_flow-outgoing)<.00001,"Balance after the cable")
	check(absf(bus.request-bus.served-bus.absent)<.00001,"No artificial shortage")
	check(bus.electrolysis<.00001 or (bus.backup==0. and bus.bridge==0. and
		bus.storage_flow<=0. and bus.rover<=0. and bus.firm==0. and bus.shed.is_empty()),"Passive energy only")


func partial() -> void:
	district()
	check(bus.loss>.005,"Lossy cable")
	step_light(IDLE+RATED*.099)
	check(stack.powered and stack.duty=="surplus" and not stack.in_process,"Hold below minimum")
	check(stack.stock.water==4 and stack.phase==0. and stack.shaft==0.,"No speculative feed")
	var consumed:=0.
	for i in 96:
		step_light(IDLE+RATED*.5)
		check(is_equal_approx(stack.stack_rate,.5),"Half throttle")
		consumed+=-stack.flow*.25
	check(is_equal_approx(stack.phase,.25) and stack.batch=={"water":1},"Quarter cycle owns feed")
	var sample:=island.forecast(bus,0.,6,30.)
	check(is_equal_approx(sample[0].demand,IDLE),"Flexible share excluded from firm forecast")
	check(is_equal_approx(stack.phase,.25) and is_equal_approx(stack.stack_rate,.5),"Forecast copy")
	var preview:=Study.new()
	preview.capture(island,bus,0.,4)
	var test:Dictionary=preview.cases[1].net.loads.front()
	check(is_equal_approx(test.draw,8.) and test.stack_kw==0.,"Rated forecast counts stack once")
	step_light(0.,7.5)
	check(not stack.powered and is_equal_approx(stack.phase,.25),"No watts, no progress")
	step_light(IDLE+.1,70.)
	check(stack.powered and stack.duty=="surplus" and stack.batch=={"water":1},"Standby preserves material")
	for i in 288:
		step_light(IDLE+RATED*.5)
		consumed+=-stack.flow*.25
	check(stack.batches==1 and stack.stock=={"water":3,"hydrogen":1,"oxygen":1},"One completed reaction")
	check(consumed>=384. and consumed<389.,"Partial duty includes full control cost")
	var cell:=add("cell")
	for gas:String in Grid.Generators.GASES:Line.move(stack.stock,cell.stock,gas,1)
	check(Grid.Generators.reserve_kj(cell)<consumed*.52,"Conversion cannot create energy")
	stack.enabled=false
	var load:=add("mast")
	# A cold industrial load needs 51 seconds of reserve to reclose.
	load.draw=Grid.Generators.CELL_KW*.5*(1.-bus.loss)
	var production:=0.
	for i in 256:
		step_light(0.)
		production+=bus.backup*.25
	check(cell.batches==1 and cell.stock=={"water":1},"Return the split water")
	check(is_equal_approx(production,198.4*(1.-bus.loss)),"Fuel cell output pays distribution loss")
	print("Half duty ",consumed," kJ to split, ",production," kJ returned at load")


func priorities() -> void:
	district()
	var bank:=add("battery")
	step_light(4.)
	check(stack.stack_rate==0. and bank.energy>0.,"Bank first")
	bank.energy=Grid.charge_limit(bank)
	island.service.attach(stack.id,Grid.Inverter.SINK)
	island.service.charge=15.
	step_light(4.)
	check(bus.rover< -3.9 and stack.stack_rate==0.,"Vehicle first")
	step_light(11.)
	check(is_equal_approx(bus.rover,-7.2) and is_equal_approx(bus.electrolysis,3.8-IDLE),"Any remainder still available")
	island.service.attach(stack.id,Grid.Inverter.SOURCE)
	step_light(0.)
	check(bus.rover<.05 and stack.phase<.01 and stack.stack_rate==0.,"Inverter limited to controls")
	island.service.unplug()
	var second:=add("electrolyser")
	step_light(10.)
	check(stack.stack_rate==1. and second.stack_rate>0. and second.stack_rate<.3,"Earlier ID goes first")
	second.priority=0
	island.rebuild(fixtures,spans)
	bus=island.bus_for(second.id)
	step_light(10.)
	check(stack.stack_rate<.3 and second.stack_rate==1.,"Player priority wins")
	var tool:=add("press")
	tool.draw=100.
	step_light(11.)
	check(tool.id in bus.shed and bus.electrolysis==0. and bus.waste>0.,"Unserved loads inhibit diversion")
	tool.enabled=false
	second.enabled=false
	step_light(0.,1.)
	check(bank.flow>0. and bank.flow<.05 and stack.stack_rate==0.,"Bank covers only controls")
	var lander:=add("fission")
	step_light(0.,1.)
	check(lander.flow>0. and stack.stack_rate==0.,"No fission for reaction")
	bank.enabled=false
	lander.enabled=false
	var dish:=add("iris")
	dish.sun_kw=9.
	step_light(0.,1.)
	check(dish.capture_kw>7. and stack.stack_rate==0.,"Save heat first")
	dish.hot_kwh=Grid.Iris.CAPACITY
	step_light(0.,1.)
	check(stack.stack_rate>.9 and bus.bridge==0.,"Saturated store releases daylight")
	dish.sun_kw=0.
	step_light(0.,1.)
	check(bus.bridge>0. and stack.stack_rate==0.,"No discharging heat into reaction")
	dish.enabled=false
	var cell:=add("cell")
	cell.stock={"hydrogen":1,"oxygen":1}
	step_light(0.,1.)
	check(cell.flow>0. and cell.flow<.06 and stack.stack_rate==0.,"No gas loop")
	var saved:=stack.phase as float
	stack.surplus=false
	lander.enabled=true
	step_light(0.)
	check(is_equal_approx(stack.flow,-8.) and stack.phase>saved and bus.firm>=8.,"Operator can finish with firm supply")


func workshop() -> void:
	setup_shop()
	yard.sandbox=true
	yard.unlimited=true
	yard.phase=3
	add_tool("electrolyser")
	if failures:return
	var id:int=row.back()
	yard.tick(5.)
	check(not yard.surplus_only(depot) and yard.surplus_only(id),"P06 setting only")
	goal={"oxygen":1,"hydrogen":1}
	start_stock({"water":1})
	if failures:return
	yard.tick(135.)
	var job:Dictionary=yard.jobs[depot]
	check(job.stall=="power" and "surplus" in job.status,"Job explains exactly which P06 is waiting")
	var mission:=Orders.new()
	mission.setup(yard)
	var help:=mission._manufacture(base,depot)
	check("P06 %02d"%id in help.title and "Full rate" in help.note,"Explain the operator override")
	check(not job.completed and yard.units[id].stock=={"water":1},"Wait without burning feed")
	var snapshot:=yard.snapshot()
	check(Archive._yard(snapshot),"Valid profile with an open order")
	var invalid:=snapshot.duplicate(true)
	invalid.units[id].surplus="true"
	check(not Archive._yard(invalid),"Malformed control rejected")
	invalid=snapshot.duplicate(true)
	invalid.units[depot].surplus=false
	check(not Archive._yard(invalid),"Wrong station rejected")
	snapshot.units[id].stack_rate=123.
	snapshot.units[id].stack_kw=-2.
	yard.restore(snapshot)
	yard.tick(1.)
	check(yard.units[id].surplus and yard.units[id].stack_rate==0. and is_equal_approx(yard.units[id].stack_kw,RATED),"Recompute on restore")
	check(yard.surplus_only(id),"Switch in place")
	yard.tick(7.)
	check(yard.units[id].phase>0. and yard.units[id].phase<.5,"Ordinary powered cycle")
	var phase:float=yard.units[id].phase
	check(yard.surplus_only(id),"Intercept mid-cycle")
	yard.tick(20.)
	check(is_equal_approx(phase,yard.units[id].phase) and yard.units[id].in_process,"Pause loaded reaction")
	var legacy:=yard.snapshot()
	legacy.units[id].erase("surplus")
	check(Archive._yard(legacy),"Pre-control save compatible")
	yard.restore(legacy)
	yard.tick(170.)
	check(yard.jobs[depot].completed and Line.has_all(yard.units[depot].stock,goal),"Old profile resumes at full rate")
	check(yard.units[id].batches==1 and delivered==1,"One delivery")


func _run() -> void:
	if not terrain.read():
		quit(1)
		return
	root.add_child(rocks)
	rocks.prepare(terrain,0)
	partial()
	priorities()
	workshop()
	print("SURPLUS  Checks ",checks,"  Errors ",failures)
	quit(1 if failures else 0)
