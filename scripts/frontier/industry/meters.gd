extends RefCounted
## Meter a single drive, after dispatch and before movement. Moving or
## manually adding stock can never earn production credit. Times use the
## fixed colony clock even when long catch-up intervals are subdivided.
const Recorder:=preload("res://scripts/frontier/industry/recorder.gd")
const WINDOW:=120
const STEP:=.5
const DURATION:=300.
const STRIDE:=6
enum {IDLE, RUN, STARVED, BLOCKED, SHED, HOT, HELD}
const LABELS:=["Idle","Working","Waiting for input","Output blocked","Power cut","Too hot","On hold"]


static func _empty()->Dictionary:
	var values:=PackedFloat32Array()
	values.resize(STRIDE*WINDOW)
	var parts:=PackedStringArray()
	parts.resize(WINDOW)
	return {"head":0,"size":0,"values":values,"parts":parts}


static func _mass(net,goods:Dictionary)->float:
	var kg:=0.
	for key:String in goods:kg+=float(net.items[key].kg)*goods[key]
	return kg


static func _state(net,m:Dictionary,finished:bool)->int:
	if m.running or finished:return RUN
	if net.held.has(m.id) or m.has("signal_hold") or m.get("stock_hold","")!="" or m.get("hold_reason","")!="":return HELD
	if m.tripped:return HOT
	if not m.enabled or not m.commissioned or (m.limited and m.jobs.is_empty()):return IDLE
	if not m.powered:return SHED
	if m.status=="Output blocked":return BLOCKED
	if m.status.begins_with("Needs "):return STARVED
	return IDLE


static func sample(net,m:Dictionary,recipe:String,retained:float)->void:
	if not m.has("meter"):m.meter=_empty()
	var ring:Dictionary=m.meter
	var slot:int=ring.head
	var i:=slot*STRIDE
	var rule:Dictionary=net.recipes[recipe]
	var product:String=rule.outputs.keys()[0]
	var out:Dictionary=m.get("_meter_output",{})
	var kj:float=m.get("served_last",0.)*STEP
	var units:int=out.get(product,0)
	var feed:=0.
	var mass:=0.
	# Material left in the separator is recovered during this batch.
	# Releasing it later must not count the same kilogram a second time.
	var balance:float=m.residue.get(recipe,0.)-retained
	if balance!=0. and not ring.has("balance"):
		ring.balance=PackedFloat32Array()
		ring.balance.resize(WINDOW)
	if ring.has("balance"):ring.balance[slot]=balance
	if units:
		feed=_mass(net,rule.inputs)
		mass=_mass(net,out)
		m.erase("_meter_output")
	var v:PackedFloat32Array=ring.values
	v[i]=_state(net,m,units>0)
	v[i+1]=kj
	v[i+2]=units
	v[i+3]=feed
	v[i+4]=mass
	v[i+5]=m.heat
	ring.parts[slot]=product
	ring.head=(slot+1)%WINDOW
	ring.size=mini(ring.size+1,WINDOW)
	if ring.head==0:Recorder.minute(m)
	if m.has("trial") and m.trial.state in ["armed","active"]:
		_advance(m,product,units,kj,feed,mass+balance,recipe,retained)


static func read(net,m:Dictionary)->Dictionary:
	if m.get("recipe","")=="":return {}
	var rule:Dictionary=net.recipes[m.recipe]
	var part:String=rule.outputs.keys()[0]
	var cap:float=60.*rule.outputs[part]/net.cycle_seconds(m)
	var seconds:=0.
	var units:=0
	var kj:=0.
	var feed:=0.
	var mass:=0.
	var balance:=0.
	var peak:float=m.heat
	var history:=PackedByteArray()
	var events:=PackedInt32Array()
	var times:=PackedFloat32Array()
	times.resize(LABELS.size())
	if m.has("meter"):
		var ring:Dictionary=m.meter
		var values:PackedFloat32Array=ring.values
		for n in ring.size:
			var slot:int=(ring.head+WINDOW-ring.size+n)%WINDOW
			var i:=slot*STRIDE
			var code:=int(values[i])
			times[code]+=STEP
			history.append(code)
			peak=maxf(peak,values[i+5])
			seconds+=STEP
			# A switch in a sequenced line remains visible in the strip.
			# Attribute paid drive energy only to its corresponding part.
			if ring.parts[slot]!=part:continue
			kj+=values[i+1]
			if values[i+2]>0.:events.append(n)
			units+=int(values[i+2])
			feed+=values[i+3]
			mass+=values[i+4]
			if ring.has("balance"):balance+=ring.balance[slot]
	var power:float=m.get("served_last",0.)
	var jacket:float=m.get("jacket",{}).get("flow",0.)
	return {"product":part,"rated":cap,"units":units,"seconds":seconds,"history":history,"events":events,
		"rate":60.*units/seconds if seconds>0. else 0.,"working":times[RUN],"starved":times[STARVED],
		"blocked":times[BLOCKED],"held":times[HELD],"shed":times[SHED],"hot":times[HOT],"idle":times[IDLE],
		"heat":m.heat,"peak":peak,"cooling":maxf(0.,power-4.-jacket),"jacket_kw":jacket,
		"power":power,"kj":kj,"unit_wh":kj/3.6/units if units else 0.,"output_kg":mass,"input_kg":feed,
		"retained_kg":balance,"loss_kg":maxf(0.,feed-mass-balance),"yield_pct":100.*(mass+balance)/feed if feed>0. else 0.}


