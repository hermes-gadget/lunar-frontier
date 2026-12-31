extends RefCounted
## Bus dispatch. Each connected load draws along available paths to actual
## sources. Link capacities are shared and line losses are paid at the source.
const Plant:=preload("res://scripts/frontier/industry/utilities.gd")
var utility:=Plant.new()
# A reversible town resilience test disconnects output, not the player’s switch.
var withheld:=0
const BREAKERS:=["pylon","substation"]
const CYCLE:=2160.
const EVENT_AT:=1860.
const EVENT_DURATION:=90.
const STORAGE:={"battery":[1.4,6.,6.,.94],"thermal":[6.,8.,9.,.71],"iris":[1.4,16.,16.,.82]}
const RATED:={"solar":4.6,"tracking":8.8,"iris":16.,"fission":40.,"receiver":82.,"fuel_cell":6.2,"solar_tower":176.,"reactor_hall":192.,"rectenna":96.}
const SOURCES:=["solar","tracking","fission","receiver","iris","solar_tower","reactor_hall","rectenna"]
const FLUX:=180. # kJ of recoverable electricity per oxygen/hydrogen pair
const Rules:=preload("res://scripts/frontier/industry/load_rules.gd")
var networks:={}
var _paths:={}
var _wires:Array[Dictionary]=[]
var _plain:Array[Dictionary]=[]
var _isolated:Array[Dictionary]=[]
var _switched:Array[Dictionary]=[]
var _revision:=-1
var _graph:={}
var _connected:={}
var _priorities:Array[int]=[]
var _sequence:Array[Dictionary]=[]
var _loads:Array[Dictionary]=[]
var _flex:Array[Dictionary]=[]
var _bank_energy:Dictionary={}
var _reserves:Array[Dictionary]=[]
const GENERATOR:=1
const STORE:=2
const CELL:=4
var _feeds:={}
var _branches:={}
var _direct:={}
var _supply:={}
var _generation:={}
var _dispatched:={}
var _drawn:={}
# Kestrel plugs into one reserve bank at a time. Charge after normal
# production and backup storage. Drawing down the bank is opt-in.
const SHORE_EFFICIENCY:=.94
var plug:=0
var _shore_banks:Array=[]
var draw_reserve:=false
var shore_need:=0.
var shore_kwh:=0.
var shore_kw:=0.
var backup_need:={}
var backup_kj:={}
# Each automatic home proof names exactly the loads it must island. Test
# reservations only exist for the current physical dispatch interval.
var reserve_tests:={}
var reserve_served:={}
# The compressor at a qualified home can wait for spare capacity. The
# habitat and its oxygen plant still have to pay their entire load.
var dock_kw:={}
var paused_docks:={}
var held:={}


func _top_up_backups(net:RefCounted,dt:float)->void:
	# After firm demand but before site storage. Never run a habitat's
	# backup charger on another battery or on emergency fuel.
	for id in backup_need:
		if reserve_served.has(id):continue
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


func dock(id:int,missing_kwh:float,include_reserve:bool,alternates:Array=[])->void:
	_shore_banks.clear()
	if id:
		_shore_banks.append(id)
		_shore_banks.append_array(alternates)
	if plug not in _shore_banks:
		plug=id
		shore_kw=0.
	draw_reserve=id!=0 and include_reserve
	shore_need=maxf(0.,missing_kwh) if id else 0.
	shore_kwh=0.


func _charge_vehicle(net:RefCounted,dt:float)->void:
	shore_kw=0.
	if _shore_banks.is_empty() or shore_need<=0.:return
	# Only this dispatch knows what is left after life support, industry and
	# storage. An empty, isolated bank must not mask a live one nearby.
	plug=0
	for id:int in _shore_banks:
		if not net.machines.has(id) or held.has(id):continue
		var bank:Dictionary=net.machines[id]
		if bank.kind!="battery" or not bank.enabled or bank.tripped or not bank.commissioned:continue
		if not plug:plug=id
		_try_charge(bank,dt)
		if shore_kw>0.:
			plug=id
			return

