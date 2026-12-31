extends RefCounted
## Optional loadouts use real construction bills. They neither mark an
## undiscovered site nor reserve cargo. Operator stock is never overwritten.
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const MINE:={"design/digger":1,"design/depot":1,"design/solar":1,"design/battery":1,
	"item/cell":1,"item/plate":2,"item/wire":3}
const GALLERY:={"design/bore":1,"design/battery":2,"item/wire":4,"item/cell":3,"item/cartridge":2}
const NAMES:={"portable":"Short shift","mine":"Surface outpost","gallery":"Gallery survey","grid":"Use an existing grid"}

static func options(net,key:String)->Array:
	if not net.extractor_for(key):return []
	if net.extractor_for(key)=="bore":return ["gallery","grid"]
	return ["portable","mine","grid"]

static func lines(net,key:String,kit:String)->Dictionary:
	if not kit in options(net,key):return {}
	match kit:
		"portable":return {"design/digger":1,"design/battery":1,"item/cell":1,"item/wire":1}
		"gallery":return GALLERY.duplicate()
		"mine":return MINE.duplicate()
		"grid":return {"design/"+net.extractor_for(key):1,"item/wire":1}
	return {}

static func merge(packing:Dictionary,requested:Dictionary)->Dictionary:
	var combined:=packing.duplicate()
	for code in requested:combined[code]=maxi(combined.get(code,0),requested[code])
	return combined

static func estimate(w:Node,key:String,kit:String,available:Dictionary,grade:=100)->Dictionary:
	var request:=lines(w.net,key,kit)
	if request.is_empty():return {}
	var unit:Dictionary=w.net.extraction(key,75 if kit=="gallery" else 100,grade)
	var parts:Dictionary=w.works.packing_bill(request)
	var combined:=merge(w.pilot.packing,request)
	var mass:float=w.pilot.mass(parts)
	var missing:=Supply.shortfall(parts,available) if not w.unlimited else {}
	var pack:Dictionary=Supply.shortfall(parts,w.pilot.cargo)
	var cells:int=mini(request.get("design/battery",0),request.get("item/cell",0))
	var specs:Array=w.net.Grid.STORAGE.battery
	var unlocked:bool=unit.era<=w.era()
	var ready:bool=unlocked
	for line in request:
		if line.begins_with("design/") and w.works.cards[line.get_slice("/",1)].era>w.era():ready=false
	return {"key":key,"kit":kit,"spec":request,"parts":parts,"kg":mass,"gap":missing,
		"combined":combined,"total_mass":w.pilot.mass(w.works.packing_bill(combined)),"ready":ready,
		"listed":combined==w.pilot.packing,"unit":unit,"pack":pack,"max_kw":cells*specs[2],
		"reserve":cells*specs[3],"packed":mass-w.pilot.mass(pack)}

static func add(w:Node,key:String,kit:String)->String:
	var request:=lines(w.net,key,kit)
	if not request or w.net.extraction_era(key)>w.era():return "Review extraction unlock"
	for line in request:
		if line.begins_with("design/") and w.works.cards[line.get_slice("/",1)].era>w.era():return "Design not yet available"
	w.pilot.packing=merge(w.pilot.packing,request)
	return ""
