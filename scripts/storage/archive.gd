class_name ColonyArchive
extends RefCounted
## A colony is a versioned tree of values. Scene nodes, code and object
## resources are never deserialised from a player save. Each slot keeps its
## previous valid generation through a failed write or an interrupted rename.
const Run := preload("res://scripts/storage/expedition_record.gd")
const FOLDER := "user://colonies/"
const PRE_FRONTIER := FOLDER+"legacy-1/"
const MAGIC := 0x4C465231
const FORMAT := 1
const MAX_BYTES := 192*1024*1024
const Expansion := preload("res://scripts/frontier/sim/manifest.gd")
var frontier := false
const HEADER := 48
const Crossing:=preload("res://scripts/sim/crossing.gd")
const Catalog := preload("res://scripts/sim/catalog.gd")
const Book := preload("res://scripts/sim/process_book.gd")
const Imprints:=preload("res://scripts/world/pressure_record.gd")
const PolarLog:=preload("res://scripts/sim/polar_archive.gd")
const Commissions:=preload("res://scripts/sim/commissions.gd")
const Condition:=preload("res://scripts/sim/condition.gd")
const RangeSite:=preload("res://scripts/sim/flight_range.gd")
const Work:=preload("res://scripts/sim/work_orders.gd")
const Channel:=preload("res://scripts/audio/watch_channel.gd")
const Pantry:=preload("res://scripts/sim/provisions.gd")
const Geology:=preload("res://scripts/world/geology.gd")
const Fleet:=preload("res://scripts/routes/fleet.gd")
const Heat:=preload("res://scripts/sim/concentrator.gd")
const Meridian:=preload("res://scripts/sim/meridian.gd")
const MANUAL := ["slot1","slot2","slot3","slot4","slot5","slot6"]
const AUTOS := ["auto1","auto2","auto3"]
const ALL := ["quick","auto1","auto2","auto3","slot1","slot2","slot3","slot4","slot5","slot6"]
const NAMES := {"slot1":"Manual 01","slot2":"Manual 02","slot3":"Manual 03","slot4":"Manual 04",
	"slot5":"Manual 05","slot6":"Manual 06","quick":"Quick save","auto1":"Autosave 01",
	"auto2":"Autosave 02","auto3":"Autosave 03"}
var error := ""
var used_backup := false
var protected_slots:Dictionary={}


static func path_for(slot: String) -> String:
	return FOLDER+slot+".lfc" if slot in ALL else ""


static func _digest(bytes: PackedByteArray) -> PackedByteArray:
	var checker := HashingContext.new()
	checker.start(HashingContext.HASH_SHA256)
	checker.update(bytes)
	return checker.finish()


static func _stock(items: Variant) -> bool:
	if not items is Dictionary: return false
	for key in items:
		if not Catalog.CARGO.has(key) or not items[key] is int or items[key]<0: return false
	return true


static func _orders(data:Variant, phase:int, sandbox:bool) -> bool:
	if not data is Dictionary or not _stock(data.get("delivered")): return false
	if not data.get("history") is Array or data.history.size()>5: return false
	if not data.get("visited") is Dictionary: return false
	for label in data.visited:
		if not label is String or not data.visited[label] is float or not is_finite(data.visited[label]): return false
	for k in ["routes","consignments","crew"]:
		if not data.get(k) is int or data[k]<0: return false
	if data.crew>3: return false
	for k in ["backup","steady"]:
		if not data.get(k) is float or not is_finite(data[k]) or data[k]<0.: return false
	for k in ["post","underway"]:
		if not data.get(k) is bool: return false
	if not data.get("focused") is String or (data.focused!="" and not Book.RULES.has(data.focused)): return false
	# A save taken during the film always contains the launch-ready state.
	# A reservation without a running controller would strand the player.
	if data.underway:return false
	if data.post and (sandbox or phase!=5 or data.history.size()!=5):return false
	if not sandbox and data.history.size()!=phase-1+int(data.post):return false
	for i in data.history.size():
		var receipt=data.history[i]
		if not receipt is Dictionary or receipt.get("phase")!=i+1: return false
		if not receipt.get("time") is float or not is_finite(receipt.time) or not _stock(receipt.get("goods")): return false
	return true


