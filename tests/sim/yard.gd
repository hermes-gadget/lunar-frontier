extends SceneTree
const Region := preload("res://scripts/world/region.gd")
const Geology := preload("res://scripts/world/geology.gd")
const Yard := preload("res://scripts/sim/yard.gd")
const Grid := preload("res://scripts/sim/grid.gd")
const Catalog := preload("res://scripts/sim/catalog.gd")
var terrain := Region.new()
var rocks := Geology.new()
var yard := Yard.new()
var failures := 0
var checks := 0


func _init() -> void:
	call_deferred("_run")


func check(result: bool, note: String) -> void:
	checks+=1
	if result: return
	failures+=1
	if failures<14: push_error(note)


func install(kind: String, x: float, z: float, yaw := 0.) -> int:
	var id := yard.construct(kind,Vector3(x,0,z),yaw)
	check(id>0,"%s %.1f %.1f  %s" % [kind,x,z,yard.last_error])
	if id<0: print("Could not install ",kind," ",yard.last_error)
	return id


func stock(item: String) -> int:
	var n := 0
	for u: Dictionary in yard.units.values():
		n+=u.stock.get(item,0)+u.batch.get(item,0)
	for track: Dictionary in yard.lines.values():
		for car: Dictionary in track.cars:
			if car.item==item: n+=1
	for c: Dictionary in yard.caches.values(): n+=c.stock.get(item,0)
	return n+int(yard.pack.get(item,0))+int(yard.truck.get(item,0))


func invariant() -> void:
	check(stock("ore")+yard.printed.get("frame",0)*2==yard.printed.get("ore",0),"Every quarried pallet accounted for")
	var total := yard.frames+stock("frame")
	for machine: Dictionary in yard.units.values(): total+=machine.cost
	for rail: Dictionary in yard.lines.values(): total+=rail.cost
	check(total==yard.printed.get("frame",0)+18,"Every build frame accounted for")


