extends RefCounted
## An optional delayed reply to a field pulse. The archived signal points to
## a gallery, never directly through rock at the parked expedition probe.
const Finds:=preload("res://scripts/frontier/geo/expedition_find.gd")
const SITES:=Finds.SITES
const DELAY:=2.8
var _pending:=""
var _time:=0.
var _sample:=0.
var _last:Dictionary={}

func save(data:Dictionary)->void:
	# A probe picked up during the delay already filed its own signal.
	if _pending!="" and not data.echoes.has(_pending):
		data.pending_echo={"item":_pending,"left":_time}

func restore(data:Dictionary)->void:
	if not data.has("pending_echo"):return
	_pending=data.pending_echo.item
	_time=data.pending_echo.left

static func item_for(serial:String)->String:
	for item in SITES:
		if SITES[item].id==serial:return item
	return ""

static func _near(w:Node,d:Dictionary)->bool:
	return w.actor.position.distance_squared_to(d.area)<145.*145.

func _detect(w:Node,heard:Dictionary)->String:
	# First local approach is enough to trigger the passive receivers,
	# even before the regional relays are available after Foundations.
	var pulse:bool=w.pulse>0. and not is_same(w.readings,_last)
	if pulse:_last=w.readings
	var best:=INF
	var reply:=""
	for item in SITES:
		if heard.has(item):continue
		var rule:Dictionary=SITES[item]
		var d:Dictionary=w.geo.survey.catalog.get(rule.id,{})
		if d.is_empty() or d.amount<=0:continue
		if not _near(w,d) and (not pulse or w.era()<rule.era):continue
		var distance:float=w.actor.position.distance_squared_to(d.area)
		if distance<best:
			best=distance
			reply=item
	return reply

func tick(w:Node,dt:float,heard:Dictionary)->void:
	if heard.size()>=SITES.size():return
	_sample-=dt
	if _pending.is_empty():
		if _sample>0.:return
		_sample=.42
		if not w or not w.get("live") or w.get("pulse")==null:return
		_pending=_detect(w,heard)
		_time=DELAY
		return
	_time-=dt
	if _time>0.:return
	if not heard.has(_pending):
		var rule:Dictionary=SITES[_pending]
		heard[_pending]=true
		w.audio.one("scan","Interface",-4.,.67)
		w.report("Delayed echo   ·   "+rule.title,w.controls.hint("map")+"   Journal   /   Leads   ·   "+rule.cave)
	_pending=""

# Keep display, storage checks and the authoritative lab transaction together.
# The generic scientific-instrument pool can never substitute for a probe.
static func analyse(w:Node,lab,serial:String)->String:
	var item:=item_for(serial)
	if item.is_empty():return "Select an expedition probe"
	var rule:Dictionary=SITES[item]
	if lab.evidence.has(serial) or w.net.learned.has(rule.recipe):return "Probe already analysed"
	var hold:String=lab.research_hold(w)
	if hold:return hold
	var benches:Array=lab.benches(w)
	var portable:bool=w.get("expeditions") and w.expeditions.lab()
	if benches.is_empty() and not portable:return "Enter a powered, breathable lab"
	if w.geo.survey.taken.get(serial,0)!=1:return "Recover the original probe"
	var source:=0
	for id in benches:
		if lab.drawers.get(id,{}).get(serial)==item:
			source=id
			break
	if source:
		lab._remove(source,serial)
	else:
		if w.ops.fragments.get(serial)!=item or w.pilot.take(item,1)!=1:return "Bring the "+w.item(item)+" to this room"
		w.ops.fragments.erase(serial)
	lab.echoes[item]=true
	if portable:w.expeditions.car.energy-=.25
	lab.evidence[serial]=rule.recipe
	w.net.learned[rule.recipe]=true
	var name:String=w.net.recipes[rule.recipe].name
	w.ops.history.append(rule.title+" · "+name)
	return "Learned "+name

static func reports(w:Node,lab)->Array:
	var rows:=[]
	for item in lab.echoes:
		var rule:Dictionary=SITES[item]
		var d:Dictionary=w.geo.survey.catalog.get(rule.id,{})
		if d.is_empty():continue
		var recovered:bool=d.amount==0
		var analysed:bool=lab.evidence.has(rule.id)
		var label:String=rule.title
		var clue:String=rule.clue
		var target:={"name":rule.cave+"  /  Entrance","id":"relay_"+item,"pos":d.entrance}
		var source:String="Delayed echo   /   "+rule.cave
		var lost:=false
		if analysed:
			clue=rule.evidence+"  "+w.net.recipes[rule.recipe].name+" is in Research records."
		elif recovered:
			clue="At a powered lab, open Research → Finds. Analyse the recovered probe to decode its process data."
			for box in w.caches.values():
				if box.get("specimens",{}).has(rule.id):
					# The instrument has moved. Tracking the original cave entrance
					# at this point would send the player back to an empty site.
					lost=true
					target={"name":"Lost pack   %03d"%box.id,"id":box.id,"pos":box.pos}
					source=target.name
					clue="Recover your probe from the marked pack, then take it to a powered lab."
					break
		rows.append({"key":"echo_"+item,"title":label,"source":source,
			"text":clue,"transcript":rule.call,"pin":target,"radius":0.,"cave":"" if lost else rule.cave,"item":w.item(item),
			"done":recovered and not lost,"analysed":analysed,"lost":lost})
	return rows

static func valid(data:Dictionary,taken:Dictionary,seen:Dictionary,learned:Dictionary)->bool:
	var echoes:Variant=data.get("echoes",{})
	var records:Variant=data.get("evidence",{})
	if not echoes is Dictionary or not records is Dictionary:return false
	if data.has("pending_echo"):
		var pending:Variant=data.pending_echo
		if not pending is Dictionary or not pending.get("item") is String:return false
		if pending.item not in SITES or echoes.has(pending.item):return false
		var left:Variant=pending.get("left")
		if not left is float or not is_finite(left) or left<=0. or left>DELAY:return false
	for key in echoes:
		if not key is String or key not in SITES or not is_same(echoes[key],true):return false
	for key in records:
		if not key is String or item_for(key).is_empty():return false
	for item in SITES:
		var rule:Dictionary=SITES[item]
		var serial:String=rule.id
		if records.has(serial):
			if seen.has(serial) or not is_same(records[serial],rule.recipe):return false
			if not is_same(learned.get(rule.recipe),true):return false
			seen[serial]=true
		elif learned.has(rule.recipe):return false
		if taken.has(serial):
			if not seen.has(serial) or not is_same(taken[serial],1) or not echoes.has(item):return false
		elif seen.has(serial):return false
	return true

static func untracked(stock:Variant)->bool:
	if not stock is Dictionary:return true
	for item in SITES:
		if stock.has(item):return true
	return false

static func legacy(state:Dictionary)->bool:
	# Old builds never wrote expedition probes. Removing a missing or
	# corrupt collection cannot turn off the ownership checks on new items.
	for pair in [["pilot","cargo"],["industry","learned"],["geography","taken"]]:
		var record:Variant=state.get(pair[0],{})
		if not record is Dictionary or not record.get(pair[1],{}) is Dictionary:return false
		var keys:Dictionary=record.get(pair[1],{})
		for item in SITES:
			var rule:Dictionary=SITES[item]
			if keys.has(item) or keys.has(rule.id) or keys.has(rule.recipe):return false
	return true