static func _map(value:Variant) -> bool:
	if not value is Dictionary or not value.get("seen") is Dictionary: return false
	if not value.get("at") is Vector3 or not value.at.is_finite(): return false
	if not value.get("pin") is String or not value.get("site") is int: return false
	if not value.get("km") is float or not is_finite(value.km):return false
	if not value.get("trail") is Dictionary:return false
	var trail:Dictionary=value.trail
	if not Fleet.Survey.valid_notes(trail.get("drafts",{})):return false
	if not trail.get("xz") is Array or not trail.get("cuts") is Array or not trail.get("anchor") is Array: return false
	if not trail.get("gap") is bool or not trail.get("selected") is int: return false
	if trail.xz.size()%2 or trail.xz.size()>34816 or trail.cuts.size()>17408:return false
	for cut in trail.cuts:
		if not cut is int or cut<0 or cut*2>trail.xz.size():return false
	return true


static func _yard(data: Variant) -> bool:
	if not data is Dictionary: return false
	if not Geology.valid_cuts(data.get("cuts",[])):return false
	for k in ["units","lines","leads","pack","truck","caches","printed","shipped","known"]:
		if not data.get(k) is Dictionary: return false
	for k in ["clock","remainder"]:
		if not data.get(k) is float or not is_finite(data[k]) or data[k]<-.00001: return false
	if not data.get("phase") is int or data.phase<1 or data.phase>6: return false
	if not data.get("frames") is int or data.frames<0 or not data.get("counts") is int: return false
	for k in ["pack","truck","printed","shipped"]:
		if not _stock(data[k]): return false
	var used := {}
	for category in ["units","lines","leads","caches"]:
		for id in data[category]:
			if not id is int or id<1 or id>=data.counts or used.has(id): return false
			used[id]=true
			var record = data[category][id]
			if not record is Dictionary or record.get("id",0)!=id: return false
			if category in ["units","caches"]:
				if not record.get("position") is Vector3 or not record.position.is_finite(): return false
				if record.position.length()>4600. or not _stock(record.get("stock")): return false
			else:
				if not data.units.has(record.get("a")) or not data.units.has(record.get("b")): return false
				if record.a==record.b: return false
			if category=="units":
				if not Catalog.CARDS.has(record.get("kind")): return false
				if not record.has_all(["yaw","mineral","cost","level","multiplier","enabled","fault","powered",
					"priority","draw","deploy","duty","flow","energy","batch","in_process","phase","shaft",
					"batches","pressure","age"]): return false
				for k in ["yaw","phase","pressure","energy","deploy","shaft","age"]:
					if not record[k] is float or not is_finite(record[k]): return false
				if not _stock(record.batch) or not _stock(record.get("parts",{})): return false
				if record.has("recipe") and (not Book.RULES.has(record.recipe) or Book.RULES[record.recipe][0]!=record.kind): return false
				if record.has("crew_kw") and (not record.crew_kw is float or not is_finite(record.crew_kw) or record.crew_kw<0. or record.crew_kw>2.):return false
				if not record.get("canopy",true) is bool or not record.get("protected",false) is bool:return false
				if record.kind=="overpass" and not Crossing.valid(record):return false
				if record.kind=="launch" and not RangeSite.valid(record):return false
				if record.kind=="iris" and not Heat.valid(record):return false
				if record.has("surplus") and (record.kind!="electrolyser" or not record.surplus is bool):return false
				if record.kind=="receiver":
					if not record.get("priority_beam") is bool:return false
					if not record.get("acquire") is float or not is_finite(record.acquire):return false
					if record.acquire<0. or record.acquire>Meridian.MIN_FIX:return false
				if record.kind=="digger" and not Catalog.SEAMS.has(record.mineral): return false
				if Catalog.CARDS[record.kind].has("collar"):
					var earlier: int=record.get("parent",0)
					if not data.units.has(earlier) or earlier>=id: return false
					if data.units[earlier].kind!=Catalog.CARDS[record.kind].collar: return false
			elif category=="lines":
				if not record.has_all(["path","cost","filter","enabled","cars","cooldown","delivered","next_car"]): return false
				if not record.path is Dictionary or not record.path.get("points") is PackedVector3Array: return false
				if record.path.points.size()<4 or not record.path.get("length") is float or record.path.length<.01: return false
				if not record.cars is Array: return false
				for car in record.cars:
					if not car is Dictionary or not Catalog.CARGO.has(car.get("item")): return false
					if not car.get("s") is float or not is_finite(car.s): return false
			elif category=="leads" and not record.has_all(["closed","mode"]): return false
	if not PolarLog.valid(data.get("archives",{})):return false
	if not Commissions.valid(data.get("commissions",{})):return false
	return Condition.valid(data.get("condition",{}),data.units) and Work.valid(data) and Fleet.valid(data)


