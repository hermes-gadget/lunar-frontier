extends RefCounted
## One shared store for the inhabited string. All times are compressed
## shift seconds. A missed delivery costs work time, never a crew member.
const Yard:=preload("res://scripts/sim/yard.gd")
const Line:=preload("res://scripts/sim/production.gd")
const ITEMS:=["water","oxygen","nutrient"]
const LIMIT:={"water":18,"oxygen":12,"nutrient":5}
const TARGET:={"water":6,"oxygen":4,"nutrient":2}
const PERIOD:={"water":5400.,"oxygen":8640.,"meals":1800.}
const LAMPS:=1.86
const CROP:=156.
const YIELD_COUNT:=8
const LOW:=900.
signal alert(subject:String,note:String)
signal call_crew(line:String)
var yard:Yard
var hub:=0
var wing:=0
var lab:=0
var enrolled:=0
var aboard:=0
var stock:={"water":0,"oxygen":0,"nutrient":0,"meals":0}
var used:={"water":0.,"oxygen":0.,"meals":0.}
var stores:={}
var garden:=0.
var harvests:=0
var lamps:=true
var growing:=false
var supplied:=false
var operational:=false
var meal_mask:=0
var note:=""
var _clock:=0.
var _warning:=""
var _relayed:=false
var _synced:=false
var _refresh:=true


func setup(location:Yard) -> void:
	yard=location
	yard.changed.connect(_changed)


func _changed(reason:String,_id:int) -> void:
	if reason in ["install","restore","remove","wire"]:_refresh=true


func _arrival(population:int) -> void:
	# The two orders delivered six water pallets each. The first lander
	# carried emergency air and rations. The grow bed includes one charge.
	if enrolled<1 and population>=1:
		stock.water+=6
		stock.oxygen+=3
		stock.meals+=8
	if enrolled<2 and population>=2:
		stock.water=mini(LIMIT.water,stock.water+6)
		stock.oxygen=mini(LIMIT.oxygen,stock.oxygen+4)
		stock.nutrient=mini(LIMIT.nutrient,stock.nutrient+1)
	enrolled=maxi(enrolled,population)


func _disconnect() -> void:
	for id in [hub,wing,lab]:
		if id and yard.units.has(id):
			yard.units[id].erase("crew_kw")
			yard.units[id].erase("canopy")


func lamp_kw() -> float:
	return yard.commissions.lamp_kw(LAMPS)


func _load() -> void:
	# The base cabin pumps are part of each building's ordinary load.
	# Extra recirculation and lighting are visible separately in the panel.
	if hub:yard.units[hub].crew_kw=.28*enrolled
	if wing:yard.units[wing].crew_kw=.21*enrolled
	if lab:
		var on:=lamps and enrolled>=2
		yard.units[lab].crew_kw=lamp_kw() if on else 0.
		yard.units[lab].canopy=on
	_synced=true


func set_lights(on:bool) -> void:
	lamps=on
	_load()
	yard._balance(0.)
	_status()


func attach(cabin:int,work:int,assigned:int,present:int) -> void:
	aboard=present
	if assigned>enrolled:
		_arrival(assigned)
		_synced=false
	if cabin==wing and work==lab and _synced and not _refresh:return
	_refresh=false
	_disconnect()
	wing=cabin if yard.units.has(cabin) else 0
	hub=yard.units[wing].parent if wing else 0
	lab=work if wing and yard.units.has(work) and yard.units[work].parent==wing else 0
	_load()
	for depot:int in stores.keys():
		if not in_reach(depot):stores.erase(depot)
	_status()


func crew_room(id:int) -> bool:
	return id>0 and id in [hub,wing,lab] and yard.units.has(id)


func in_reach(id:int) -> bool:
	if not yard.units.has(id):return false
	var depot:Dictionary=yard.units[id]
	if depot.kind not in ["dispatch","depot"]:return false
	for room in [hub,wing,lab]:
		if crew_room(room) and depot.position.distance_to(yard.units[room].position)<=Yard.DOCK_RADIUS:return true
	return false


func toggle_store(id:int) -> bool:
	if stores.has(id):
		stores.erase(id)
		return false
	if not in_reach(id):return false
	stores[id]=true
	return true


