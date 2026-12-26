extends "res://tests/sim/yard.gd"
## S13 shares the two standard sled joints. Test the queue, both transfer
## boundaries, workshop allowances and disabled receivers with actual cargo.
const Archive:=preload("res://scripts/storage/archive.gd")
const Rack:=preload("res://scripts/sim/crossing.gd")
const Work:=preload("res://scripts/sim/work_orders.gd")
const Line:=preload("res://scripts/sim/production.gd")
const MID:=Vector3(-64.,0.,-14.)
var inlet:=0
var span:=0
var outlet:=0
var start:=0
var finish:=0
var mill:=0
var bank:=0


func assemble() -> void:
	inlet=install("depot",MID.x-33.,MID.z)
	span=install("overpass",MID.x,MID.z)
	outlet=install("depot",MID.x+33.,MID.z)
	mill=install("press",MID.x+42.,MID.z)
	bank=install("battery",MID.x-9.,MID.z+10.)
	if failures:return
	yard.units[bank].energy=1.31
	for id:int in [inlet,span,outlet,mill]:
		check(yard.wire(id,bank)>0,"Connect bay "+str(id))
	start=yard.rail(inlet,span)
	finish=yard.rail(span,outlet)
	check(start>0 and finish>0,"S12 on each side "+yard.last_error)
	if failures:return
	yard.tick(10.)
	var rack:Dictionary=yard.units[span]
	check(rack.powered and rack.accepting,"Working rack")
	check(yard.lines[finish].deck_start,"Outbound track starts on the deck")
	check(yard.rail(inlet,span)<0,"No second intake")
	check(is_equal_approx(rack.draw,.06),"Guidance load")
	check(Rack.valid(rack),"Initial state")
	check(yard.put(span,"ore",rack.position,Vector3.ZERO)<0,"Cannot fill by hand")
	check(yard.take(span,"ore",rack.position,Vector3.ZERO)<0,"Cannot unload by hand")
	check(yard.dismantle(span,rack.position)<0,"Keep the footprint clear")


func spacing() -> void:
	var a:Dictionary=yard.lines[start]
	var b:Dictionary=yard.lines[finish]
	var u:Dictionary=yard.units[span]
	check(Rack.valid(u),"Ordered positions agree with stock")
	if a.cars and u.cars:
		var gap:float=a.path.length-a.cars[0].s+u.cars.back().s-Rack.LEAD
		check(gap>=Rack.GAP-.0001,"Entry gap "+str(gap))
	if b.cars and u.cars:
		var gap:float=Rack.EXIT-u.cars[0].s+b.cars.back().s
		check(gap>=Rack.GAP-.0001,"Exit gap "+str(gap))


