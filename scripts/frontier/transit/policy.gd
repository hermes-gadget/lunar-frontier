extends RefCounted
## Scheduling changes future pickups only. A paid manifest belongs to its
## vehicle, including its receiving store, until it unloads or is recalled.
const WAITS:=[0,15,30,60,120,300,600]
const PRIORITIES:=["Urgent","Normal","Deferred"]
const LIMITS:={"minimum":100,"max_wait":600,"priority":2,"to_store":2147483647,
	"home_store":2147483647,"return_minimum":100,"return_wait":600}


static func _number(v:Variant,max_value:int)->bool:
	return v is int and v>=0 and v<=max_value


static func valid_line(line:Dictionary)->bool:
	for field:String in LIMITS:
		if line.has(field) and not _number(line[field],LIMITS[field]):return false
	if not line.has("return_item"):
		for field:String in ["home_store","return_wait","return_minimum"]:
			if line.has(field):return false
	if not line.has("load_history"):return true
	if not line.load_history is Array or line.load_history.size()>5000:return false
	for leg in line.load_history:
		if not leg is Array or leg.size()!=4:return false
		if not leg[0] is float or not is_finite(leg[0]) or leg[0]<0.:return false
		if not _number(leg[2],100000) or not _number(leg[1],leg[2]) or leg[2]<1 or not leg[3] is bool:return false
	return true


static func valid_vehicle(v:Dictionary)->bool:
	if v.has("dropoff") and (not _number(v.dropoff,2147483647) or not v.dropoff or not v.get("load") is int or v.load<1):return false
	if v.has("secured_at"):
		if not v.secured_at is float or not is_finite(v.secured_at) or v.secured_at<0.:return false
		if not v.get("load") is int or v.load<1:return false
	if v.has("wait_ticks"):
		if not _number(v.wait_ticks,3000) or v.get("load")!=0:return false
		if v.get("mode") not in ["home","away"]:return false
	return true


static func apply(d,line:Dictionary,changes:Dictionary)->String:
	if line.get("item","")=="" or line.kind not in ["terminal","station"]:return "Choose a freight train or Tern"
	for field in changes:
		if not LIMITS.has(field) or not _number(changes[field],LIMITS[field]):return "Unsupported freight policy"
		if field in ["home_store","return_minimum","return_wait"] and not line.has("return_item"):return "Choose return cargo first"
		if field in ["to_store","home_store"] and changes[field]:
			var back:bool=field=="home_store"
			var sites:Array=d.stores(line.a if back else line.b,line.return_item if back else line.item)
			if changes[field] not in sites:return "Choose a powered, compatible receiving store within 22 m"
	line.merge(changes,true)
	d.revision+=1
	return ""


static func required(line:Dictionary,capacity:int,back:=false)->int:
	var pct:int=line.get("return_minimum" if back else "minimum",0)
	return maxi(1,ceili(capacity*pct*.01))


static func wait_limit(line:Dictionary,back:bool)->int:
	return line.get("return_wait" if back else "max_wait",0)


static func remaining(line:Dictionary,v:Dictionary,back:bool)->float:
	return maxf(0.,wait_limit(line,back)-v.get("wait_ticks",0)*.2)


static func wait_for(line:Dictionary,v:Dictionary,back:bool,ready:int,rider:bool)->bool:
	# A loaded or moving vehicle is never waiting for a minimum. Count
	# only actual, powered loading ticks after the timetable releases it.
	if rider or wait_limit(line,back)==0:return false
	if remaining(line,v,back)<=0.:return false
	v.wait_ticks=mini(3000,int(v.get("wait_ticks",0))+1)
	var label:="Return pickup" if back else "Part load"
	v.status="%s · %d ready · %d s left"%[label,ready,ceili(remaining(line,v,back))]
	return true


static func secure(line:Dictionary,v:Dictionary,back:bool,clock:float)->void:
	v.erase("wait_ticks")
	v.erase("dropoff")
	var target:int=line.get("home_store" if back else "to_store",0)
	if target:v.dropoff=target
	v.secured_at=clock


