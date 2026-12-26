extends "res://tests/sim/yard.gd"
const Logbook:=preload("res://scripts/sim/polar_archive.gd")
const Saves:=preload("res://scripts/storage/archive.gd")


func _run() -> void:
	check(terrain.read(),"Read the region")
	root.add_child(rocks)
	rocks.prepare(terrain,0)
	yard.setup(terrain,rocks)
	yard.phase=2
	yard.frames=14
	check(not yard.preview("helios",Vector3(29,0,-4),0.).ok,"Need a returned recorder")
	var older:=yard.snapshot()
	older.erase("archives")
	check(Saves._yard(older),"Default-compatible register")
	var book:=yard.archives
	check(not book.record("hopper",Logbook.RECOVERED),"Cannot return an unread archive")
	for key:String in Logbook.SITES:
		var site:=Logbook.site(key)
		for stop:Vector2 in [site.point,site.stand]:
			var p:=yard.preview("battery",terrain.ground(stop),site.yaw)
			check(not p.ok,"Preserve room at "+key)
		check(book.record(key,Logbook.CONTACT),"Detect "+key)
		check(book.record(key,Logbook.SCANNED),"Identify "+key)
		check(not book.record(key,Logbook.CONTACT),"Do not lose survey progress")
	check(book.record("hopper",Logbook.RECOVERED),"Recover a spare")
	check(not book.record("hopper",Logbook.RECOVERED),"Each site once")
	check(yard.field_spares()==1 and book.count()==1,"One available")
	var id:=install("helios",29,-4)
	var relay:=install("mast",29,-11)
	var depot:=install("depot",29,-18)
	if failures:quit(1);return
	check(yard.wire(id,relay)>0 and yard.wire(relay,depot)>0,"Attach both loads")
	for i in 45:yard.tick(.25)
	var bus:=yard.grid.bus_for(id)
	check(bus.solar==0. and bus.charge==0. and bus.firm==0.,"No other source")
	check(is_equal_approx(bus.request,.32) and bus.absent==0.,"Night stop covered")
	check(yard.units[relay].powered and yard.units[depot].powered,"Loads running")
	check(bus.isotope<.35 and bus.isotope>.34 and bus.waste>.02,"Losses charged before serving")
	check(yard.field_spares()==0 and yard.construct("helios",Vector3(10,0,-20),0.)<0,"Assignment cannot be duplicated")
	var forecast:=yard.grid.forecast(bus,yard.time,24,90.)
	for point:Dictionary in forecast:
		check(is_equal_approx(point.power,bus.isotope) and not point.shed,"Constant through one Sun cycle")
	var battery:=install("battery",37,-4)
	check(yard.wire(id,battery)>0,"Store any remaining energy")
	var before:float=yard.grid.bus_for(id).isotope
	for i in 400:yard.tick(.25)
	var stored:float=yard.units[battery].energy
	check(absf(stored-(before-.32)*Grid.CELLS.battery.efficiency*96./3600.)<.00005,"Trickle charge")
	var state:=yard.snapshot()
	check(Saves._yard(state),"Archive and assignment state serialises")
	for bad in [{"hopper":4},{"array":0},{"hopper":true},{"unknown":3},[1]]:
		state.archives=bad
		check(not Saves._yard(state),"Reject invalid archive records")
	state=yard.snapshot()
	check(yard.toggle(id),"Isolate the R04")
	for i in 90:yard.tick(.25)
	check(yard.grid.bus_for(id).isotope==0. and not yard.units[relay].powered,"Reserve eventually depleted")
	check(yard.dismantle(id)>=0 and yard.field_spares()==1,"Dismantling restores the unit")
	yard.restore(state)
	check(yard.archives.count()==1 and yard.field_spares()==0,"Restore the occupied assignment")
	check(yard.archives.record("array",Logbook.RECOVERED) and yard.field_spares()==1,"Recover another")
	yard.restore(state)
	check(yard.archives.count()==1,"Snapshot is independent")
	yard.restore(older)
	check(yard.archives.count()==0 and yard.archives.logbook.is_empty(),"Old yard has no false assignments")
	yard.sandbox=true
	check(yard.construct("helios",Vector3(10,0,-20),0.)>0,"Paid sandbox can build without a log")
	print("Remote power and recovery. Checks ",checks,"  Errors ",failures)
	quit(int(failures>0))
