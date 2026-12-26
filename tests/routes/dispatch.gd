extends "res://tests/sim/yard.gd"
## White-box fault injection for the two loading stops. Separate campaign
## replay records a real drive. Only this fixture supplies wheel samples.
const Archive:=preload("res://scripts/storage/archive.gd")
const Line:=preload("res://scripts/sim/production.gd")
const Fleet:=preload("res://scripts/routes/fleet.gd")
var a:=0
var b:=0
var cell:=0
var id:=0
var task:Dictionary={}
var notices:=[]
var delivered:=[]
var actual:={}
var f:Fleet


func sum_stock(item:String) -> int:
	var count:=stock(item)
	for truck:Dictionary in f.lines.values():
		count+=truck.cargo.get(item,0)+int(truck.parcel==item)
		if item=="hauler" and truck.paid:count+=1
	return count


func keep_accounts() -> void:
	for key:String in actual:
		check(sum_stock(key)==actual[key],"One owner for "+key)


func advance(seconds:float) -> void:
	for i in roundi(seconds*4.):
		yard.tick(.25)
		keep_accounts()


func until(stage:String,reverse:bool,budget:=500) -> bool:
	for i in budget:
		if task.stage==stage and task.reverse==reverse:return true
		advance(.25)
	check(false,"Timeout "+stage+"   /   "+task.status)
	return false


func restore_and_check() -> void:
	var pos:=f.pose(task)
	var pending:String=task.parcel
	var t:float=task.timer+task.at
	var saved:=yard.snapshot()
	check(Archive._yard(saved),"Valid schedule save")
	var wrong:=saved.duplicate(true)
	wrong.fleet[0].loads.append("ice")
	check(not Archive._yard(wrong),"Reject inconsistent slot list")
	wrong=saved.duplicate(true)
	wrong.fleet[0].proof.proof[0]=INF
	check(not Archive._yard(wrong),"Reject invalid survey evidence")
	wrong=saved.duplicate(true)
	wrong.fleet[0].b=a
	check(not Archive._yard(wrong),"Reject duplicated stop")
	wrong=saved.duplicate(true)
	wrong.fleet[0].timer=Fleet.HANDLING[yard.units[Fleet.where(task)].kind]+.25
	check(not Archive._yard(wrong),"Reject timer running past local loader")
	yard.restore(saved)
	task=f.lines[id]
	check(task.road.ok and f.pose(task).is_equal_approx(pos),"Restore rated road and pose")
	check(is_equal_approx(task.timer+task.at,t) and task.parcel==pending,"Restore suspended task")
	keep_accounts()


func commissioning() -> void:
	yard.setup(terrain,rocks,true,true)
	f=yard.fleet
	f.alert.connect(func(_v:int,note:String):notices.append(note))
	f.unloaded.connect(func(_v:int,station:int,cargo:Dictionary):delivered.append([station,cargo]))
	a=install("dispatch",-576.8,-686.)
	b=install("depot",-572.2,-718.,PI*.5)
	cell=install("battery",-592.,-702.)
	if failures:return
	check(yard.wire(a,cell)>0 and yard.wire(cell,b)>0,"Feed both docks")
	yard.units[cell].energy=.93
	yard.tick(6.)
	yard.unlimited=false
	check(not f.planned(a,b).ok,"Pins cannot replace driving evidence")
	for i in 17:f.history.record(Vector3(-578.,0.,-686.-i*2.))
	var plan:=f.planned(a,b)
	check(plan.ok and absf(plan.distance-32.)<.1,"Straight dispatch lane")
	if not plan.ok:return
	var edited:PackedVector3Array=plan.waypoints.duplicate()
	edited[0].x+=1.
	check(not f.planner.plan(a,b,true,edited).ok,"Cannot drag an endpoint off the platform")
	check(f.history.save_draft(a,b,plan.waypoints,plan.evidence),"Store an independent draft")
	check(f.sign_route(a,b,plan,"water","ice")<0,"No drive kit")
	check(f.history.draft_stop(a)==b,"Unsuccessful commissioning retains draft")
	yard.pack.hauler=1
	f.boots=Vector3(1000.,0.,0.)
	check(f.sign_route(a,b,plan,"water","ice")<0,"No access to a remote backpack")
	f.boots=yard.units[a].position+Vector3.LEFT*4.9
	f.rover=yard.units[a].position
	check(f.sign_route(a,b,plan,"water","ice")<0,"Move Kestrel first")
	f.rover=yard.units[b].position+Vector3(0.,3.34,0.)
	check(f.sign_route(a,b,plan,"water","ice")<0 and "crane" in f.error and yard.pack.has("hauler"),"Clear roof before fitting")
	f.rover=Vector3.INF
	check(f.sign_route(a,b,plan,"","")<0,"No empty trains")
	yard.units[a].stock.water=3
	yard.units[b].stock.ice=7
	yard.units[b].stock.silica=2
	actual={"water":3,"ice":7,"silica":2,"hauler":1}
	id=f.sign_route(a,b,plan,"water","ice",3)
	check(id>0 and not yard.pack.has("hauler"),"Pay drive kit once "+f.error)
	if id<0:return
	task=f.lines[id]
	check(f.history.draft_stop(a)==0,"Commissioning closes draft")
	check(Archive._yard(yard.snapshot()),"Commissioned schedule")
	check(not f.planned(a,b).ok,"Loading berth reserved")
	check(yard.dismantle(a)<0,"Cannot remove either stop")
	var site:=yard.preview("battery",Vector3(-578.,0.,-701.),0.,[],false)
	check(not site.ok and "Tern" in site.message,"Cannot build across the road")
	keep_accounts()