static func clear(v:Dictionary)->void:
	v.erase("wait_ticks")
	v.erase("dropoff")
	v.erase("secured_at")


static func target(line:Dictionary,v:Dictionary)->int:
	if not v.has("return_item"):
		if v.recall or v.mode=="return" or (v.mode=="home" and not line.enabled):return 0
	return v.get("dropoff",0)


static func _by_time(a:Dictionary,b:Dictionary)->bool:
	# Allocate single-bay jobs first. A pooled convoy can spill into
	# another store, a bound shipment cannot, even on a same-tick tie.
	if a.has("dropoff")!=b.has("dropoff"):return a.has("dropoff")
	var t1:float=a.get("secured_at",0.)
	var t2:float=b.get("secured_at",0.)
	return t1<t2 or (t1==t2 and a.id<b.id)


static func booked(fleet:Dictionary)->Array:
	var cars:=[]
	for v:Dictionary in fleet.values():
		if v.load:cars.append(v)
	if cars.size()>1:cars.sort_custom(_by_time)
	return cars


static func pickups(d,vehicles:Array)->void:
	# Order only simultaneous requests for unclaimed stock. Keep occupied
	# rail blocks, passenger calls and active flights in their original slots.
	var indices:=[]
	var groups:=[[],[],[]]
	for i in vehicles.size():
		var v:Dictionary=vehicles[i]
		if v.load or v.recall or v.timer>0. or d.w.freight.train==v.id:continue
		if v.mode!="home" and not (v.mode=="away" and v.has("return_order")):continue
		var line:Dictionary=d.lines[v.line]
		if line.kind not in ["terminal","station"] or not line.enabled or line.item=="":continue
		indices.append(i)
		groups[line.get("priority",1)].append(v)
	if indices.size()<2:return
	var j:=0
	for group:Array in groups:
		for v:Dictionary in group:
			vehicles[indices[j]]=v
			j+=1


static func departed(d,line:Dictionary,v:Dictionary,back:bool)->void:
	v.erase("wait_ticks")
	if v.recall:return
	if line.has("mixed"):
		if v.load:
			var cap:int=16 if v.manifest.box else 192
			var used:int=d.w.net.Holds.used(d.w.net.items,v.manifest.stock) if v.manifest.box else v.load
			line.get_or_add("load_history",[]).append([float(d.time),used,cap,back])
		return
	if line.item=="":return
	var item:String=v.get("return_item",line.get("return_item","") if back else line.item)
	if item=="":return
	var cap:int=d.capacity(line.kind,item)
	if cap>0:line.get_or_add("load_history",[]).append([float(d.time),v.load,cap,back])


static func reading(d,line:Dictionary)->Dictionary:
	var elapsed:=clampf(float(d.time-line.created),0.,60.)
	var n:=0
	var home:=0
	var loaded:=0
	var slots:=0
	var departures:=0
	var by_item:={}
	var kg:=0.
	for entry:Array in line.recent:
		if entry[0]<=d.time-60.:continue
		# Legacy pairs predate leg attribution. Preserve total units
		# without guessing their mass or direction.
		n+=entry[1]
		if entry.size()<4:continue
		var item:String=entry[2]
		by_item[item]=int(by_item.get(item,0))+entry[1]
		kg+=entry[1]*float(d.w.net.items[item].kg)
		if entry[3]:home+=entry[1]
	for entry:Array in line.get("load_history",[]):
		if entry[0]<=d.time-60.:continue
		loaded+=entry[1]
		slots+=entry[2]
		departures+=1
	return {"seconds":elapsed,"units":n,"received":by_item,"home":home,"departures":departures,
		"rate":n*60./elapsed if elapsed>0. else 0.,"kg":kg,"loaded":loaded,"slots":slots,
		"fill":100.*loaded/slots if slots else 0.}
