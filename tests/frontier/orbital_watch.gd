extends SceneTree
## Isolate the flight recorder using settled readings. No simulation,
## dispatch or transfer method exists in this world.
const Monitor:=preload("res://scripts/frontier/orbit/watch.gd")

class Town:
	var homes:={2:{"credit":132.},3:{"credit":0.}}
	var count:=4
	var protected:=false
	var air:=false
	var shelter:=false
	var seconds:=960.
	func hearth(id:int)->bool:return id in homes
	func members(id:int)->Array:return range(count) if id==2 else []
	func sealed(_id:int)->int:return 2
	func duration(_id:int)->float:return seconds
	func migration_cover(_id:int)->bool:return protected
	func air_stop(_id:int)->bool:return air
	func refuge(_id:int)->bool:return shelter
	func note(_id:int)->String:return "Old cabin reserve"

class Pressure:
	var safe:=true
	func working(_id:int)->bool:return safe

class Sites:
	var sites:={}
	func site_name(id:int)->String:return sites.get(id,{}).get("label","Unknown")

class TrainControl:
	var lines:={}
	var fleet:={}
	func label(id:int)->String:return "Depot %03d"%id

class Cabin:
	var w
	var where:="orbit"
	var home:=Vector3.ZERO
	var _time:=0.
	var _notice:=""
	var _detail:=""
	var surface:=Monitor.new()
	var _advance:=0.
	func advance_stop()->void:_advance=0.

class Console:
	var w
	var visible:=false
	var tab:=0
	var rows:=[]
	var selected:=0
	var TEXT:=Color.WHITE
	var message:=""
	func heading(_title,_group,_tabs,_search)->void:pass
	func row(id,name,note,description,verb,aux:="",readout:="",colour:=Color.WHITE,details:Dictionary={})->void:
		rows.append({"id":id,"name":name,"note":note,"description":description,"verb":verb,"aux":aux,"readout":readout,"tint":colour,"details":details})
	func current()->Dictionary:return rows[selected]
	func tip(text:String)->void:message=text
	func choose(i:int)->void:selected=i
	func _reveal()->void:pass
	func rebuild()->void:
		rows.clear()
		w.orbit.surface.populate(self)
		selected=clampi(selected,0,rows.size()-1)
	func change_tab(direction:int)->void:
		tab=posmod(tab+direction,7)
		selected=0
		rebuild()

class World extends Node:
	var orbit:=Cabin.new()
	var book:=Console.new()
	var works:=Sites.new()
	var districts:=Town.new()
	var hab:=Pressure.new()
	var net:={"grid":{"networks":{}},"machines":{},"held":{},"recipes":{"field_frame":{"name":"Frame"}}}
	var freight:={"transit":TrainControl.new()}
	var elapsed:=100.
	var unlimited:=false

var w:=World.new()
var o:=w.orbit
var x:=o.surface
var b:=w.book
var checks:=0
var failures:=0

func check(ok:bool,label:String)->bool:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL   ",label)
	return ok

func reading(kind:String)->Dictionary:
	for q in x.rows:
		if q.kind==kind:return q
	return {}

func tick(seconds:=3.)->void:
	w.elapsed+=seconds
	o._time=maxf(0.,o._time-seconds)
	if o._time==0.:
		o._notice=""
		o._detail=""
	x.tick(o,seconds)

func _initialize()->void:
	o.w=w
	b.w=w
	_seed()
	_legacy()
	_urgency()
	_delays()
	_controls()
	_serial()
	w.free()
	print("Surface watch   ",checks," checks   ",failures," failures")
	quit(1 if failures else 0)

func _seed()->void:
	for id in range(2,8):
		w.works.sites[id]={"label":"Yard %d"%id,"pos":Vector3(id,0.,-id*30.)}
	w.works.sites[2].label="Deepwell"
	w.net.grid.networks[4]={"id":4,"generation":20.,"request":15.,"loss":1.,"accessory":0.,
		"served":15.,"capacity":4.,"charge":3.,"shed":[]}
	w.net.machines[5]={"id":5,"recipe":"field_frame","running":true,"jobs":[{"order":4}],"stock":{"ore":9},
		"tripped":false,"enabled":true,"commissioned":true,"powered":true,"limited":true,
		"status":"Working","progress":.3,"heat":43.,"kw":2.}
	w.freight.transit.lines[81]={"id":81,"kind":"station","a":6,"b":7,"length":1700.,"enabled":true,"item":"panel"}
	w.freight.transit.fleet[94]={"id":94,"line":81,"status":"En route","s":1444.,"speed":18.,
		"load":9,"blocked":0,"recall":false}

