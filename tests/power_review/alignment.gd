extends "res://tests/sim/work_orders.gd"
## Work a live row through a brownout. No save fixture or graphical
## renderer is required. Only the explicit panel action changes its yaw.
var mission:=Orders.new()
var panels:Array[int]=[]
var spare:=0
var furnace:=0
var azimuth:=0.


func prepare() -> void:
	setup_shop()
	if failures:return
	mission.setup(yard)
	furnace=row[3]
	yard.frames=40
	azimuth=Grid.face_sun(yard.time)
	for dx in [-16.,-6.,4.,14.]:
		var id:=install("solar",base.x+dx,base.z+12.,azimuth+PI*.5)
		if failures:return
		if panels.size()<3:
			panels.append(id)
			check(yard.wire(id,depot)>0,"Connect workshop array")
		else:spare=id
	yard.tick(5.)
	yard.units[depot].stock={"ore":6}
	check(Work.start(yard,depot,{"iron":2},"Iron for structures"),"Book workshop")
	for i in 240:
		yard.tick(.25)
		if yard.units[furnace].in_process:break
	check(yard.units[furnace].in_process,"Furnace load is real")
	for id in feeds:yard.toggle(id)
	yard.tick(.5)
	check(not yard.units[furnace].powered and yard.jobs[depot].stall=="line","Shed the active furnace")
	before=yard.snapshot()


func estimate() -> void:
	var bus:=yard.grid.bus_for(furnace)
	var state:=yard.snapshot()
	var suggestion:=yard.alignment(bus)
	var advice:=mission._manufacture(base,depot)
	print("Service estimate ",suggestion,"   ",advice)
	check(suggestion.gain>=Grid.ALIGN_THRESHOLD and suggestion.count==3,"Estimate all eligible sources")
	check(not suggestion.panels.has(spare),"Exclude a live array on a different grid")
	check("Realign S01" in advice.title and "Face the Sun" in advice.note,"Give the panel action")
	check("%.1f kW"%suggestion.gain in advice.note,"Report estimated gain")
	check(advice.get("at",Vector3.INF).is_equal_approx(yard.units[suggestion.id].position+Vector3.UP*1.64),"Point to the actual panel")
	check(state==yard.snapshot(),"Inspection never moves equipment or spends energy")
	var initial:float=bus.solar
	var gained:float=suggestion.gain
	for i in panels.size():
		var next:=yard.alignment(yard.grid.bus_for(depot))
		check(next.id in panels and next.count==panels.size()-i,"Next useful turn follows the preview")
		if not next.id:return
		check(yard.align_panel(next.id),"Turn only the selected panel")
		check(yard.units[next.id].deploy>0.,"Physical redeployment")
		yard.tick(1.75)
	var actual:float=yard.grid.bus_for(depot).solar-initial
	print("Estimated net gain %.2f kW, measured %.2f kW"%[gained,actual])
	check(absf(gained-actual)<.25,"Account for actual line loss and moving Sun")
	yard.tick(95.)
	check(yard.jobs[depot].completed,"Factory resumes and returns the interrupted batch")
	check(mission._solar_recovery(furnace).is_empty(),"No unsolicited hint on a recovered grid")


func limits() -> void:
	yard.restore(before)
	var first:=panels[0]
	var pos:Vector3=yard.units[first].position
	var old:float=yard.units[first].yaw
	for id in panels.slice(1):yard.toggle(id)
	var bus:=yard.grid.bus_for(depot)
	check(yard.alignment(bus).count==1,"Ignore isolated collectors")
	var avoid:={"id":-45,"position":pos,"yaw":0.,"size":Vector2.ONE,"reason":"Occupied"}
	check(not yard.align_panel(first,[avoid]),"Still check moving obstacles on activation")
	check(yard.units[first].yaw==old,"Rejected turns keep their previous bearing")
	yard._obstacles.append(avoid)
	yard.grid.refresh_panels(yard.time,true)
	check(yard.alignment(bus).gain==0. and mission._solar_recovery(furnace).is_empty(),"Skip blocked footprints")
	yard.units[first].yaw=Grid.face_sun(yard.time)+.4
	yard.rebuild()
	bus=yard.grid.bus_for(depot)
	var small:=yard.alignment(bus)
	check(small.gain>0. and small.gain<Grid.ALIGN_THRESHOLD,"Small gains available at console")
	check(not yard.units[furnace].powered and mission._solar_recovery(furnace).is_empty(),"Do not distract for less than one kilowatt")
	yard.restore(before)
	yard.toggle(furnace)
	yard.tick(.5)
	check(mission._manufacture(base,depot).title.begins_with("Enable"),"A disabled tool needs its own switch")
	yard.restore(before)
	for t in range(0,2160,45):
		yard.time=t
		yard.grid.refresh_panels(yard.time,true)
		yard._balance(0.)
		if yard.grid.bus_for(depot).solar>.01:continue
		if yard.alignment(yard.grid.bus_for(depot)).gain>.01:continue
		check(mission._solar_recovery(furnace).is_empty(),"No useful turn in terrain shadow")
		check("shadow" in mission._manufacture(base,depot).note,"Explain shadow recovery")
		return
	check(false,"Exercise a dark interval")


func _run() -> void:
	if not terrain.read():
		quit(1)
		return
	root.add_child(rocks)
	rocks.prepare(terrain,0)
	prepare()
	if not failures:estimate()
	if not failures:limits()
	print("Panel guidance. Checks ",checks," Errors ",failures)
	quit(int(failures>0))
