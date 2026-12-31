extends RefCounted
## A plant is a shared asset. Every reflector or fuel module belongs to
## exactly one header. A beam can spend only surplus already dispatched
## at the sending end. A district pump spends only paid jacket heat.
const KINDS:=["substation","solar_tower","heliostat","reactor_hall","reactor_pod","beam_dish","rectenna","district_heat"]
const FIELD:={"heliostat":["solar_tower",98.,16],"reactor_pod":["reactor_hall",36.,4]}
const FEEDS:=["solar_tower","reactor_hall","rectenna"]
const LIMITS:=[24,48,96,192]
const ARMOUR:=[24,48,96,192,240]
const DISH_LIMITS:=[12,24,48,96]
const BUFFER:=144.0
const MAX_SPAN:=6200.
const HEAT_CAP:=384.
const HEAT_REACH:=42.
const MAX_WARM:=1.6
const LINE_CHECK:=5.
var plants:Array[Dictionary]=[]
var petals:Array[Dictionary]=[]
var beams:Array[Dictionary]=[]
var receivers:Array[Dictionary]=[]
var heaters:Array[Dictionary]=[]
var warmth:=[]
var assigned:={}
var _next_check:=-1.

static func populate(c)->void:
	c._card("substation","Sectional substation","Power","substation",4,{"plate":6,"wire":4,"breaker":2,"controller":1},0.,
		"Connect up to 2.4 km between substations. Set a limit on each feeder. Open the breaker to isolate a district or service a branch.",0,Vector3(4.6,4.2,3.8))
	c._card("heliostat","Field reflector","Power","heliostat",5,{"truss":2,"mirror":5,"servo":1,"cable":1},0.,
		"Wire to a solar tower circuit within 98 m. The mirrors track the nearest clear tower in sunlight. Each contributes up to 11 kW.",0,Vector3(7.4,5.8,7.4))
	c._card("solar_tower","Solstice tower","Power","solar_tower",5,{"truss":8,"tube":6,"stirling":3,"controller":2,"radiator":2},0.,
		"Converts reflected sunlight from up to 16 wired field reflectors. Site the tower on a well-lit ridge with unobstructed views.",0,Vector3(6.4,22.,6.4))
	c._card("reactor_pod","Sealed core module","Power","reactor_pod",5,{"shield":3,"breaker":2,"radiator":2,"superalloy":2},0.,
		"One sealed fuel core for a reactor hall. Connect to the hall circuit within 36 m. Each hot module requires a radiator field.",0,Vector3(5.4,5.6,5.4))
	c._card("reactor_hall","Fission turbine hall","Power","reactor_hall",5,{"truss":7,"shield":3,"motor":4,"controller":2,"valves":2},0.,
		"Combine up to four sealed modules. 48 kW per core. Provide heat rejection and connect a sectional substation for full output.",0,Vector3(11.,10.,8.))
	c._card("beam_dish","Line-of-sight transmitter","Power","beam_dish",5,{"truss":4,"mirror":4,"tracking_kit":2,"capacitor":2},0.,
		"Aim at a rectenna on another grid. Transmit surplus generation across a clear valley up to 6.2 km. Conversion and distance incur losses.",0,Vector3(6.,9.,6.))
	c._card("rectenna","Power rectenna","Power","rectenna",5,{"truss":4,"lenses":3,"capacitor":2,"cable":2},0.,
		"Receives directed power on a separate circuit. Feed a local bank to bridge shadow and outages. Select this site from a transmitter.",0,Vector3(7.2,8.,6.))
	c._card("district_heat","District heating plant","Power","district_heat",4,{"tube":5,"frame":3,"heat_sink":2,"pump":1},.22,
		"Pipe jacket return water here. Recover heat for a nearby habitat up to 42 m away on the same circuit. Return the cooled water to the factory.",24,Vector3(5.,3.8,4.))
	c.process("district_return","district_heat",4,10.,{"warm_water":1},{"water":1},"Recover district heat")

static func live(m:Dictionary)->bool:
	return m.enabled and m.commissioned and not m.tripped

static func rate(m:Dictionary)->int:
	return m.get("feeder",48 if m.kind=="beam_dish" else 192)

static func efficiency(length:float)->float:
	return clampf(.78-.000036*length,.55,.78)

static func aim(m:Dictionary)->Vector3:
	return m.pos+Vector3.UP*m.size.y*.7

static func clear(net,a:Dictionary,b:Dictionary)->bool:
	return not net.terrain_blocked.is_valid() or not net.terrain_blocked.call(aim(a),aim(b),1.5)