func _legacy()->void:
	check(Monitor.valid({}) and not Monitor.valid(null),"Optional old archive and malformed replacement")
	o.where="moon"
	tick(360.)
	check(not x.rows and not x.journal,"The station recorder is dormant on the Moon")
	o.where="orbit"
	w.districts.protected=true
	w.districts.seconds=0.
	tick()
	check(x.rows.size()==4 and not x.journal,"Occupied prior colony plus three running operations")
	check(reading("town").status=="Arrival protection" and reading("town").level==0,"Prior crew keep their genuine migration grace")
	check(reading("rail").site==7 and reading("rail").pos==w.works.sites[7].pos,"Train points to its nearer station")
	w.districts.protected=false
	w.districts.seconds=INF
	w.unlimited=true
	tick()
	check(not x.journal and reading("town").status.contains("Continuous"),"Unlimited kit service does not create bogus shortages")
	w.unlimited=false
	w.districts.seconds=960.
	var stored:=w.net.duplicate(true)
	var load:Dictionary=w.freight.transit.fleet.duplicate(true)
	var account:Dictionary=w.districts.homes.duplicate(true)
	tick(7200.)
	check(w.net==stored and w.freight.transit.fleet==load and account==w.districts.homes,"No debit, new movement, crew credit or production from observing")

func _urgency()->void:
	var power:Dictionary=w.net.grid.networks[4]
	power.charge=.12
	tick()
	check(not x.journal,"A low bank being replenished is quiet")
	power.generation=5.
	o._notice="Return shuttle approaching"
	o._time=9.
	tick()
	check(x.journal.size()==1 and x.journal.front().kind=="power" and o._notice=="Return shuttle approaching","Record depleting reserve without covering a shuttle notice")
	tick(6.)
	check(o._notice.contains("Circuit") and o._time>0.,"A pending issue waits for the old banner")
	tick(6.)
	w.districts.air=true
	o._advance=100.
	power.shed=[5]
	power.served=5.
	tick()
	check(x.rows[0].kind=="town" and x.rows[0].level==3,"Occupied air failure outranks load shedding")
	check(not o._advance,"A critical surface event stops accelerated time")
	check(o._notice.contains("Deepwell"),"A fresh life-support emergency can interrupt the quiet interval")
	check(x.journal.front().kind=="town" and x.journal.size()==3,"Simultaneous events keep urgency order")
	tick(240.)
	check(x.journal.size()==3 and o._notice.is_empty(),"No repeated alarms for a continuing incident")
	var saved:=x.snapshot()
	x=Monitor.new()
	o.surface=x
	x.restore(bytes_to_var(var_to_bytes(saved)))
	tick()
	check(x.journal.size()==3 and not o._notice,"Cold load does not replay a continuing fault")
	power.shed=[]
	power.served=15.
	power.generation=20.
	w.districts.air=false
	tick()
	check(x.journal.size()==5 and x.journal[0].level==0,"Each clearance recorded once")
	x.silence("town")
	w.districts.shelter=true
	tick()
	check(reading("town").code=="refuge" and not o._notice,"Mute keeps the visible emergency and its log")
	w.districts.shelter=false
	w.districts.protected=true
	w.hab.safe=false
	tick()
	check(reading("town").code=="air","Migration grace never hides real pressure failure")
	w.hab.safe=true
	w.districts.protected=false
	x.silence("town")
	tick()

