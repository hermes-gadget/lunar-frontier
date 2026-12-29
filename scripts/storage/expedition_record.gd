extends RefCounted
## A run outlives its quick, auto and manual slots. Retiring it must not
## delete unrelated colonies, or allow an earlier generation to resume it.
const ROOT := "user://colonies/expeditions/"
const GRACE := 3600.

static func fresh()->String:
	return Crypto.new().generate_random_bytes(16).hex_encode()

static func valid_id(value:Variant)->bool:
	return value is String and value.length()==32 and value.is_valid_hex_number(false) and value.to_lower()==value and not value.begins_with("-") and not value.begins_with("+")

static func id_for(data:Dictionary)->String:
	if data.has("survival"):return data.survival.run
	# A legacy slot has no identity. Use its content, not the district and
	# seed, so another player's independent colony cannot be retired.
	var digest:=HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(var_to_bytes(data))
	return digest.finish().hex_encode().left(32)

static func retired(id:String)->bool:
	return valid_id(id) and (FileAccess.file_exists(ROOT+id+".ended") or FileAccess.file_exists(ROOT+id+".ended.part"))

# The record belongs to an unproven expedition. Loading a pre-proof
# save and failing there must not erase progress already earned and
# archived after commissioning on another branch of this same run.
static func closed_for(state:Dictionary)->bool:
	if state.sandbox or state.get("survival",{}).get("protected",false):return false
	return retired(id_for(state))

static func end_run(id:String,report:Dictionary)->bool:
	if not valid_id(id):return false
	if DirAccess.make_dir_recursive_absolute(ROOT)!=OK:return false
	var path:=ROOT+id+".ended"
	if FileAccess.file_exists(path):return true
	var f:=FileAccess.open(path+".part",FileAccess.WRITE)
	if not f:return false
	f.store_var(report)
	f.flush()
	var written:=f.get_error()==OK
	f.close()
	return written and DirAccess.rename_absolute(path+".part",path)==OK

# A converted expedition shares its migration clock between slot generations.
# Rewinding an older slot must not grant another hour. A failed write never
# shortens the protection in a save.
static func remaining(id:String,fallback:float)->float:
	if fallback<=0. or not valid_id(id):return 0.
	var result:=minf(fallback,GRACE)
	for suffix in [".grace",".grace.part"]:
		var path:String=ROOT+id+suffix
		if not FileAccess.file_exists(path):continue
		var f:=FileAccess.open(path,FileAccess.READ)
		if not f or f.get_length()!=8:continue
		var value:=f.get_double()
		if is_finite(value) and value>=0.:result=minf(value,result)
	return result

static func checkpoint(id:String,grace:float)->bool:
	if not valid_id(id) or DirAccess.make_dir_recursive_absolute(ROOT)!=OK:return false
	var path:=ROOT+id+".grace"
	var f:=FileAccess.open(path+".part",FileAccess.WRITE)
	if not f:return false
	f.store_double(clampf(grace,0.,GRACE))
	f.flush()
	var written:=f.get_error()==OK
	f.close()
	return written and DirAccess.rename_absolute(path+".part",path)==OK