func traffic() -> void:
	var a:Dictionary=yard.units[inlet]
	var rack:Dictionary=yard.units[span]
	var z:Dictionary=yard.units[outlet]
	a.stock={"ice":9,"ore":16}
	yard.lines[finish].filter="ore"
	for i in 76:
		yard.tick(.25)
		check(a.stock.ice==9,"No incompatible loads on the rack")
		spacing()
	check(rack.cars.size()>3 and not rack.stock.has("ice"),"Mixed intake observes exit filter")
	var checkpoint:=yard.snapshot()
	check(Archive._yard(checkpoint),"Working queue saves")
	var broken:=checkpoint.duplicate(true)
	broken.units[span].cars[0].s+=1.e5
	check(not Archive._yard(broken),"Reject a position beyond the end stop")
	broken=checkpoint.duplicate(true)
	broken.units[span].stock.ore+=1
	check(not Archive._yard(broken),"Reject untracked load")
	yard.toggle(span)
	var pose:Array=rack.cars.duplicate(true)
	yard.tick(18.)
	check(pose==rack.cars and not rack.running and not rack.powered,"No coasting with power off")
	yard.toggle(span)
	yard.toggle(outlet)
	for i in 148:
		yard.tick(.25)
		spacing()
	check(z.stock.is_empty() and rack.cars.size()==6,"Full rack pauses behind dark receiver")
	check(not rack.running and rack.duty=="blocked","Blocked status")
	yard.toggle(outlet)
	var restart:=yard.snapshot()
	var source:int=a.stock.ore
	z.stock.ice=72
	yard.tick(4.)
	check(a.stock.ore==source and yard.lines[start].cars.is_empty(),"An already full receiver holds the next ore at source")
	check(rack.cars.size()==6 and yard.lines[finish].cars.size()==1,"Only committed pallets remain on the bridge")
	yard.restore(restart)
	rack=yard.units[span]
	z=yard.units[outlet]
	# Let both joints commit while there is room, then fill the depot
	# by hand before the leading pallet reaches the receiver.
	yard.tick(.5)
	check(z.stock.is_empty() and yard.lines[start].cars.size()==1 and yard.lines[finish].cars.size()==1,"Both joints committed before manual delivery")
	z.stock.ice=72
	for i in 196:
		yard.tick(.25)
		spacing()
	# These eight-metre links are crossed faster than the 3.25 s release
	# interval. A jam at the first pallet stops further departures.
	check(rack.cars.size()==6 and yard.lines[finish].duty=="full" and yard.lines[start].duty=="full","Full destination backs up both joints")
	check(yard.lines[finish].cars.size()==1 and yard.lines[start].cars.size()==1,"One leading pallet at each blocked handoff")
	var pause:=yard.snapshot()
	yard.restore(bytes_to_var(var_to_bytes(pause)))
	rack=yard.units[span]
	z=yard.units[outlet]
	check(rack.cars==pause.units[span].cars,"Restore blocked positions exactly")
	z.stock.erase("ice")
	check(yard.improve(span)==2 and Rack.speed(rack)==2.95,"New rack drive")
	for i in 460:
		yard.tick(.25)
		spacing()
	check(z.stock=={"ore":16} and yard.units[inlet].stock=={"ice":9},"Complete filtered order")
	check(yard.lines[finish].delivered==16 and rack.stock.is_empty(),"Exactly one handoff per pallet")
	yard.restore(checkpoint)
	for i in 25:
		yard.tick(.25)
		if yard.lines[finish].cars:break
	check(not yard.lines[finish].cars.is_empty(),"Obstruct the outbound joint at the instant of handoff")
	yard.toggle(outlet)
	for i in 130:
		yard.tick(.25)
		spacing()
	check(yard.lines[finish].cars[0].s==0. and yard.units[span].cars[0].s<=Rack.EXIT-Rack.GAP+.00001,"Keep the exit clear of a stationary load")
	yard.restore(checkpoint)
	check(yard.dismantle(span)==0,"Unpaid sandbox equipment refunds no frames")
	var recovered:=0
	for cache:Dictionary in yard.caches.values():recovered+=int(cache.stock.get("ore",0))
	check(recovered+int(yard.units[inlet].stock.get("ore",0))==16,"Recovery includes rack and moving freight")


func orders() -> void:
	var edge:=yard.rail(outlet,mill)
	check(edge>0,"Start a workshop at the far depot "+yard.last_error)
	if failures:return
	yard.units[inlet].stock={"ice":6,"cloth":8,"mesh":8}
	check(Work.start(yard,outlet,{"blanket":2},"Field shelter"),"Book the press")
	for i in 1090:
		yard.tick(.25)
		spacing()
		if yard.jobs[outlet].completed:break
	check(yard.jobs[outlet].completed,"Both materials reach the press")
	check(yard.units[inlet].stock=={"ice":6,"cloth":4,"mesh":4},"Reserve exactly the remaining bill")
	check(yard.lines[start].delivered==8 and yard.lines[finish].delivered==8,"No unrequested freight across the span")


func _run() -> void:
	if not terrain.read():
		quit(1)
		return
	root.add_child(rocks)
	rocks.prepare(terrain,0)
	yard.setup(terrain,rocks,true,true)
	assemble()
	if not failures:
		var ready:=yard.snapshot()
		traffic()
		yard.restore(ready)
		orders()
	print("Crossing under load. Checks ",checks,"  Errors ",failures)
	quit(int(failures>0))