func _run() -> void:
	if not terrain.read():
		quit(1)
		return
	root.add_child(rocks)
	rocks.prepare(terrain,0)
	yard.setup(terrain,rocks)
	yard.frames=18
	check(yard.construct("digger",Vector3(23,0,-9),0.)<0,"Miner must meet seam")
	check(yard.construct("solar",Vector3.ZERO,0.)<0,"Gear clearance")
	check(yard.construct("mast",Vector3(0,0,-11),0.)<0,"Preserve ramp")
	check(yard.construct("press",Vector3(-13.7,0,-27.5),.8)<0,"Geology is solid")
	check(yard.construct("purifier",Vector3(-20,0,-6),0.)<0,"Locked station")
	check(yard.frames==18,"Invalid placements consume nothing")
	var seeds := []
	for p in [Vector2(17,1),Vector2(16,-5),Vector2(10,-12),Vector2(-65,-57)]:
		seeds.append(terrain.ground(p))
	var home := install("hearth",17,1)
	check(yard.construct("mast",Vector3(17,0,-9),PI*.5)<0,"Footprint includes lock")
	var pv1 := install("solar",99,-76,Grid.face_sun(0.))
	var pv2 := install("solar",101,-84,Grid.face_sun(240.))
	var cells := install("battery",15,-15)
	var relay := install("mast",10,-12)
	var depot := install("depot",-2.5,-18)
	var miner := install("digger",-74,-57)
	var press := install("press",-65,-57)
	if failures:
		quit(1)
		return
	var hp: Vector3 = yard.units[home].position
	check(absf(terrain.height(hp.x,hp.z)-hp.y)<.002,"Graded module")
	check(yard.frames==1,"Starter installation budget")
	check(yard.wire(home,home)<0,"Self link")
	check(yard.wire(pv1,miner)<0 or terrain.site("Sun Saddle").distance_to(terrain.site("Kiln Quarry"))<Grid.WIRE_LIMIT,"Reel length")
	# Rebuild one clean trunk with a single disconnect at the remote end.
	for id in yard.leads.keys(): yard.dismantle(id)
	for pair in [[home,cells],[cells,pv1],[pv1,pv2],[cells,relay],[relay,depot],[miner,press]]:
		check(yard.wire(pair[0],pair[1])>0,"Valid lead")
	var breaker := yard.wire(relay,miner)
	check(breaker>0,"Quarry link")
	check(yard.wire(miner,relay)<0,"Reject redundant reverse")
	var line := yard.rail(miner,press)
	check(line>0,"Valid conveyor "+yard.last_error)
	check(yard.rail(miner,press)<0,"Occupied sockets")
	check(yard.frames==0,"Exact opening budget including conveyor")
	check(yard.construct("battery",Vector3(-12,0,8),0.)<0,"Reject overspend")
	if line<0:
		quit(1)
		return
	# Solar commissioning takes 3.65 s, up to the next quarter-second.
	yard.tick(12.75)
	check(yard.units[home].powered,"Powered life support")
	check(yard.units[miner].batches==1,"Machine output after deployment")
	check(yard.lines[line].cars.size()==1,"Loaded cargo on track")
	var backup: Dictionary = bytes_to_var(var_to_bytes(yard.snapshot()))
	var all_at: Array = yard.lines[line].cars.duplicate(true)
	yard.toggle(breaker)
	yard.tick(29.)
	check(yard.lines[line].cars==all_at and not yard.units[press].powered,"Power loss holds freight")
	check(yard.units[home].powered,"Other island keeps working")
	yard.toggle(breaker)
	yard.tick(6.)
	check(yard.lines[line].delivered==1,"Restart completes exactly one hand-off")
	yard.restore(backup)
	check(yard.lines[line].cars==all_at,"Recover load in flight")
	for i in 290:
		yard.tick(1.)
		invariant()
	print("At %.2f s  made %s | moved %s | stock %s | bus %.2f kW" %
		[yard.time,yard.printed,yard.shipped,yard.units[press].stock,yard.grid.bus_for(home).generation])
	check(yard.printed.get("frame",0)>=12,"First order reachable with opening stock")
	check(yard.available_frames(Vector3.ZERO)==0,"No remote construction stock")
	check(yard.take(press,"frame",Vector3.ZERO,Vector3.ZERO)<0,"No remote pickup")
	var at: Vector3 = yard.units[press].position+Vector3(0,0,-3)
	check(yard.take(press,"frame",at,Vector3.ZERO,false,5)==5,"Local collection")
	check(yard.frames==5,"Pickup balance")
	invariant()
	yard.toggle(press)
	yard.tick(78.)
	var jammed: Dictionary = yard.units[press].stock.duplicate()
	yard.tick(20.)
	check(jammed==yard.units[press].stock,"Idle station holds material")
	yard.toggle(press)
	yard.tick(3.)
	check(yard.dismantle(press,at+Vector3(0,0,3))<0,"No collapse under operator")
	check(yard.dismantle(press)==4,"Reclaim machine plus link")
	check(not yard.lines.has(line),"Disconnect linked track")
	invariant()
	check(yard.take(miner,"ore",at,Vector3.ZERO)>0,"Carry one load")
	check(yard.take(miner,"ore",at,Vector3.ZERO)<0,"Too heavy for a second")
	check(yard.put(depot,"ore",at,Vector3.ZERO)<0,"No remote delivery")
	check(yard.put(depot,"ore",Vector3(-4,0,-19),Vector3.ZERO)==1,"Deliver locally")
	invariant()
	for key in yard.units.keys():
		check(yard.dismantle(key)>=0,"Reclaim site")
	invariant()
	for p: Vector3 in seeds: check(terrain.ground(Vector2(p.x,p.z))==p,"Recover original elevation")
	check(yard.units.is_empty() and yard.leads.is_empty() and yard.lines.is_empty(),"No orphan links")
	print("Local inventory, placement, deployment and accounting. Checks ",checks,"  Errors ",failures)
	quit(int(failures>0))
