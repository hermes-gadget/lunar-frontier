extends RefCounted
## Follow one pad to one physical handover. This is an observer. Ground
## service in Spaceport remains the only writer of a flight manifest.
const Trace:=preload("res://scripts/frontier/industry/input_trace.gd")
const INTERVAL:=1800
const STALL:=90.
const LABEL:={"tanker":"Tanker","oxygen_liquid":"Liquid oxygen","hydrogen_liquid":"Liquid hydrogen"}
var pad:=0
var target:=""
var _last_change:=0.
var _inspect:=0.
var _sample:=[]

static func stage(port,id:int)->String:
	if id not in port.manifests:return "removed"
	if port.in_flight() or port.carrier(id) or port._block(id)!="":return "ground"
	if port.clear_needed(id):return "unpaid"
	var m:Dictionary=port.manifests[id]
	var repeat_check:bool=port._second() and not m.reloaded
	if not port.loaded(id) or repeat_check:
		if not m.automatic and (not m.loading or port._second()):return "controls"
		if not m.stock.has("tanker"):return "tanker"
		return "verify" if port.loaded(id) else "fuel"
	if not port.w.sandbox and port.flights>0:
		if port._crew_hold()!="":
			var careers=port.w.career
			if port._deliveries()==2 and careers.era>=8 and careers.staff_ok and careers.crew>=3:return "crew"
			return "support"
	return "ground" if port._launch_hold(id) else "ready"

static func stage_label(next:String)->String:
	return {"removed":"Pad removed","ground":"Launch hold","unpaid":"Remove free supplies","controls":"Service off","tanker":"Install flight set",
		"fuel":"Fill both tanks","verify":"Recheck load","crew":"Sustain crew","support":"Crew hold","ready":"Ready for launch"}.get(next,"")

static func watchable(next:String)->bool:
	return next in ["tanker","fuel","verify","crew"]

static func _ahead(net,site:int,key:String)->int:
	var before:=0
	for job in net.machines[site].jobs:
		if key in net.recipes[job.recipe].outputs:return before
		before+=1
	return -1

static func _backpressure(route:Dictionary)->bool:
	return route.why in ["Depot full","Buffer full","Intake limit"]

static func _priority(route:Dictionary)->int:
	# An emptying depot can still serve the flight. Several depot routes
	# to the same queued cell can otherwise tie with a closed branch.
	var penalty:=10 if route.rank>=5 and not _backpressure(route) else 0
	return (route.rank+penalty)*1000+mini(route.path.size(),999)

static func shared_loader(port,id:int,key:String,stores:Array)->int:
	# A pad never owns unpumped stock. Report an enabled neighbour even
	# during a ground hold, before the hall comes back and both can draw.
	if port.free_load() or port.manifests.size()<2:return 0
	var target:int=port.PARTS[key]
	if port.manifests[id].stock.get(key,0)>=target:return 0
	for other:int in port.manifests:
		if other==id or port.carrier(other) or port.clear_needed(other):continue
		var job:Dictionary=port.manifests[other]
		if not job.automatic and (not job.loading or port._second()):continue
		if job.stock.get(key,0)>=target:continue
		for store:Dictionary in stores:
			if store.stock.get(key,0)<=0 or not port.w.works.power(store.id):continue
			if port.stations[other].pos.distance_to(store.pos)<=port.RANGE:return other
	return 0

static func sharing_note(other:int)->String:
	return "Shared with pad %03d. Pause its loader to give this pad priority. Cargo already aboard stays there."%other

