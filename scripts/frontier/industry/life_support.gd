extends RefCounted
## Field extraction and H01 water service. Oxygen is held as equivalent
## walking seconds, water in the same parcels as industrial pipes. The
## fractional remainder of one opened parcel stays with the installation.
const LIVE:=60.
const PROVED:=120.
const PARCEL:=3600.
const ELECTROLYSER:=1.5
const COMPRESSOR:=.5
const HAND:=45.
const BOOST:=180.
const MELT_TIME:=30.
const GAS_RATE:=30.
const FILL_RATE:=90.
var _requests:={}
var _credit:={}
var _homes:={}


static func mount(m:Dictionary)->void:
	if m.kind=="oxy_station":
		if not m.has("life"):m.life={"melt":0.}
	elif m.get("site_kind","")=="hearth":
		# Two water parcels, twelve fresh kits and twelve spent shells.
		m.capacity=26
		if not m.has("life"):
			m.life={"water":0.,"oxygen":0.,"seconds":0.,"inlet":0,"note":"Connect water and power"}


static func _bounded(v:Variant,maximum:float)->bool:
	return v is float and is_finite(v) and v>=0. and v<=maximum


static func valid(m:Dictionary)->bool:
	if m.get("kind")=="oxy_station":
		return m.get("ore")=="frost" and m.get("life") is Dictionary and _bounded(m.life.get("melt"),MELT_TIME)
	if not m.has("life"):return true # Pre-water H01
	if m.get("kind")!="consumer" or m.get("site_kind")!="hearth" or not m.life is Dictionary:return false
	var s:Dictionary=m.life
	if not s.get("safe",false) is bool:return false
	return _bounded(s.get("water"),1.) and _bounded(s.get("oxygen"),PARCEL) and _bounded(s.get("seconds"),PROVED) \
		and fmod(s.seconds,.5)==0. and s.get("inlet") is int and s.inlet>=0 and s.get("note") is String and s.note.length()<=160


func request(id:int,safe:bool,missing:float)->void:
	_requests[id]={"safe":safe,"missing":missing if safe and is_finite(missing) and missing>0. else 0.}


func forget(id:int)->void:
	_requests.erase(id)
	_credit.erase(id)
	_homes.erase(id)


func collect(id:int)->float:
	var seconds:float=_credit.get(id,0.)
	_credit.erase(id)
	return seconds


func _deliver(id:int,amount:float)->void:
	if amount<=0.:return
	_requests[id].missing=maxf(0.,_requests[id].missing-amount)
	_credit[id]=_credit.get(id,0.)+amount


static func _water(m:Dictionary)->float:
	return float(m.stock.get("water",0))+m.life.get("water",0.)


static func draw_water(net:RefCounted,id:int,amount:float)->bool:
	var m:Dictionary=net.machines.get(id,{})
	if m.get("site_kind","")!="hearth" or amount<=0. or not is_finite(amount):return false
	if _water(m)+.0000001<amount:return false
	var opened:int=maxi(0,ceili(amount-m.life.water-.0000001))
	if opened:net.withdraw(id,"water",opened)
	m.life.water=maxf(0.,m.life.water+opened-amount)
	return true


static func breathe(m:Dictionary,amount:float)->float:
	if m.get("site_kind","")!="hearth" or amount<=0. or not is_finite(amount):return 0.
	var taken:=minf(amount,m.life.oxygen)
	m.life.oxygen-=taken
	return taken


static func _open(line:Dictionary)->bool:
	return line.kind=="pipe" and line.enabled and line.head>=0. and line.filter in ["","water"] \
		and line.medium in ["","water"] and line.get("water_share",100)>0


static func _feed(net:RefCounted,m:Dictionary,live:=false)->Array:
	# One already delivered parcel establishes a connection. A tank or
	# pump by itself is not a renewable source. Follow the actual path
	# through the manifold, including the selected valve and head limit.
	if not m.life.inlet:return []
	var paths:=[[m.id]]
	var seen:={m.id:true}
	var i:=0
	while i<paths.size():
		var path:Array=paths[i]
		i+=1
		for line:Dictionary in net._receivers.get(path.back(),[]):
			if not _open(line) or seen.has(line.a):continue
			var src:Dictionary=net.machines[line.a]
			if not src.enabled or src.tripped or not src.commissioned or net.held.has(src.id):continue
			if live and not src.powered:continue
			seen[line.a]=true
			if src.kind=="oxy_station":return path+[src.id]
			if src.kind in net.STORAGE:
				if net.compatible_fluid(src,"water"):paths.append(path+[src.id])
			elif src.recipe!="" and net.recipes[src.recipe].outputs.has("water") \
					and (src.running or src.stock.has("water") or not src.batch.is_empty()):
				return path+[src.id]
	return []