func faults() -> void:
	if not until("transfer",false):return
	advance(2.)
	var hold:float=task.timer
	check(task.parcel=="water" and yard.units[a].road_lift,"Lock slewing gear and rail")
	f.boots=yard.units[a].position+Vector3.RIGHT*2.
	advance(5.)
	check(hold==task.timer and "Clear the loading table" in notices,"Hold on person in swept area")
	f.boots=Vector3.INF
	yard.toggle(a)
	advance(6.)
	check(task.timer==hold and "No power" in task.status,"Secure the load on loss of power")
	restore_and_check()
	yard.toggle(a)
	if not until("moving",false):return
	check(task.loads.size()==3 and task.cargo.water==3,"Carry partial load above threshold")
	var p:=f.pose(task)
	f.rover=p*Vector3(0.,0.,-6.)
	var travel:float=task.at
	advance(5.)
	check(task.at==travel and "Clear the road" in notices,"Road obstruction")
	f.rover=Vector3.INF
	advance(3.)
	check(task.at>travel and task.energy<Fleet.BATTERY,"Discharge on the road")
	restore_and_check()
	yard.units[b].stock.ore=63
	actual.ore=63
	if not until("stop",true):return
	advance(5.)
	check("Destination full" in notices and task.cargo.water==3,"Destination back pressure")
	yard.units[b].stock.erase("ore")
	actual.erase("ore")
	if not until("transfer",true):return
	check(Line.room(yard.units[b],"water")==62,"Reserve the incoming pallet")
	var stop:Dictionary=yard.units[b]
	f.boots=stop.position+Vector3(1.74,0.,-8.63).rotated(Vector3.UP,stop.yaw)
	advance(2.)
	check(task.timer==0. and "Clear the loading table" in task.status,"Harbor jack foot interlock")
	f.boots=Vector3.INF
	advance(4.)
	hold=task.timer
	f.rover=stop.position+Vector3(-4.,0.,-3.8).rotated(Vector3.UP,stop.yaw)
	advance(4.5)
	check(task.timer==hold and task.parcel=="water" and not task.advancing,"Hold crane for Kestrel without moving the load")
	f.rover=Vector3.INF
	advance(4.75)
	check(task.timer>Fleet.HANDLING.dispatch and task.stage=="transfer","Harbor needs a longer lift")
	restore_and_check()
	if not until("moving",true):return
	check(delivered==[[b,{"water":3}]],"Exactly one arrival report")
	check(task.cargo=={"ice":7} and yard.units[b].stock.silica==2,"Filter protects other stock")
	f.pause(id)
	advance(25.)
	check(task.stage=="stop" and not task.reverse and task.status=="Paused","Stop at berth")
	check(not yard.units[a].has("road_lift"),"No unexpected interlock")
	f.pause(id)
	if not until("transfer",false):return
	advance(3.25)
	restore_and_check()
	advance(49.)
	check(delivered==[[b,{"water":3}],[a,{"ice":7}]],"Both directions delivered once")
	check(task.pallets==10 and task.journeys==2,"Odometer and count")
	var energy:float=task.energy
	task.energy=.12
	task.rate=0
	advance(25.)
	check(task.energy>.12 and task.energy<energy and task.charging,"Metered charging at exchange")
	check(f.set_filter(id,1,Fleet.ANY) and f.set_filter(id,0,""),"Return mixed cargo only")
	if not until("moving",false):return
	advance(2.)
	var here:=f.pose(task).origin
	check(f.retire(id),"Retire mid-flight")
	check(f.lines.is_empty() and f.berths.is_empty() and not f.traffic.blocks,"Clear route")
	keep_accounts()
	check(yard.caches.values()[0].position.distance_to(here)<.01,"Recovery at exact vehicle position")
	check(f.history.save_draft(a,b,task.road.waypoints,task.road.evidence),"Sketch a replacement after retirement")
	check(yard.dismantle(a)>=0,"Release berth")
	check(f.history.draft_stop(a)==0,"Reclaiming a stop abandons the draft")


func _run() -> void:
	if not terrain.read():
		quit(1)
		return
	root.add_child(rocks)
	rocks.prepare(terrain,0)
	commissioning()
	if not failures:faults()
	print("Tern dispatch and recovery. Checks ",checks,"  Errors ",failures)
	quit(int(failures>0))
