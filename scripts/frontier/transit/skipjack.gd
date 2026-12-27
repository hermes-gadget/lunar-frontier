extends RefCounted
## The two pads and their common airspace are one launch authority. A
## committed flight owns both through the loaded return, even in blackout.
## Ownership is reconstructed from flight modes, never a second save list.
const Flight=preload("res://scripts/frontier/transit/ballistic.gd")
const FUELS:=["hydrogen_liquid","oxygen_liquid"]
const RATES:=[1.2,2.4,3.2,6.]
const ARM:=1.6
const GRACE:=8.
var d:Node
var pads:={}
var active:={}
var _claims:={}
var _checked:={}

func bind(owner:Node)->void:
	d=owner
	_checked.clear()
	sync()

func _hold(line:Dictionary,id:int)->void:
	pads[line.a]=id
	pads[line.b]=id
	active[id]=line

func sync()->void:
	pads.clear()
	active.clear()
	_claims.clear()
	for v:Dictionary in d.fleet.values():
		if v.mode=="home":continue
		var line:Dictionary=d.lines[v.line]
		if line.kind=="hopper":_hold(line,v.id)

func flight_conflict(zone:AABB)->String:
	for id:int in active:
		var line:Dictionary=active[id]
		if line.has("ballistic"):
			if not Flight.overlaps(line.ballistic,zone):continue
		else:
			# Older flights already paid for the return. Let those vehicles
			# finish their original arc before surveying the next departure.
			var hit:=false
			for i in range(1,line.path.size()):
				if zone.grow(3.).intersects_segment(line.path[i-1],line.path[i])!=null:
					hit=true
					break
			if not hit:continue
		return "Skipjack %d in flight · keep the landing corridor clear until it returns"%id
	return ""

func _first(a:Dictionary,b:Dictionary)->bool:
	var x:float=a.get("slot",INF)
	var y:float=b.get("slot",INF)
	return x<y or (x==y and a.id<b.id)

func order()->Array:
	sync()
	var ships:=[]
	for v:Dictionary in d.fleet.values():
		if d.lines[v.line].kind=="hopper":
			v.blocked=0
			ships.append(v)
	ships.sort_custom(_first)
	return ships

func _blocker(line:Dictionary,v:Dictionary)->int:
	if not v.has("slot"):v.slot=d.time
	var peer:=0
	for uid:int in [line.a,line.b]:
		if not peer:peer=pads.get(uid,_claims.get(uid,0))
		_claims.get_or_add(uid,v.id)
	if peer:return peer
	for id:int in active:
		var other:Dictionary=active[id]
		if other.has("ballistic") and Flight.shared(line.ballistic,other.ballistic):return id
	return 0

func _survey(line:Dictionary)->String:
	var w:Node=d.w
	var stamp:=[d.revision,w.works.revision,w.net.revision,w.geo.get("revision")]
	var entry:Dictionary=_checked.get(line.id,{})
	if entry.get("stamp")==stamp:return entry.error
	for other in active.values():
		if line.id==other.id:return "Wait for the active flight to return"
	var replacement:Dictionary=d.proposal(line.a,line.b)
	if replacement.error=="":line.merge(replacement,true)
	_checked[line.id]={"stamp":stamp,"error":replacement.error}
	return replacement.error

func cost(line:Dictionary,item:String,load:int=-1)->Dictionary:
	var payload:float=(d.capacity("hopper",item) if load<0 else load)*d.w.net.items[item].kg
	if not line.has("ballistic"):
		return {"pairs":maxi(1,ceili(line.length/3500.)),"kg":0.,"payload":payload,"kj":0.,"grid_kj":0.}
	return Flight.fuel(line.ballistic,payload)

func distribute()->void:
	for stop:Dictionary in d.stops.values():
		if stop.kind!="hopper":continue
		var m:Dictionary=d.w.net.machines[stop.id]
		var paid:float=m.get("charger_kj",0.)
		var id:int=stop.get("charging",0)
		if paid>0. and id in d.fleet:
			var car:Dictionary=d.fleet[id]
			car.pad_kj=float(car.get("pad_kj",0.))+paid*Flight.CHARGE_EFF
			car.grid_kj=float(car.get("grid_kj",0.))+paid
		m.charger_kj=0.
		stop.charging=0

func request(stop:Dictionary)->float:
	var kw:=0.
	var grid=d.w.net
	# One metered lead per launch pad. Vehicles can prepare in the bay
	# while another flight is away. No fuel leaves a tank until clearance.
	for v:Dictionary in d.fleet.values():
		if v.mode!="home" or v.recall or not v.load:continue
		var line:Dictionary=d.lines[v.line]
		if line.a!=stop.id or not line.enabled or not line.has("ballistic"):continue
		var need:float=cost(line,line.item,v.load).kj-v.get("pad_kj",0.)
		if need<=.001:continue
		kw=minf(stop.get("feed_kw",Flight.FEED_KW),need/(grid.TICK*Flight.CHARGE_EFF))
		stop.charging=v.id
		break
	grid.machines[stop.id].charger_kw=kw
	return kw

func _fuel_issue(line:Dictionary,pairs:int)->String:
	for kind:String in FUELS:
		var n:int=d.stock(line.a,kind)
		if n<pairs:return "%s · %d/%d at pad %d"%[d.w.item(kind),n,pairs,line.a]
	return ""

func _receiving_room(line:Dictionary)->int:
	var slots:=0
	for uid:int in d.stores(line.b,line.item):slots+=d.w.net.available_space(uid,line.item)
	return slots

