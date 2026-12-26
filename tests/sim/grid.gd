extends SceneTree
const Grid := preload("res://scripts/sim/grid.gd")
const Territory := preload("res://scripts/world/region.gd")
const Catalog := preload("res://scripts/sim/catalog.gd")
var world := Territory.new()
var net := Grid.new()
var failed := 0
var checks := 0
var units := {}
var leads := {}


func expect(condition: bool, label: String) -> void:
	checks+=1
	if not condition:
		failed+=1
		if failed<=12: push_error(label)


func add(kind: String, p: Vector3, yaw := 0.) -> Dictionary:
	var id := units.size()+1
	var card: Dictionary = Catalog.CARDS[kind]
	var unit := {"kind":kind,"id":id,"position":p,"yaw":yaw,"priority":card.priority,
		"draw":card.kw,"powered":false,"enabled":true,"energy":0.,"fault":false}
	units[id]=unit
	if id>1: leads[id]={"a":id-1,"b":id,"closed":true}
	return unit


func _init() -> void:
	if not world.read():
		quit(1)
		return
	net.field=world
	var ridge := world.site("Sun Saddle")
	var face := net.face_sun(0.)
	var first := add("solar",ridge,face)
	var reserve := add("battery",ridge+Vector3(-4,0,6))
	var home := add("hearth",Vector3(17.,0.,2.))
	var relay := add("mast",Vector3(12.,0.,-8.))
	var miner := add("digger",world.site("Kiln Quarry"))
	var press := add("press",miner.position+Vector3.RIGHT*10.)
	net.rebuild(units,leads)
	net.dispatch(0.,1.)
	var all := net.bus_for(home.id)
	print("First sunrise ",first.sun_kw," / ",all.generation," net. Demand ",all.request)
	expect(all.members.size()==6,"Single island")
	expect(first.sun_kw>4.42 and first.sun_kw<=Grid.SOLAR_PEAK,"Near-normal sun")
	expect(all.loss>0. and all.generation<first.sun_kw,"Cable losses")
	expect(home.powered and relay.powered and miner.powered and not press.powered,"Priority shedding")
	expect(all.shed==[6],"Identify shed load")
	expect(all.charge>0. and all.storage_flow<0.,"Capture surplus")
	var before: float = reserve.energy
	leads[3].closed=false
	net.rebuild(units,leads)
	net.dispatch(1.,1.)
	expect(net.nets.size()==2 and not home.powered,"Disconnected habitation")
	expect(net.bus_for(1).charge>before and not press.powered,"Break does not teleport power")
	leads[3].closed=true
	net.rebuild(units,leads)
	reserve.energy=.31
	first.enabled=false
	net.dispatch(2.,1.)
	expect(home.powered and relay.powered and miner.powered,"Use batteries first for priority loads")
	expect(not press.powered and net.bus_for(1).absent>2.5,"Discharge rate capped")
	expect(absf(reserve.energy-(.31-2.4/3600.))<.00001,"kWh conservation")
	reserve.energy=.00001
	net.dispatch(3.,1.)
	expect(not home.powered,"Undervoltage")
	expect(reserve.energy>=0.,"No negative store")
	first.enabled=true
	var second := add("solar",ridge+Vector3(0,0,-8),face)
	net.rebuild(units,leads)
	net.dispatch(4.,1.)
	expect(press.powered and miner.powered and home.powered,"Rebuilt bus restores loads")
	var projections := net.forecast(net.bus_for(1),4.)
	expect(projections.size()==13 and projections[0].power>8.,"Full forward curve")
	expect(absf(projections[0].power-net.bus_for(2).generation)<.002,"Forecast matches present")
	var lowest := INF
	for point in projections: lowest=minf(point.power,lowest)
	expect(lowest<1.1,"Azimuth changes production")
	second.fault=true
	first.enabled=false
	reserve.energy=0.
	net.dispatch(5.,1.)
	expect(not press.powered and net.bus_for(1).generation==0.,"Fault isolates array")
	second.fault=false
	first.enabled=true
	second.yaw+=PI*.5
	var total_energy := 0.
	var used := 0.
	var waste := 0.
	var recovered := 0.
	var blink := 0
	for i in 4320:
		var time := float(i+6)
		var last: float = reserve.energy
		var was: bool = press.powered
		net.dispatch(time,1.)
		var bus := net.bus_for(1)
		total_energy+=bus.generation
		used+=bus.served
		waste+=bus.waste
		recovered+=bus.storage_flow
		if press.powered!=was: blink+=1
		expect(absf(bus.generation+bus.storage_flow-bus.served-bus.waste)<.00001,"Energy balance")
		expect(reserve.energy>=-1e-6 and reserve.energy<=net.charge_limit(reserve)+1e-6,"Storage bounds")
		expect(absf(reserve.energy-last)<.0012,"Storage limit")
	expect(absf(total_energy+recovered-used-waste)<.0001,"Multi-day conservation")
	print("Two full cycles. Produced %.3f kWh, used %.3f kWh, net stored input %.3f kWh, shed or restart events %d."
		% [total_energy/3600.,used/3600.,-recovered/3600.,blink])
	# Check an obstruction between a previously clear array and the Sun.
	var top := Grid.sun(0.)
	var under := ridge+Vector3(top.x,0.,top.z)*4.3
	var tower := add("thermal",under)
	net.rebuild(units,leads)
	var blocked := net.panel_at(first.position,first.yaw,0.,1)
	expect(blocked.kw==0. and str(tower.id) in blocked.reason,"Tower occlusion")
	var pit := world.site("Cold Cut")
	expect(net.panel_at(pit,face,0.).kw<.01,"Cold Cut shadow")
	print("DC island tests. Checks ",checks,"  Errors ",failed)
	quit(int(failed>0))
