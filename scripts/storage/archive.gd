class_name ColonyArchive
extends RefCounted
## A colony is a versioned tree of values. Scene nodes, code and object
## resources are never deserialised from a player save. Each slot keeps its
## previous valid generation through a failed write or an interrupted rename.
const FOLDER := "user://colonies/"
const MAGIC := 0x4C465231
const FORMAT := 1
const MAX_BYTES := 48*1024*1024
const HEADER := 48
const MANUAL := ["slot1","slot2","slot3","slot4","slot5","slot6"]
const AUTOS := ["auto1","auto2","auto3"]
const ALL := ["quick","auto1","auto2","auto3","slot1","slot2","slot3","slot4","slot5","slot6"]
const NAMES := {"slot1":"Manual 01","slot2":"Manual 02","slot3":"Manual 03","slot4":"Manual 04",
	"slot5":"Manual 05","slot6":"Manual 06","quick":"Quick save","auto1":"Autosave 01",
	"auto2":"Autosave 02","auto3":"Autosave 03"}
var error := ""
var used_backup := false


static func path_for(slot: String) -> String:
	return FOLDER+slot+".lfc" if slot in ALL else ""


static func _digest(bytes: PackedByteArray) -> PackedByteArray:
	var checker := HashingContext.new()
	checker.start(HashingContext.HASH_SHA256)
	checker.update(bytes)
	return checker.finish()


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
	if not state.arrival is Dictionary or not state.arrival.has_all(["hatch","hoist","opened","visited"]): return false
	if not state.arrival.opened is int or state.arrival.opened<0 or state.arrival.opened>3: return false
	if not state.arrival.visited is bool: return false
	for k in ["hatch","hoist"]:
		if not state.arrival[k] is float or not is_finite(state.arrival[k]): return false
	if not state.frames is int or state.frames<0: return false
	if not state.sandbox is bool or not state.unlimited is bool: return false
	if not state.seconds is float or state.seconds<0. or not is_finite(state.seconds): return false
	return true


func _decode(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var f := FileAccess.open(path,FileAccess.READ)
	if not f: return {}
	if f.get_length()<HEADER or f.get_length()>MAX_BYTES+HEADER: return {}
	if f.get_32()!=MAGIC:
		error = "Unrecognised save header."
		return {}
	if f.get_32()!=FORMAT:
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
	if not result.state is Dictionary or not _valid(result.state): return {}
	return result


func read(slot: String) -> Dictionary:
	error = ""
	used_backup = false
	var path := path_for(slot)
	if path.is_empty():
		error = "No such slot."
		return {}
	var record := _decode(path)
	if not record.is_empty(): return record
	if error.begins_with("This save needs"): return {}
	for suffix in [".previous",".part"]:
		record = _decode(path+suffix)
		if not record.is_empty():
			used_backup = true
			error = ""
			return record
	if error.is_empty(): error = "No readable colony in this slot."
	return {}


func save(slot: String, state: Dictionary, sector: String, order: String) -> bool:
	error = ""
	var path := path_for(slot)
	if path.is_empty() or not _valid(state):
		error = "Could not validate the colony."
		return false
	if DirAccess.make_dir_recursive_absolute(FOLDER)!=OK:
		error = "Cannot create the save folder."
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
	var replace := FileAccess.file_exists(path) and not _decode(path).is_empty()
	if error.begins_with("This save needs"):
		error = "The slot belongs to another version. Choose an empty slot."
		return false
	error = ""
	var f := FileAccess.open(part,FileAccess.WRITE)
	if not f:
		error = "Cannot open the temporary save. Check write access."
		return false
	f.store_32(MAGIC)
	f.store_32(FORMAT)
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
	if replace and DirAccess.rename_absolute(path,last)!=OK:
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
				output.append({"key":slot,"valid":false,"stamp":0.,"exists":FileAccess.file_exists(path_for(slot))})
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