func _try_charge(bank:Dictionary,dt:float)->void:
	var id:int=bank.id
	var bus:Dictionary=networks[bank.bus]
	var ceiling:float=STORAGE.battery[2]
	var need:=minf(ceiling,shore_need*3600./(dt*SHORE_EFFICIENCY))
	# A connected panel can feed the charger directly once storage is full.
	var input:=_allocate(id,bus,need,true)
	if draw_reserve and input<need:
		var kw:=minf(need-input,minf(bank.charge*3600./dt,_supply[id]))
		bank.charge=maxf(0.,bank.charge-kw*dt/3600.)
		bus.charge=maxf(0.,bus.charge-kw*dt/3600.)
		bus.available-=kw
		_supply[id]-=kw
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
			return RATED[m.kind]*sun*(.18 if event else 1.)
		"fission":return RATED.fission
		"reactor_hall","rectenna","solar_tower":
			# A receiving terminal forecasts only the energy already there.
			if m.kind=="rectenna" and offset>0.:
				return minf(96.,m.get("link_kj",0.)/offset)
			if m.kind=="solar_tower" and offset>0.:
				var total:=0.
				for lens in m.get("lenses",[]):
					total+=lens[1]*sunlight(solar,lens[0],offset)
				return total*(.18 if event else 1.)
			return m.get("plant_kw",0.)
		"receiver":return RATED.receiver if not event and fposmod(stamp,420.)<148. else 0.
	return 0.


func _changed(net:RefCounted)->bool:
	if _revision!=net.revision:return true
	# Only a link terminating on a pylon has a second breaker. Its
	# *effective* state matters, even when both endpoints are isolated.
	for line:Dictionary in _plain:
		if not line.enabled:return true
	for line:Dictionary in _isolated:
		if line.enabled:return true
	for line:Dictionary in _switched:
		if _connected[line.id]!=_live(net,line):return true
	for i in _sequence.size():
		if _sequence[i].priority!=_priorities[i]:return true
	return false


func _live(net:RefCounted,line:Dictionary)->bool:
	if not line.enabled:return false
	var a:Dictionary=net.machines[line.a]
	var b:Dictionary=net.machines[line.b]
	return (a.kind not in BREAKERS or Plant.live(a)) and (b.kind not in BREAKERS or Plant.live(b))


func _rebuild(net:RefCounted)->void:
	_revision=net.revision
	_graph.clear()
	_paths.clear()
	_connected.clear()
	_priorities.clear()
	_wires.clear()
	_plain.clear()
	_isolated.clear()
	_switched.clear()
	_sequence.clear()
	_feeds.clear()
	_reserves.clear()
	_supply.clear()
	_generation.clear()
	_drawn.clear()
	networks.clear()
	var tiers:={}
	for id:int in net.machines:
		_graph[id]=[]
		var m:Dictionary=net.machines[id]
		m.bus=0
		if not tiers.has(m.priority):tiers[m.priority]=[]
		tiers[m.priority].append(id)
	# Sort plain numbers instead of comparing two machine dictionaries
	# for every comparison. This also determines the stable bus root.
	var levels:=tiers.keys()
	levels.sort()
	for level in levels:
		var ids:Array=tiers[level]
		ids.sort()
		for id:int in ids:
			var m:Dictionary=net.machines[id]
			_sequence.append(m)
			_priorities.append(level)
			var flags:=GENERATOR if m.kind in SOURCES else 0
			if m.kind in STORAGE:flags|=STORE
			if m.kind=="fuel_cell":flags|=CELL
			if flags:_feeds[id]=flags
			if flags&(STORE|CELL):_reserves.append(m)
	for line:Dictionary in net.links.values():
		if line.kind!="power":continue
		_wires.append(line)
		var live:bool=line.enabled
		if net.machines[line.a].kind in BREAKERS or net.machines[line.b].kind in BREAKERS:
			_switched.append(line)
			live=_live(net,line)
		elif live:_plain.append(line)
		else:_isolated.append(line)
		_connected[line.id]=live
		if live:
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
			i+=1
			var flags:int=_feeds.get(uid,0)
			if flags&GENERATOR:bus.sources.append(uid)
			if flags&STORE:bus.stores.append(uid)
			if flags&CELL:bus.cells.append(uid)
			for line:Dictionary in _graph[uid]:
				var other:int=line.b if uid==line.a else line.a
				if net.machines[other].bus!=0:continue
				net.machines[other].bus=m.id
				queue.append(other)
	_index_branches()
	utility.rebuild(net)