func prepare(net:RefCounted,m:Dictionary)->void:
	var call:Dictionary=_requests.get(m.id,{})
	var dock:bool=call.get("missing",0.)>0.
	if m.kind=="oxy_station":
		if dock:m.kw+=COMPRESSOR
		return
	var s:Dictionary=m.life
	var safe:bool=call.get("safe",false) and m.enabled and m.commissioned and not m.tripped
	s.safe=safe
	# Prefer a working branch to a shorter, unpowered branch. On a cold
	# start still request power for the connected equipment.
	var route:=_feed(net,m,true) if safe else []
	if safe and route.is_empty():route=_feed(net,m)
	var testing:bool=safe and s.seconds<PROVED and not route.is_empty()
	var generating:bool=safe and _water(m)>.0000001 and (s.oxygen<PARCEL or testing)
	dock=dock and safe and (s.oxygen>0. or generating)
	if generating:m.kw+=ELECTROLYSER
	if dock:
		var kw:=COMPRESSOR*(1.5 if m.id in net.compressors else 1.)
		m.kw+=kw
		if s.seconds>=PROVED:net.grid.dock_kw[m.id]=kw
	_homes[m.id]={"route":route,"safe":safe,"dock":dock,"generate":generating}
	if testing and generating and s.seconds>=LIVE:
		net.grid.reserve_tests[m.id]={"loads":route,"duration":PROVED-s.seconds}


func _extract(net:RefCounted,m:Dictionary,dt:float,missing:float)->void:
	# The crank draws through the probe directly into the suit. No hand
	# power is exported to another machine and industrial ice credit is
	# never emitted. The powered melt outlet is a separate flow path.
	if m.tripped or not m.commissioned or not m.enabled:return
	if missing>0.:
		_deliver(m.id,minf(missing,dt*(BOOST if m.powered else HAND)))
		m.status="Powered valve · filling" if m.powered else "Hand generator · filling"
	elif not m.powered:m.status="Dock for hand power"
	if not m.powered or m.stock.get("water",0)>=m.capacity:return
	m.life.melt+=dt
	if m.life.melt>=MELT_TIME:
		m.life.melt-=MELT_TIME
		m.stock.water=int(m.stock.get("water",0))+1
		m.made.water=int(m.made.get("water",0))+1
		net.produced.water=int(net.produced.get("water",0))+1
	m.progress=m.life.melt/MELT_TIME


# These are physical stages, not a promise of delivery through a closed
# branch. The extraction clock stops when power fails or the tank is full.
static func melt_note(m:Dictionary)->String:
	if not m.enabled or m.tripped or not m.commissioned:return "Station paused"
	if not m.powered:return "Power the station to export water"
	if m.stock.get("water",0)>=m.capacity:return "Water tank full"
	return "Melting ice · %d s"%maxi(1,ceili(MELT_TIME-m.life.melt))


static func water_note(net:RefCounted,line:Dictionary)->String:
	if not _open(line) or line.a in net.held or line.b in net.held:return ""
	if not line.packets.is_empty():
		var p:Dictionary=line.packets.front()
		if p.item=="water":
			if line.full:return "Water inlet full"
			return "Water arriving · %d s"%maxi(1,ceili(p.sent+p.duration-net.clock))
	var head:Dictionary=net.machines[line.a]
	if head.kind=="oxy_station" and not head.stock.get("water",0):return melt_note(head)
	return ""