## Compare all connected feeds. Keep goods behind open breakers out
## of the ready column, even in the same yard.
static func supply(port,id:int,key:String,stores:Array)->Dictionary:
	var w:Node=port.w
	var net=w.net
	var installed:int=port.manifests[id].stock.get(key,0)
	var required:int=port.PARTS[key]
	var available:=0
	var offline:=0
	var fault:=0
	var stockist:=0
	var trace:={}
	var sink:=0
	for m in stores:
		if not net.accepts(m,key):continue
		var units:int=m.stock.get(key,0)
		if not w.works.power(m.id):
			offline+=units
			if units:fault=m.id
			continue
		available+=units
		if units:stockist=m.id
		if installed+available>=required or port.free_load():continue
		var route:Dictionary=Trace.find(net,m.id,key)
		if not route.get("focus",0):continue
		if trace.is_empty() or _priority(route)<_priority(trace):
			trace=route
			sink=m.id
	var missing:=0 if port.free_load() else maxi(0,required-installed-available)
	var focus:=0
	var advice:=""
	var ahead:=-1
	var other:=shared_loader(port,id,key,stores) if available else 0
	if port.clear_needed(id):
		advice="Remove free supplies in Operations. Keep paid supplies and load the balance from powered local stores."
	elif port.carrier(id):
		advice="Stowed with Harrier. Unberth Oriole to use this pad."
	elif installed>=required:
		advice="On board. This load stays with pad %03d until launch."%id
	elif port.free_load():
		advice="Unlimited materials. Service facilities still need power."
	elif not missing:
		focus=stockist
		if other:
			advice=sharing_note(other)
		else:
			advice="Enough stock within 110 m. "
			advice+="The set loads first." if key=="tanker" else "Transfer starts once the flight set is installed."
	elif offline>0 and (offline>=missing or trace.get("rank",99)>3):
		focus=fault
		advice="%d in unpowered stores. Check power at %03d."%[offline,fault]
	elif trace:
		focus=trace.focus
		var machine:Dictionary=net.machines[trace.source]
		ahead=_ahead(net,machine.id,key)
		var title:="%s %03d"%[w.works.site_name(focus),focus]
		if trace.rank==0:
			advice="%d in transit to %03d. Next arrival in %d s."%[trace.count,sink,ceili(trace.eta)]
		elif trace.rank==1:
			advice="%s has %d ready to send to %03d."%[title,trace.count,sink]
		elif trace.rank<5 and ahead>0:
			advice="%s has %d %s ahead of this load."%[title,ahead,"order" if ahead==1 else "orders"]
		elif trace.rank>=20 and trace.why=="Waiting for cargo":
			advice="%s has no order for this cargo. Feed %03d."%[title,sink]
		else:
			advice="%s   /   %s. Delivery to %03d."%[title,trace.why,sink]
	else:
		advice="Deliver %d to a powered %s within 110 m."%[missing,"depot" if key=="tanker" else "reservoir"]
	if missing and other:advice+=" Stock shared with pad %03d."%other
	return {"key":key,"installed":installed,"required":required,"ready":available,"offline":offline,"missing":missing,"shared":other,
		"focus":focus,"trace":trace,"sink":sink,"ahead":ahead,"advice":advice}

static func manifest(port,id:int)->Dictionary:
	var board:={}
	if id not in port.manifests:return board
	var sources:Array=port._sources(id,true)
	for key:String in port.PARTS:board[key]=supply(port,id,key,sources)
	return board

func begin(port,id:int,goal:String)->bool:
	if not watchable(goal) or stage(port,id)!=goal:return false
	pad=id
	target=goal
	_last_change=port.w.elapsed
	_inspect=_last_change
	_sample.clear()
	return true

## Look upstream only through the chosen route and the current job's
## missing inputs. A permanently running mine elsewhere cannot keep a
## stopped flight order alive. Account for travel on long connections.
static func _feed(net,trace:Dictionary,sample:Array,seen:Dictionary)->void:
	var pending:=[trace]
	while pending:
		var line:Dictionary=pending.pop_back()
		var uid:int=line.get("source",0)
		# A full depot can clear as earlier orders consume stock. Include
		# their actual tools through backpressure, never through a closed
		# gate, incompatible filter or a branch with no production.
		if not uid or line.rank>=20:continue
		if line.rank>=5 and not _backpressure(line):continue
		if line.rank==0:
			sample.append([line.path,line.count,ceili(line.eta)])
		if seen.has(uid):continue
		seen[uid]=true
		var m:Dictionary=net.machines[uid]
		sample.append([uid,m.recipe,m.completed,m.progress])
		if not m.recipe or not m.batch.is_empty():continue
		var due:=Trace.cycle(net,m)
		for key in due.gap.keys()+due.pending.keys():
			sample.append([uid,key,m.stock.get(key,0)])
			pending.append(Trace.find(net,uid,key))

func check(port)->String:
	if pad not in port.manifests:return "Selected pad removed"
	var m:Dictionary=port.manifests[pad]
	match target:
		"tanker":
			if m.stock.has("tanker"):return "Installed"
		"fuel":
			if port.loaded(pad):return "Loaded"
		"verify":
			if m.reloaded:return "Cleared"
		"crew":
			if port._crew_hold()=="":return "Cleared"
	var now:float=port.w.elapsed
	if now<_inspect:return ""
	_inspect=now+5.
	var next:=stage(port,pad)
	if next!=target:
		if next=="ground":return port._launch_hold(pad)
		if next=="support":return port._crew_hold()
		return stage_label(next)
	if target=="crew":return ""
	var sample:=[]
	var seen:={}
	var stores:Array=port._sources(pad,true)
	var waiting:=""
	for key:String in port.PARTS:
		if (key=="tanker")!=(target=="tanker"):continue
		var item:=supply(port,pad,key,stores)
		if item.installed==item.required:continue
		sample.append([key,item.installed,mini(item.ready,item.required)])
		if not waiting:waiting=LABEL[key]
		_feed(port.w.net,item.trace,sample,seen)
	if sample!=_sample:
		_sample=sample
		_last_change=now
	if now-_last_change>=STALL:return "%s   /   No progress in 90 s. Check Service watch."%waiting
	return ""