static func _valid(state: Dictionary) -> bool:
	if not state.has_all(["actor","pilot","arrival","seconds","sandbox","unlimited","frames"]): return false
	if not state.actor is Dictionary or not state.actor.has_all(["p","v","yaw","pitch","o2","battery","condition","lamp"]): return false
	if not state.actor.p is Vector3 or not state.actor.p.is_finite(): return false
	if not state.actor.v is Vector3 or not state.actor.v.is_finite(): return false
	if not state.actor.lamp is bool: return false
	for k in ["yaw","pitch","o2","battery","condition"]:
		if not state.actor[k] is float or not is_finite(state.actor[k]): return false
	for k in ["o2","battery","condition"]:
		if not (state.actor[k]>=0. and state.actor[k]<=1.): return false
	if absf(state.actor.p.x)>3100 or absf(state.actor.p.z)>3100 or absf(state.actor.p.y)>2000: return false
	if not state.pilot is Dictionary or not state.pilot.has_all(["frame","v","spin","cleared","charge","chase",
			"seat","lights","yaw","pitch","load"]): return false
	if not state.pilot.frame is Transform3D or not state.pilot.frame.is_finite(): return false
	for k in ["seat","lights","chase","cleared"]:
		if not state.pilot[k] is bool: return false
	for k in ["v","spin"]:
		if not state.pilot[k] is Vector3 or not state.pilot[k].is_finite(): return false
	for k in ["charge","yaw","pitch","load"]:
		if not (state.pilot[k] is float or state.pilot[k] is int) or not is_finite(state.pilot[k]): return false
	if not state.pilot.get("plug",0) is int or state.pilot.get("plug",0)<0:return false
	if not state.pilot.get("auto_lamps",true) is bool:return false
	if not state.pilot.get("low_range",false) is bool:return false
	if not state.pilot.get("inverter",0) is int or state.pilot.get("inverter",0) not in [0,1,2]:return false
	if (state.pilot.get("plug",0)==0)!=(state.pilot.get("inverter",0)==0):return false
	if not state.arrival is Dictionary or not state.arrival.has_all(["hatch","hoist","opened","visited"]): return false
	if not state.arrival.opened is int or state.arrival.opened<0 or state.arrival.opened>3: return false
	if not state.arrival.visited is bool: return false
	for k in ["hatch","hoist"]:
		if not state.arrival[k] is float or not is_finite(state.arrival[k]): return false
	if not state.frames is int or state.frames<0: return false
	if not state.sandbox is bool or not state.unlimited is bool: return false
	if not state.seconds is float or state.seconds<0. or not is_finite(state.seconds): return false
	if state.has("yard") and (not _yard(state.yard) or state.yard.frames!=state.frames): return false
	if state.has("yard") and not state.sandbox:
		var assignments:int=state.yard.get("archives",{}).values().count(PolarLog.RECOVERED)
		var discoveries:=PolarLog.new()
		discoveries.logbook=state.yard.get("archives",{})
		for u:Dictionary in state.yard.units.values():
			if u.kind=="helios":assignments-=1
			if not discoveries.permits(u.get("recipe","")):return false
		for job:Dictionary in state.yard.get("jobs",{}).values():
			for route in job.choices.values():
				if not discoveries.permits(route):return false
		if assignments<0:return false
	if state.has("orders") and (not state.has("yard") or not _orders(state.orders,state.yard.phase,state.sandbox)): return false
	if state.has("map") and not _map(state.map):return false
	if state.has("imprints") and not Imprints.valid(state.imprints):return false
	if state.has("channel") and not Channel.valid(state.channel):return false
	if state.has("pantry") and not Pantry.valid(state.pantry):return false
	if state.has("watch"):
		if not state.watch is Array or state.watch.size()>3:return false
		for member in state.watch:
			if not member is Dictionary:return false
			if member.is_empty():continue
			if member.get("path") not in ["arrival","quarters","lab"]:return false
			for k in ["leg","hub","lab"]:
				if not member.get(k) is int or member[k]<0:return false
			for k in ["clock","heading"]:
				if not member.get(k) is float or not is_finite(member[k]):return false
			if member.clock<0. or member.clock>120. or member.leg>50:return false
	return true


