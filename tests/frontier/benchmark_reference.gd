extends "res://tests/frontier/first_light.gd"
## The last benchmark scene uses the actual campaign launch controls. An
## older flight-ready save may lose clearance when crew requirements change.
const Scenario:=preload("res://scripts/profiling/expansion.gd")

func exercise()->void:
	await cold()
	var stage:=Scenario.new()
	var data:Dictionary=stage.state("ignition",true)
	if not verify(not data.is_empty() and not data.sandbox and not data.unlimited,"Funded reference colony · "+stage.error):
		finish()
		return
	# Match the native benchmark. No settling ticks to repair a stale
	# clearance, no mocked roster and no starting a replay instead.
	await shell._start("restore",data)
	var w:Node=shell.world
	if not verify(is_instance_valid(w) and w.live,"Reference loaded"):
		finish()
		return
	verify(w.port.flights==2 and w.port.loaded(157),"Two past receipts and one paid tanker")
	verify(w.career.crew==3 and w.career.staff_ok and w.career.stable>=300.,"Full watch remains qualified at load")
	verify(w.districts.watch_ready() and w.survival.usable(2),"Working cabin and crew service · "+w.districts.watch_issue())
	var ship=w.orbit.voyage
	verify(ship.sections==5 and ship.fills()==0 and not ship.departed,"The old receipts did not fuel Halcyon")
	verify(w.orbit.station.life.stable() and ship.fuel_hold()=="","Cairn can receive the first modern tanker")
	if verify(stage.prepare(w),"Launch from the native benchmark fixture · "+stage.error):
		await wait(90)
		var report:Dictionary=stage.result()
		verify(stage.error.is_empty() and report.launch_active and report.flight_seconds>0.,"Live benchmark flight advances · "+stage.error)
		verify(w.port.flights==2 and ship.fills()==0 and not ship.departed,"The benchmark sample awards no campaign completion")
		print("Reference transfer   ",report)
	stage.release()
	finish()
