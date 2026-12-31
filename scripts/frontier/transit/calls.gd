extends RefCounted
## Through trains never change identity or leave their reserved track.
## Intermediate handover and the stop receipt commit together on arrival.
const DWELLS:=[4,8,16,30,60]
const DROPS:=[0,1,2,4,8,16,32,64,96,192]
const LIMIT:=8

static func platforms(d,id:int,exclude:Array)->Array:
	if id not in d.stops:return []
	var here:Vector3=d.stops[id].pos
	var choices:=[]
	for stop in d.stops.values():
		if stop.kind=="station" and stop.id!=id and stop.pos.distance_to(here)<=40.:choices.append(stop.id)
	choices.sort()
	# Cycle through eligible platforms in address order.
	for peer in choices.duplicate():
		if peer in exclude:choices.erase(peer)
		elif peer<id:
			choices.erase(peer)
			choices.append(peer)
	return choices

static func ticket(uid:int,at:float)->Dictionary:
	return {"id":uid,"at":at,"dwell":8,"drop":0,"collect":0,"platform":0,"delivered":0,"visits":0}

static func valid(data:Dictionary,line:Dictionary)->bool:
	if line.has("siding"):
		if line.get("kind")!="station" or not line.siding is Dictionary or not line.get("via") is Array or not data.get("stops") is Dictionary:return false
		for key in line.siding:
			if not key is int or key not in line.via or not line.siding[key] is int or absi(line.siding[key])!=1:return false
			var post:Variant=data.stops.get(key)
			if not post is Dictionary or post.get("kind")!="signal":return false
	if not line.has("calls"):return true
	if line.get("kind")!="station" or not line.calls is Array or line.calls.is_empty() or line.calls.size()>LIMIT:return false
	if not data.get("stops") is Dictionary or not line.get("signals") is Dictionary or not line.get("via") is Array:return false
	if not line.get("length") is float or not is_finite(line.length):return false
	var seen:={}
	var last:=-1.
	for entry in line.calls:
		if not entry is Dictionary or not entry.get("id") is int or entry.id in seen:return false
		if entry.id in [line.get("a"),line.get("b")] or entry.id not in line.via:return false
		var stop:Variant=data.stops.get(entry.id)
		if not stop is Dictionary or stop.get("kind")!="station":return false
		if not entry.get("at") is float or not is_finite(entry.at) or entry.at<=last or entry.at>=line.length:return false
		if not is_same(line.signals.get(entry.id),entry.at):return false
		if not entry.get("dwell") is int or entry.dwell not in DWELLS:return false
		for k in ["drop","collect"]:
			if not entry.get(k) is int or entry[k] not in DROPS:return false
		for k in ["delivered","visits","platform"]:
			if not entry.get(k) is int or entry[k]<0:return false
		if entry.visits>0:
			if not entry.get("serviced") is bool or not entry.get("last") is int:return false
			if entry.last<0 or entry.last>entry.delivered or (not entry.serviced and entry.last):return false
		elif entry.delivered or entry.has("last") or entry.has("serviced"):return false
		seen[entry.id]=true
		last=entry.at
	return true

static func valid_train(line:Dictionary,v:Dictionary)->bool:
	if not v.has("next_call") and not v.has("doors") and not v.has("dwell"):return true
	if not line.get("calls") is Array or not v.get("next_call") is int:return false
	if v.next_call<0 or v.next_call>line.calls.size() or v.get("mode") not in ["out","return"]:return false
	if not v.has("doors"):return not v.has("dwell")
	if not v.doors is int or not v.get("dwell") is float or not is_finite(v.dwell) or v.dwell<0. or v.dwell>60.:return false
	var stop:=upcoming(line,v)
	return stop.get("id")==v.doors and stop.get("visits",0)>0 and is_same(stop.at,v.get("s")) and is_same(v.get("speed"),0.)

static func upcoming(line:Dictionary,v:Dictionary)->Dictionary:
	if not line.has("calls"):return {}
	var seq:int=v.get("next_call",0)
	if seq>=line.calls.size():return {}
	return line.calls[-seq-1 if v.mode=="return" else seq]

static func boarding(v:Dictionary)->bool:
	return v.mode in ["home","away"] or v.has("doors")

static func distance(line:Dictionary,v:Dictionary)->float:
	var call:=upcoming(line,v)
	if not call:return INF
	return absf(v.s-call.at)

static func holds(d,id:int)->Array:
	var choices:=[]
	for kind in ["depot","tank"]:
		for state in [true,false]:
			for site in d._stores(id,kind,state):
				if site not in choices:choices.append(site)
	choices.sort()
	return choices