func _index_branches()->void:
	# Strip terminal branches without generation or storage. Each such
	# load has exactly one way back to the remaining network. Never strip
	# a source, a cell, a store or any part of a ring.
	_branches.clear()
	_direct.clear()
	var degree:={}
	var tips:Array[int]=[]
	for id:int in _graph:
		if _feeds.has(id):continue
		var count:int=_graph[id].size()
		if count==1:tips.append(id)
		elif count>1:degree[id]=count
	while not tips.is_empty():
		var id:int=tips.pop_back()
		for edge:Dictionary in _graph[id]:
			var other:int=edge.b if edge.a==id else edge.a
			if _branches.has(other):continue
			_branches[id]=edge
			if _feeds.get(other,0)&GENERATOR:_direct[id]=edge
			if other in degree:
				degree[other]-=1
				if degree[other]==1:tips.append(other)
			break


# Build candidate feeds lazily. The first hop is nearest the consuming machine.
func _routes(id:int,bus:Dictionary)->Array:
	if id in _paths:return _paths[id]
	var pending:int=bus.sources.size()+bus.stores.size()+bus.cells.size()
	if pending==0:return []
	if id in _branches:
		var parent:=id
		var branch:=[]
		while parent in _branches and parent not in _paths:
			var edge:Dictionary=_branches[parent]
			branch.append(edge)
			parent=edge.b if parent==edge.a else edge.a
		# Every producer is the same number of additional hops away.
		# Preserve the parent's breadth-first ties and multiply losses
		# in the exact same source-to-load order as the full search.
		var routes:=[]
		for supply:Array in _routes(parent,bus):
			var loss:float=supply[2]
			for i in range(branch.size()-1,-1,-1):loss*=1.-branch[i].loss
			routes.append([supply[0],branch+supply[1],loss,supply[3]])
		_paths[id]=routes
		return routes
	var bins:=[[],[],[]]
	var previous:={id:null}
	var queue:=[id]
	var index:=0
	while index<queue.size() and pending>0:
		var uid:int=queue[index]
		index+=1
		var flags:int=_feeds.get(uid,0)
		if flags:
			var segment:=[]
			var cursor:=uid
			var loss:=1.
			while cursor!=id:
				var line:Dictionary=previous[cursor]
				segment.append(line)
				loss*=1.-line.loss
				cursor=line.b if line.a==cursor else line.a
			segment.reverse()
			if flags&GENERATOR:
				bins[0].append([uid,segment,loss,0])
				pending-=1
			if flags&STORE:
				bins[1].append([uid,segment,loss,1])
				pending-=1
			if flags&CELL:
				bins[2].append([uid,segment,loss,2])
				pending-=1
			if not pending:break
		for edge:Dictionary in _graph[uid]:
			var other:int=edge.b if uid==edge.a else edge.a
			if previous.has(other) or _branches.has(other):continue
			queue.append(other)
			previous[other]=edge
	_paths[id]=bins[0]+bins[1]+bins[2]
	return _paths[id]


func _record_dispatch(id:int,source:int,path:Array,flow:float,kind:int,skip:=false)->void:
	if flow<=.000001 or skip:return
	if not _dispatched.has(id):_dispatched[id]=[]
	var ids:=PackedInt32Array()
	for edge:Dictionary in path:ids.append(int(edge.id))
	_dispatched[id].append({"source":source,"edges":ids,"flow":flow,"kind":kind})


func dispatch(id:int)->Dictionary:
	# The route(s) electricity actually took for this terminal on the last
	# evaluation: source, ordered enabling link ids and delivered kW.
	if not _dispatched.has(id):return {}
	var list:Array=_dispatched[id]
	if list.is_empty():return {}
	var best:Dictionary=list[0]
	var total:=0.
	for entry in list:
		total+=float(entry.flow)
		if float(entry.flow)>float(best.flow):best=entry
	return {"source":int(best.source),"edges":best.edges,"flow":float(best.flow),"total":total,"kind":int(best.kind),"routes":list.size()}


