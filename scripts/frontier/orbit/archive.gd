extends RefCounted
## Validate the shared Moon/orbit ledger before mounting either location.
## The manifest for a receipt has no callable delivery path. A box in
## flight is counted once with every rail box, never once per location.
const Service:=preload("res://scripts/frontier/orbit/services.gd")
const M:=Service.M
const H:=M.Holds
const Catalog:=preload("res://scripts/frontier/industry/catalog.gd")
const Settlement:=preload("res://scripts/frontier/orbit/station_record.gd")
static var items:={}

static func n(x:Variant,cap:=2147483647)->bool:
	return x is int and x>=0 and x<=cap

static func seconds(x:Variant,cap:=1.e12)->bool:
	return x is float and x>=0. and is_finite(x) and x<=cap

static func wet(bag:Variant,cap:int)->bool:
	if not bag is Dictionary:return false
	for k in bag:
		if not k in M.PERMITTED or not n(bag[k],cap) or not bag[k]:return false
	return M.sum(bag)<=cap

static func _numbers(dest:Variant)->bool:
	if not dest is Dictionary:return false
	for k in dest:
		if not k in items or not n(dest[k]) or not dest[k]:return false
	return true

static func _ticket(q:Variant,time:float,old:bool)->bool:
	if not q is Dictionary or not n(q.get("id")) or not q.id or not n(q.get("pad")) or not q.pad:return false
	if not n(q.get("dock"),15) or not seconds(q.get("start"),time) or not n(q.get("box")):return false
	if not q.get("core") is bool or not q.get("recall") is bool or q.get("passenger") not in ["","up","back"]:return false
	if not q.get("fuel") is int or not q.get("regular",false) is bool:return false
	if not n(q.get("watch",0),4) or (q.get("watch",0) and (q.core or q.passenger=="up")):return false
	if q.core:
		if q.get("up")!={M.CORE:1} or q.fuel!=M.CORE_FUEL or q.box or q.passenger or q.recall:return false
	elif q.fuel<M.BASE_FUEL or q.fuel>16:return false
	for key in ["up","returned"]:
		if not H.valid_stock(items,"cargo_bay",q.get(key)):return false
	for key in ["bulk","pumped"]:
		if not wet(q.get(key),M.CELL_UNITS) or q[key].size()>1:return false
	if old:return seconds(q.get("finish"),time) and q.finish>=q.start
	return not q.has("finish")

static func _service(r:Dictionary,state:Dictionary,id:int,away:Array,claims:Dictionary,ids:Dictionary)->bool:
	var machines:Dictionary=state.industry.machines
	var dock:Dictionary=state.port.loads
	if not id in dock or r.get("pad")!=id or not machines.has(id):return false
	for key in ["pad","stand","cradle","skipped","returned"]:
		if not n(r.get(key)):return false
	for key in ["spent","turnaround","elapsed"]:
		if not seconds(r.get(key)):return false
	for key in ["installed","empty","core","recall"]:
		if not r.get(key) is bool:return false
	if not n(r.get("priority"),3) or not n(r.get("dock"),15):return false
	if r.get("phase") not in Service.PHASES or r.get("mode") not in ["once","repeat","off"]:return false
	if r.get("request") not in ["","up","back"] or not r.get("last") is int or r.last< -1:return false
	for key in ["up","back"]:
		if not M.rule_ok(items,r.get(key)):return false
	if not r.get("ticket") is Dictionary or not M.load_ok(items,r.get("load"),(M.MAN+Service.CABIN) if r.request else 0.):return false
	if not machines.get(r.stand) is Dictionary or not machines.get(id) is Dictionary:return false
	var bay:Dictionary=machines[r.stand]
	if H.kind_of(bay)!="cargo_bay" or not bay.get("pos") is Vector3:return false
	var base=machines[id].get("pos")
	if not base is Vector3 or not base.is_finite() or not bay.pos.is_finite():return false
	if r.stand!=id and bay.get("kind")!="cargo_bay":return false
	if r.cradle:
		if not machines.get(r.cradle) is Dictionary:return false
		var m:Dictionary=machines[r.cradle]
		if m.get("kind")!="cradle" or not m.get("pos") is Vector3:return false
		if r.load.box and (m.get("box_id")!=0 or not m.get("lashed",false)):return false
	var live:bool=r.phase!="stand" or r.mode!="off"
	if live:
		if base.distance_to(bay.pos)>110.001:return false
		if r.cradle and base.distance_to(machines[r.cradle].pos)>110.001:return false
		if r.core and (r.request or r.mode=="repeat" or r.recall):return false
		if r.request=="up" and r.phase not in ["stand","climb","approach"]:return false
		if r.request=="back" and r.phase=="apron":return false
		if not r.installed or r.stand in claims or (r.cradle and r.cradle in claims):return false
		claims[r.stand]=true
		if r.cradle:claims[r.cradle]=true
	elif r.request or r.core:return false
	if r.phase=="stand":return not r.ticket and r.load==M.fresh() and not r.recall and r.elapsed==0.
	if not _ticket(r.ticket,state.seconds,false):return false
	var q:Dictionary=r.ticket
	if q.id in ids or q.pad!=id or q.dock!=r.dock or q.core!=r.core or q.box!=r.load.box:return false
	ids[q.id]=true
	if r.load.box:
		if not r.cradle:return false
		away.append(r.load.box)
	if r.phase in ["climb","approach"]:
		if q.get("watch",0) and not M.load_ok(items,r.load,M.MAN*3.):return false
		if q.up!=M.solids(r.load) or q.bulk!=r.load.bulk or q.returned or q.pumped:return false
		if r.phase=="climb" and r.elapsed>=Service.UP:return false
	elif r.phase=="berth":
		if M.count(r.load) or q.returned or q.pumped:return false
	else:
		if r.phase=="fall" and r.elapsed>=Service.DOWN:return false
		if q.returned!=M.solids(r.load) or q.pumped!=r.load.bulk:return false
	return true