static func _deliver(d,line:Dictionary,v:Dictionary,row:Dictionary)->int:
	var back:bool=v.mode=="return"
	var quota:int=row.collect if back else row.drop
	if not quota or v.recall or not v.load or line.get("mixed",{}).get("box",false):return 0
	if back and not v.has("return_item") and not v.has("manifest"):return 0
	var cargo:Dictionary=v.get("manifest",{}).get("stock",{})
	var mixed:bool=v.has("manifest")
	var goods:Array=cargo.keys() if mixed else [d.Returns.item(line,v)]
	var receipts:={}
	var left:=quota
	# Honour older reservations, incoming belt parcels and tank purity.
	var prior:Dictionary=d._reservations()
	for key in goods:
		var remaining:int=cargo[key] if mixed else v.load
		for site in d.stores(row.id,key):
			if row.platform!=0 and site!=row.platform:continue
			if left==0 or remaining==0:break
			var capacity:int=d._free(site,key,prior)
			var offered:=mini(left,mini(remaining,capacity))
			if offered<=0:continue
			var n:int=d.w.net.deposit(site,key,offered)
			if not n:continue
			remaining-=n
			left-=n
			v.load-=n
			receipts[key]=int(receipts.get(key,0))+n
		if mixed:
			if remaining:cargo[key]=remaining
			else:cargo.erase(key)
	if not receipts:return 0
	d.Mixed._receipt(d,line,receipts,back,v.load==0)
	if not v.load:
		v.erase("manifest")
		v.erase("return_item")
		d.Policy.clear(v)
	return quota-left

static func arrive(d,line:Dictionary,v:Dictionary)->void:
	var row:=upcoming(line,v)
	if not row:return
	v.s=row.at
	v.speed=0.
	v.draw=false
	v.wheel_kw=0.
	v.doors=row.id
	v.dwell=float(row.dwell)
	if d.w.get("districts") and d.w.districts.get("town") and d.w.districts.town.enabled(3):
		var district:int=d.w.districts.owner(row.id)
		if district and d.w.districts.town.enabled(3,district):v.dwell=maxf(3.,v.dwell-2.)
	row.visits+=1
	row.last=0
	var live:bool=d.w.works.power(row.id)
	if live:
		row.last=_deliver(d,line,v,row)
		row.delivered+=row.last
		if row.last and d.w.get("career"):d.w.career.record("rail_unloaded",row.last)
	row.serviced=live
	v.status="Doors open    /    "+d.label(row.id)
	d.rail.reset(v)

static func wait_here(d,line:Dictionary,v:Dictionary)->void:
	var row:=upcoming(line,v)
	v.status="%s   ·   %ds"%[d.label(row.id),ceili(v.dwell)]
	if not row.serviced:v.status+="   /   No power"
	elif row.last:v.status+="   /   %d delivered"%row.last
	v.dwell=maxf(0.,v.dwell-d.TICK)
	v.draw=false
	v.speed=0.
	v.wheel_kw=0.
	if v.dwell>.001 and not v.recall:return
	v.erase("doors")
	v.erase("dwell")
	v.next_call+=1
	v.status="Departing"

static func rows(d,b,line:Dictionary)->void:
	for row in line.get("calls",[]):
		var label:String=d.label(row.id)
		var detail:="Allow time for passengers to board in either direction. If this platform loses power, the cargo stays aboard and the timetable continues."
		if row.visits:detail+="\n\n%d visits   ·   %d delivered"%[row.visits,row.delivered]
		b.row("dwell/"+str(row.id),label,"Dwell    /    %d s"%row.dwell,detail,"Longer","Shorter","STOP")
		if line.get("mixed",{}).get("box",false) or (line.item=="" and not line.has("mixed")):continue
		var how:="Unload up to this many units from the passing train. Anything the platform cannot store continues to the terminus. Use 0 for a passenger stop only."
		for key:String in ["drop","collect"]:
			var direction:="Outbound" if key=="drop" else "Return"
			b.row(key+"/"+str(row.id),direction+" delivery","%d units at %s"%[row[key],label],how,"Raise","Lower",str(row[key]))
		var target:String="Any nearby store" if not row.platform else "Hold %03d"%row.platform
		b.row("platform/"+str(row.id),"Platform store",target,"Use powered storage within 22 m of "+label+". Existing bookings and incoming conveyors have priority. Both directions use the same assignment.","Next","Previous")

static func adjust(d,line:Dictionary,uid:int,cmd:String,back:bool)->String:
	for row in line.get("calls",[]):
		if row.id!=uid:continue
		var options:Array=DWELLS if cmd=="dwell" else [0]+holds(d,uid) if cmd=="platform" else DROPS
		if cmd=="platform" and options.size()==1 and row.platform==0:return "Build a store or tank within 22 m"
		var at:=options.find(row[cmd])
		if cmd=="platform":row[cmd]=options[posmod(at+(-1 if back else 1),options.size())] if at>=0 else 0
		else:row[cmd]=options[clampi(at+(-1 if back else 1),0,options.size()-1)]
		return ""
	return "Stop removed"
