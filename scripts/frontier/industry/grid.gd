extends RefCounted
## Bus dispatch. Each connected load draws along available paths to actual
## sources. Link capacities are shared and line losses are paid at the source.
const CYCLE:=2160.
const EVENT_AT:=1860.
const EVENT_DURATION:=90.
const STORAGE:={"battery":[1.4,6.,6.,.94],"thermal":[6.,8.,9.,.71],"iris":[1.4,16.,16.,.82]}
const SOURCES:=["solar","tracking","fission","receiver","iris"]
const FLUX:=180. # kJ of recoverable electricity per oxygen/hydrogen pair
var networks:={}
var _paths:={}
var _wires:={}
var _revision:=-1
var _graph:={}
var _state:={}
var _sequence:=[]
var _supply:={}
var _generation:={}
var _drawn:={}
# Kestrel plugs into one reserve bank at a time. Charge after normal
# production and backup storage. Drawing down the bank is opt-in.
const SHORE_EFFICIENCY:=.94
var plug:=0
var draw_reserve:=false
var shore_need:=0.
var shore_kwh:=0.
var shore_kw:=0.
var backup_need:={}
var backup_kj:={}


func _top_up_backups(net:RefCounted,dt:float)->void:
	# After firm demand but before site storage. Never run a habitat's
	# backup charger on another battery or on emergency fuel.
	for id in backup_need:
		if not net.machines.has(id) or backup_need[id]<=0.:continue
		var m:Dictionary=net.machines[id]
		if not m.powered or m.kind!="consumer":continue
		var bus:Dictionary=networks[m.bus]
		var need:=minf(.35,backup_need[id]/dt)/SHORE_EFFICIENCY
		var taken:=_allocate(id,bus,need,true)
		bus.accessory+=taken
		var kj:=taken*dt*SHORE_EFFICIENCY
		backup_kj[id]=backup_kj.get(id,0.)+kj
		backup_need[id]-=kj


func dock(id:int,missing_kwh:float,include_reserve:bool)->void:
	if plug!=id:shore_kw=0.
	plug=id
	draw_reserve=include_reserve
	shore_need=maxf(0.,missing_kwh)
	shore_kwh=0.


func _charge_vehicle(net:RefCounted,dt:float)->void:
	shore_kw=0.
	if not plug or shore_need<=0. or not net.machines.has(plug):return
	var bank:Dictionary=net.machines[plug]
	if bank.kind!="battery" or not bank.enabled or bank.tripped or not bank.commissioned:return
	var bus:Dictionary=networks[bank.bus]
	var ceiling:float=STORAGE.battery[2]
	var need:=minf(ceiling,shore_need*3600./(dt*SHORE_EFFICIENCY))
	# A connected panel can feed the charger directly once storage is full.
	var input:=_allocate(plug,bus,need,true)
	if draw_reserve and input<need:
		var kw:=minf(need-input,minf(bank.charge*3600./dt,_supply[plug]))
		bank.charge=maxf(0.,bank.charge-kw*dt/3600.)
		bus.charge=maxf(0.,bus.charge-kw*dt/3600.)
		bus.available-=kw
		_supply[plug]-=kw
		input+=kw
	bus.accessory+=input
	shore_kw=input*SHORE_EFFICIENCY
	var delivered:=minf(shore_need,shore_kw*dt/3600.)
	shore_need-=delivered
	shore_kwh+=delivered


static func event_in(stamp:float)->float:
	var time:=fposmod(stamp,CYCLE)
	if time<EVENT_AT:return EVENT_AT-time
	if time<EVENT_AT+EVENT_DURATION:return 0.
	return CYCLE+EVENT_AT-time


static func sunlight(solar:Variant,point:Vector3,offset:=0.)->float:
	if solar is Callable:
		if not solar.is_valid():return 0.
		var amount:Variant=solar.call(point,offset) if solar.get_argument_count()==2 else solar.call(point)
		return clampf(float(amount),0.,1.)
	return clampf(float(solar),0.,1.)


