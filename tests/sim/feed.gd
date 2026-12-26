extends "res://tests/sim/yard.gd"
## A merger has one physical pallet deck. A workshop short of cloth
## should never be locked out by a passing train of unrequested ore.
const Work:=preload("res://scripts/sim/work_orders.gd")


func exercise() -> void:
	var p:=terrain.site("Departure Terrace")
	var a:=install("depot",p.x-9.,p.z)
	var b:=install("depot",p.x,p.z+9.,PI*.5)
	var j:=install("junction",p.x,p.z)
	var hub:=install("depot",p.x+9.,p.z)
	var press:=install("press",p.x+18.,p.z)
	var bank:=install("battery",p.x+4.,p.z-9.)
	if failures:return
	yard.units[bank].energy=.91
	for id:int in [a,b,j,hub,press]:yard.wire(bank,id)
	var ore:=yard.rail(a,j)
	var ice:=yard.rail(b,j)
	var exit:=yard.rail(j,hub)
	var machine:=yard.rail(hub,press)
	check(mini(mini(ore,ice),mini(exit,machine))>0,"Complete two inputs and one tool "+yard.last_error)
	if failures:return
	yard.tick(6.)
	yard.units[a].stock={"ore":22,"mesh":12}
	yard.units[b].stock={"cloth":9,"mesh":12}
	check(Work.start(yard,hub,{"blanket":2},"Fabrication"),"Reserve turnout for two blankets")
	var loaded:=false
	var finished:=false
	for i in 900:
		yard.tick(.25)
		var q:Dictionary=yard.units[j]
		if not loaded and not q.deck.is_empty():
			loaded=true
			var state:=yard.snapshot()
			yard.restore(state)
			check(yard.units[j].deck==q.deck,"Restore the active reservation")
		check(yard.units[a].stock.get("ore",0)==22,"Reject the wrong cargo before the merging deck")
		if yard.jobs[hub].completed:
			finished=true
			break
	check(finished and loaded,"Both materials reached the press")
	check(yard.units[hub].stock.get("blanket",0)==2,"Finished products are physical")
	check(yard.lines[exit].delivered==8,"Only the requested four cloth and four mesh shipped")
	check(yard.units[a].stock.mesh+yard.units[b].stock.mesh==20,"Shared allowances avoid double sending")
	check(yard.units[j].deck.is_empty(),"No stranded pallet")
	if failures:return
	check(Work.start(yard,hub,{"frame":1},"Miner test"),"Next order after rebooking")
	yard.lines[exit].filter="mesh"
	yard.tick(19.)
	check(yard.units[a].stock.ore==22,"Downstream filter limits both approaches")
	yard.lines[exit].filter=""
	for _i in 42:
		yard.tick(.25)
		if not yard.units[j].deck.is_empty():break
	check(not yard.units[j].deck.is_empty(),"Waiting input admitted")
	yard.units[hub].stock.ore=2
	yard.tick(50.)
	check(yard.units[j].deck.is_empty() and yard.jobs[hub].completed,"Last-minute hand delivery never locks the junction")
	check(stock("ore")==22,"All unspent raw feed accounted for")


func _run() -> void:
	if not terrain.read():
		quit(1)
		return
	root.add_child(rocks)
	rocks.prepare(terrain,0)
	yard.setup(terrain,rocks,true,true)
	exercise()
	print("Intake reservations. Checks ",checks,"  Errors ",failures)
	quit(int(failures>0))