static func link_issue(net,m:Dictionary,r:Dictionary)->String:
	if r.get("kind")!="rectenna" or m.get("kind")!="beam_dish":return "Select a rectenna"
	if m.bus==r.bus and m.bus>0:return "Use separate grids"
	if aim(m).distance_to(aim(r))>MAX_SPAN:return "More than 6.2 km away"
	if not clear(net,m,r):return "Terrain blocks the beam"
	return ""

static func pair(net,id:int,target:int)->String:
	var m:Dictionary=net.machines.get(id,{})
	if m.get("kind")!="beam_dish":return "Transmitter removed"
	if target:
		var reason:=link_issue(net,m,net.machines.get(target,{}))
		if reason:return reason
		m.target=target
	else:m.erase("target")
	net.revision+=1
	return ""

static func set_limit(net,id:int,amount:int)->bool:
	var m:Dictionary=net.machines.get(id,{})
	if m.get("kind") not in ["beam_dish","substation"]:return false
	if amount not in (DISH_LIMITS if m.kind=="beam_dish" else (ARMOUR if net.get("reinforced") else LIMITS)):return false
	m.feeder=amount
	for line:Dictionary in net.links.values():
		if line.kind=="power" and (line.a==id or line.b==id):net._profile(line)
	net.revision+=1
	return true

static func valid(m:Dictionary,all:Dictionary)->bool:
	if m.has("target") and m.kind=="beam_dish":
		if not m.target is int or not all.get(m.target,{}) is Dictionary or all.get(m.target,{}).get("kind")!="rectenna":return false
	if m.has("feeder"):
		if m.kind not in ["beam_dish","substation"] or not m.feeder is int:return false
		if m.feeder not in (DISH_LIMITS if m.kind=="beam_dish" else ARMOUR):return false
	if m.has("link_kj") and (m.kind!="rectenna" or not bounded(m.link_kj,BUFFER)):return false
	if m.has("hot_kj") and (m.kind!="district_heat" or not bounded(m.hot_kj,HEAT_CAP)):return false
	for k in ["sent_kj","received_kj","network_loss_kj","supplied_kj","heating_kj","heat_leak_kj"]:
		if m.has(k) and not bounded(m[k],1.e14):return false
	return true

static func bounded(v:Variant,cap:float)->bool:
	return v is float and is_finite(v) and v>=0. and v<=cap

func rebuild(net)->void:
	plants.clear()
	petals.clear()
	beams.clear()
	receivers.clear()
	heaters.clear()
	_next_check=-1.
	for m:Dictionary in net.machines.values():
		match m.kind:
			"reactor_hall","solar_tower":plants.append(m)
			"heliostat","reactor_pod":petals.append(m)
			"beam_dish":beams.append(m)
			"rectenna":receivers.append(m)
			"district_heat":
				m.reclaimed=bool(net.get("reclaimed"))
				heaters.append(m)

func _survey(net)->void:
	_next_check=net.clock+LINE_CHECK
	assigned.clear()
	var counts:={}
	for part in petals:
		var spec:Array=FIELD[part.kind]
		var best:float=spec[1]
		var target:={}
		for plant in plants:
			if plant.kind!=spec[0] or plant.bus!=part.bus or counts.get(plant.id,0)>=spec[2]:continue
			var length:float=plant.pos.distance_to(part.pos)
			if length>best or (part.kind=="heliostat" and not clear(net,part,plant)):continue
			best=length
			target=plant
		part.header=target.get("id",0)
		if target:
			counts[target.id]=counts.get(target.id,0)+1
			assigned[part.id]=target
	for m in beams:
		m.link_reason="Choose a rectenna"
		if m.has("target"):m.link_reason=link_issue(net,m,net.machines.get(m.target,{}))

func prepare(net,grid,dt:float,solar:Variant)->void:
	if net.clock>=_next_check and (beams or petals):_survey(net)
	var storm:bool=grid.event_in(net.clock)==0.
	for m in plants:
		m.plant_kw=0.
		if m.kind=="solar_tower":m.lenses=[]
		m.modules=0
	for p in petals:
		p.contribution=0.
		var plant:Dictionary=assigned.get(p.id,{})
		if plant.is_empty() or not live(p) or grid.held.has(p.id):continue
		var value:=48.
		if p.kind=="heliostat":
			var flux:float=clampf(grid.sunlight(solar,aim(p)),0.,1.)
			var separation:float=plant.pos.distance_to(p.pos)
			var nominal:=11.*(1.-separation*.0006)
			plant.lenses.append([aim(p),nominal])
			value=nominal*flux*(.18 if storm else 1.)
		p.contribution=value if live(plant) and not grid.held.has(plant.id) else 0.
		plant.plant_kw+=value
		plant.modules+=1
	for r in receivers:
		r.plant_kw=minf(96.,r.get("link_kj",0.)/dt)
		r.in_kw=0.
		r.incident=0
	for m in beams:
		m.out_kw=0.
		m.loss_kw=0.
	_warm(net,grid,dt)

