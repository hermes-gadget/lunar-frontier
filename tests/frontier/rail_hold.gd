extends "res://tests/frontier/rail_blocks.gd"
## Sample the real interlock at a path signal without running the service.
const Board:=preload("res://scripts/frontier/ui/rail_board.gd")

func _run()->void:
	_new()
	w.transit=d
	_station(1,0,0)
	_station(2,300,0)
	station(3,"signal",Vector3(100,0,0))
	station(4,"signal",Vector3(200,0,0))
	var lead:=_call(1,2,[3,4])
	expect(d.add_vehicle(lead.line)=="","Build a second train")
	var cab:Dictionary=d.fleet.values()[-1]
	w.train=cab.id
	for back in [false,true]:
		# Protect two blocks together. Only the farther block is occupied.
		d.stops[3].path=back
		d.stops[4].path=not back
		cab.mode="return" if back else "out"
		lead.mode=cab.mode
		lead.s=50. if back else 250.
		cab.s=210. if back else 90.
		cab.speed=3.
		cab.erase("permit")
		d.rail.compile_routes()
		d.rail.authority(d.lines[cab.line],cab,back)
		var before:=d.snapshot()
		var sign:=Board.reading(w)
		expect(sign.location==("In block 03" if back else "In block 01"),"Show the train's physical block")
		expect(sign.status=="Block %02d held by #%d"%[1 if back else 3,lead.id],"Name the actual denied block and its owner")
		expect(d.snapshot()==before,"Reading a hold leaves dispatch unchanged")
		d.rail.reset(cab)
		expect(Board.reading(w).location=="","Clear the hold badge on release")
	d.rail.hold(cab,lead.id,"Junction with line 18")
	expect(Board.reading(w).status=="Junction with line 18 held by #%d"%lead.id,"Keep junction names distinct from blocks")
	cab.erase("hold")
	expect(Board.reading(w).status==cab.status,"Keep the reported reason when no separate claim was recorded")
	cab.mode="away"
	d.rail.hold(cab,lead.id,"Oncoming")
	var platform:=Board.reading(w)
	expect(platform.location=="" and platform.status==cab.status,"A platform wait is not an occupied running block")
	w.free()
	print("Switchback holds    ",checks," checks    ",faults," failures")
	quit(int(faults>0))