func _allocate(id:int,bus:Dictionary,need:float,charging:=false,minimum:=0,island:Dictionary={})->float:
	if need<=0. or bus.available<=0.:return 0.
	# The only cable from a terminal to a generator is always its first
	# choice. If this one offer covers the load, avoid constructing routes
	# to backup sources. Partial claims still take the ordered path below.
	if island.is_empty() and need>.000001 and id in _direct:
		var line:Dictionary=_direct[id]
		var producer:int=line.b if line.a==id else line.a
		var factor:float=1.-line.loss
		var free:float=_generation[producer]
		if free*factor>=need and (line.limit-line.flow)*factor>=need:
			var kw:=need/factor
			_generation[producer]=free-kw
			line.flow+=kw
			bus.available-=kw
			bus.loss+=kw-need
			_record_dispatch(id,producer,[line],need,0,charging)
			return need
	var remaining:=need
	var claims:=[]
	var rec_start:int=(_dispatched.get(id,[]) as Array).size() if _dispatched.has(id) else 0
	var feeds:Array=_paths[id] if id in _paths else _routes(id,bus)
	for route:Array in feeds:
		var generated:bool=route[3]==0
		if not island.is_empty() and route[3]!=1:continue
		if charging and not generated:break
		# Protected drives may draw live generation. They never burn fuel
		# cell reagents. In surplus-only mode they cannot touch a bank.
		if minimum>0 and (route[3]==2 or (minimum==100 and not generated)):break
		var source:int=route[0]
		var ledger:Dictionary=_generation if generated else _supply
		var offer:float=ledger.get(source,0.)
		if not island.is_empty():
			offer=island.available.get(source,0.)
		if minimum>0 and not generated and offer>0.:
			var bank:Array=_bank_energy[source]
			var used:float=_drawn[source]-offer
			offer=minf(offer,bank[0]-bank[1]*minimum-used)
		if offer<=0.:continue
		var efficiency:float=route[2]
		var path:Array=route[1]
		var delivered:=minf(remaining,offer*efficiency)
		for edge:Dictionary in path:
			var pending:float=0. if island.is_empty() else island.flows.get(edge.id,0.)
			delivered=minf(delivered,maxf(0.,edge.limit-edge.flow-pending)*efficiency)
		if delivered<=.000001:continue
		var cost:float=delivered/efficiency
		if not island.is_empty():
			# Stage the group atomically. A failed trial cannot deplete a
			# bank, black out a pump or charge a cable a second time.
			island.available[source]-=cost
			for edge:Dictionary in path:island.flows[edge.id]=island.flows.get(edge.id,0.)+cost
			island.claims.append([id,bus,route,cost,delivered])
			remaining-=delivered
			if remaining<.000001:return need-remaining
			continue
		ledger[source]-=cost
		for edge:Dictionary in path:edge.flow+=cost
		bus.available-=cost
		bus.loss+=cost-delivered
		_record_dispatch(id,source,path,delivered,route[3],charging)
		remaining-=delivered
		# Only an incomplete firm delivery can require a rollback.
		if remaining<.000001:return need-remaining
		if not charging:claims.append([route,cost,delivered])
	if not island.is_empty():return 0.
	if not charging and remaining>.000001:
		# Failed claims are rolled back below. Keep their delivered limit
		# for diagnostics only. No current flowed through those wires.
		if minimum==0 and bus.has("shortfall"):bus.shortfall[id]=remaining
		if _dispatched.has(id):(_dispatched[id] as Array).resize(mini(rec_start,(_dispatched[id] as Array).size()))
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


