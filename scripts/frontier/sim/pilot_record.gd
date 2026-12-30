extends RefCounted
## The pilot owns tools, carried cargo and medical state. Nothing here owns a
## scene node. World transactions resolve this identity at their commit point.
const MAX_KG := 135.0
const EVA_SECONDS := 900.0
const TANKS := [EVA_SECONDS,1350.,1800.]
const MAX_HEALTH := 100.
const FOOD := {"produce":35., "meal":MAX_HEALTH, "ration":MAX_HEALTH}
const EMERGENCY_AIR := 300.
const FUEL := 180.0
const Bars:=preload("res://scripts/frontier/sim/hotbars.gd")
const Journal:=preload("res://scripts/frontier/sim/field_journal.gd")

var uid := 1
var cargo := {"liner":1,"regulator":1,"cartridge":1,"cell":2,"ration":5}
var health := MAX_HEALTH
var tank := 0
var emergency := false
var project := "oxy_station"
var sprinting := false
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
var journal:=Journal.new()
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

# A permanent packing list answers "what do I want to carry again?"
# A trip is a private copy that contracts as the pilot uses that kit.
# Moving or dropping a parcel is never a completed job.
static func mark(order:Dictionary,line:String,n:int)->void:
	if n<=0 or order.is_empty():return
	if order.has("trip"):
		var left:Dictionary=order.trip
		if not left.has(line):return
		if n>=left[line]:left.erase(line)
		else:left[line]-=n
		if left.is_empty():order.clear()
	elif order.has("item") and line=="item/"+order.item:
		var need:int=order.get("n",1)
		if n>=need:order.clear()
		else:order.n=need-n

func credit(line:String,n:int)->void:
	mark(checklist,line,n)

func credit_supplies(parts:Dictionary)->void:
	if not checklist.has("trip") and not checklist.has("item"):return
	for key in parts:credit("item/"+key,parts[key])

func consume(key:String,n:int)->int:
	var count:=take(key,n)
	credit("item/"+key,count)
	return count

# Pack projects a single serving, regardless of the stack set aside for Drop.
func health_after(food:String)->float:
	return minf(MAX_HEALTH,health+FOOD.get(food,0.))

func health_points(food:="")->int:
	var value:=health_after(food)
	if value<=0.:return 0
	if value>=MAX_HEALTH:return int(MAX_HEALTH)
	# Damage ticks can leave 33.00000000004. Keep the last point visible
	# and reserve a full gauge for the same boundary that blocks eating.
	return clampi(ceili(value-.000001),1,int(MAX_HEALTH)-1)

func capacity() -> float:
	return TANKS[tank]

# Tank contents and cartridge yield are both in nominal suit seconds,
# independent of sprint rate, passenger status and the scrubber.
func reserve_gain()->float:
	return clampf(capacity()-reserve,0.,EMERGENCY_AIR) if emergency else 0.

func reserve_fits()->bool:
	return reserve_gain()>=EMERGENCY_AIR

func oxygen_fraction() -> float:
	return clampf(reserve/capacity(),0.,1.)

func oxygen_percent()->int:
	# Show the same rounding at the socket, on the wrist and on the home panel.
	return maxi(1 if reserve>0. else 0,roundi(100.*oxygen_fraction()))

# Storage is expressed in nominal seconds of oxygen. Changing pace or
# fitting a scrubber changes the rate of consumption, never the gas mass.
func air_rate(scrubber:bool,riding:=false,walking:=false) -> float:
	var rate:=.75 if scrubber else 1.
	if riding and not walking:return rate*.18
	return rate*(2. if sprinting and not walking else 1.)

func air_seconds(scrubber:bool,riding:=false,walking:=false) -> int:
	return ceili(reserve/air_rate(scrubber,riding,walking)-.000001)

func recover() -> Dictionary:
	var cache:=cargo.duplicate()
	cargo.clear()
	health=50.
	sprinting=false
	rescued+=1
	reserve=EVA_SECONDS
	charge=1.
	lamp=false
	return cache

func snapshot()->Dictionary:
	return {"uid":uid,"cargo":cargo.duplicate(),"reserve":reserve,"charge":charge,
		"health":health,"tank":tank,"emergency":emergency,"project":project,
		"propellant":propellant,"lamp":lamp,"preferred":preferred,"favourites":favourites.duplicate(),
		"hotbar":hotbar.duplicate(),"hotbars":bars.snapshot(),"pin":pin.duplicate(),"rescued":rescued,"travel":travel,
		"visited":visited.duplicate(),"load_limit":load_limit,"checklist":checklist.duplicate(true),
		"packing":packing.duplicate(),"journal":journal.snapshot()}

func restore(s:Dictionary)->void:
	packing={}
	sprinting=false
	tank=0
	health=MAX_HEALTH
	emergency=false
	project="oxy_station"
	bars.restore(s)
	journal.restore(s.get("journal",{}))
	for key in snapshot():
		if key not in ["hotbar","hotbars","journal"] and s.has(key):
			set(key,s[key].duplicate(true) if key in ["packing","checklist"] else s[key])

	if not s.has("tank"):
		# Old expeditions used a fixed 40-minute tank.
		reserve=clampf(s.reserve/2400.,0.,1.)*capacity()
		project="hearth"

static func _valid_list(lines:Variant)->bool:
	if not lines is Dictionary:return false
	for line in lines:
		if not line is String or line.length()>128 or line.get_slice_count("/")!=2:return false
		if line.get_slice("/",0) not in ["design","item"] or line.get_slice("/",1).is_empty():return false
		if not lines[line] is int or lines[line]<1 or lines[line]>9999:return false
		if line.begins_with("design/") and lines[line]>100:return false
	return true

static func valid(s:Dictionary)->bool:
	if s.get("uid")!=1 or not s.get("cargo") is Dictionary:return false
	if s.has("journal") and not Journal.valid(s.journal):return false
	if s.get("pin") is Dictionary:
		if s.pin.has("marker") and (not s.has("journal") or s.journal.markers.get(s.pin.marker)!=s.pin):return false
		if s.pin.has("lead"):
			if not s.has("journal") or not s.journal.heard.get(s.pin.lead,""):return false
			if not s.pin.get("name") is String or not Journal._inside(s.pin.get("pos")):return false
	if not Bars.valid(s) or not _valid_list(s.get("packing",{})):return false
	var order=s.get("checklist",{})
	if not order is Dictionary:return false
	if order.has("trip") and (not _valid_list(order.trip) or order.trip.is_empty()):return false
	for k in s.cargo:
		if not k is String or not s.cargo[k] is int or s.cargo[k]<0:return false
	for key in ["reserve","charge","propellant","travel","load_limit"]:
		if not s.get(key) is float or not is_finite(s[key]) or s[key]<0.:return false
	var limit:=2400.
	if s.has("tank"):
		if not s.tank is int or s.tank<0 or s.tank>=TANKS.size():return false
		if not s.get("health") is float or not is_finite(s.health) or s.health<0. or s.health>MAX_HEALTH:return false
		if not s.get("emergency") is bool or s.get("project") not in ["oxy_station","hearth"]:return false
		limit=TANKS[s.tank]
	return s.charge<=1. and s.reserve<=limit and s.propellant<=FUEL and s.load_limit>0.
