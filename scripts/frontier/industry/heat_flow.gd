extends RefCounted
## Water jacket and counterflow plate stack. Units are actual grid kJ
## captured on a paid drive tick. The item name alone has no heat value.
const PUMP_KW:=.2
const CYCLE:=20.
const TRANSFER_KW:=3.2
const MAX_KJ:=CYCLE*TRANSFER_KW
const ASSIST_KW:=1.5
const TRAY_KW:=.15
const WATER:="warm_water"
const SOURCES:=["smelter","cold","separator","chemical","electrolyser","bore","assembler","purifier","press",
	"mill","foundry","machine_shop","reclaimer","pressure_shop","autoclave","cleanroom","coachworks","shipworks"]
const TRAYS:=["smelter","press","purifier","mill","foundry","reclaimer"]


static func jacket(m:Dictionary,enabled:bool)->void:
	if not m.has("jacket"):
		m.jacket={"enabled":false,"seconds":0.,"heat":0.,"total":0.,"flow":0.,"returned":0}
	m.jacket.enabled=enabled
	m.jacket.flow=0.


static func _bounded(v:Variant,limit:float)->bool:
	return v is float and is_finite(v) and v>=0. and v<=limit+.0000001


static func valid(m:Dictionary)->bool:
	if m.has("jacket"):
		if m.get("kind") not in SOURCES or not m.jacket is Dictionary:return false
		var j:Dictionary=m.jacket
		if not j.get("enabled") is bool or not j.get("returned") is int or j.returned<0:return false
		if not _bounded(j.get("seconds"),CYCLE) or not _bounded(j.get("heat"),j.seconds*TRANSFER_KW):return false
		if not _bounded(j.get("flow"),TRANSFER_KW) or not _bounded(j.get("total"),INF):return false
	if m.has("sieve") and (m.get("kind") not in TRAYS or not m.sieve is bool):return false
	if m.has("fines") and (not m.has("sieve") or not _bounded(m.fines,1.)):return false
	if m.has("water_kj"):
		if not m.get("stock") is Dictionary or not m.stock.get(WATER,0) is int:return false
		if not _bounded(m.water_kj,m.stock.get(WATER,0)*MAX_KJ):return false
	if m.has("batch_kj"):
		if not m.get("batch") is Dictionary or not _bounded(m.batch_kj,MAX_KJ if m.batch.has(WATER) else 0.):return false
	for key in ["used_kj","rejected_kj"]:
		if m.has(key) and not _bounded(m[key],INF):return false
	return true


static func per_unit(m:Dictionary)->float:
	# A reservoir mixes all incoming heat. A fresh or hand-carried
	# parcel therefore dilutes the average instead of creating energy.
	var count:int=m.get("stock",{}).get(WATER,0)
	return m.get("water_kj",0.)/count if count else 0.


static func remove(m:Dictionary,n:int)->void:
	if n<=0 or not m.has("water_kj"):return
	m.water_kj=maxf(0.,m.water_kj-per_unit(m)*n) if n<m.stock.get(WATER,0) else 0.


static func receive(m:Dictionary,kj:float)->void:
	if kj>0.:m.water_kj=m.get("water_kj",0.)+kj


static func start(m:Dictionary)->void:
	if m.batch.has(WATER):m.batch_kj=per_unit(m)
	if m.has("sieve"):m.fines=0.


static func cancel(m:Dictionary)->void:
	if m.has("batch_kj"):
		receive(m,m.batch_kj)
		m.erase("batch_kj")
	if m.has("fines"):m.fines=0.


static func _flow(net:RefCounted,m:Dictionary,r:Dictionary,kw:float)->float:
	if not m.jacket.enabled or m.cooling>0. or kw<=4.:return 0.
	# Process water takes precedence. Never evaporate an input promised
	# to an electrolyser's own next batch or fill its last output slot.
	var keep:int=r.inputs.get("water",0)
	if m.limited:keep=net._queue_cost(m).get("water",0)
	if m.stock.get("water",0)<=keep or m.stock.get(WATER,0)>=2:return 0.
	return minf(TRANSFER_KW,kw-4.)


static func price(net:RefCounted,m:Dictionary,r:Dictionary,kw:float,dt:float)->float:
	if m.has("jacket") and _flow(net,m,r,kw)>0.:kw+=PUMP_KW
	if m.get("sieve",false) and r.waste_kg>0.:kw+=TRAY_KW
	if r.id=="counterflow":
		var kj:float=m.get("batch_kj",per_unit(m))
		kw-=minf(minf(kj/dt,ASSIST_KW),kw*.7)
	return kw


static func tick(net:RefCounted,m:Dictionary,dt:float)->void:
	if m.has("water_kj") and m.water_kj>0.:
		# A powered tank insulates stored heat better than a hot outlet.
		var retention:=.99985 if m.kind=="tank" and m.powered else .998
		m.water_kj*=pow(retention,dt)
	if not m.has("jacket"):return
	var j:Dictionary=m.jacket
	j.flow=0.
	if m.powered and m.kw>4. and m.recipe!="":
		j.flow=_flow(net,m,net.recipes[m.recipe],net.nominal_kw(m))
	if j.flow<=0.:
		if j.heat>0.:j.heat*=pow(.998,dt)
		return
	j.seconds+=dt
	j.heat+=j.flow*dt
	j.total+=j.flow*dt
	if j.seconds<CYCLE:return
	net.withdraw(m.id,"water",1)
	m.stock[WATER]=int(m.stock.get(WATER,0))+1
	receive(m,j.heat)
	j.seconds=0.
	j.heat=0.
	j.returned+=1


static func work(m:Dictionary,r:Dictionary,nominal:float,fraction:float,dt:float)->void:
	if r.id=="counterflow":
		var paid:=minf(m.batch_kj,maxf(0.,nominal-m.kw)*dt)
		m.batch_kj-=paid
		m.used_kj=m.get("used_kj",0.)+paid
	if m.get("sieve",false) and r.waste_kg>0.:
		# Refractory inclusions already claim their share of the waste.
		var free:float=r.waste_kg*maxf(0.,1.-.25*m.recovery)
		m.fines=minf(1.,m.fines+fraction*free)


static func finish(m:Dictionary,out:Dictionary,room:int)->void:
	if m.has("batch_kj"):
		if m.kind=="district_heat":
			var thermal:=preload("res://scripts/frontier/industry/utilities.gd")
			var stored:=minf(thermal.HEAT_CAP-m.get("hot_kj",0.),m.batch_kj*(.95 if m.get("reclaimed",false) else .82))
			m.hot_kj=m.get("hot_kj",0.)+stored
			m.batch_kj-=stored
		m.rejected_kj=m.get("rejected_kj",0.)+m.batch_kj
		m.erase("batch_kj")
	if m.has("fines"):
		if room>0 and m.fines>=.999999:out.mineral_fines=1
		m.fines=0.