func _warm(net,grid,dt:float)->void:
	warmth.clear()
	var fed:={}
	for m in heaters:
		var available:float=m.get("hot_kj",0.)
		var leak:=available*(1.-pow(.999,dt))
		m.hot_kj=available-leak
		m.heat_leak_kj=m.get("heat_leak_kj",0.)+leak
		m.heat_kw=0.
		m.heated=0
		if m.hot_kj<.001 or not live(m) or grid.held.has(m.id):continue
		var best:=HEAT_REACH
		var home:={}
		for id in grid.networks[m.bus].members:
			var node:Dictionary=net.machines[id]
			if node.get("site_kind") not in ["hearth","air_plant"] or id in fed or grid.held.has(id) or not live(node):continue
			var d:float=m.pos.distance_to(node.pos)
			if d<=best and node.kw>.2:
				best=d
				home=node
		if not home:continue
		var eta:=.95-best*.003
		# No more than 30% of habitat demand represents replaceable heating.
		var kw:=minf(minf(MAX_WARM,m.hot_kj/dt)*eta,home.kw*.30)
		home.kw-=kw
		fed[home.id]=true
		warmth.append([m,home,kw,eta])

func settle(net,grid,dt:float)->void:
	# The sending bus pays first. No receiving circuit can see this
	# energy until the next dispatch, even with reciprocal transmitters.
	for m in beams:
		if not live(m) or not m.powered or m.link_reason!="" or grid.held.has(m.id):continue
		var dest:Dictionary=net.machines.get(m.get("target",0),{})
		if not dest or not live(dest) or grid.held.has(dest.id) or dest.bus==m.bus:continue
		var eta:=efficiency(aim(m).distance_to(aim(dest)))
		var free:=maxf(0.,BUFFER-dest.get("link_kj",0.))
		var request:=minf(rate(m),free/(dt*eta))
		if request<=.000001:continue
		var bus:Dictionary=grid.networks[m.bus]
		var sent:float=grid._allocate(m.id,bus,request,true)
		var delivered:=sent*eta
		m.out_kw=sent
		m.loss_kw=sent-delivered
		m.sent_kj=m.get("sent_kj",0.)+sent*dt
		m.network_loss_kj=m.get("network_loss_kj",0.)+m.loss_kw*dt
		bus.accessory+=sent
		dest.link_kj=minf(BUFFER,dest.get("link_kj",0.)+delivered*dt)
		dest.received_kj=dest.get("received_kj",0.)+delivered*dt
		dest.in_kw+=delivered
		dest.incident=m.id
	for r in receivers:
		var used:=maxf(0.,r.generation-grid._generation.get(r.id,0.))*dt
		r.link_kj=maxf(0.,r.get("link_kj",0.)-used)
		r.supplied_kj=r.get("supplied_kj",0.)+used
	for pair_data in warmth:
		var m:Dictionary=pair_data[0]
		var home:Dictionary=pair_data[1]
		if not home.powered:continue
		var kw:float=pair_data[2]
		var thermal:float=kw/pair_data[3]
		m.heat_kw=kw
		m.heated=home.id
		m.hot_kj=maxf(0.,m.hot_kj-thermal*dt)
		m.heating_kj=m.get("heating_kj",0.)+kw*dt
		m.heat_leak_kj+=(thermal-kw)*dt

static func status(m:Dictionary)->String:
	match m.kind:
		"heliostat","reactor_pod":
			if not m.get("header",0):return "Wire to a nearby "+("tower" if m.kind=="heliostat" else "turbine hall")
			return "%03d    /    %.1f kW"%[m.header,m.get("contribution",0.)]
		"reactor_hall","solar_tower":
			if not m.get("modules",0):return "Connect "+("core modules" if m.kind=="reactor_hall" else "reflectors")
			return "%d online    /    %.1f kW"%[m.modules,m.generation]
		"beam_dish":
			if m.get("link_reason","")!="":return m.link_reason
			return "Sending %.1f kW    /    %.1f lost"%[m.get("out_kw",0.),m.get("loss_kw",0.)]
		"rectenna":return "%.1f kW in    /    %.1f kJ held"%[m.get("in_kw",0.),m.get("link_kj",0.)]
		"substation":return "%d kW per feeder"%rate(m)
		"district_heat":return "%.1f kJ    /    %.1f kW delivered"%[m.get("hot_kj",0.),m.get("heat_kw",0.)]
	return ""
