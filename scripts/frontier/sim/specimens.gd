extends RefCounted
## Every physical find has one owner. Installed samples live with the
## machine, stored ones with an actual bench, and carried ones in the pack.
## Analysis consumes a scientific instrument and retains its serial number.
const Survey=preload("res://scripts/frontier/geo/survey.gd")
const Catalog=preload("res://scripts/frontier/industry/catalog.gd")
const Network=preload("res://scripts/frontier/industry/network.gd")
const CATEGORIES=Survey.FIELD
static var _methods:={}
# Fragments of the pre-landing survey. Each recovered reference points at
# one real, still recoverable signal near the writer's position.
const RECORDS:=[
	["A second reflection","crystal","We kept chasing two echoes from the same patch of ground. Turning off the repeater made no difference. Bring a clean sample bag."],
	["Last light","instrument","The shadow beat us back to the rover. The tripod is still out there with three nights of data in its recorder."],
	["The dark grains","inclusion","Most of the sample melted in the furnace. A dark grain survived six passes. There is more of it along the traverse."],
	["Tripod number two","instrument","I left the spare sensor on its legs. If the dust has covered its panel, the orange case should still be visible."],
	["Quiet channel","crystal","Listen on the sampler lead. That steady tone is coming from the rock under the housing. We marked the strongest reading."],
	["Cold crucible","inclusion","After cooldown I found the same bright specks in the slag. Set the separator a little slower on the next run."],
	["End of the reel","instrument","We ran out of tether here. The next instrument on the line still has its own recorder. Collect the whole unit."],
	["Crystal face","crystal","The cutter shook hard as we crossed the vein. The fracture surface catches the low Sun at a very narrow angle."],
	["Third tray","inclusion","Tray three came back heavier. I checked the balance twice. Something in the fines is holding metal that we usually lose."],
	["A way home","instrument","The bearing runs past an old survey post. I marked our last working receiver before we started the return walk."]]
var drawers:={}
var studies:={}
var credits:={}
var surveys:={}
var notes:={}

func snapshot()->Dictionary:
	return {"drawers":drawers,"studies":studies,"credits":credits,"surveys":surveys,"notes":notes}

func restore(data:Dictionary)->void:
	for key in snapshot():set(key,data.get(key,{}))

func benches(w:Node)->Array:
	var room:int=w.hab.zone_at(w.actor.position)
	if not room or "lab" not in w.hab.room_functions(room):return []
	var ids:=[]
	var owner:int=w.hab.owners.get(room,0)
	if w.hab.pieces.get(owner,{}).get("kind")=="workshop":ids.append(owner)
	for id in w.hab.fixtures.get(owner,[]):
		if w.hab.pieces[id].kind=="lab":ids.append(id)
	ids.sort_custom(func(a,b):
		return w.actor.position.distance_squared_to(w.hab.pieces[a].pos)<w.actor.position.distance_squared_to(w.hab.pieces[b].pos))
	return ids

func store(w:Node,serial:String)->String:
	var local:=benches(w)
	if local.is_empty():return "Enter a powered, breathable lab"
	var item:String=w.ops.fragments.get(serial,"")
	if item=="" or w.pilot.take(item,1)!=1:return "Find no longer in pack"
	w.ops.fragments.erase(serial)
	var id:int=local.front()
	var slot:Dictionary=drawers.get_or_add(id,{})
	slot[serial]=item
	return "Stored at bench %03d   ·   "%id+w.item(item)

func withdraw(w:Node,id:int,serial:String)->String:
	if id not in benches(w):return "Visit the room with bench %03d"%id
	var item:String=drawers.get(id,{}).get(serial,"")
	if item=="":return "Find no longer in storage"
	if w.pilot.retain(item,1)!=1:return "Make room in your pack"
	w.ops.fragments[serial]=item
	_remove(id,serial)
	return "Collected "+w.item(item)

func _remove(id:int,serial:String)->void:
	drawers[id].erase(serial)
	if drawers[id].is_empty():drawers.erase(id)