func _reserve_limit(net:RefCounted,test:Dictionary,bus:Dictionary)->String:
	# Explain only the failed circuit. A remote water source may use its
	# own banks and another home may already be testing a shared pump.
	var load:=0.
	for id:int in test.loads:
		var device:Dictionary=net.machines[id]
		if device.bus==bus.id and not reserve_served.has(id):load+=device.kw
	var installed:=0.
	var enabled:=0.
	var sustainable:=0.
	var rated:={}
	var other:=0.
	var offline:=""
	for id:int in bus.stores:
		var bank:Dictionary=net.machines[id]
		if bank.kind!="battery":continue
		var kw:float=STORAGE.battery[2]
		installed+=kw
		if not bank.enabled or bank.tripped or not bank.commissioned or held.has(id):
			offline=("Reset" if bank.tripped else "Enable" if not bank.enabled else "Check")+" reserve bank %03d"%id
			continue
		enabled+=kw
		rated[id]=kw
		sustainable+=minf(kw,bank.charge*3600./test.duration)
		other+=maxf(0.,_drawn[id]-_supply[id])
	if not installed:return "Connect a reserve bank to grid %03d"%bus.id
	if load>installed+.000001:return "Add a bank · %.2f kW needed / %.2f kW max"%[load,installed]
	if load>enabled+.000001:return offline
	if load>sustainable+.000001:return "Charge reserve banks on grid %03d"%bus.id
	if other>.000001:return "Another home is testing on grid %03d"%bus.id
	# The unadjusted load can fit while the route losses still need a
	# little more charge. Repeat only this bus at rated output. Island
	# allocation writes to its own scratch claims, never to live cables.
	var wiring:="Check cable limits or add a local bank on grid %03d"%bus.id
	if sustainable+.000001<enabled:
		var probe:={"available":rated,"flows":{},"claims":[]}
		for id:int in test.loads:
			var device:Dictionary=net.machines[id]
			if device.bus!=bus.id or reserve_served.has(id):continue
			if _allocate(id,bus,device.kw,false,0,probe)<=0.:return wiring
		return "Charge reserve banks on grid %03d"%bus.id
	return wiring

func _test_reserves(net:RefCounted)->void:
	for test:Dictionary in reserve_tests.values():
		var island:={"available":{},"flows":{},"claims":[]}
		for bank:Dictionary in _reserves:
			if bank.kind!="battery":continue
			# Account for other homes testing on this bus, the actual
			# cable losses and the energy needed for the remaining test.
			var used:float=_drawn[bank.id]-_supply[bank.id]
			var ceiling:float=bank.charge*3600./test.duration
			island.available[bank.id]=minf(_supply[bank.id],ceiling-used)
		var complete:=true
		for id:int in test.loads:
			if reserve_served.has(id):continue # Shared water feed
			var m:Dictionary=net.machines[id]
			# An interruptible water producer cannot be both islanded
			# and then billed a second time through managed dispatch.
			if m.get("power_floor",0)>0 or (m.has("heat_watch") and Rules.cooling(m)):
				complete=false
				break
			if held.has(id) or not m.enabled or m.tripped or not m.commissioned or m.kw<=.00001:
				complete=false
				break
			if _allocate(id,networks[m.bus],m.kw,false,0,island)<=0.:
				test.hold=_reserve_limit(net,test,networks[m.bus])
				complete=false
				break
		if not complete:continue
		for claim:Array in island.claims:
			var id:int=claim[0]
			var bus:Dictionary=claim[1]
			var route:Array=claim[2]
			var cost:float=claim[3]
			_supply[route[0]]-=cost
			bus.available-=cost
			bus.loss+=cost-claim[4]
			for edge:Dictionary in route[1]:edge.flow+=cost
			_record_dispatch(id,route[0],route[1],claim[4],1)
			reserve_served[id]=true


func generated_only(id:int)->bool:
	if not _dispatched.has(id) or _dispatched[id].is_empty():return false
	for part:Dictionary in _dispatched[id]:
		if part.kind!=0:return false
	return true


func _standby(m:Dictionary,bus:Dictionary,reason:String)->void:
	m.hold_reason=reason
	bus.standby.append(m.id)
	bus.deferred_kw+=m.kw


func _managed(dt:float)->void:
	# A bank's *energy* limit can be lower than its maximum discharge
	# rating. Remember kW-equivalents for this single interval, before
	# subtracting priority loads and every preceding drive on this bus.
	_bank_energy.clear()
	for m:Dictionary in _reserves:
		if m.kind not in STORAGE or _supply[m.id]<=0.:continue
		_bank_energy[m.id]=[m.charge*3600./dt,STORAGE[m.kind][0]*36./dt]
	for m:Dictionary in _flex:
		var group:Dictionary=networks[m.bus]
		var target:int=m.power_floor
		if not group.shed.is_empty():
			_standby(m,group,"supply")
			continue
		# Require a little headroom to resume under marginal light. A
		# complete offer of direct power always bypasses this condition.
		if m.hold_reason=="reserve":target+=Rules.MARGIN
		if m.kw>.00001 and _allocate(m.id,group,m.kw,false,target)<=0.:
			_standby(m,group,"surplus" if target==100 else "reserve")
			continue
		m.hold_reason=""
		m.powered=true
		m["served_last"]=m.kw
		group.served+=m.kw
		group.request+=m.kw
		group.dissipation+=maxf(0.,m.kw-4.-m.get("jacket",{}).get("flow",0.))


