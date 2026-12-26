extends SceneTree
## End-to-end accounting in the 36-minute study. No save is required.
const Grid:=preload("res://scripts/sim/grid.gd")
const Catalog:=preload("res://scripts/sim/catalog.gd")
const Study:=preload("res://scripts/sim/shift_study.gd")
const Review:=preload("res://scripts/session/shift_review.gd")
var checks:=0
var failures:=0
var live:=Grid.new()
var units:={}
var cables:={}
var land:=Grid.Region.new()


func _initialize() -> void:
	call_deferred("_run")


func check(test:bool,note:String) -> void:
	checks+=1
	if not test:
		failures+=1
		if failures<6:push_error(note)


func reset() -> void:
	live=Grid.new()
	live.field=land
	units={}
	cables={}


func unit(kind:String,overrides:Dictionary={}) -> Dictionary:
	var id:=units.size()+1
	var card:Dictionary=Catalog.CARDS[kind]
	var u:={"id":id,"kind":kind,"position":Vector3(-6.,0.,-12.-id*10.),"yaw":0.,
		"draw":card.kw,"priority":card.priority,"powered":true,"enabled":true,"energy":0.,
		"stock":{},"fault":false,"deploy":0.,"shaft":0.,"batches":0,"flow":0.}
	u.merge(overrides,true)
	units[id]=u
	if id>1:cables[id]={"a":id-1,"b":id,"closed":true}
	return u


func predict(phase:=5) -> Study:
	live.rebuild(units,cables)
	live.dispatch(0.,0.)
	var bus:=live.bus_for(1)
	var frozen:=bus.duplicate(true)
	var hardware:=units.duplicate(true)
	var charge:=live.service.charge
	var result:=Study.new()
	result.capture(live,bus,0.,phase)
	result.advance(0)
	check(result.done and result.elapsed==Grid.CYCLE,"Project exactly one cycle")
	check(bus==frozen and units==hardware,"No live inventories or switches changed")
	check(live.service.charge==charge,"Kestrel stays untouched")
	for row in result.cases:
		check(row.trace.size()==72 and row.energy>=0. and row.minimum>=-.00001 and row.end<=row.capacity+.0001,"Storage stays within capacity")
		check(absf(row.served_kwh+row.loss_kwh-row.demand_kwh)<.0001,"Requested equals served plus unmet energy")
		check(row.total>=0. and row.total<=Grid.CYCLE and row.longest<=row.total,"Outage duration bounds")
	return result


func isolated() -> void:
	reset()
	unit("hearth",{"draw":1.})
	unit("battery",{"energy":.94})
	var a:=predict(1)
	check(a.reference.total==0. and absf(a.reference.end-.34)<.0001,"A continuous kilowatt needs 0.6 kWh")
	check(a.cases.size()==5,"Only first-order additions")
	check(a.cases.back().cut>=948. and a.cases.back().cut<960.,"An extra 2.55 kW press drains the bank in 15.9 min")
	check(a.cases.back().cause=="Low charge","Identify bank depletion")
	check(a.cases.back().end>=0. and a.cases.back().total>0.,"Cut flexible jobs first")
	reset()
	unit("cold")
	unit("battery",{"energy":.94})
	var b:=predict()
	check(b.reference.cut==0. and b.reference.end==.94,"Outage despite full bank")
	check(b.reference.cause=="Output limit","Identify a rate limit")
	check(b.reference.first.begins_with("Cryogenic"),"First affected installation")
	check(b.cases[2].total==0.,"Removing flexible load resolves outage")
	reset()
	unit("hearth",{"draw":.5})
	unit("battery",{"energy":.94,"protected":true})
	unit("battery",{"energy":.94})
	var c:=predict()
	check(c.reference.net.banks[0].energy==.94,"Respect reserve order")


func supplies() -> void:
	reset()
	unit("hearth",{"draw":.34})
	unit("helios")
	var trickle:=predict()
	check(trickle.reference.total==0. and trickle.reference.end==0.,"Isotope covers a short light circuit")
	reset()
	unit("hearth",{"draw":1.})
	unit("cell",{"stock":{"oxygen":3,"hydrogen":3}})
	var fuel:=predict()
	check(fuel.reference.cut>560. and fuel.reference.cut<600.,"Finite fuel exhausts")
	check(fuel.reference.net.cells[0].batches>0 and units[2].stock.oxygen==3,"Only the copy releases water")
	reset()
	unit("hearth",{"draw":1.})
	live.service.attach(1,Grid.Inverter.SOURCE)
	live.service.charge=6.25
	var rover:=predict()
	check(rover.reference.cause=="Rover reserve","Identify the inverter reserve")
	check(rover.reference.cut>790. and rover.reference.cut<805.,"Trip at the rover reserve")
	check(rover.reference.service.charge>=6. and rover.reference.service.charge<6.002,"Protect the driving allowance")
	reset()
	unit("launch")
	unit("fission",{"heat":.0})
	var pad:=predict()
	check(pad.cases.back().key=="launch" and is_equal_approx(pad.cases.back().peak,19.6),"L01 pump load")
	check(pad.cases.back().net.landers[0].heat>0. and units[2].heat==0.,"Only simulated radiators heat up")


func threaded() -> void:
	var runner:=Review.new()
	var frozen:=live.nets.duplicate(true)
	for i in 5:
		runner.begin(live,live.bus_for(1),0.,5)
		runner.cancel()
		check(not runner.result and not runner._worker,"Retire a closed review")
	runner.begin(live,live.bus_for(1),0.,5)
	var deadline:=Time.get_ticks_msec()+30000
	while not runner.result and Time.get_ticks_msec()<deadline:
		await process_frame
		runner.poll()
	check(runner.result and runner.result.done and runner.ratio==1.,"Publish a complete forecast")
	check(frozen==live.nets,"Thread preserves the real network")
	runner.cancel()


func _run() -> void:
	isolated()
	supplies()
	await threaded()
	print("Power study. Checks ",checks,"  Errors ",failures)
	quit(int(failures>0))
