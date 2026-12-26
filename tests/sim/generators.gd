extends "res://tests/sim/yard.gd"
## The auxiliary supplies must conserve material even across arbitrary save
## boundaries, power switches, expired gas and a full output bin.
const Aux := preload("res://scripts/sim/generators.gd")
const Line := preload("res://scripts/sim/production.gd")


func _run() -> void:
	if not terrain.read():
		quit(1)
		return
	root.add_child(rocks)
	rocks.prepare(terrain,0)
	yard.setup(terrain,rocks)
	yard.frames=120
	yard.phase=3
	var home := install("hearth",17,1)
	var generator := install("cell",15,-15)
	var cell: Dictionary=yard.units[generator]
	var home_loc: Vector3=yard.units[home].position
	var lead := yard.wire(home,generator)
	yard.tick(9.)
	check(cell.duty=="fuel","No gas in remote island")
	check(not yard.units[home].powered,"Empty fuel cell does not generate")
	yard.pack={"hydrogen":3,"oxygen":3}
	check(yard.put(generator,"hydrogen",home_loc,Vector3.ZERO)<0,"No remote transfer")
	var near: Vector3=cell.position+Vector3.RIGHT*3.
	check(yard.put(generator,"hydrogen",near,Vector3.ZERO)==3,"Fuel inlet")
	yard.tick(8.)
	check(cell.stock=={"hydrogen":3},"Single gas cannot be spent")
	check(yard.put(generator,"oxygen",near,Vector3.ZERO)==3,"Oxidiser inlet")
	yard.tick(12.)
	var net:=yard.grid.bus_for(home)
	check(yard.units[home].powered and net.generation>.83,"Cell restores service")
	var converted := Aux.CELL_KJ*3-Aux.reserve_kj(cell)
	check(absf(converted-cell.flow*12.)<.00001,"Fractional fuel ownership")
	var state := yard.snapshot()
	var remaining: float=cell.work_kj
	yard.toggle(lead)
	yard.tick(35.)
	check(cell.work_kj==remaining,"Isolated cell holds reactants")
	yard.restore(bytes_to_var(var_to_bytes(state)))
	cell=yard.units[generator]
	check(cell.work_kj==remaining and cell.stock.hydrogen==2,"Save partial reaction")
	for i in 3160:
		yard.tick(.25)
		net=yard.grid.bus_for(home)
		converted+=cell.flow*.25
		check(absf(net.generation+net.storage_flow-net.served-net.waste)<.000001,"Grid energy accounting")
		check(absf(converted+Aux.reserve_kj(cell)-3.*Aux.CELL_KJ)<.00001,"Fuel balance")
	check(cell.batches==3 and cell.stock=={"water":3},"Recover each water lot")
	check(not yard.units[home].powered,"Supply ends at gas exhaustion")
	cell.stock={"water":24,"oxygen":3,"hydrogen":3}
	yard.tick(20.)
	check(cell.stock.oxygen==3 and cell.flow==0. and cell.duty=="water_full","Full collection tray")
	check(yard.take(generator,"water",near,Vector3.ZERO,false,1)==1,"Make room")
	yard.tick(5.)
	check(cell.running and cell.stock.oxygen==2,"Restart after draining water")
	var n_pre:=stock("water")
	yard.dismantle(generator)
	check(stock("water")==n_pre+1 and stock("hydrogen")==2,"Partial reaction returns water without duplicating hydrogen")
	for key in ["electrolyser","split_clean"]:
		for scale in [1.,1.4,1.8]:
			var work: float=Line.RECIPES[key].time*Catalog.CARDS.electrolyser.kw*(1.+(scale-1.)*.58)/scale
			check(work>Aux.CELL_KJ,"No storage over-unity at maximum tool speed")
	print("Cell %.2f kJ per pair | %.2f kJ recovered after link & restore" % [Aux.CELL_KJ,converted])
	_lander()
	print("Auxiliary supply. Checks ",checks,"  Errors ",failures)
	quit(int(failures>0))


