extends RefCounted
## The pilot owns tools, carried cargo and medical state. Nothing here owns a
## scene node. World transactions resolve this identity at their commit point.
const MAX_KG := 135.0
const EVA_SECONDS := 2400.0
const FUEL := 180.0
const PROTECTED := ["liner","regulator","cartridge","cell","instrument","crystal","inclusion","log"]
const Bars:=preload("res://scripts/frontier/sim/hotbars.gd")

var uid := 1
var cargo := {"liner":1,"regulator":1,"cartridge":1,"cell":2}
var reserve := EVA_SECONDS
var charge := 1.0
var propellant := 0.0
var lamp := false
var preferred := "ore"
var favourites := []
var bars:=Bars.new()
var hotbar:Dictionary:
	get:return bars.slots[bars.active]
	set(value):bars.slots[bars.active]=value
var pin := {}
var checklist := {}
# A reusable list of building and loose item counts. The tracked order
# references it, so tracking a different job never discards the design.
var packing := {}
var rescued := 0
var travel := 0.0
var visited := {}
var load_limit := MAX_KG
# The unfinished batch is still inside the suit. Derived from field_ops
# on restore so there is only one saved copy of the ingredients.
var reserved_kg:=0.
var items:Dictionary

func _init(definitions:Dictionary={}) -> void:
	items=definitions

func mass(stock:Dictionary) -> float:
	var kg:=0.
	for key in stock:
		kg+=float(items.get(key,{}).get("kg",1.))*int(stock[key])
	return kg

func room(key:String) -> int:
	if not items.has(key) or items[key].fluid:return 0
	return maxi(0,floori((load_limit-load_kg()+.0001)/maxf(.01,items[key].kg)))

func load_kg()->float:
	return mass(cargo)+reserved_kg

func retain(key:String,n:int)->int:
	var count:=clampi(n,0,room(key))
	if count>0:cargo[key]=cargo.get(key,0)+count
	return count

func take(key:String,n:int)->int:
	var count:=clampi(n,0,cargo.get(key,0))
	if count>0:
		cargo[key]-=count
		if cargo[key]==0:cargo.erase(key)
	return count

func recover() -> Dictionary:
	var cache:={}
	for key in cargo.keys():
		if key not in PROTECTED:cache[key]=take(key,cargo[key])
	rescued+=1
	reserve=EVA_SECONDS
	charge=1.
	lamp=false
	return cache

func snapshot()->Dictionary:
	return {"uid":uid,"cargo":cargo.duplicate(),"reserve":reserve,"charge":charge,
		"propellant":propellant,"lamp":lamp,"preferred":preferred,"favourites":favourites.duplicate(),
		"hotbar":hotbar.duplicate(),"hotbars":bars.snapshot(),"pin":pin.duplicate(),"rescued":rescued,"travel":travel,
		"visited":visited.duplicate(),"load_limit":load_limit,"checklist":checklist.duplicate(true),
		"packing":packing.duplicate()}

func restore(s:Dictionary)->void:
	packing={}
	bars.restore(s)
	for key in snapshot():
		if key not in ["hotbar","hotbars"] and s.has(key):set(key,s[key])

static func valid(s:Dictionary)->bool:
	if s.get("uid")!=1 or not s.get("cargo") is Dictionary:return false
	if not Bars.valid(s):return false
	if not s.get("packing",{}) is Dictionary:return false
	for line in s.get("packing",{}):
		if not line is String or line.length()>128 or line.get_slice_count("/")!=2:return false
		if line.get_slice("/",0) not in ["design","item"] or line.get_slice("/",1).is_empty():return false
		if not s.packing[line] is int or s.packing[line]<1 or s.packing[line]>9999:return false
		if line.begins_with("design/") and s.packing[line]>100:return false
	for k in s.cargo:
		if not k is String or not s.cargo[k] is int or s.cargo[k]<0:return false
	for key in ["reserve","charge","propellant","travel","load_limit"]:
		if not s.get(key) is float or not is_finite(s[key]) or s[key]<0.:return false
	return s.charge<=1. and s.reserve<=EVA_SECONDS and s.propellant<=FUEL and s.load_limit>0.