func _start(line:Dictionary,v:Dictionary,back:bool)->void:
	v.mode="return" if back else "out"
	v.phase=0.
	v.last_phase=0.
	v.speed=0.
	v.departed=d.time
	v.ignition=ARM
	v.status="Return ignition" if back else "Launch committed"
	v.erase("slot")
	_hold(line,v.id)

func prepare(line:Dictionary,v:Dictionary)->void:
	var reason:=_survey(line)
	if reason!="":
		v.status=reason
		return
	var w:Node=d.w
	if not w.works.power(line.b):
		v.status="Power receiving pad %d"%line.b
		return
	var slots:=_receiving_room(line)
	if slots<v.load:
		v.status="Receiving depot · %d/%d free"%[slots,v.load]
		return
	var quote:=cost(line,line.item,v.load)
	var issue:=_fuel_issue(line,quote.pairs)
	if issue!="":
		v.status=issue
		return
	var ready:float=v.get("pad_kj",0.)
	if ready+.001<quote.kj:
		v.status="Conditioning · %.0f / %.0f kJ"%[ready,quote.kj]
		return
	for uid:int in [line.a,line.b]:
		var clearing:float=d.stops[uid].get("clear_at",0.)-d.time
		if clearing>0.:
			v.status="Clearing pad %d · %ds"%[uid,ceili(clearing)]
			return
		var delta:Vector3=w.actor.position-d.stops[uid].pos
		if delta.slide(Vector3.UP).length()<3.8 and absf(delta.y)<5.:
			v.status="Step off pad %d to launch"%uid
			return
	v.blocked=_blocker(line,v)
	if v.blocked:
		v.status="Launch hold · Skipjack %d"%v.blocked
		return
	# The two powered stock checks and both withdrawals run in one tick.
	# The manifest never uses loose propellant as cargo.
	for kind:String in FUELS:d._transfer(line.a,kind,quote.pairs,false)
	v.pad_kj=maxf(0.,ready-quote.kj)
	v.spent_kj=float(v.get("spent_kj",0.))+quote.kj
	v.paid_pairs=int(v.get("paid_pairs",0))+quote.pairs
	v.reserve=quote.pairs
	v.erase("abort")
	v.ground_time=0.
	line.next=d.time+line.interval
	_start(line,v,false)

func turnaround(line:Dictionary,v:Dictionary)->void:
	# A failed receiver cannot strand the vehicle. Keep the entire load
	# intact while waiting briefly for a powered depot, then return it.
	if v.timer>0.:
		v.timer=maxf(0.,v.timer-d.TICK)
		v.status="Touchdown checks · %ds"%ceili(v.timer)
		return
	if not v.recall and v.load>0:
		var live:bool=d.w.works.power(line.b)
		if live and _receiving_room(line)>=v.load:
			d.unload(line,v)
			v.timer=1.4
			return
		v.ground_time=float(v.get("ground_time",0.))+d.TICK
		if v.ground_time<GRACE:
			v.status=("%s · return in %ds"%["No power" if not live else "Free receiving depot",ceili(GRACE-v.ground_time)])
			return
		v.recall=true
		v.abort="Receiving pad offline" if not live else "Receiving depot full"
	_start(line,v,true)

func recover(line:Dictionary,v:Dictionary)->bool:
	if not v.get("recover",false):return false
	if v.load>0 and d.w.works.power(line.a):v.load-=d._transfer(line.a,line.item,v.load,true)
	if v.load:
		v.status="Returning cargo · free origin depot"
		return true
	v.recover=false
	v.recall=false
	return false

func travel(line:Dictionary,v:Dictionary)->bool:
	var back:bool=v.mode=="return"
	v.last_phase=v.phase
	if v.get("ignition",0.)>0.:
		v.ignition=maxf(0.,v.ignition-d.TICK)
		v.status=("Return" if back else "Launch")+" · %.1f s"%v.ignition
		return false
	v.phase=minf(1.,v.phase+d.TICK/line.duration)
	var progress:float=1.-v.phase if back else v.phase
	var f:float=progress*(line.path.size()-1)
	var i:=mini(floori(f),line.path.size()-2)
	v.s=lerpf(line.offsets[i],line.offsets[i+1],f-i)
	var time_left:float=(1.-v.phase)*line.duration
	var sub:="Coast"
	if line.has("ballistic"):
		var c:Dictionary=line.ballistic
		v.speed=Flight.velocity(c,progress*c.duration).length()
		if v.phase*c.duration<c.burn:sub="Ascent"
		elif time_left<c.burn:sub="Braking"
	else:v.speed=line.length/line.duration
	v.status="%s · %s · %ds"%["Return" if back else "Outbound",sub,ceili(time_left)]
	if v.phase<1.:return false
	if back:
		# The corridor opens at touchdown. Stowing the arriving craft
		# takes the same four seconds as the home dock cycle.
		d.stops[line.a].clear_at=d.time+4.
		v.recover=v.load>0
		v.reserve=0
	return true

func seconds(line:Dictionary,v:Dictionary,alpha:float)->float:
	if v.mode=="home":return 0.
	if v.mode=="away":return line.duration
	var phase:=lerpf(v.get("last_phase",v.phase),v.phase,alpha)
	return (1.-phase if v.mode=="return" else phase)*line.duration

func pose(line:Dictionary,v:Dictionary,alpha:float)->Transform3D:
	var t:=seconds(line,v,alpha)
	var c:Dictionary=line.ballistic
	return Transform3D(Flight.attitude(c,t),Flight.position(c,t))