func _available(d:Dictionary,item:String) -> int:
	# Do not steal feed from the row that made the supplies.
	if not d.powered or d.has("owner"):return 0
	if yard.jobs.has(d.id) and not yard.jobs[d.id].completed:return 0
	return d.stock.get(item,0)


func _refill() -> void:
	for id:int in stores.keys():
		if not in_reach(id):
			stores.erase(id)
			continue
		var u:Dictionary=yard.units[id]
		for item:String in ITEMS:
			var want:int=TARGET[item]-stock[item]
			if want<=0 or not _available(u,item):continue
			var n:=Line.move(u.stock,stock,item,want)
			if n>0:
				yard.changed.emit("provisions",id)
				if item=="water" and aboard>=2:call_crew.emit("sam_water")


func available(id:int,item:String,feet:Vector3,rover:Vector3) -> int:
	if not crew_room(id) or item not in ITEMS or enrolled==0:return 0
	var position:Vector3=yard.units[id].position
	if position.distance_to(feet)>10.:return 0
	var ready:int=yard.pack.get(item,0)
	if position.distance_to(rover)<=Yard.DOCK_RADIUS:ready+=int(yard.truck.get(item,0))
	return mini(ready,LIMIT[item]-stock[item])


func transfer(id:int,item:String,feet:Vector3,rover:Vector3,count:int) -> int:
	var total:=mini(count,available(id,item,feet,rover))
	if total<=0:return 0
	var packed:=Line.move(yard.pack,stock,item,total)
	var trucked:=Line.move(yard.truck,stock,item,total-packed)
	yard.changed.emit("transfer",id)
	if item=="water" and aboard>=2:call_crew.emit("sam_water")
	_status()
	return packed+trucked


func can_unload(id:int,feet:Vector3,rover:Vector3) -> bool:
	if enrolled<2:return false
	for key:String in Yard.WATCH_PACK:
		if available(id,key,feet,rover)<Yard.WATCH_PACK[key]:return false
	return true


func unload(id:int,feet:Vector3,rover:Vector3) -> bool:
	if not can_unload(id,feet,rover):return false
	# Collect the whole set before publishing its arrival. Only one water
	# call is needed for the two pallets. No other cargo is touched.
	for key:String in Yard.WATCH_PACK:
		var left:int=Yard.WATCH_PACK[key]-Line.move(yard.pack,stock,key,Yard.WATCH_PACK[key])
		if left:Line.move(yard.truck,stock,key,left)
	_status()
	yard.changed.emit("transfer",id)
	if aboard>=2:call_crew.emit("sam_water")
	return true


func seconds_left(key:String) -> float:
	if not PERIOD.has(key) or not enrolled:return INF
	return maxf(0.,float(stock[key])*PERIOD[key]-used[key])/enrolled


func _consume(key:String,seconds:float) -> void:
	if not stock[key]:return
	used[key]+=seconds*enrolled
	var n:=mini(stock[key],floori(used[key]/PERIOD[key]))
	stock[key]-=n
	used[key]=used[key]-n*PERIOD[key] if stock[key] else 0.


func status() -> String:
	if not enrolled:return "Awaiting crew"
	if not wing:return "Rebuild quarters"
	if aboard<enrolled:return "Crew arriving"
	if not supplied:return "Reserve protocol"
	if not operational:return "Restore power"
	return "On watch"


func nursery() -> String:
	if enrolled<2:return "Install grow bed"
	if not lab:return "Connect W03"
	if not lamps:return "Lights off"
	if not yard.units[lab].powered:return "No power"
	if aboard<enrolled:return "Crew arriving"
	if not operational:return "Standby"
	if growing:return "Harvest in %d s"%ceili(CROP-garden)
	if stock.meals>YIELD_COUNT:return "Pantry full"
	if stock.water<=1:return "Needs water"
	if stock.nutrient<=0:return "Needs nutrient"
	return "Planting"


func nursery_hint() -> String:
	match nursery():
		"Install grow bed":return "Deliver The Long Road to start growing food with Sam."
		"Connect W03":return "Fit the field lab to the crew quarters."
		"Lights off":return "Switch on grow lights to start or resume the tray."
		"No power":return "Restore power to the field lab, including 1.86 kW for lighting."
		"Crew arriving":return "The tray starts once the new watch checks in."
		"Standby":return "Check power and pressure in Hearth, the quarters and the lab."
		"Pantry full":return "The next crop starts when space opens for eight meals."
		"Needs water":return "Supply two water pallets. One stays in reserve."
		"Needs nutrient":return "Store a nutrient kit to plant the next tray."
		"Planting":return "Water and nutrients ready. The next tray will start automatically."
	return nursery()+". Eight meals will go directly to the mess."


