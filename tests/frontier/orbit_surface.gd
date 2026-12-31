extends RefCounted
## Ground endurance fixture for settle_cairn. Retain only scalar identities
## between snapshots. Every production and delivery counter belongs to w.
const Town := preload("res://scripts/frontier/sim/neighbourhood.gd")
const Profile := preload("res://scripts/frontier/transit/profile.gd")


static func _site(t, ids: Array, kind: String, pos: Vector3, ore := "") -> int:
	var p := {"kind":kind,"pos":pos,"yaw":0,"color":0}
	if ore:p.ore = ore
	if kind == "press":p.recipe = "press"
	var id: int = t.w.works._install(p)
	ids.append(id)
	if t.w.works.timers.has(id):
		t.w.works.timers.erase(id)
		if id in t.w.net.machines:t.w.net.machines[id].enabled = true
	return id


static func _wire(t, a: int, b: int, kind := "power", item := "") -> bool:
	var id: int = t.w.allocate()
	var issue: String = t.w.net.wire(id,kind,a,b,item)
	if issue:return t.verify(false,"Surface "+kind+"   "+issue)
	t.w.works.bills[id] = {}
	return true


static func _town(t, ids: Array) -> Dictionary:
	# District Watch's connected bench, followed by Town Capacity wings.
	var w = t.w
	var site: Vector3 = w.geo.ground(Vector2(-115,91))
	var home := _site(t,ids,"hearth",site)
	w.districts._entry(home)
	_site(t,ids,"room",site+Vector3.BACK*9.)
	_site(t,ids,"workbench",site+Vector3(2.25,0,6))
	for i in 2:_site(t,ids,"crew_wing",site+Vector3.BACK*(18+i*10))
	var tap := _site(t,ids,"oxy_station",site+Vector3.LEFT*16.,"frost")
	var plant := _site(t,ids,"fission",site+Vector3(-14,0,-14))
	var depot := _site(t,ids,"depot",site+Vector3(14,0,0))
	var radiator := _site(t,ids,"radiator",site+Vector3(-24,0,-13))
	for load_id: int in [tap,home,depot,radiator]:
		if not _wire(t,plant,load_id):return {}
	for i in 3:
		var battery := _site(t,ids,"battery",site+Vector3(3+i*7,0,-14))
		if not _wire(t,plant,battery):return {}
		w.net.machines[battery].charge = 2.
	if not _wire(t,tap,home,"pipe","water"):return {}
	return {"home":home,"store":depot}


static func _invite(t, address: Dictionary) -> bool:
	var w = t.w
	var h: int = address.home
	var town = w.districts.town
	if not t.verify(w.survival.usable(h),"Hearth proof   "+str(w.net.life_reading(h))):
		return false
	var cost: Dictionary = Town.TEAMS[0][6]
	for k: String in cost:
		if not t.verify(w.net.deposit(address.store,k,cost[k]) == cost[k],"Civic "+k):return false
	var previous: Vector3 = w.actor.position
	w.actor.position = w.hab.inside(h)
	var message: String = town.invite(0,h)
	if town.groups.has(0):
		town.step(37.)
		message = town.install(0,town.order(0))
	w.actor.position = previous
	if not t.verify(town.groups.get(0,{}).get("paid",false),"Watch booking   "+message):
		return false
	t.run_clock(94.)
	return t.verify(town.enabled(0,h),"Air services staffed   "+town.conditions(0,h))


static func _rail(t, ids: Array) -> Dictionary:
	var w = t.w
	var points := []
	# Survey an isolated stretch before committing either endpoint.
	for z in [-115,-145,-175,-205,-235,-265]:
		var a := {"kind":"station","id":-1,"pos":w.geo.ground(Vector2(-130,z)),"yaw":0}
		var b := {"kind":"station","id":-2,"pos":w.geo.ground(Vector2(20,z)),"yaw":0}
		if not Profile.build(w,a,b,[],[]).get("error",""):
			points = [a.pos,b.pos]
			break
	if not t.verify(points.size() == 2,"Find an isolated grade for the railway"):return {}
	var route := {}
	for i in 2:
		var p: Vector3 = points[i]
		var stop := _site(t,ids,"station",p)
		var warehouse := _site(t,ids,"warehouse" if i else "depot",p+Vector3(0,0,-14))
		var power := _site(t,ids,"fission",p+Vector3(13,0,-16))
		var cooler := _site(t,ids,"radiator",p+Vector3(20,0,-7))
		for load_id: int in [stop,warehouse,cooler]:
			if not _wire(t,power,load_id):return {}
		if i == 1:
			route.to = stop
			route.sink = warehouse
			continue
		route.origin = stop
		route.stock = warehouse
		var press := _site(t,ids,"press",p+Vector3(-11,0,-14))
		var mine := _site(t,ids,"digger",p+Vector3(-21,0,-14),"ore")
		route.press = press
		if not _wire(t,power,press) or not _wire(t,power,mine):return {}
		if not _wire(t,mine,press,"belt","ore"):return {}
		if not _wire(t,press,warehouse,"belt","frame"):return {}
	return route


