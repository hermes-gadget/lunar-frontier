extends RefCounted
## One compressed sample per minute on each production meter, up to half
## an hour. Traces remain true through paused drives and long time steps.
const KEEP:=30
const SAMPLES:=120
const STATES:=7

static func minute(m:Dictionary)->void:
	var ring:Dictionary=m.meter
	if ring.head!=0 or ring.size!=SAMPLES:return
	var totals:=PackedInt32Array()
	totals.resize(STATES)
	var counts:={}
	var kj:=0.
	var peak:=-100.
	for i in SAMPLES:
		var cell:=i*6
		totals[int(ring.values[cell])]+=1
		kj+=ring.values[cell+1]
		peak=maxf(peak,ring.values[cell+5])
		if ring.values[cell+2]>0:
			var k:String=ring.parts[i]
			counts[k]=counts.get(k,0)+int(ring.values[cell+2])
	var record:Array=m.get_or_add("logbook",[])
	if record.size()==KEEP:record.pop_front()
	record.append({"states":totals,"output":counts,"wh":kj/3.6,"peak":peak})

static func valid(m:Dictionary,items:Dictionary)->bool:
	if not m.has("logbook"):return true
	if not m.logbook is Array or m.logbook.size()>KEEP or m.get("recipe","")=="":return false
	for row in m.logbook:
		if not row is Dictionary or not row.get("states") is PackedInt32Array or row.states.size()!=STATES:return false
		for key in ["wh","peak"]:
			if not row.get(key) is float or not is_finite(row[key]):return false
		if row.wh<0. or not row.get("output") is Dictionary:return false
		var n:=0
		for x in row.states:
			if x<0:return false
			n+=x
		if n!=SAMPLES:return false
		for k in row.output:
			if not k is String or k not in items or not row.output[k] is int or row.output[k]<1:return false
	return true

static func summary(m:Dictionary,minutes:int)->Dictionary:
	var record:Array=m.get("logbook",[])
	var span:=mini(record.size(),minutes)
	var totals:=PackedInt32Array()
	totals.resize(STATES)
	var items:={}
	var wh:=0.
	var peak:=-100.
	var bars:=[]
	for i in range(record.size()-span,record.size()):
		var row:Dictionary=record[i]
		for j in STATES:totals[j]+=row.states[j]
		for k in row.output:items[k]=items.get(k,0)+row.output[k]
		wh+=row.wh
		peak=maxf(peak,row.peak)
		bars.append(row.states)
	var reason:=0
	for j in range(2,STATES):
		if totals[j]>totals[reason]:reason=j
	return {"minutes":span,"wh":wh,"peak":peak,"states":totals,"units":items,"bars":bars,
		"working":100.*totals[1]/maxi(1,span*SAMPLES),"reason":reason if totals[reason]>0 else -1}
