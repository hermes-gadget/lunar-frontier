extends RefCounted
## An optional order on a freight service and a physical load on a vehicle
## have separate lifetimes. Once collected, the latter keeps its identity
## through a schedule edit, recall, loss of power and partial delivery.
const Profile:=preload("res://scripts/frontier/transit/profile.gd")
const Catalog:=preload("res://scripts/frontier/industry/catalog.gd")
const Survey:=preload("res://scripts/frontier/geo/survey.gd")
const Policy:=preload("res://scripts/frontier/transit/policy.gd")
static var _items:={}

static func supported(line:Dictionary)->bool:
	return not line.has("mixed") and line.get("kind") in ["terminal","station"] and line.get("item","")!=""

static func capacity(kind:String,key:String,items:Dictionary)->int:
	if key in ["","frost"] or key not in items or kind not in Profile.CAPACITY:return 0
	var info:Dictionary=items[key]
	if info.fluid and kind!="station":return 0
	return mini(Profile.CAPACITY[kind],floori(float(Profile.LIMIT_KG[kind])/maxf(.1,info.kg)))

static func allowed(line:Dictionary,key:String,items:Dictionary)->bool:
	# Sending the same commodity both ways would shuttle the same parcels
	# indefinitely, registering a fresh delivery on each crossing.
	return supported(line) and line.item!=key and key not in Survey.FIELD and key not in Survey.Probes.SITES and capacity(line.kind,key,items)>0

static func item(line:Dictionary,v:Dictionary)->String:
	return v.get("return_item",line.item)

static func paired(line:Dictionary,cars:Array)->bool:
	# Show both directions until the last accepted return has unloaded.
	return line.has("return_item") or cars.any(func(v):return v.has("return_item"))

static func receiver(line:Dictionary,v:Dictionary)->int:
	if v.has("return_item") or v.recall or v.mode=="return":return line.a
	if v.mode=="home" and not line.enabled:return line.a
	return line.b

static func _valid_item(line:Dictionary,key:Variant)->bool:
	if _items.is_empty():_items=Catalog.new().items
	if not line.get("item") is String or not key is String or not allowed(line,key,_items):return false
	return capacity(line.kind,line.item,_items)>0

static func valid(record:Dictionary)->bool:
	# Legacy lines have no return fields, including recalls in flight.
	# Reject a broken manifest before the archive reader picks its save.
	var lines:Variant=record.get("lines",{})
	var fleet:Variant=record.get("fleet",{})
	if not lines is Dictionary or not fleet is Dictionary:return false
	for line in lines.values():
		if not line is Dictionary or not Policy.valid_line(line):return false
		if not preload("res://scripts/frontier/transit/calls.gd").valid(record,line):return false
		if not line.get("recent",[]) is Array:return false
		for entry in line.get("recent",[]):
			if not entry is Array or entry.size() not in [2,4]:return false
			if not entry[0] is float or not is_finite(entry[0]) or entry[0]<0.:return false
			if not entry[1] is int or entry[1]<1:return false
			if entry.size()==4:
				if _items.is_empty():_items=Catalog.new().items
				if not entry[3] is bool or not entry[2] is String or entry[2] not in _items:return false
				if line.get("mixed_history",false) and line.get("kind")=="station":continue
				if entry[3] and not _valid_item(line,entry[2]):return false
				if not entry[3] and entry[2]!=line.get("item"):return false
		if line.has("return_item") and not _valid_item(line,line.return_item):return false
		if line.has("returned"):
			if not line.returned is Dictionary:return false
			for key in line.returned:
				if line.get("mixed_history",false) and line.get("kind")=="station":
					if _items.is_empty():_items=Catalog.new().items
					if key not in _items:return false
				elif not _valid_item(line,key):return false
				if not line.returned[key] is int or line.returned[key]<=0:return false
		if line.has("return_runs") and (not line.return_runs is int or line.return_runs<0):return false
	for v in fleet.values():
		if not v is Dictionary or not Policy.valid_vehicle(v):return false
		if not preload("res://scripts/frontier/transit/calls.gd").valid_train(lines.get(v.get("line"),{}),v):return false
		if v.has("secured_at") or v.has("dropoff"):
			if _items.is_empty():_items=Catalog.new().items
			var booked:Dictionary=lines.get(v.get("line"),{})
			if not booked.get("item") is String or not booked.get("kind") is String:return false
			var cargo:Variant=v.get("return_item",booked.item)
			if not cargo is String or v.load>capacity(booked.kind,cargo,_items):return false
			if v.get("mode") not in ["home","away","out","return"]:return false
			if v.has("dropoff") and not supported(booked):return false
			if v.has("secured_at") and (not record.get("time") is float or v.secured_at>record.time):return false
		if not v.has("return_order") and not v.has("return_item"):continue
		var line:Dictionary=lines.get(v.get("line"),{})
		if v.has("return_order"):
			if v.has("return_item") or v.get("mode") not in ["out","away"]:return false
			if v.return_order!=line.get("return_item","") or not _valid_item(line,v.return_order):return false
			if not v.get("load") is int or v.load<0 or v.load>capacity(line.kind,line.item,_items):return false
		else:
			if v.get("mode") not in ["away","return","home"] or not _valid_item(line,v.return_item):return false
			if not v.get("load") is int or v.load<1 or v.load>capacity(line.kind,v.return_item,_items):return false
	return true