func evaluate(net:RefCounted,dt:float,solar:Variant)->void:
	if _changed(net):_rebuild(net)
	utility.prepare(net,self,dt,solar)
	_loads.clear()
	_flex.clear()
	_dispatched.clear()
	reserve_served.clear()
	paused_docks.clear()
	for line:Dictionary in _wires:line.flow=0.
	for bus:Dictionary in networks.values():
		bus.merge({"available":0.,"request":0.,"served":0.,"loss":0.,"generation":0.,"bank_in":0.,
			"charge":0.,"capacity":0.,"cooling":0.,"dissipation":0.,"shed":[],"shortfall":{},"hottest":0.,"accessory":0.,"discharge":0.,
			"standby":[],"deferred_kw":0.},true)
	for m:Dictionary in _sequence:
		var group:Dictionary=networks[m.bus]
		var active:bool=m.id!=withheld and m.enabled and not m.tripped and m.commissioned and not held.has(m.id)
		var flags:int=_feeds.get(m.id,0)
		m.generation=0.
		m.powered=false
		m["served_last"]=0.
		group.hottest=maxf(group.hottest,m.heat)
		if m.has("power_floor"):
			if not active:m.hold_reason=""
			elif Rules.cooling(m):
				_standby(m,group,"heat")
				continue
			elif m.power_floor>0:
				_flex.append(m)
				continue
			else:m.hold_reason=""
		if flags&GENERATOR:
			m.generation=_raw(m,net.clock,solar,net.sun_direction) if active else 0.
			_generation[m.id]=m.generation
			group.generation+=m.generation
			group.available+=m.generation
			m.powered=m.generation>0.
		if flags&STORE:
			var storage:Array=STORAGE[m.kind]
			_supply[m.id]=minf(storage[2],m.charge*3600./dt) if active else 0.
			_drawn[m.id]=_supply[m.id]
			group.discharge+=_supply[m.id]
			group.available+=_supply[m.id]
			m.powered=active and (m.charge>0. or m.generation>0.)
		elif flags&CELL:
			var pairs:=mini(m.stock.get("hydrogen",0),m.stock.get("oxygen",0))
			if m.stock.get("water",0)>=12:pairs=0
			_supply[m.id]=minf(RATED.fuel_cell,(m.fuel+FLUX*pairs)/dt) if active else 0.
			_drawn[m.id]=_supply[m.id]
			group.available+=_supply[m.id]
			m.powered=_supply[m.id]>0. or (active and m.stock.has("water"))
		elif active:
			if not flags:_loads.append(m)
			var demand:float=m.kw
			if demand>0.:group.request+=demand
			if flags and m.kind in ["fission","reactor_hall"] and m.generation>0.:group.dissipation+=maxf(0.,m.generation*.4-4.)
	if not reserve_tests.is_empty():_test_reserves(net)
	for m:Dictionary in _loads:
		var group:Dictionary=networks[m.bus]
		var draw:float=m.kw
		var served_this:=draw<=.00001 or reserve_served.has(m.id)
		if not served_this:served_this=_allocate(m.id,group,draw)>0.
		if not served_this and m.id in dock_kw:
			# The failed firm claim already rolled back its current and losses.
			# Retry only when removing this one accessory can close the gap.
			var extra:float=dock_kw[m.id]
			var gap:float=group.shortfall.get(m.id,INF)
			if gap<=extra+.000001 and draw>extra:
				if _allocate(m.id,group,draw-extra)>0.:
					draw-=extra
					m.kw=draw
					group.request-=extra
					group.shortfall.erase(m.id)
					paused_docks[m.id]=extra
					served_this=true
				else:group.shortfall[m.id]=gap
		m.powered=served_this
		# Last evaluated draw that the circuit actually paid for; survives the
		# completion tick where operate() switches the machine to idle draw.
		m["served_last"]=draw if served_this else 0.
		if m.powered:
			group.served+=draw
			# Request includes unserved drives. Cooling is shared only
			# between equipment that actually dissipates heat this tick.
			if draw>4.:group.dissipation+=maxf(0.,draw-4.-m.get("jacket",{}).get("flow",0.))
			if m.kind=="radiator":group.cooling+=22.5 if m.id in net.serviced_radiators else 18.
		else:group.shed.append(m.id)
	_top_up_backups(net,dt)
	if not _flex.is_empty():_managed(dt)
	for m:Dictionary in _reserves:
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
		if drawn<.000001 and m.id!=withheld and m.enabled and m.commissioned and not m.tripped and m.charge<spec[0] and not held.has(m.id):
			var need:=minf(spec[1],(spec[0]-m.charge)*3600./(dt*spec[3]))
			var received:=_allocate(m.id,group,need,true)
			group.bank_in+=received
			m.charge=minf(spec[0],m.charge+received*dt*spec[3]/3600.)
			if received>0.:m.powered=true
		group.charge+=m.charge
		group.capacity+=spec[0]
	_charge_vehicle(net,dt)
	utility.settle(net,self,dt)
	for line:Dictionary in _wires:
		if line.flow>.001:line.status="Near limit" if line.flow>=line.limit*.92 else "Live"
		else:line.status="Idle" if _connected[line.id] else "Isolated"