func _status() -> void:
	supplied=stock.water>0 and stock.oxygen>0 and stock.meals>0
	operational=wing!=0 and aboard>=enrolled and enrolled>0
	for id in [hub,wing,lab]:
		if id and (not yard.units.has(id) or not yard.units[id].powered or yard.units[id].pressure<.82):
			operational=false
	if not lab and enrolled>=2:operational=false
	if not operational or not supplied:meal_mask=0


func _grow(dt:float) -> void:
	if not lab or not lamps or not operational or enrolled<2:return
	if not growing:
		if stock.meals>YIELD_COUNT or stock.nutrient<=0 or stock.water<=1:return
		stock.nutrient-=1
		stock.water-=1
		growing=true
	garden+=dt
	if garden>=CROP:
		garden=0.
		growing=false
		stock.meals+=YIELD_COUNT
		harvests+=1
		alert.emit("Nursery harvest","Eight fresh rations are ready in the mess.")


func _report() -> void:
	var message:=""
	for item in ["water","oxygen","meals"]:
		if seconds_left(item)>=LOW:continue
		var missing:bool=stock[item]==0
		if item=="meals" and growing and operational and lamps and not missing:continue
		message=("Out of " if missing else "Low ")+item
		note="Run W03 with water, nutrient solution and grow lights." if item=="meals" else "Bring "+item+" to the crew console or link a stocked depot."
		if missing:note+=" Crew are safe on emergency stores."
		break
	if message!="" and message!=_warning:alert.emit(message,note)
	_warning=message
	if message=="":note=""


func advance(dt:float) -> void:
	if not enrolled:return
	_clock+=dt
	if _clock<.25:return
	var delta:=_clock
	_clock=0.
	_status()
	_refill()
	for key:String in PERIOD:_consume(key,delta)
	_grow(delta)
	_status()
	if operational and supplied and fposmod(yard.time,450.)<80.:
		meal_mask=(1<<aboard)-1
	else:meal_mask=0
	_report()
	if lab and lamps and aboard>=2 and not _relayed:
		var net:=yard.grid.bus_for(lab)
		if not net.is_empty() and net.absent>.05:
			_relayed=true
			call_crew.emit("sam_pump")


func snapshot() -> Dictionary:
	return {"enrolled":enrolled,"stock":stock.duplicate(),"used":used.duplicate(),
		"suppliers":stores.keys(),"garden":garden,"harvests":harvests,
		"lamps":lamps,"growing":growing,"clock":_clock,"warning":_warning,"relayed":_relayed}


static func valid(r:Variant) -> bool:
	if not r is Dictionary or not r.get("stock") is Dictionary or not r.get("used") is Dictionary:return false
	if not r.get("enrolled") is int or r.enrolled<0 or r.enrolled>3:return false
	if not r.get("harvests") is int or r.harvests<0:return false
	if not r.get("suppliers") is Array or r.suppliers.size()>4096:return false
	for id in r.suppliers:
		if not id is int or id<=0:return false
	for item in ["water","oxygen","nutrient","meals"]:
		if not r.stock.get(item) is int or r.stock[item]<0 or r.stock[item]>LIMIT.get(item,16):return false
	for item:String in PERIOD:
		if not r.used.get(item) is float or not is_finite(r.used[item]) or r.used[item]<0. or r.used[item]>=PERIOD[item]:return false
	for key in ["lamps","growing","relayed"]:
		if not r.get(key) is bool:return false
	for key in ["garden","clock"]:
		if not r.get(key) is float or not is_finite(r[key]) or r[key]<0.:return false
	return r.garden<CROP and r.clock<.25 and r.get("warning") is String


func restore(r:Dictionary) -> void:
	if not valid(r):return
	enrolled=r.enrolled
	stock=r.stock.duplicate()
	used=r.used.duplicate()
	garden=r.garden
	harvests=r.harvests
	stores.clear()
	for id:int in r.suppliers:stores[id]=true
	lamps=r.lamps
	growing=r.growing
	_clock=r.clock
	_warning=r.warning
	_relayed=r.relayed
	_synced=false
