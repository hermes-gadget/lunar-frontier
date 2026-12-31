extends RefCounted
## A single owner for each mounted tool, cart and traveller. Validate the
## record before restoring a single node, with no assumptions about input.
const Parts:=preload("res://scripts/frontier/range/reliefs.gd")
const Archive:=preload("res://scripts/frontier/range/archive.gd")
const Library:=preload("res://scripts/frontier/industry/catalog.gd")
static var catalog:Library

static func num(x:Variant,cap:float,low:=0.)->bool:
	return (x is int or x is float) and is_finite(float(x)) and x>=low and x<=cap
static func count(x:Variant,n:=2147483647)->bool:return x is int and x>=0 and x<=n
static func point(v:Variant)->bool:
	return v is Vector3 and v.is_finite() and maxf(absf(v.x),absf(v.z))<8040. and absf(v.y)<2600.

static func _car(v:Dictionary,site:Dictionary)->bool:
	if not site:return v.is_empty()
	if not count(v.get("id")) or site.get("id")!=v.id or not point(v.get("p")) or v.p!=site.get("pos"):return false
	if not v.get("stock") is Dictionary or not v.get("modules") is Array or v.modules.size()>2:return false
	for key in v.modules:
		if key not in Parts.HARDPOINTS or v.modules.count(key)!=1:return false
	if not catalog:catalog=Library.new()
	for key in v.stock:
		if not key is String or key not in catalog.items or catalog.items[key].fluid or not count(v.stock[key],1000000) or v.stock[key]==0:return false
	if catalog.mass(v.stock)>Parts.TONNES+.01:return false
	if not v.get("tripped") is bool or not v.get("alert") is bool:return false
	if not num(v.get("energy"),48.) or not num(v.get("air"),1800.) or not num(v.get("heat"),100.) or not num(v.get("travel"),1.e12):return false
	if not num(v.get("speed"),11.51,-4.51) or not num(v.get("fall"),100.,-200.):return false
	return num(v.get("yaw"),TAU+.01,-TAU-.01) and num(v.get("pitch"),.46,-.46) and num(v.get("roll"),.42,-.42)

static func _story(s:Dictionary,learned:Dictionary,at:float,v:Dictionary)->bool:
	if not s.get("progress") is Array or s.progress.size()!=5:return false
	for i in 5:
		var q=s.progress[i]
		if not q is Dictionary or not count(q.get("phase"),5) or not count(q.get("trials")):return false
		if not q.get("setting") is Vector2i or not count(q.setting.x,6) or not count(q.setting.y,6):return false
		if not q.get("staff") is bool or not q.get("log") is bool or q.log!=(q.phase>=2):return false
		if q.phase>=2 and not q.staff or q.phase==0 and q.staff:return false
		if q.phase<3 and (q.trials or q.setting!=Vector2i.ZERO):return false
		if q.phase>=4 and (q.trials==0 or q.setting!=Archive.TARGET[i]):return false
		if not q.get("result") is int or (q.phase<5 and q.result!=-1) or (q.phase==5 and not count(q.result,0 if i==4 else 1)):return false
		if not q.phase:continue
		if i in [1,2] and s.progress[0].phase<2:return false
		if i==3 and (s.progress[1].phase<2 or s.progress[2].phase<2):return false
		if i==4:
			for prior in 4:
				if s.progress[prior].phase<5:return false
	for side in 2:
		var key:String=["brine_return","fines_return"][side]
		if learned.get(key,false)!=(s.progress[0].result==side):return false
	if not count(s.get("attempt")) or not count(s.get("home")) or not count(s.get("trades")):return false
	if not s.get("last") is int or s.last< -1 or s.last>floori(at/600.) or s.trades>s.last+1:return false
	if (s.last==-1)!=(s.trades==0) or s.trades and s.progress[2].result!=1:return false
	if s.get("rescue") not in ["","window","escort","aboard","home"]:return false
	if s.rescue!="" and (not s.attempt or s.progress[4].phase<4):return false
	if (s.rescue=="home")!=(s.home>0) or (s.rescue=="home")!=(s.progress[4].phase==5):return false
	if s.rescue in ["window","escort","aboard"] and (not v or "jump_seats" not in v.modules):return false
	return num(s.get("left"),Archive.WINDOW) and (s.left>0.)==(s.rescue in ["window","escort"])