func bank_draw(id:int)->float:
	# Includes the optional vehicle charger as well as firm demand.
	return maxf(0.,_drawn.get(id,0.)-_supply.get(id,0.))


func _charged_trial(net:RefCounted,bus:Dictionary,restore:int=0)->bool:
	# Test line limits and losses with charged stores. Dispatch only firm
	# loads, in their real priority order. All wire flows and offers are
	# private so inspection cannot move energy or consume fuel.
	var trial=get_script().new()
	trial._feeds=_feeds
	var group:={"available":0.,"loss":0.,"sources":bus.sources,"stores":bus.stores,"cells":bus.cells}
	var edges:={}
	for uid:int in bus.members:
		trial._graph[uid]=[]
		for line:Dictionary in _graph[uid]:
			if not edges.has(line.id):
				edges[line.id]={"id":line.id,"a":line.a,"b":line.b,"loss":line.loss,"limit":line.limit,"flow":0.}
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
		if m.get("power_floor",0)>0 or m.get("hold_reason","")=="heat":continue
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


func interruption(net:RefCounted,id:int,others:=0)->String:
	var m:Dictionary=net.machines.get(id,{})
	var bus:Dictionary=networks.get(m.get("bus",0),{})
	var group:=" +%d"%others if others>0 else ""
	var label:="Power lost at %03d%s   ·   "%[id,group]
	if m.get("tripped",false):return label+"Cool below 45 °C"
	if id not in bus.get("shed",[]):return label+"Check Service"
	return label+recovery(net,bus).action


func forecast(net:RefCounted,id:int,seconds:float,solar:Variant)->Dictionary:
	if id not in net.machines or _changed(net):return {}
	var bus:Dictionary=networks[net.machines[id].bus]
	var generation:=0.
	var dir:Vector3=net.solar_position.call(seconds) if net.solar_position.is_valid() else net.sun_direction
	for uid:int in bus.sources:
		if uid!=withheld:generation+=_raw(net.machines[uid],net.clock+seconds,solar,dir,seconds)
	var deficit:float=bus.request+bus.loss+bus.accessory-bus.generation
	return {"generation":bus.generation,"request":bus.request,"served":bus.served,"discharge":bus.discharge,
		"loss":bus.loss,"accessory":bus.accessory,"capacity":bus.capacity,"charge":bus.charge,"event_in":event_in(net.clock),
		"projected":generation,"outage_in":0. if not bus.shed.is_empty() else bus.charge*3600./deficit if deficit>.00001 else -1.,
		"thermal_margin":maxf(0.,90.-bus.hottest),"cooling":bus.cooling,"shed":bus.shed.duplicate()}