static func valid(state:Dictionary,away:Array)->bool:
	if not state.has("orbit"):return true
	if items.is_empty():items=Catalog.new().items
	var s=state.orbit
	if not s is Dictionary or s.get("version")!=1:return false
	if not state.get("industry") is Dictionary or not state.get("port") is Dictionary:return false
	if not state.get("freight") is Dictionary or not seconds(state.get("seconds")):return false
	if not state.industry.get("machines") is Dictionary or not state.port.get("loads") is Dictionary:return false
	for key in ["serial","turns","deliveries","runs","origin","trips"]:
		if not n(s.get(key)):return false
	if s.serial<=s.turns or s.runs>s.turns or s.deliveries>=s.serial:return false
	if not s.get("last_window") is int or s.last_window< -1 or s.last_window>floori(state.seconds/90.):return false
	if not seconds(s.get("fractions"),1.) or not seconds(s.get("epoch"),state.seconds) or not _numbers(s.get("receipts")):return false
	if not Settlement.Voyage.valid(state):return false
	if not Settlement.valid(s,state.port.get("orbital_store",{}),items):return false
	var transfer:Dictionary=s.get("voyage",{})
	var tier:int=transfer.get("yard",0)
	var room:=384+96*(Settlement.racks(state)-int(tier>0))+160*int(tier>=2)
	room-=M.sum(Settlement.Voyage.refund(transfer,true))
	if not wet(s.get("bulk"),room) or not s.get("fleet") is Dictionary or not s.get("log") is Array or s.log.size()>96:return false
	if not M.locker_ok(items,s.get("locker")):return false
	if not s.get("home") is Vector3 or not s.home.is_finite():return false
	if s.get("where") not in ["moon","orbit","up","back","escape"]:return false
	if not n(s.get("ride")) or not seconds(s.get("escape"),Service.DOWN):return false
	if not s.get("motion") is Dictionary:return false
	if s.where!="moon":
		if not s.origin or state.port.get("voyage") or state.get("thrust",false):return false
		var field:Dictionary=state.get("range",{})
		if field.get("inside",false) or field.get("tent",0) or field.get("clip",{}).get("id",0):return false
		if state.freight.get("train",0) or state.freight.get("driving",false):return false
		if not _motion(s.motion):return false
		if s.motion.get("eva",false) and (s.where!="orbit" or s.motion.at.distance_to(Vector3(1.21,5.52,-.82))>86.01):return false
		if s.motion.get("rim",{}) and not preload("res://scripts/frontier/orbit/plans.gd").count(s.get("station",{}).get("modules",{}),"wheel"):return false
	var ids:={}
	var claims:={}
	var request:=""
	var core:=false
	var tracked:=0
	for id in s.fleet:
		var r=s.fleet[id]
		if not n(id) or not r is Dictionary or not _service(r,state,id,away,claims,ids):return false
		if r.request:
			if request:return false
			request=r.request
			if (r.request=="up" and r.phase in ["climb","approach"]) or (r.request=="back" and r.phase=="fall"):tracked=id
		if r.core:
			if core or (s.origin>0)!=(r.phase in ["berth","fall","apron"]):return false
			core=true
		elif not s.origin and (r.mode!="off" or r.phase!="stand"):return false
	if not Settlement.assigned(s):return false
	if tracked:
		if s.ride!=tracked or s.where!=request:return false
	elif s.ride or s.where in ["up","back"]:return false
	if request=="back" and s.where not in ["orbit","back"]:return false
	if request=="up" and s.where not in ["moon","up"]:return false
	for q in s.log:
		if not _ticket(q,state.seconds,true) or ids.has(q.id):return false
		ids[q.id]=true
	for uid in ids:
		if uid>=s.serial:return false
	return true

static func _motion(p:Dictionary)->bool:
	if not p.get("assisted",true) is bool or not n(p.get("route",0)):return false
	for k in ["eva","returning"]:
		if not p.get(k,false) is bool:return false
	if p.get("returning",false) and not p.get("eva",false):return false
	if not preload("res://scripts/frontier/orbit/rim_motion.gd").valid(p.get("rim",{})):return false
	if p.get("eva",false) and p.get("rim",{}):return false
	for key in ["at","v"]:
		if not p.get(key) is Vector3 or not p[key].is_finite() or p[key].length()>620.:return false
	for key in ["yaw","pitch"]:
		if not p.get(key) is float or not is_finite(p[key]) or absf(p[key])>TAU+.01:return false
	return true