static func _raw(m:Dictionary,stamp:float,solar:Variant,dir:Vector3,offset:=0.)->float:
	if not m.enabled or m.tripped or not m.commissioned:return 0.
	var event:=event_in(stamp)==0.
	match m.kind:
		"solar","tracking","iris":
			var sun:=sunlight(solar,m.pos+Vector3.UP*m.size.y*.7,offset)
			if m.kind=="solar" and dir.length_squared()>.01:
				var n:=Vector3.FORWARD.rotated(Vector3.UP,m.yaw)
				sun*=.62+.38*maxf(0.,dir.dot(n))
			var watts:=4.6 if m.kind=="solar" else 8.8 if m.kind=="tracking" else 16.
			return watts*sun*(.18 if event else 1.)
		"fission":return 40.
		"receiver":return 82. if not event and fposmod(stamp,420.)<148. else 0.
	return 0.


func _changed(net:RefCounted)->bool:
	if _revision!=net.revision:return true
	for id:int in _wires:
		var line:Dictionary=_wires[id]
		if _state[id]!=_live(net,line):return true
	for m:Dictionary in _sequence:
		if _state[m.id]!=m.priority:return true
	return false


func _live(net:RefCounted,line:Dictionary)->bool:
	if not line.enabled:return false
	var a:Dictionary=net.machines[line.a]
	var b:Dictionary=net.machines[line.b]
	return (a.kind!="pylon" or a.enabled) and (b.kind!="pylon" or b.enabled)


func _rebuild(net:RefCounted)->void:
	_revision=net.revision
	_graph.clear()
	_paths.clear()
	_state.clear()
	_wires.clear()
	_sequence.clear()
	networks.clear()
	for id:int in net.machines:
		_graph[id]=[]
		var m:Dictionary=net.machines[id]
		m.bus=0
		_state[id]=m.priority
		_sequence.append(m)
	_sequence.sort_custom(func(a:Dictionary,b:Dictionary)->bool:
		return a.id<b.id if a.priority==b.priority else a.priority<b.priority)
	for line:Dictionary in net.links.values():
		if line.kind!="power":continue
		_wires[line.id]=line
		_state[line.id]=_live(net,line)
		if _state[line.id]:
			_graph[line.a].append(line)
			_graph[line.b].append(line)
	for m:Dictionary in _sequence:
		if m.bus!=0:continue
		var queue:=[m.id]
		m.bus=m.id
		var bus:={"id":m.id,"members":queue,"sources":[],"stores":[],"cells":[]}
		networks[m.id]=bus
		var i:=0
		while i<queue.size():
			var uid:int=queue[i]
			var node:Dictionary=net.machines[uid]
			i+=1
			if node.kind in SOURCES:bus.sources.append(uid)
			if node.kind in STORAGE:bus.stores.append(uid)
			if node.kind=="fuel_cell":bus.cells.append(uid)
			for line:Dictionary in _graph[uid]:
				var other:int=line.b if uid==line.a else line.a
				if net.machines[other].bus!=0:continue
				net.machines[other].bus=m.id
				queue.append(other)


# Build candidate feeds lazily. The first hop is nearest the consuming machine.
func _routes(id:int,bus:Dictionary)->Array:
	if id in _paths:return _paths[id]
	var bins:=[[],[],[]]
	var previous:={id:null}
	var queue:=[id]
	var index:=0
	var sources:Dictionary={}
	for uid:int in bus.sources:sources[uid]=0
	for uid:int in bus.stores:sources[uid]=1
	for uid:int in bus.cells:sources[uid]=2
	while index<queue.size() and not sources.is_empty():
		var uid:int=queue[index]
		index+=1
		if uid in sources:
			var segment:=[]
			var cursor:=uid
			var loss:=1.
			while cursor!=id:
				var line:Dictionary=previous[cursor]
				segment.push_front(line)
				loss*=1.-line.loss
				cursor=line.b if line.a==cursor else line.a
			if uid in bus.sources:bins[0].append([uid,segment,loss,0])
			if uid in bus.stores:bins[1].append([uid,segment,loss,1])
			if uid in bus.cells:bins[2].append([uid,segment,loss,2])
			sources.erase(uid)
		for edge:Dictionary in _graph[uid]:
			var other:int=edge.b if uid==edge.a else edge.a
			if previous.has(other):continue
			queue.append(other)
			previous[other]=edge
	_paths[id]=bins[0]+bins[1]+bins[2]
	return _paths[id]


