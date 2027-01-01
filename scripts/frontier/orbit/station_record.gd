extends RefCounted
## Validate the station before activating the saved camera or simulating a
## shift. Older Cairn flights always arrive at a single, unexpanded core.
const Station:=preload("res://scripts/frontier/orbit/station.gd")
const P:=Station.P
const M:=Station.M
const Life:=Station.Life
const Trade:=preload("res://scripts/frontier/orbit/trade.gd")
const Voyage:=preload("res://scripts/frontier/orbit/voyage_record.gd")
const Watch:=preload("res://scripts/frontier/orbit/watch.gd")

static func racks(state:Dictionary)->int:
	return int(state.get("orbit",{}).get("voyage",{}).get("yard",0)>0)+P.count(state.get("orbit",{}).get("station",{}).get("modules",{}),"rack")

static func reserve(state:Dictionary)->Dictionary:
	var data:Dictionary=state.get("orbit",{}).get("station",{})
	var held:Dictionary=data.get("project",{}).get("cost",{}).duplicate()
	if data.get("life",{}).get("call",0):M.add(held,Life.TRANSFER)
	M.add(held,Voyage.refund(state.get("orbit",{}).get("voyage",{})))
	return held

static func _lift(job:Variant,modules:Dictionary)->bool:
	if not job is Dictionary:return false
	if not job:return true
	if not job.get("piece") is Dictionary or job.get("method") not in Station.METHODS:return false
	var m:Dictionary=job.piece
	if not m.get("kind") in P.PROJECTS or not m.get("parent") is int or not modules.has(m.parent):return false
	if not m.get("face") is int or m.face<0 or m.face>=4:return false
	if P.offer(m.parent,modules[m.parent],m.face,m.kind)!=m:return false
	if P.issue(modules,m,P.footprints(modules)):return false
	if m.kind in ["wheel","gantry"] and P.count(modules,m.kind):return false
	if m.kind=="dock" and P.count(modules,"dock")>=15:return false
	if not job.get("cost") is Dictionary or job.cost!=P.COST[m.kind]:return false
	return job.get("duration") is float and job.duration==Station.duration(m.kind) and job.get("elapsed") is float and is_finite(job.elapsed) and job.elapsed>=0. and job.elapsed<=job.duration

static func valid(o:Dictionary,store:Variant,items:Dictionary)->bool:
	if not Watch.valid(o.get("watch",{})):return false
	var data=o.get("station",{})
	if not data is Dictionary:return false
	if not data:
		return Trade.valid(o.get("trade",{}),{})
	if not o.origin or not data.get("version") is int or data.version!=1:return false
	if not data.get("serial") is int or data.serial<2 or data.serial>2147483647:return false
	if not P.valid(data.get("modules"),data.serial):return false
	var modules:Dictionary=data.modules
	if not _lift(data.get("project"),modules):return false
	if not data.get("builds") is Dictionary:return false
	var total:=0
	for method in Station.METHODS:
		var n=data.builds.get(method)
		if not n is int or n<0 or n>data.serial:return false
		total+=n
	if total+2!=data.serial:return false
	if not Life.valid(data.get("life"),modules):return false
	if not Trade.valid(o.get("trade",{}),modules):return false
	var n_racks:=P.count(modules,"rack")+int(o.get("voyage",{}).get("yard",0)>0)
	if not M.Holds.fits(items,store,96+32*n_racks,7200.+2400.*n_racks):return false
	var held:Dictionary=store.duplicate()
	M.add(held,Voyage.refund(o.get("voyage",{})))
	if data.project:M.add(held,data.project.cost)
	if data.life.call:M.add(held,Life.TRANSFER)
	if not M.Holds.fits(items,held,96+32*n_racks,7200.+2400.*n_racks):return false
	return true

static func assigned(o:Dictionary)->bool:
	var modules:Dictionary=o.get("station",{}).get("modules",{})
	var docks:=1+P.count(modules,"dock")
	var flight:=0
	var active:={}
	for r:Dictionary in o.fleet.values():
		if r.dock>=docks:return false
		if r.phase in ["climb","approach","berth"]:
			if active.has(r.dock):return false
			active[r.dock]=true
		var watch:Variant=r.ticket.get("watch",0)
		if not watch is int or watch<0 or watch>4:return false
		if watch and r.phase in ["climb","approach"]:
			if flight or r.request or r.core or watch!=o.get("station",{}).get("life",{}).get("call",0):return false
			flight=watch
	return true