static func _block(net:RefCounted,m:Dictionary,setup:Dictionary)->String:
	if not setup.safe:return "Seal and pressurise Hearth"
	if not m.powered:return "Restore grid power to Hearth"
	if setup.route.is_empty():
		for line:Dictionary in net._receivers.get(m.id,[]):
			if line.kind!="pipe":continue
			if line.head<0.:return "Reduce the rise in the water line"
			if not line.enabled or line.get("water_share",100)==0:return "Open water valve · line %03d"%line.id
			if not net.machines[line.a].powered:return "Power water supply · %03d"%line.a
			if not m.life.inlet:
				var next:=water_note(net,line)
				return next if next!="" else "Waiting for water · line %03d"%line.id
		return "Connect a working water supply"
	for id:int in setup.route:
		if not net.machines[id].powered:return "Power water supply · %03d"%id
	if _water(m)<.0000001:return "Low water · check inlet split"
	if m.life.seconds>=PROVED:return ""
	if m.life.seconds>=LIVE:
		for id:int in setup.route:
			if net.machines[id].get("power_floor",0)>0:return "Set normal power on supply %03d"%id
		if not net.grid.reserve_served.has(m.id):
			return net.grid.reserve_tests.get(m.id,{}).get("hold","Check reserve power and the water supply")
	else:
		for id:int in setup.route:
			if not net.grid.generated_only(id):return "Supply full load from live generation"
	return ""


func operate(net:RefCounted,m:Dictionary,dt:float)->void:
	var missing:float=_requests.get(m.id,{}).get("missing",0.)
	if m.kind=="oxy_station":
		_extract(net,m,dt,missing)
		return
	var setup:Dictionary=_homes[m.id]
	var s:Dictionary=m.life
	var reason:=_block(net,m,setup)
	var proof:bool=reason=="" and s.seconds<PROVED
	if setup.generate and m.powered:
		# A controlled diagnostic bleed keeps the stack under load when
		# retrying a test with a full tank. Never grant that excess to a suit.
		var amount:=minf(GAS_RATE*dt,_water(m)*PARCEL)
		if not proof:amount=minf(amount,PARCEL-s.oxygen)
		if amount>0. and draw_water(net,m.id,amount/PARCEL):
			s.oxygen=minf(PARCEL,s.oxygen+amount)
		if amount+.0000001<GAS_RATE*dt and proof:reason="Low water · check inlet split"
	if setup.dock and m.powered and not net.grid.paused_docks.has(m.id):
		_deliver(m.id,breathe(m,minf(FILL_RATE*dt*(1.5 if m.id in net.compressors else 1.),missing)))
	if s.seconds<PROVED:
		if reason=="":s.seconds=minf(PROVED,s.seconds+dt)
		else:s.seconds=LIVE if s.seconds>=LIVE else 0.
	s.note=reason
	if reason=="":
		if s.seconds>=PROVED:s.note="Respawn available"
		elif s.seconds>=LIVE:s.note="Testing reserve bank"
		else:s.note="Testing live generation"


# The visor needs the last committed test result every frame. Reading the
# clock does not require a live search through the water manifold.
static func read_test(out:Dictionary,s:Dictionary)->void:
	out.seconds=s.seconds
	out.proven=s.seconds>=PROVED
	out.stage=3 if out.proven else 2 if s.seconds>=LIVE else 1 if s.seconds>0. else 0
	out.note=s.note


func reading(net:RefCounted,id:int)->Dictionary:
	var m:Dictionary=net.machines.get(id,{})
	var out:={"proven":false,"stage":0,"phase":"Pending","seconds":0.,"note":"No service","water":0.,
		"oxygen":0.,"kw":0.,"online":false,"flow":0.,"docked":false,"dock_paused":false}
	if not m.has("life"):return out
	out.kw=m.kw if m.powered else 0.
	out.water=_water(m)
	out.docked=_requests.get(id,{}).get("missing",0.)>0.
	if m.kind=="oxy_station":
		out.phase="Grid" if m.powered else "Hand"
		out.online=m.powered and m.enabled and not m.tripped and m.commissioned
		out.note=m.status
		out.melt=melt_note(m)
		for line:Dictionary in net._senders.get(id,[]):
			if line.kind=="pipe":out.flow+=line.rate
		return out
	var s:Dictionary=m.life
	out.dock_paused=out.docked and net.grid.paused_docks.has(id)
	out.oxygen=s.oxygen
	read_test(out,s)
	out.phase=["Pending","Live generation","Reserve bank","Proven"][out.stage]
	out.online=m.enabled and m.commissioned and not m.tripped and m.powered and out.water>0. \
		and _requests.get(id,{}).get("safe",s.get("safe",false)) and not _feed(net,m,true).is_empty()
	for line:Dictionary in net._receivers.get(id,[]):
		if line.kind=="pipe":out.flow+=line.rate
	return out
