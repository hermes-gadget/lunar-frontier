extends RefCounted
## Local telemetry. Read all probes before the first machine prepares a
## batch. Never issue a command to the observed site or draw from its stock.
const Rules:=preload("res://scripts/frontier/industry/load_rules.gd")
const REACH:=250.
const LIMIT:=4
const KIND:=["stock","space","temperature","charge","power","running","trip"]
const TITLES:=["Stored units","Free slots","Drive temperature","Battery charge","Has power","Working","Thermal trip"]
const BOUNDS:=[9999,2400,120,100,1,1,1]
const UNITS:=[" units"," slots"," °C","%","","",""]
const MODES:=["All","Any"]

static func supported(m:Dictionary)->bool:
	return m.get("recipe","")!="" and m.kind in Rules.APPLIES

static func sources(net,m:Dictionary)->Array:
	var ids:=[m.id]
	var other:=[]
	for r:Dictionary in net.machines.values():
		if r.id==m.id or r.pos.distance_squared_to(m.pos)>REACH*REACH:continue
		other.append(r.id)
	other.sort_custom(func(a,b):
		var p:float=net.machines[a].pos.distance_squared_to(m.pos)
		var q:float=net.machines[b].pos.distance_squared_to(m.pos)
		return a<b if p==q else p<q)
	ids.append_array(other)
	return ids

static func default_rule(m:Dictionary)->Dictionary:
	return {"source":m.id,"signal":"temperature","part":"","threshold":75,"above":false}

static func check(m:Dictionary,items:Dictionary)->bool:
	if not m.has("interlock"):return true
	var user=m.interlock
	if not user is Dictionary or not supported(m):return false
	if user.get("mode") not in MODES or not user.get("active") is bool:return false
	var rules=user.get("rules")
	if not rules is Array or not rules.size() in range(1,LIMIT+1):return false
	for row in rules:
		if not row is Dictionary or row.get("signal") not in KIND:return false
		if not row.get("source") is int or row.source<=0 or not row.get("above") is bool:return false
		if not row.get("threshold") is int or row.threshold<1 or row.threshold>BOUNDS[KIND.find(row.signal)]:return false
		if not row.get("part") is String or (row.part!="" and (row.signal!="stock" or row.part not in items)):return false
	return true

static func read(net,m:Dictionary,row:Dictionary)->Dictionary:
	var source:Dictionary=net.machines.get(row.source,{})
	if source.is_empty():return {"ok":false,"error":"Sensor removed"}
	if m.pos.distance_squared_to(source.pos)>REACH*REACH:return {"ok":false,"error":"Outside 250 m"}
	var value:=0.
	match row.signal:
		"stock":
			value=net.total(source.stock) if row.part=="" else source.stock.get(row.part,0)
		"space":
			if source.capacity==0:return {"ok":false,"error":"No storage"}
			if net.Holds.owns(source):value=net.Holds.ledger(net,row.source).free
			else:value=net.manual_buffer(row.source).free
		"temperature":value=source.heat
		"charge":
			if source.kind not in net.Grid.STORAGE:return {"ok":false,"error":"Choose a bank"}
			value=100.*source.charge/net.Grid.STORAGE[source.kind][0]
		"power":value=float(source.powered)
		"running":value=float(source.running)
		"trip":value=float(source.tripped)
	return {"ok":(value>=row.threshold)==row.above,"value":value}

static func describe(row:Dictionary)->String:
	var index:=KIND.find(row.signal)
	if BOUNDS[index]==1:return TITLES[index]+("   ·   yes" if row.above else "   ·   no")
	return TITLES[index]+(" ≥ " if row.above else " < ")+str(row.threshold)+UNITS[index]

static func report(net,m:Dictionary,user:Dictionary)->Dictionary:
	var passed:=0
	var errors:=0
	var why:=""
	var probes:=[]
	for row in user.rules:
		var r:=read(net,m,row)
		probes.append(r)
		if r.ok:passed+=1
		if r.has("error"):errors+=1
		if not r.ok and (why.is_empty() or r.has("error")):
			why="%03d   ·   "%row.source+str(r.get("error",describe(row)))
	var ready:bool=errors==0 and (passed>0 if user.mode=="Any" else passed==user.rules.size())
	return {"ok":ready,"passed":passed,"readings":probes,"error":"" if ready else why}

static func apply(net,id:int,plan:Dictionary,era:int)->String:
	if id not in net.machines:return "No machine"
	var m:Dictionary=net.machines[id]
	if plan.is_empty():
		m.erase("interlock")
		m.erase("signal_hold")
	elif era<3 or not supported(m):return "Available at Water and Air"
	else:
		var copy:=m.duplicate()
		copy.interlock=plan
		if not check(copy,net.items):return "Check each signal and threshold"
		if plan.active:
			for row in plan.rules:
				var r:=read(net,m,row)
				if r.has("error"):return r.error
		m.interlock=plan.duplicate(true)
		m.erase("signal_hold")
	net.revision+=1
	return ""

static func sample(net,m:Dictionary)->void:
	m.erase("signal_hold")
	if not m.interlock.active or net.refuge_recipes.has(m.id) or net.held.has(m.id):return
	# Finish paid batches. The next start is evaluated at its own tick.
	if m.progress>0. or not m.batch.is_empty():return
	var verdict:=report(net,m,m.interlock)
	if not verdict.ok:m.signal_hold="Signal   ·   "+verdict.error