static func _escort(team:Dictionary,active:bool)->bool:
	if not active:return team.is_empty()
	if not team.get("path") is PackedVector3Array or team.path.size()>8192 or not team.path.size():return false
	if not team.get("feet") is Array or team.feet.size()!=2 or not team.get("index") is Array or team.index.size()!=2:return false
	for p in team.path:
		if not point(p):return false
	for i in 2:
		if not point(team.feet[i]) or not count(team.index[i],team.path.size()-1):return false
	return true

static func _gear(gear:Dictionary,serial:int)->bool:
	if gear.size()>128:return false
	for id in gear:
		if not count(id,serial-1) or id==0:return false
		var g=gear[id]
		if not g is Dictionary or g.get("kind") not in Parts.EQUIPMENT or not point(g.get("p")) or not point(g.get("end")):return false
		if not num(g.get("height"),50.) or not num(g.get("yaw"),1000000.,-1000000.):return false
		var reach:float=g.p.distance_to(g.end)
		if g.kind=="drop_anchor":
			if reach>75.01 or reach<1.59 or g.end.y>=g.p.y:return false
		elif reach>.001:return false
		if not num(g.get("air"),1800. if g.kind=="survey_lamp" else (600. if g.kind=="field_tent" else 0.)):return false
	return true

static func valid(state:Dictionary)->bool:
	var site:={}
	var sites=state.construction.get("sites",{})
	if not sites is Dictionary:return false
	for id in sites:
		if not sites[id] is Dictionary or sites[id].get("kind")!=Parts.CAR:continue
		if site or sites[id].get("id")!=id:return false
		site=sites[id]
	var learned=state.industry.get("learned",{})
	if not learned is Dictionary:return false
	var s=state.get("range")
	if not state.has("range"):return not site and not learned.has("brine_return") and not learned.has("fines_return")
	if not s is Dictionary:return false
	for k in ["archive","kit","clip","team","vehicle"]:
		if not s.get(k) is Dictionary:return false
	if not s.get("climate") is Array or s.climate.size()!=3:return false
	for i in 3:
		if not num(s.climate[i],[120.,180.,20.][i]):return false
	if not count(s.get("serial")) or not _gear(s.kit,s.serial):return false
	if not _car(s.vehicle,site) or not _story(s.archive,learned,state.seconds,s.vehicle):return false
	var control:Dictionary=s.archive.progress[3]
	var routes=state.industry.get("machines",{})
	if not routes is Dictionary:return false
	for station in routes.values():
		if not station is Dictionary:return false
		if station.get("feeder",0)==240 and control.result!=1:return false
		if station.get("reclaimed",false) and control.result!=0:return false
	if s.archive.progress[2].result==0:
		var cuts=state.geography.get("edits",[])
		if not cuts is Array or not Archive.Crossing.valid(cuts):return false
	if not _escort(s.team,s.archive.rescue=="escort"):return false
	if not s.get("inside") is bool or not s.get("drive") is bool or s.drive and not s.inside or s.inside and not site:return false
	if not count(s.get("tent")) or not count(s.clip.get("id")) or not num(s.clip.get("line"),1.):return false
	if s.tent and s.kit.get(s.tent,{}).get("kind")!="field_tent":return false
	if s.clip.id and s.kit.get(s.clip.id,{}).get("kind")!="drop_anchor":return false
	var located:=int(s.inside)+int(s.tent!=0)+int(s.clip.id!=0)
	if not located:return true
	if located!=1 or state.freight.get("train",0) or state.freight.get("driving",false) or state.get("thrust",false):return false
	if not point(state.actor.get("p")):return false
	if s.inside and state.actor.p.distance_to(s.vehicle.p)>7.1:return false
	if s.tent and state.actor.p.distance_to(s.kit[s.tent].p)>3.4:return false
	if s.clip.id and state.actor.p.distance_to(s.kit[s.clip.id].p)>76.4:return false
	return true