func _allocate(id:int,bus:Dictionary,need:float,charging:=false)->float:
	var remaining:=need
	var claims:=[]
	if need<=0. or bus.available<=0.:return 0.
	for route:Array in _routes(id,bus):
		if charging and route[3]!=0:break
		var source:int=route[0]
		var offer:float=_generation[source] if route[3]==0 else _supply.get(source,0.)
		if offer<=0.:continue
		var delivered:=minf(remaining,offer*route[2])
		for edge:Dictionary in route[1]:
			delivered=minf(delivered,maxf(0.,edge.limit-edge.flow)*route[2])
		if delivered<=.000001:continue
		var cost:float=delivered/route[2]
		if route[3]==0:_generation[source]-=cost
		else:_supply[source]-=cost
		for edge:Dictionary in route[1]:edge.flow+=cost
		bus.available-=cost
		bus.loss+=cost-delivered
		claims.append([route,cost,delivered])
		remaining-=delivered
		if remaining<.000001:break
	if not charging and remaining>.000001:
		# Failed claims are rolled back below. Keep their delivered limit
		# for diagnostics only. No current flowed through those wires.
		if bus.has("shortfall"):bus.shortfall[id]=remaining
		for claim:Array in claims:
			var route:Array=claim[0]
			var source:int=route[0]
			if route[3]==0:_generation[source]+=claim[1]
			else:_supply[source]+=claim[1]
			for edge:Dictionary in route[1]:edge.flow-=claim[1]
			bus.available+=claim[1]
			bus.loss-=claim[1]-claim[2]
		return 0.
	return need-remaining


func evaluate(net:RefCounted,dt:float,solar:Variant)->void:
	if _changed(net):_rebuild(net)
	_supply.clear()
	_generation.clear()
	_drawn.clear()
	for line:Dictionary in _wires.values():
		line.flow=0.
		line.status="Idle" if _state[line.id] else "Isolated"
	for bus:Dictionary in networks.values():
		bus.merge({"available":0.,"request":0.,"served":0.,"loss":0.,"generation":0.,"bank_in":0.,
			"charge":0.,"capacity":0.,"cooling":0.,"dissipation":0.,"shed":[],"shortfall":{},"hottest":0.,"accessory":0.,"discharge":0.},true)
	for m:Dictionary in _sequence:
		var group:Dictionary=networks[m.bus]
		var active:bool=m.enabled and not m.tripped and m.commissioned
		m.generation=0.
		m.powered=false
		if m.kind in SOURCES:
			m.generation=_raw(m,net.clock,solar,net.sun_direction)
			_generation[m.id]=m.generation
			group.generation+=m.generation
			group.available+=m.generation
			m.powered=m.generation>0.
		if m.kind in STORAGE:
			var storage:Array=STORAGE[m.kind]
			_supply[m.id]=minf(storage[2],m.charge*3600./dt) if active else 0.
			_drawn[m.id]=_supply[m.id]
			group.discharge+=_supply[m.id]
			group.available+=_supply[m.id]
			m.powered=active and (m.charge>0. or m.generation>0.)
		elif m.kind=="fuel_cell":
			var pairs:=mini(m.stock.get("hydrogen",0),m.stock.get("oxygen",0))
			if m.stock.get("water",0)>=12:pairs=0
			_supply[m.id]=minf(6.2,(m.fuel+FLUX*pairs)/dt) if active else 0.
			_drawn[m.id]=_supply[m.id]
			group.available+=_supply[m.id]
			m.powered=_supply[m.id]>0. or (active and m.stock.has("water"))
		elif active and m.kw>0.:
			group.request+=m.kw
			group.dissipation+=maxf(0.,m.kw-4.)
		if m.kind=="fission" and m.generation>0.:group.dissipation+=12.
		group.hottest=maxf(group.hottest,m.heat)
	for m:Dictionary in _sequence:
		if not m.enabled or m.tripped or not m.commissioned:continue
		if m.kind in SOURCES or m.kind in STORAGE or m.kind=="fuel_cell":continue
		var group:Dictionary=networks[m.bus]
		m.powered=m.kw<=.00001 or _allocate(m.id,group,m.kw)>0.
		if m.powered:
			group.served+=m.kw
			if m.kind=="radiator":group.cooling+=18.
		else:group.shed.append(m.id)
	_top_up_backups(net,dt)
	for m:Dictionary in _sequence:
		if m.id not in _drawn:continue
		var group:Dictionary=networks[m.bus]
		var drawn:=maxf(0.,_drawn[m.id]-_supply[m.id])
		if m.kind=="fuel_cell":
			m.generation=drawn
			group.generation+=drawn
			if drawn*dt>m.fuel:
				net.withdraw(m.id,"oxygen",1)
				net.withdraw(m.id,"hydrogen",1)
				m.stock.water=int(m.stock.get("water",0))+1
				m.fuel+=FLUX
			m.fuel=maxf(0.,m.fuel-drawn*dt)
			continue
		var spec:Array=STORAGE[m.kind]
		m.charge=maxf(0.,m.charge-drawn*dt/3600.)
		if drawn<.000001 and m.enabled and m.commissioned and not m.tripped and m.charge<spec[0]:
			var need:=minf(spec[1],(spec[0]-m.charge)*3600./(dt*spec[3]))
			var received:=_allocate(m.id,group,need,true)
			group.bank_in+=received
			m.charge=minf(spec[0],m.charge+received*dt*spec[3]/3600.)
			if received>0.:m.powered=true
		group.charge+=m.charge
		group.capacity+=spec[0]
	_charge_vehicle(net,dt)
	for line:Dictionary in _wires.values():
		if line.flow>.001:line.status="Near limit" if line.flow>=line.limit*.92 else "Live"