static func seed(t) -> bool:
	var w = t.w
	var ids := []
	var address := _town(t,ids)
	if not address:return false
	var route := _rail(t,ids)
	if not route:return false
	w.works._log_build(ids)
	w.on_constructed(ids)
	var home: int = address.home
	w.hab.tick(1.,{home:true})
	w.hab.supply(home,"cartridge",8)
	w.hab.tick(32.,{home:true})
	w.net.machines[home].stock.life_kit = 12
	t.run_clock(183.)
	if not _invite(t,address):return false
	return _dispatch(t,route,home)


static func _dispatch(t, route: Dictionary, home: int) -> bool:
	var w = t.w
	var d = w.freight.transit
	var quote: Dictionary = d.proposal(route.origin,route.to)
	if not t.verify(quote.error == "","Rail survey   "+quote.error):return false
	for k: String in quote.cost:
		var n: int = quote.cost[k]
		if not t.verify(w.net.deposit(route.stock,k,n) == n,"Track parts   "+k):return false
	var previous: Vector3 = w.actor.position
	w.actor.position = d.stops[route.origin].pos+Vector3.BACK*9.
	var result: String = d.create(route.origin,route.to,"frame")
	w.actor.position = previous
	if not t.verify(result == "","Train commission   "+result):return false
	route.line = d.lines.keys().back()
	route.home = home
	t.installations.orbit_surface = route.duplicate()
	return true


static func _reading(t, route: Dictionary) -> Dictionary:
	var w = t.w
	var d = w.freight.transit
	var town = w.districts.town
	var home: int = route.home
	var m: Dictionary = w.net.machines
	if not m.has(route.press) or not m.has(route.sink) or not d.lines.has(route.line):
		return {}
	var group: Dictionary = town.groups.get(0,{})
	if group.get("home",0) != home:return {}
	var line: Dictionary = d.lines[route.line]
	var train: bool = line.kind == "station" and line.item == "frame" and line.enabled
	var staffed: bool = town.enabled(0,home) and not w.districts.paused(home)
	return {"elapsed":w.elapsed,"work":group.clock,"pause":group.pause,
		"staffed":staffed and w.survival.usable(home),"residents":w.districts.members(home).size(),
		"cover":w.districts.duration(home),"made":m[route.press].made.get("frame",0),
		"received":m[route.sink].stock.get("frame",0),"train":train,
		"delivered":line.delivered,"arrivals":line.arrivals,"route":route.duplicate()}


static func begin(t) -> Dictionary:
	var start := _reading(t,t.installations.orbit_surface)
	print("Ground watch at departure   ",start)
	if not t.verify(start and start.staffed and start.train and start.made>0,
			"Occupied Hearth, operating press and train before endurance"):return {}
	return start


static func check(t, baseline: Dictionary) -> bool:
	if not baseline:return false
	var end := _reading(t,baseline.route)
	print("Ground watch after return   ",end)
	if not t.verify(not end.is_empty(),"Same ground identities after reload"):return false
	var elapsed: float = end.elapsed-baseline.elapsed
	var receipts: int = end.received-baseline.received
	var ok: bool = t.verify(elapsed >= 419.9,"At least seven simulated minutes")
	ok = t.verify(end.made > baseline.made,"Dedicated press completed fresh runs") and ok
	ok = t.verify(end.train and end.arrivals>baseline.arrivals and receipts>0
		and end.delivered-baseline.delivered == receipts,"Train receipts match sink stock") and ok
	ok = t.verify(end.staffed and end.residents >= 3 and end.residents == baseline.residents
		and end.work-baseline.work >= elapsed-3. and end.pause <= baseline.pause+.6,
		"Air services staffed throughout the orbital visit") and ok
	ok = t.verify(end.cover>0. and end.cover<baseline.cover,"Resident kits consumed") and ok
	return ok