func locate_instrument(w:Node)->Dictionary:
	var local:=benches(w)
	if local.is_empty():return {}
	var serial:Variant=w.ops.fragments.find_key("instrument")
	if serial!=null:return {"id":0,"serial":serial}
	for id in local:
		serial=drawers.get(id,{}).find_key("instrument")
		if serial!=null:return {"id":id,"serial":serial}
	return {}

func _consume(w:Node,source:Dictionary)->bool:
	if source.is_empty():return false
	if source.id:
		_remove(source.id,source.serial)
	else:
		if w.pilot.take("instrument",1)!=1:return false
		w.ops.fragments.erase(source.serial)
	return true

func study(w:Node,key:String)->String:
	if key not in w.net.recipes or not w.net.recipes[key].alternate:return "Select an alternate method"
	if w.net.learned.has(key):return "Method already known"
	if benches(w).is_empty():return "Requires an analysis bench in this room"
	var source:=locate_instrument(w)
	if not _consume(w,source):return "Bring a scientific instrument to this lab"
	studies[source.serial]=key
	w.net.learned[key]=true
	w.ops.history.append("Research · "+w.net.recipes[key].name)
	return "Learned "+w.net.recipes[key].name

func credit_limit(w:Node)->int:
	# Do not let a repeat study consume the last instrument needed to
	# complete the full methods catalogue.
	var count:=0
	for recipe in w.net.recipes.values():
		if recipe.alternate:count+=1
	return CATEGORIES.instrument-count

func confirm_study(w:Node,key:String)->String:
	if not w.net.learned.has(key) or not w.net.recipes.get(key,{}).get("alternate",false):return "Analyse this method first"
	if credits.size()>=credit_limit(w):return "Reserve remaining instruments for new methods"
	var source:=locate_instrument(w)
	if not _consume(w,source):return "Bring a scientific instrument to this lab"
	credits[source.serial]=key
	return "One survey credit   ·   Redeem at a Survey terminal"

func remaining()->int:return credits.size()-surveys.size()

func transcribe(w:Node,serial:String)->String:
	if w.ops.fragments.get(serial)!="log":return "Field record unavailable"
	var found:Dictionary=w.geo.survey.catalog.get(serial,{})
	if found.is_empty():return "Record has no survey reference"
	var number:=int(serial.get_slice("_",1))
	var record:Array=RECORDS[number%RECORDS.size()]
	var claimed:={}
	for entry in notes.values():claimed[entry.target]=true
	var signals:Array=w.geo.nearest(record[1],found.anchor,1,"rare",claimed)
	if signals.is_empty():signals=w.geo.nearest(record[1],found.anchor,1,"rare")
	var target:String=signals.front().id if not signals.is_empty() else serial
	if w.pilot.take("log",1)!=1:return "Bring the record with you"
	w.ops.fragments.erase(serial)
	notes[serial]={"target":target,"title":"%02d    %s"%[number+1,record[0]],"text":record[2]}
	return "Filed in Records   ·   "+str(record[0])

func chart(w:Node,item:String)->String:
	if not w.career.room_here(w,"observatory"):return "Visit a powered Survey terminal"
	if remaining()<=0:return "Confirm a known method at the lab first"
	if item not in CATEGORIES:return "Choose a survey target"
	var detected:Array=w.geo.nearest(item,w.actor.position,1,"rare",w.pilot.visited)
	if detected.is_empty():return "No uncharted signal of this type"
	var d:Dictionary=detected.front()
	surveys[d.id]=true
	w.pilot.visited[d.id]=true
	w.pilot.pin=d.duplicate()
	return ""

static func _register(taken:Dictionary,seen:Dictionary,serial:Variant,item:Variant)->bool:
	if not serial is String or not item is String or item not in CATEGORIES:return false
	var number:=int(serial.get_slice("_",1))
	if number<0 or number>=CATEGORIES[item] or serial!="%s_%03d"%[item,number]:return false
	if seen.has(serial) or not is_same(taken.get(serial),1):return false
	seen[serial]=true
	return true

