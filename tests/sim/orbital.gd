extends "res://tests/sim/yard.gd"
## An unpowered site in shadow can cold-start its bearing servo from
## stored charge. The incoming power belongs to one regional utility.
const Meridian:=preload("res://scripts/sim/meridian.gd")


func geometry() -> void:
	for p:Vector3 in [Vector3.ZERO,terrain.site("Cold Cut"),terrain.site("Far Spur")]:
		var w:=Meridian.window(p,0.)
		check(not w.open and w.until>60.,"Acquisition starts above the horizon")
		check(w.duration>60. and w.duration<110.,"Contact lasts a fraction of the orbit")
		check(absf(Meridian.elevation(p,w.start)-Meridian.LOW)<.0005,"Rise at 15 degrees")
		check(absf(Meridian.elevation(p,w.end)-Meridian.LOW)<.0005,"Set at 15 degrees")
		check(Meridian.window(p,w.start+.1).open and Meridian.window(p,w.end-.1).open,"Pass time is local to the head")
		var later:=Meridian.window(p,w.end+.1)
		check(absf(later.start-w.start-Meridian.PERIOD)<.01 and not later.open,"Next window after set")
		check(Meridian.position(w.peak).distance_to(Meridian.position(w.peak+720.))<.01,"Orbital closure")
		for i in 720:
			var relay:=Meridian.position(i)
			check(absf((relay+Vector3.UP*Meridian.RADIUS).length()-Meridian.RADIUS-Meridian.ALTITUDE)<.9,"Constant orbital radius")
			check(Meridian.window(p,i).open==(Meridian.elevation(p,i)>Meridian.LOW),"Visibility and local rise agree")


func allocation() -> void:
	var spots:=[]
	for i in 6:spots.append({"id":i,"position":Vector3(i*125.,0.,488.),"enabled":true,"priority_beam":i==4})
	var test:=func(_start,_dir,serial):return "Crater rim" if serial==3 else ""
	var sample:=Meridian.distribute(spots,120.,test,0.,true)
	check(sample.size()==5 and spots[3].blind=="Crater rim" and spots[3].optical_kw==0.,"Blocked aperture receives nothing")
	check(spots[4].optical_kw>spots[0].optical_kw*1.99,"Double share available")
	for i in 340:
		var total:=0.
		Meridian.distribute(spots,77.+i*.25,test,0.,true)
		for site:Dictionary in spots:total+=site.optical_kw
		check(total<=Meridian.LINK_KW+.0001 and total>=0.,"All branches together under transmitter rating")