func _lander() -> void:
	yard.phase=4
	var at:=terrain.site("Departure Terrace")
	var kit: Dictionary=Catalog.CARDS.fission.parts.duplicate()
	check(yard.construct("fission",at,0.)<0,"Requires parts at site")
	yard.pack=kit.duplicate()
	check(yard.construct("fission",terrain.site("Sun Saddle"),0.)<0,"No lander near habitation")
	check(yard.pack==kit,"Invalid placement spends nothing")
	var id:=install("fission",at.x,at.z)
	if id<0: return
	var u: Dictionary=yard.units[id]
	check(yard.pack.is_empty() and u.parts==kit,"Consume local hardware")
	check(yard.construct("hearth",at+Vector3.RIGHT*17.,0.)<0,"Keep-clear works in both orders")
	check(yard.construct("fission",terrain.site("Far Spur"),0.)<0,"Single orbital supply")
	var sub:=install("pylon",at.x-10,at.z)
	var far:=install("pylon",15,-15)
	check(yard.wire(id,far)<0,"Ordinary leads have finite reach")
	check(yard.wire(sub,far)<0,"Trunk has finite reach")
	var intermediate:=0
	for delta in range(-16,17,2):
		var p:=at*.5+Vector3(delta,0.,delta*.27)
		if yard.preview("pylon",p,0.).ok:
			intermediate=yard.construct("pylon",p,0.)
			break
	check(intermediate>0,"Support a two-span line")
	if intermediate<1: return
	yard.wire(id,sub)
	var breaker:=yard.wire(sub,intermediate)
	yard.wire(intermediate,far)
	yard.wire(far,1)
	check(yard.grid.bus_for(id).id!=yard.grid.bus_for(1).id,"No transmission through unbuilt towers")
	yard.tick(15.)
	var net:=yard.grid.bus_for(id)
	check(net.generation>1. and yard.units[1].powered,"Remote baseload over pylons")
	check(net.trunk>1500. and net.loss<.06,"High voltage efficiency")
	yard.toggle(breaker)
	yard.tick(1.)
	check(not yard.units[1].powered and u.flow<.1,"Demand following without ghost load")
	yard.toggle(breaker)
	yard.toggle(intermediate)
	yard.tick(1.)
	check(not yard.units[1].powered and yard.leads[breaker].closed,"Isolator preserves mechanical breaker state")
	yard.toggle(intermediate)
	yard.tick(1.)
	check(yard.units[1].powered and yard.grid.bus_for(id).trunk>1500.,"Energise after cycling pylon")
	# Configure a laboratory load to exercise the protective governor.
	# This checks the same island dispatch that the yard uses at 4 Hz.
	var load: Dictionary=yard.units[1]
	load.draw=34.
	u.heat=0.
	for i in 1500:
		yard.grid.dispatch(i*.25,.25)
		net=yard.grid.bus_for(id)
		check(u.heat>=0. and u.heat<=1. and u.flow<=40.,"Heat and power bounded")
		check(absf(net.firm-net.served)<.00001,"Supply follows actual load")
	check(u.heat>.68 and u.limit<40.,"Sustained load forces heat limits")
	var first_heat: float=u.heat
	check(yard.improve(id)<0,"Require cooling hardware")
	yard.pack={"cryoloop":1,"radiator":1}
	check(yard.improve(id)==2 and yard.pack.is_empty(),"Install cooling circuit")
	load.draw=26.
	for i in 1800: yard.grid.dispatch(i*.25,.25)
	check(u.heat<first_heat and load.powered,"Cooling recovery")
	print("F40 %.2f km trunk | heat %.2f, improved %.2f | %.2f kW" %
		[net.trunk*.001,first_heat,u.heat,u.flow])
	var output:=yard.grid.forecast(yard.grid.bus_for(id),450.)
	check(output[1].power>=26. and output[1].sun==0.,"Forecast recognises firm generation")