static func valid(state:Dictionary)->bool:
	if not state.get("ops",{}) is Dictionary:return false
	var ops:Dictionary=state.get("ops",{})
	if not ops.has("collection"):return true
	if not ops.collection is Dictionary or not ops.get("fragments") is Dictionary or not ops.get("part_ids") is Dictionary:return false
	var data:Dictionary=ops.collection
	for key in ["drawers","studies","credits","surveys","notes"]:
		if not data.get(key) is Dictionary:return false
	for name in ["geography","construction","industry","pilot"]:
		if not state.get(name) is Dictionary:return false
	if not state.pilot.get("cargo") is Dictionary:return false
	if not state.geography.get("taken") is Dictionary or not state.construction.get("sites") is Dictionary:return false
	if not state.industry.get("machines") is Dictionary or not state.industry.get("learned") is Dictionary:return false
	if _methods.is_empty():
		for recipe in Catalog.new().recipes.values():
			if recipe.alternate:_methods[recipe.id]=true
	if data.credits.size()>CATEGORIES.instrument-_methods.size():return false
	var seen:={}
	var counts:={}
	var taken:Dictionary=state.geography.taken
	for serial in ops.fragments:
		var item:Variant=ops.fragments[serial]
		if not _register(taken,seen,serial,item):return false
		counts[item]=counts.get(item,0)+1
	for key in CATEGORIES:
		if counts.get(key,0)!=state.pilot.cargo.get(key,0):return false
	for id in data.drawers:
		if not id is int or not state.construction.sites.get(id) is Dictionary:return false
		if state.construction.sites.get(id,{}).get("kind") not in ["lab","workshop"]:return false
		if not data.drawers[id] is Dictionary or data.drawers[id].is_empty():return false
		for serial in data.drawers[id]:
			if not _register(taken,seen,serial,data.drawers[id][serial]):return false
	for id in ops.part_ids:
		if not id is int or not ops.part_ids[id] is Dictionary:return false
		if not state.industry.machines.get(id,{}) is Dictionary:return false
		for name in ops.part_ids[id]:
			if name not in ["crystal","inclusion"]:return false
		for key in ["crystal","inclusion"]:
			var ids:Variant=ops.part_ids[id].get(key,[])
			if not ids is Array or ids.size()>3:return false
			var m:Dictionary=state.industry.machines.get(id,{})
			if not is_same(ids.size(),m.get("boost" if key=="crystal" else "recovery",0)):return false
			for serial in ids:
				if not _register(taken,seen,serial,key):return false
	for id in state.industry.machines:
		if not state.industry.machines[id] is Dictionary:return false
		var m:Dictionary=state.industry.machines[id]
		if not Network.valid_recovery(m):return false
		if (m.get("boost",0) or m.get("recovery",0)) and not ops.part_ids.has(id):return false
	var studied:={}
	for results in [data.studies,data.credits]:
		for serial in results:
			var method:Variant=results[serial]
			if not method is String or method not in _methods or not is_same(state.industry.learned.get(method),true):return false
			if not _register(taken,seen,serial,"instrument"):return false
			if is_same(results,data.studies):
				if studied.has(method):return false
				studied[method]=true
	for serial in data.notes:
		if not _register(taken,seen,serial,"log"):return false
		var record:Variant=data.notes[serial]
		if not record is Dictionary or not record.get("title") is String or not record.get("text") is String:return false
		if not _signal_id(record.get("target")):return false
	for serial in data.surveys:
		if not _signal_id(serial) or not is_same(data.surveys[serial],true):return false
	# Older saves only kept the names of learned methods. They may
	# account for one spent instrument each, never a second copy.
	var legacy:=0
	for id in taken:
		if not id is String:return false
		if id.get_slice("_",0) not in CATEGORIES or id in seen:continue
		if not _signal_id(id) or not id.begins_with("instrument_") or not is_same(taken[id],1):return false
		legacy+=1
	if legacy+studied.size()>state.industry.learned.size():return false
	return data.surveys.size()<=data.credits.size()

static func _signal_id(serial:Variant)->bool:
	if not serial is String:return false
	var item:String=serial.get_slice("_",0)
	if item not in CATEGORIES:return false
	var number:=int(serial.get_slice("_",1))
	return number>=0 and number<CATEGORIES[item] and serial=="%s_%03d"%[item,number]