func bank_draw(id:int)->float:
	# Includes the optional vehicle charger as well as firm demand.
	return maxf(0.,_drawn.get(id,0.)-_supply.get(id,0.))


func _charged_trial(net:RefCounted,bus:Dictionary,restore:int=0)->bool:
	# Test line limits and losses with charged stores. Dispatch only firm
	# loads, in their real priority order. All wire flows and offers are
	# private so inspection cannot move energy or consume fuel.
	var trial=get_script().new()
	var group:={"available":0.,"loss":0.,"sources":bus.sources,"stores":bus.stores,"cells":bus.cells}
	var edges:={}
	for uid:int in bus.members:
		trial._graph[uid]=[]
		for line:Dictionary in _graph[uid]:
			if not edges.has(line.id):
				edges[line.id]={"a":line.a,"b":line.b,"loss":line.loss,"limit":line.limit,"flow":0.}
			trial._graph[uid].append(edges[line.id])
	for uid:int in bus.sources:
		trial._generation[uid]=net.machines[uid].generation
		group.available+=trial._generation[uid]
	for uid:int in bus.cells:
		trial._supply[uid]=_drawn.get(uid,0.)
		group.available+=trial._supply[uid]
	for uid:int in bus.stores:
		var m:Dictionary=net.machines[uid]
		if uid!=restore and (m.tripped or not m.commissioned or not m.enabled):continue
		trial._supply[uid]=STORAGE[m.kind][2]
		group.available+=trial._supply[uid]
	for m:Dictionary in _sequence:
		if m.bus!=bus.id or m.kw<=.00001 or not m.commissioned or not m.enabled or m.tripped:continue
		if m.kind in SOURCES or m.kind in STORAGE or m.kind=="fuel_cell":continue
		if trial._allocate(m.id,group,m.kw)<=0.:return false
	return true