static func arm(net,m:Dictionary,target:int)->String:
	if m.get("recipe","")=="":return "Select a process first"
	if target<0 or target>9999:return "Choose a target from 0 to 9999"
	if m.get("trial",{}).get("state","") in ["armed","active"]:return "Trial already in progress"
	var product:String=net.recipes[m.recipe].outputs.keys()[0]
	# Never score a nearly finished batch for a fraction of its power.
	m.trial={"product":product,"target":target,"state":"armed" if m.progress>0. else "active",
		"seconds":0.,"units":0,"kj":0.,"feed":0.,"mass":0.}
	return ""


static func _advance(m:Dictionary,product:String,units:int,kj:float,feed:float,mass:float,recipe:String,retained:float)->void:
	var t:Dictionary=m.trial
	if product!=t.product:
		t.state="changed"
		return
	if t.state=="armed":
		if m.progress==0.:t.state="active"
		return
	t.seconds+=STEP
	if units>0 and (retained>0. or m.residue.has(recipe)):
		# A recipe can retain up to one parcel. Withhold a bonus made
		# from pre-trial credit until the original balance is replenished.
		var opening:Dictionary=t.get_or_add("opening",{})
		var start:float=opening.get_or_add(recipe,retained)
		var left:float=m.residue.get(recipe,0.)
		units+=int(retained+.0000001<start)-int(left+.0000001<start)
	t.units+=units
	t.kj+=kj
	t.feed+=feed
	t.mass+=mass
	if t.seconds<DURATION:return
	t.state="complete" if t.units>=maxi(1,t.target) else "missed"
	if t.state!="complete":return
	# Compare only this station, product and target over five full minutes.
	# Track the best in each discipline, allowing different configurations.
	if not m.has("bests"):m.bests={}
	var key:=trial_key(t.product,t.target)
	var row:Dictionary=m.bests.get(key,{"units":0,"unit_wh":INF,"yield_pct":0.})
	row.units=maxi(row.units,t.units)
	row.unit_wh=minf(row.unit_wh,t.kj/3.6/t.units)
	if t.feed>0.:row.yield_pct=maxf(row.yield_pct,100.*t.mass/t.feed)
	m.bests[key]=row


static func trial_key(product:String,target:int)->String:
	return product+"/"+str(target)


static func _num(value:Variant,limit:=INF)->bool:
	return value is float and is_finite(value) and value>=0. and value<=limit


static func _int(value:Variant,limit:=2147483647)->bool:
	return value is int and value>=0 and value<=limit


static func valid(m:Dictionary,items:Dictionary,recipes:Dictionary)->bool:
	if not Recorder.valid(m,items):return false
	if m.has("_meter_output"):return false
	if m.has("meter"):
		if not m.meter is Dictionary:return false
		var ring:Dictionary=m.meter
		if not _int(ring.get("head"),WINDOW-1) or not _int(ring.get("size"),WINDOW):return false
		if ring.size<WINDOW and ring.size!=ring.head:return false
		if not ring.get("values") is PackedFloat32Array or ring.values.size()!=WINDOW*STRIDE:return false
		if not ring.get("parts") is PackedStringArray or ring.parts.size()!=WINDOW:return false
		var values:PackedFloat32Array=ring.values
		if ring.has("balance"):
			if not ring.balance is PackedFloat32Array or ring.balance.size()!=WINDOW:return false
			for kg:float in ring.balance:
				if not is_finite(kg):return false
		for slot:int in ring.size:
			if ring.parts[slot] not in items:return false
			if ring.has("balance") and absf(ring.balance[slot])>items[ring.parts[slot]].kg+.00001:return false
			var i:=slot*STRIDE
			if values[i]>=LABELS.size() or values[i]!=floorf(values[i]) or values[i+2]!=floorf(values[i+2]):return false
			for j in STRIDE:
				if not _num(values[i+j]):return false
	if m.has("trial"):
		if not m.trial is Dictionary:return false
		var t:Dictionary=m.trial
		if t.get("product") not in items or not _int(t.get("target"),9999):return false
		if t.get("state") not in ["armed","active","changed","complete","missed"]:return false
		if t.has("opening"):
			if not t.opening is Dictionary:return false
			for key in t.opening:
				if key not in recipes or recipes[key].outputs.keys()[0]!=t.product:return false
				if not _num(t.opening[key],items[t.product].kg):return false
		if not _num(t.get("seconds"),DURATION) or fmod(t.seconds,STEP)!=0.:return false
		if (t.state in ["complete","missed"])!=(t.seconds==DURATION):return false
		if not _int(t.get("units")) or not _num(t.get("kj")) or not _num(t.get("feed")) or not _num(t.get("mass")):return false
	if m.has("bests"):
		if not m.bests is Dictionary:return false
		for key in m.bests:
			if not key is String or key.get_slice("/",0) not in items or not key.get_slice("/",1).is_valid_int():return false
			if not m.bests[key] is Dictionary:return false
			var row:Dictionary=m.bests[key]
			if not _int(row.get("units")) or row.units==0 or not _num(row.get("unit_wh")) or not _num(row.get("yield_pct")):return false
	return true