func _delays()->void:
	var plant:Dictionary=w.net.machines[5]
	var train:Dictionary=w.freight.transit.fleet[94]
	x.tune("factory",-1)
	x.tune("factory",-1)
	x.tune("rail",-1)
	x.tune("rail",-1)
	check(x.limits.factory==15 and x.limits.rail==15,"Factory and rail delays adjust independently")
	plant.running=false
	plant.status="Needs Iron breccia"
	train.speed=0.
	train.status="Timetable · 90 s"
	tick()
	tick(12.)
	check(not reading("factory").level and reading("factory").delay==12.,"Brief input gap has not reached the threshold")
	plant.status="Output blocked"
	tick()
	check(reading("factory").delay==0.,"A changed cause starts a fresh waiting interval")
	tick(9.)
	var saved:=x.snapshot()
	x.restore(saved)
	tick()
	tick(6.)
	check(reading("factory").code=="jam" and reading("factory").level==2,"Continuous blockage, including time before cold save")
	check(not reading("rail").level and not reading("rail").delay,"Scheduled calls cannot trigger freight alerts")
	plant.enabled=false
	train.status="Blocked · free receiving storage"
	tick()
	tick(15.)
	check(not reading("factory").level and reading("rail").code=="room" and reading("rail").level==2,"Disabled drive versus sustained failure to unload")
	train.status="Waiting"
	train.blocked=12
	tick()
	tick(15.)
	check(reading("rail").code=="signal" and reading("rail").level==2,"Persistent interlock is distinguished from storage")
	w.freight.transit.lines[81].enabled=false
	plant.enabled=true
	plant.tripped=true
	tick()
	check(reading("factory").code=="trip" and not reading("rail").level,"A thermal trip is immediate. An explicitly paused line is quiet.")
	plant.tripped=false
	plant.running=true
	plant.status="Working"
	tick()

func _controls()->void:
	b.visible=true
	w.districts.seconds=180.
	tick()
	b.rebuild()
	if not check(b.current().id=="town/2","Top alert opens on a real named community"):return
	x.invoke(b,b.current().id,false)
	check(b.tab==1 and b.current().details.contact.site==2,"Jump to the same town in the group")
	x.invoke(b,b.current().id,false)
	check(b.tab==6 and b.current().id=="limit/town","Open the matching alarm threshold")
	x.invoke(b,b.current().id,true)
	x.invoke(b,b.current().id,true)
	check(x.limits.town==60 and reading("town").level==0,"Lowering the threshold refreshes readings without stepping")
	b.choose(1)
	x.invoke(b,b.current().id,false)
	check(x.muted.has("town"),"Per-group notice switch")
	b.change_tab(-1)
	check(b.tab==5 and b.current().details.contact.pos==w.works.sites[2].pos,"Log carries the original coordinates")
	w.works.sites[2].pos=Vector3.RIGHT*433.
	w.districts.count=0
	tick()
	x.invoke(b,b.current().id,false)
	check(b.message.contains("no longer") and b.current().id=="status","Removed community leaves a historical reading, not a live control")
	b.visible=false
	check(not o._notice,"The recorder cannot cover the field book")

func _serial()->void:
	x.silence("factory")
	for i in 42:
		w.net.machines[5].tripped=i%2==0
		tick()
	check(x.journal.size()==Monitor.LOG,"Bound the archive across repeated failures")
	var healthy:=x.snapshot()
	check(Monitor.valid(healthy),"Round-trippable settings and incident records")
	var next:=Monitor.new()
	next.restore(bytes_to_var(var_to_bytes(healthy)))
	check(next.snapshot()==healthy,"Exact log and settings after restore")
	var bad:=healthy.duplicate(true)
	bad.journal[0].pos=Vector3(INF,0.,0.)
	check(not Monitor.valid(bad),"Reject a non-finite historical location")
	bad=healthy.duplicate(true)
	bad.limits.town=61
	check(not Monitor.valid(bad),"Reject arbitrary thresholds")
	bad=healthy.duplicate(true)
	bad.muted.ghost=true
	check(not Monitor.valid(bad),"Reject an unknown mute group")
	bad=healthy.duplicate(true)
	bad.journal.append(bad.journal[0])
	check(not Monitor.valid(bad),"Reject an unbounded log")
	bad=healthy.duplicate(true)
	bad.contacts["power/9"]=["reserve",-1.,2]
	check(not Monitor.valid(bad),"Reject corrupt dwell credit")
	next.restore({})
	check(next.journal.is_empty() and next.muted.is_empty() and next.limits==Monitor.S.DEFAULTS,"Previous saves receive default tolerances")