func recovery(net:RefCounted,bus:Dictionary,carried:int=-1)->Dictionary:
	var ready:=0.
	var stored:=0.
	var ceiling:=0.
	var draw:=0.
	var bank:=0
	var offline:=0
	var depleted:=0
	for uid:int in bus.stores:
		var m:Dictionary=net.machines[uid]
		var spec:Array=STORAGE[m.kind]
		if not m.enabled or m.tripped or not m.commissioned:
			if offline==0 or m.charge>net.machines[offline].charge:offline=uid
			continue
		stored+=m.charge
		ready+=spec[0]
		ceiling+=spec[2]
		draw+=bank_draw(uid)
		if _drawn.get(uid,0.)>=spec[2]-.00001:continue
		depleted+=1
		if m.kind=="battery" and m.charge+spec[3]<=spec[0]+.00001:
			if not bank or m.charge<net.machines[bank].charge:bank=uid
	var firm:float=bus.generation
	for uid:int in bus.cells:firm+=_supply.get(uid,0.)
	var margin:float=firm+bus.discharge-bus.request-bus.loss
	var d:={"margin":margin,"draw":draw,"capacity":ready,"stored":stored,"rating":ceiling,
		"bank":bank,"cause":"","action":"","note":"","shed":""}
	if bus.shed.is_empty():return d
	var load:Dictionary=net.machines[bus.shed.front()]
	d.shed="%03d   ·   P%d   ·   %.2f kW shed"%[load.id,load.priority,load.kw]
	if bus.shed.size()>1:d.shed+="   +%d more"%(bus.shed.size()-1)
	if depleted and firm+ceiling>=bus.request and _charged_trial(net,bus):
		if bank:
			d.cause="cell"
			d.action="Bank %03d empty   ·   "%bank+("craft a cell or recharge" if carried==0 else "fit a cell or recharge")
			d.note="Operation → Emergency input   ·   +%.2f kWh"%STORAGE.battery[3]
			if depleted>1:d.note+="   ·   %d low stores"%depleted
		else:
			d.cause="charge"
			d.action="Recharge storage from surplus generation"
			d.note="Pause other loads until the stores recharge."
	elif offline and _charged_trial(net,bus,offline):
		var m:Dictionary=net.machines[offline]
		d.cause="offline"
		d.action="Bank %03d   ·   "%offline+("Close breaker" if not m.enabled else "Cool below 45 °C" if m.tripped else "Finish commissioning")
		d.note="Check Service and recharge before restarting."
	elif firm+ceiling<bus.request:
		d.cause="capacity"
		d.action="Reduce load or connect a charged bank"
		d.note="Even full, %.2f kW short before losses."%(bus.request-firm-ceiling)
		if bus.stores.is_empty():
			d.action="Connect generation or a charged bank"
			d.note="No reserve connected to this grid."
	else:
		d.cause="cable"
		d.action="Check cable limits and losses at %03d"%load.id
		d.note="Shorten the feed or supply the load locally."
		var gap:float=bus.get("shortfall",{}).get(load.id,0.)
		if gap>0.:
			var amount:="%d W"%ceili(gap*1000.) if gap<1. else "%.2f kW"%gap
			d.action="Cable delivery short by "+amount+" at %03d"%load.id
			d.note="Add a local supply or check line capacity."
			if load.recipe!="":
				for pct:int in net.SPEEDS:
					if pct>=load.pace or net.process_kw(load,pct)>load.kw-gap:continue
					d.note="Service → Drive speed   ·   try %d%% (%.2f kW)"%[pct,net.process_kw(load,pct)]
					break
	return d


func interruption(net:RefCounted,id:int)->String:
	var m:Dictionary=net.machines.get(id,{})
	var bus:Dictionary=networks.get(m.get("bus",0),{})
	var label:="Power lost at %03d   ·   "%id
	if m.get("tripped",false):return label+"Cool below 45 °C"
	if id not in bus.get("shed",[]):return label+"Check Service"
	return label+recovery(net,bus).action


func forecast(net:RefCounted,id:int,seconds:float,solar:Variant)->Dictionary:
	if id not in net.machines or _changed(net):return {}
	var bus:Dictionary=networks[net.machines[id].bus]
	var generation:=0.
	var dir:Vector3=net.solar_position.call(seconds) if net.solar_position.is_valid() else net.sun_direction
	for uid:int in bus.sources:generation+=_raw(net.machines[uid],net.clock+seconds,solar,dir,seconds)
	var deficit:float=bus.request+bus.loss+bus.accessory-bus.generation
	return {"generation":bus.generation,"request":bus.request,"served":bus.served,"discharge":bus.discharge,
		"loss":bus.loss,"accessory":bus.accessory,"capacity":bus.capacity,"charge":bus.charge,"event_in":event_in(net.clock),
		"projected":generation,"outage_in":0. if not bus.shed.is_empty() else bus.charge*3600./deficit if deficit>.00001 else -1.,
		"thermal_margin":maxf(0.,90.-bus.hottest),"cooling":bus.cooling,"shed":bus.shed.duplicate()}