func islands() -> void:
	var post:=install("receiver",-578.,-702.)
	var bank:=install("battery",-585.,-702.)
	var second:=install("receiver",29.,-14.)
	if failures:return
	check(yard.wire(post,bank)>0,"Couple remote bank to receiver")
	var remote:Dictionary=yard.units[post]
	var near:Dictionary=yard.units[second]
	var store:Dictionary=yard.units[bank]
	yard.tick(16.)
	var bus:=yard.grid.bus_for(post)
	check(bus.id!=yard.grid.bus_for(second).id,"No physical tie between settlements")
	check(remote.flow==0. and bus.generation==0. and store.energy==0.,"Servo cannot be drained to supply the grid")
	var before:=Time.get_ticks_usec()
	var future:=yard.grid.forecast(bus,yard.time,12,60.)
	var predicted:=0.
	for s:Dictionary in future:predicted+=s.orbital*60./3600.
	print("Two receiver forecast ",Time.get_ticks_usec()-before," µs and ",predicted," kWh")
	check(predicted>.16 and predicted<.33,"Partial passes integrated into the forecast")
	var actual:=0.
	for i in 416:
		yard.tick(.25)
		actual+=bus.orbital*.25/3600.
		check(remote.flow+near.flow<=Meridian.LINK_KW+.0001,"All DC islands share one transmitter")
		check(absf(bus.orbital-bus.served+bus.storage_flow-bus.waste)<.001,"Received energy conserved")
	check(remote.flow>13.3 and remote.flow<=14.01 and store.energy>.03,"Illuminated during a pass")
	check(remote.duty=="receiving","Controller sees a real link")
	var snapshot:=yard.snapshot()
	check(yard.assign_beam(post),"Give shaded loads precedence")
	check(is_equal_approx(remote.flow,16.) and near.flow<10.,"Priority capped by the surface converter")
	check(yard.toggle(post) and remote.flow==0. and near.flow==16.,"Optical interlock drops link")
	check(yard.toggle(post) and remote.flow==0.,"No immediate acquisition after opening isolator")
	yard.tick(6.75)
	check(remote.flow==0. and remote.link==Meridian.SEEK,"Acquisition delay observed")
	var recovery:=yard.snapshot()
	yard.tick(1.)
	check(remote.flow>=15.99,"Lock restored")
	yard.restore(recovery)
	check(yard.units[post].acquire>0. and yard.units[post].flow==0.,"Save and reload cannot skip lock")
	yard.restore(snapshot)
	check(not yard.units[post].priority_beam,"Restore original sharing agreement")
	bus=yard.grid.bus_for(post)
	for i in 400:
		yard.tick(.25)
		actual+=bus.orbital*.25/3600.
	check(yard.units[post].link==Meridian.OFF and bus.generation==0.,"Link drops at pass end")
	check(absf(actual-predicted)<.017,"Forecast delivered energy within sample tolerance %.4f / %.4f"%[actual,predicted])
	check(absf(yard.units[bank].energy-future[-1].reserve)<.003,"Forecast respects the short, clipped intake")
	print("Observed energy ",actual," kWh, bank ",yard.units[bank].energy," kWh, predicted bank ",future[-1].reserve)


func reserve() -> void:
	var receiver:=yard.closest("receiver",terrain.site("Cold Cut"))
	var primary:=yard.closest("battery",terrain.site("Cold Cut"))
	var second:=install("thermal",-570.,-702.)
	var mast:=install("mast",-570.,-695.)
	if failures:return
	yard.wire(receiver,second)
	yard.wire(mast,second)
	yard.tick(8.)
	var bus:=yard.grid.bus_for(mast)
	check(Grid.queue_at(bus,primary)==1,"Charge oldest store by default")
	var old:float=yard.units[primary].energy
	check(yard.protect_bank(second),"Request reserve service")
	bus=yard.grid.bus_for(second)
	check(Grid.queue_at(bus,second)==1 and Grid.queue_at(bus,second,true)==2,"Fill first and spend last")
	yard.units[second].energy=.6
	yard.tick(10.)
	check(yard.units[primary].energy<old and yard.units[second].energy==.6,"Ordinary storage serves the relay")
	yard.toggle(primary)
	yard.tick(10.)
	check(yard.units[second].energy<.6 and yard.units[mast].powered,"Reserve picks up upon isolation")
	yard.toggle(primary)
	yard.tick(618.)
	var check_time:=yard.time+720.-fposmod(yard.time-120.,720.)
	yard.tick(check_time-yard.time)
	check(yard.units[second].flow<0. and yard.units[second].energy>.6,"Peak power reaching the thermal store")
	var checkpoint:=yard.snapshot()
	yard.protect_bank(second)
	yard.restore(checkpoint)
	check(Grid.queue_at(yard.grid.bus_for(second),second)==1,"Protected status persists")


func _run() -> void:
	if not terrain.read():
		quit(1)
		return
	root.add_child(rocks)
	rocks.prepare(terrain,0)
	yard.setup(terrain,rocks,true,true)
	geometry()
	allocation()
	islands()
	if not failures:reserve()
	print("Meridian local horizon, allocation, acquisition, storage and energy. Checks ",checks,"  Errors ",failures)
	quit(int(failures>0))
