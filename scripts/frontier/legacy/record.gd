extends RefCounted
## Optional extension. Older colonies have no ledger. Uninstalled properties
## may outlive a demolished anchor, so save the site number, never a reference.
const C:=preload("res://scripts/frontier/legacy/charters.gd")
const SAMPLE:=1.
const LIMIT:=2147483647

static func fresh()->Dictionary:
	var jobs:={}
	for key:String in C.KEYS:
		jobs[key]={"site":0,"level":0,"paid":{},"watch":0.}
	jobs.rail.merge({"rides":0,"loads":0,"meters":{}})
	return {"version":1,"fraction":0.,"jobs":jobs,
		"order":{"number":0,"active":false,"landed":{}}}

static func _within(n:Variant,top:int)->bool:
	return n is int and n>=0 and n<=top

static func _counted(goods:Variant,bill:Dictionary)->bool:
	if not goods is Dictionary or goods.size()>bill.size():return false
	for k in goods:
		if not k is String or k not in bill or not _within(goods[k],bill[k]) or not goods[k]:return false
	return true

static func _time(n:Variant,top:float)->bool:
	return n is float and is_finite(n) and n>=0. and n<top

static func _valid_rail(q:Dictionary,serial:int)->bool:
	if not _within(q.get("rides"),LIMIT) or not _within(q.get("loads"),LIMIT):return false
	if not q.get("meters") is Dictionary or q.meters.size()>serial:return false
	for id in q.meters:
		if not _within(id,serial-1) or id<2:return false
		var m:Variant=q.meters[id]
		if not m is Array or m.size()!=2:return false
		if not _within(m[0],LIMIT) or not _within(m[1],LIMIT):return false
	if not q.site and (q.rides or q.loads or q.meters):return false
	if q.level:
		var duty:Array=C.TRACK[q.level-1]
		if q.rides<duty[2] or q.loads<duty[3]:return false
	return true

static func valid(state:Dictionary)->bool:
	if not state.has("legacy"):return true
	var s:Variant=state.legacy
	if not s is Dictionary:return false
	if s.is_empty():return true
	if not s.get("version") is int or s.version!=1 or s.size()!=4:return false
	if not _time(s.get("fraction"),SAMPLE) or not s.get("jobs") is Dictionary or s.jobs.size()!=3:return false
	if not state.get("next_id") is int or state.next_id<2:return false
	var sites:Dictionary={}
	if state.get("construction") is Dictionary and state.construction.get("sites") is Dictionary:sites=state.construction.sites
	var started:=false
	for key:String in C.KEYS:
		if not s.jobs.get(key) is Dictionary:return false
		var q:Dictionary=s.jobs[key]
		var sky:=key=="array" and q.has("sky")
		if q.size()!=(7 if key=="rail" else 4+int(sky)):return false
		if not _within(q.get("level"),3) or not _within(q.get("site"),state.next_id-1) or q.site==1:return false
		if sky and (q.level!=3 or not preload("res://scripts/frontier/legacy/sky_fields.gd").valid(q.sky)):return false
		var phase:Array=C.stage(key,q.level)
		if not _time(q.get("watch"),phase[2]) or not _counted(q.get("paid"),phase[1]):return false
		if q.level==3 and q.paid:return false
		if q.watch and q.paid!=phase[1]:return false
		if not q.site and (q.level or q.paid):return false
		if q.site:
			started=true
			if not q.level and not q.paid:return false
			if sites.has(q.site) and (not sites[q.site] is Dictionary or sites[q.site].get("kind")!=C.ANCHORS[key]):return false
		if key=="rail" and not _valid_rail(q,state.next_id):return false
	if not s.get("order") is Dictionary or s.order.size()!=3:return false
	var order:Dictionary=s.order
	if not _within(order.get("number"),LIMIT) or not order.get("active") is bool:return false
	if not _counted(order.get("landed"),C.contract(order.number).bill):return false
	if not order.active and order.landed:return false
	if not started and not order.active and not order.number:return true
	if state.get("sandbox",false)==true:return true
	return state.get("career") is Dictionary and state.career.get("era") is int and state.career.era==9