func activate_frontier() -> int:
	# Keep the inactive edition outside the slot list. A second import of
	# the same filename must preserve both generations, even on Windows.
	frontier=true
	protected_slots.clear()
	var moved:=0
	for slot in ALL:
		for suffix in ["",".previous",".part"]:
			var path:=path_for(slot)+str(suffix)
			if not FileAccess.file_exists(path):continue
			var f:=FileAccess.open(path,FileAccess.READ)
			if not f or f.get_length()<HEADER or f.get_32()!=MAGIC or f.get_32()!=FORMAT:continue
			f.close()
			var base:=PRE_FRONTIER+path.get_file()
			var dest:=base
			var serial:=1
			while FileAccess.file_exists(dest):
				serial+=1
				dest=base+"."+str(serial)
			if not FileAccess.file_exists(PRE_FRONTIER.trim_suffix("/")) and DirAccess.make_dir_recursive_absolute(PRE_FRONTIER)==OK and DirAccess.rename_absolute(path,dest)==OK:
				moved+=1
			else:protected_slots[slot]=true
	return moved


func _accepts(state:Dictionary) -> bool:
	return Expansion.valid(state) if frontier else _valid(state)


func _decode(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var f := FileAccess.open(path,FileAccess.READ)
	if not f: return {}
	if f.get_length()<HEADER or f.get_length()>MAX_BYTES+HEADER: return {}
	if f.get_32()!=MAGIC:
		error = "Unrecognised save header."
		return {}
	if f.get_32()!=(Expansion.FORMAT if frontier else FORMAT):
		error = "This save needs a different game version."
		return {}
	var unpacked := f.get_32()
	var packed := f.get_32()
	if unpacked<1 or packed<1 or unpacked>MAX_BYTES or packed+HEADER!=f.get_length(): return {}
	var expected := f.get_buffer(32)
	var data := f.get_buffer(packed)
	f.close()
	if _digest(data)!=expected:
		error = "The file failed its integrity check."
		return {}
	var raw := data.decompress(unpacked,FileAccess.COMPRESSION_ZSTD)
	if raw.size()!=unpacked: return {}
	var result = bytes_to_var(raw)
	if not result is Dictionary or not result.has_all(["state","info"]): return {}
	if not result.info is Dictionary or not result.info.has_all(["stamp","date","sector","order","seconds","creative"]):
		return {}
	if not result.state is Dictionary or not _accepts(result.state): return {}
	return result


func _available(record:Dictionary)->Dictionary:
	if frontier and Run.closed_for(record.state):
		error="Expedition ended before a home was proven."
		return {}
	return record

func read(slot: String) -> Dictionary:
	error = ""
	used_backup = false
	var path := path_for(slot)
	if path.is_empty():
		error = "No such slot."
		return {}
	var ended:=""
	for suffix in ["",".previous",".part"]:
		var record:=_decode(path+suffix)
		if record.is_empty():
			if error.begins_with("This save needs"):return {}
			continue
		# A newer failed attempt can sit over a proven copy. Recover
		# that copy only if it is from the same expedition, never
		# expose some unrelated colony previously occupying the slot.
		if ended!="" and Run.id_for(record.state)!=ended:continue
		if _available(record).is_empty():
			ended=Run.id_for(record.state)
			continue
		used_backup=suffix!=""
		error=""
		return record
	if ended!="":error="Expedition ended before a home was proven."
	elif error.is_empty():error="No readable colony in this slot."
	return {}


func save(slot: String, state: Dictionary, sector: String, order: String) -> bool:
	error = ""
	if slot in protected_slots:
		error="Earlier save could not be archived. Choose another slot."
		return false
	var path := path_for(slot)
	if path.is_empty() or not _accepts(state):
		error = "Could not validate the colony."
		return false
	if DirAccess.make_dir_recursive_absolute(FOLDER)!=OK:
		error = "Cannot create the save folder."
		return false
	if frontier and Run.closed_for(state):
		error="Expedition ended before a home was proven."
		return false
	var info := {"date":Time.get_datetime_string_from_system(false,true),
		"stamp":Time.get_unix_time_from_system(),"sector":sector,"order":order,
		"seconds":state.seconds,"creative":state.sandbox}
	var data := var_to_bytes({"state":state,"info":info})
	var compressed := data.compress(FileAccess.COMPRESSION_ZSTD)
	if data.size()>MAX_BYTES or compressed.is_empty() or compressed.size()>MAX_BYTES:
		error = "The colony exceeds the supported save size."
		return false
	var part := path+".part"
	var last := path+".previous"
	# Keep the same generation that read() would recover. A failed first
	# rename can leave the only complete colony in the temporary file.
	var keep := ""
	for candidate: String in [path,last,part]:
		var prior:=_decode(candidate)
		if not prior.is_empty() and not _available(prior).is_empty():
			keep = candidate
			break
		if error.begins_with("This save needs"):
			error = "The slot belongs to another version. Choose an empty slot."
			return false
	# Move that copy out of the way before WRITE can truncate it. Leave a
	# good primary in place until its replacement has passed verification.
	if keep==part and DirAccess.rename_absolute(part,last)!=OK:
		error = "Could not preserve the recovered save."
		return false
	error = ""
	var f := FileAccess.open(part,FileAccess.WRITE)
	if not f:
		error = "Cannot open the temporary save. Check write access."
		return false
	f.store_32(MAGIC)
	f.store_32(Expansion.FORMAT if frontier else FORMAT)
	f.store_32(data.size())
	f.store_32(compressed.size())
	f.store_buffer(_digest(compressed))
	f.store_buffer(compressed)
	f.flush()
	var ok := f.get_error()==OK
	f.close()
	if not ok or _decode(part).is_empty():
		error = "The new save could not be verified. Check free space."
		return false
	if keep==path and DirAccess.rename_absolute(path,last)!=OK:
		error = "Could not preserve the old save."
		return false
	if DirAccess.rename_absolute(part,path)!=OK:
		error = "The final save rename failed. The old file is intact."
		return false
	if _decode(path).is_empty():
		error = "The save failed verification. The previous version is still available."
		return false
	error = ""
	return true


func list_slots(manual_only := false) -> Array[Dictionary]:
	var output: Array[Dictionary] = []
	for slot: String in MANUAL if manual_only else ALL:
		var record := read(slot)
		if record.is_empty():
			if manual_only or FileAccess.file_exists(path_for(slot)):
				output.append({"key":slot,"valid":false,"ended":error.begins_with("Expedition ended"),"stamp":0.,"exists":FileAccess.file_exists(path_for(slot))})
			continue
		var info: Dictionary = record.info
		info.key = slot
		info.valid = true
		info.exists = true
		info.backup = used_backup
		output.append(info)
	if not manual_only:
		output.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.stamp>b.stamp)
	return output


func latest() -> String:
	var slots := list_slots()
	if slots.is_empty() or not slots[0].valid: return ""
	return slots[0].key


func autoslot() -> String:
	var oldest := INF
	var slot: String = AUTOS[0]
	for key: String in AUTOS:
		if key in protected_slots:continue
		var record := read(key)
		if error.begins_with("This save needs"): continue
		if record.is_empty(): return key
		if record.info.stamp<oldest:
			oldest = record.info.stamp
			slot = key
	return slot


static func duration(seconds: float) -> String:
	var whole := floori(seconds)
	return "%02d:%02d:%02d" % [whole/3600,(whole/60)%60,whole%60]
