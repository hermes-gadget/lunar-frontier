extends "res://tests/sim/provisions.gd"
## Exercise Long Shadow instructions with delivery hardware in different
## stores and auxiliary power either serving the crew, isolated, or empty.
var mission:=Orders.new()
const HOME:=Vector3(17.,1.,-8.)


func cue(expect:String,at:=HOME) -> void:
	if yard.jobs.is_empty():
		yard.tick(.25)
		stores.advance(.25)
	else:
		# Check the three notifications from one frozen line report.
		yard.changed.emit("transfer",depot)
	var brief:=mission.guidance(at)
	check(expect in brief.title,expect+" expected, saw "+str(brief.title))
	check(not brief.note.is_empty(),"Each cue explains the next action")


func _run() -> void:
	if not terrain.read():
		quit(1)
		return
	root.add_child(rocks)
	rocks.prepare(terrain,0)
	yard.setup(terrain,rocks)
	yard.phase=4
	yard.frames=150
	mission.setup(yard)
	stores.setup(yard)
	mission.provisions=stores
	var original:Dictionary=mission.STAGES[4].goods.duplicate()
	check(mission.next_order_loads("ilmenite")==5 and mission.next_order_loads("silica")==3,"Estimate both minerals for the tanker and launch site kits")
	check(mission.STAGES[4].goods==original and yard.phase==4 and yard.jobs.is_empty(),"Forecast leaves the live orders unchanged")
	yard.phase=3
	check(mission.next_order_loads("ilmenite")==3,"Forecast follows the current phase")
	yard.phase=5
	check(mission.next_order_loads("ilmenite")==0,"No further orders after departure")
	yard.phase=4
	yard.sandbox=true
	check(mission.next_order_loads("ice")==0,"No forced planning in sandbox")
	yard.sandbox=false
	home=install("hearth",17.,-8.)
	cabin=install("crew_wing",17.,2.)
	lab=install("workshop",17.,12.)
	depot=install("depot",26.,2.)
	mast=install("mast",7.,-13.)
	var panels:=[]
	for i in 3:
		var panel:=install("solar",99.,-76.-8.*i,Grid.face_sun(80.))
		if panel>0:panels.append(yard.wire(panel,home))
	check(yard.wire(depot,home)>0 and yard.wire(mast,home)>0,"Instrumented base")
	if failures:
		quit(1)
		return
	yard.tick(24.)
	stores.attach(cabin,lab,2,2)
	wait_for(10)
	check(mission.field_status()=="Silica and ilmenite    0/2","Initial visor counts deposits mined")
	cue("Survey Glass Flats")
	yard.truck=Catalog.CARDS.fission.parts.duplicate()
	cue("Site the F40")
	yard.truck.clear()
	yard.pack=Catalog.CARDS.receiver.parts.duplicate()
	cue("Meridian")
	yard.pack.clear()
	yard.printed.silica=3
	check(mission.field_status()=="Silica and ilmenite    1/2","Visor records one resource family")
	cue("Survey Far Spur")
	yard.printed.ilmenite=3
	cue("Prove auxiliary")
	var cell:=install("cell",3.,-22.)
	yard.tick(12.)
	if failures:
		quit(1)
		return
	cue("Connect the crew grid")
	var cable:=yard.wire(cell,home)
	check(cable>0,"Connection")
	cue("Charge the fuel cell")
	var u:Dictionary=yard.units[cell]
	u.stock={"water":24}
	cue("Drain the fuel cell")
	u.stock={"oxygen":9,"hydrogen":9}
	cue("Put auxiliary power")
	yard.toggle(panels[0])
	yard.toggle(panels[1])
	wait_for(2)
	cue("Auxiliary supply")
	mission.monitor(17.,HOME,false,true)
	check(mission.backup==17.,"Time counts once on the watch circuit")
	check(mission.field_status()=="Auxiliary power    17/60 s","Power has its own units")
	yard.toggle(cable)
	cue("Connect the crew grid")
	mission.monitor(17.,HOME,false,true)
	check(mission.backup==17.,"No credit for an isolated fuel cell")
	yard.toggle(cable)
	wait_for(12)
	stores.stock.water=0
	cue("Replenish the crew")
	stores.stock.water=4
	wait_for(1)
	mission.monitor(50.,HOME,false,true)
	check(mission.backup==60.,"Recover and cap progress")
	check(mission.field_status()=="Workshop cargo    0/16","A completed watch yields the display to the manifest")
	mission.delivered={"glass":3}
	check(mission.field_status()=="Workshop cargo    3/16","Count only goods already received")
	mission.delivered.clear()
	cue("Prepare Long Shadow")
	u.stock={}
	u.work_kj=0.
	yard.toggle(panels[0])
	yard.toggle(panels[1])
	wait_for(5)
	yard.jobs[depot]={"goal":{"titanium":3},"completed":false,"missing":[],"raw":{},"stall":"line",
		"status":"Free storage at depot 07","nodes":[depot]}
	cue("Make space")
	yard.jobs[depot].status="Conveyor 02 is paused"
	cue("Restart the conveyor")
	yard.jobs[depot].status="Check power at Vacuum furnace 09"
	cue("Restore workshop power")
	yard.jobs[depot].raw={"silica":3,"ilmenite":3}
	yard.jobs[depot].stall=""
	cue("Glass Flats")
	check("Far Spur" in mission.guidance(HOME,"Far Spur").title,"Repin immediately without waiting for the clock")
	cue("Far Spur",terrain.site("Far Spur"))
	yard.truck={"ilmenite":3}
	cue("Supply the workshop")
	check("ilmenite" in mission.guidance(HOME,"Glass Flats").note,"Return the loaded order first")
	mission.backup=0.
	cue("Supply the workshop",terrain.site("Far Spur"))
	yard.truck.clear()
	check("Far Spur" in mission.guidance(HOME,"Far Spur").title,"Follow a marked haul before fuel cell guidance")
	cue("Charge the fuel cell")
	yard.jobs.erase(depot)
	yard.truck=Orders.STAGES[3].goods.duplicate()
	cue("Deliver at")
	print("Long Shadow field guidance. Checks ",checks,"  Errors ",failures)
	quit(int(failures>0))
