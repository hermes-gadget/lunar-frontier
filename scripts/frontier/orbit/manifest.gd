extends RefCounted
## A lift has two decks of sixteen bays apiece. The upper deck accepts
## loose stacks or one complete standard box. The lower deck also takes
## one double-walled tank. Its cradle, tank and pressure suit count as mass.
## All quotes are pure, and none of these tables are a second inventory.
const Holds:=preload("res://scripts/frontier/industry/holds.gd")
const Bill:=preload("res://scripts/frontier/industry/waybill.gd")
const Parts:=preload("res://scripts/frontier/industry/processes.gd")
const SLOTS:=32
const LIMIT:=2400.
const MAN:=138.
const CELL_SLOTS:=4
const CELL_TARE:=56.
const CELL_UNITS:=80
const BASE_FUEL:=8
const CORE_FUEL:=20
const CORE:="station_core"
const SHIP:="oriole"
const PERMITTED:=["water","air","oxygen","hydrogen","nitrogen","argon","helium","distillate","coolant","spent_coolant","brine","oxygen_liquid","hydrogen_liquid"]
const PARTS:=[
	["flight_ribs","Nested hull frames","frame:16 plate:8 panel:2 seal:2",39.,150.],
	["wing_fold","Folding solar blanket","collector:2 cell wire:3 skin",35.,14.],
	["lock_capsule","Return capsule","cab guidance tps:2 relief",52.,61.],
	[CORE,"Cairn orbital core","flight_ribs:6 service_spine wing_fold lock_capsule life_kit:2 panel:2",90.,995.],
	[SHIP,"Oriole shuttle","flight_ribs:8 saddle cab flight_tank:2 engine:2 guidance",83.,1320.]
]

static func populate(c)->void:
	for p in PARTS:c.item(p[0],p[1],p[4],"cast")
	for p in PARTS:c.process(p[0],"shipworks",6,p[3],Parts._parts(p[2]),{p[0]:1})

static func rules(up:bool)->Dictionary:
	return {"filter":{},"fill":up,"minimum":0,"wait":0,"fluid":"","amount":CELL_UNITS}

# Personal discoveries can be carried in a suit but must never become
# commercial freight. The rescue locker is independent of the cargo racks.
static func stowable(items:Dictionary,bag:Dictionary)->Dictionary:
	var cargo:={}
	for key:String in bag:
		if Holds.valid_solid(items,key):cargo[key]=bag[key]
	return cargo

static func locker_ok(items:Dictionary,bag:Variant)->bool:
	if not bag is Dictionary or bag.size()>items.size():return false
	for key in bag:
		if not key is String or not items.has(key) or items[key].fluid:return false
		if not bag[key] is int or bag[key]<=0 or bag[key]>2000000:return false
	return Holds.mass(items,bag)<=600.+.001

static func fresh()->Dictionary:
	return {"loose":{},"box":0,"boxed":{},"bulk":{}}

static func sum(a:Dictionary)->int:
	var n:=0
	for k in a:n+=int(a[k])
	return n

static func add(a:Dictionary,b:Dictionary)->void:
	for key:String in b:a[key]=a.get(key,0)+b[key]

static func take(a:Dictionary,b:Dictionary)->bool:
	for k in b:
		if a.get(k,0)<b[k]:return false
	for k in b:
		a[k]-=b[k]
		if not a[k]:a.erase(k)
	return true

static func solids(load:Dictionary)->Dictionary:
	var all:Dictionary=load.loose.duplicate()
	add(all,load.boxed)
	return all

static func count(load:Dictionary)->int:
	return sum(load.loose)+sum(load.boxed)+sum(load.bulk)

static func kg(items:Dictionary,load:Dictionary)->float:
	var weight:=Holds.mass(items,load.loose)+Holds.mass(items,load.boxed)+Holds.mass(items,load.bulk)
	if load.box:weight+=Holds.TARE
	if load.bulk:weight+=CELL_TARE
	return weight

static func slots(items:Dictionary,load:Dictionary)->int:
	return Holds.used(items,load.loose)+(16 if load.box else 0)+(CELL_SLOTS if load.bulk else 0)

static func full(items:Dictionary,load:Dictionary,rule:Dictionary,tare:=0.)->bool:
	var taken:=count(load)
	if not taken:return false
	if kg(items,load)+tare>=LIMIT-.001:return true
	if rule.fluid and load.bulk.get(rule.fluid,0)<rule.amount:return false
	var chosen:=solids(load)
	for k in rule.filter:
		if chosen.get(k,0)<rule.filter[k]:return false
	if rule.fill:return slots(items,load)>=SLOTS and all_stacks_full(items,load.loose)
	return true

static func all_stacks_full(items:Dictionary,bag:Dictionary)->bool:
	for key in bag:
		if int(bag[key])%Holds.size_for(items[key]):return false
	return true

static func from_box(box:Dictionary)->Dictionary:
	var load:=fresh()
	if box:
		load.box=box.box_id
		load.boxed=box.stock.duplicate()
	return load

static func _space(items:Dictionary,inventory:Dictionary,k:String,capacity:int,limit:float)->int:
	var step:=Holds.size_for(items[k])
	var n:int=inventory.get(k,0)
	var room:=(capacity-Holds.used(items,inventory)+Holds.stacks(n,step))*step-n
	return maxi(0,mini(room,floori((limit-Holds.mass(items,inventory)+.00001)/items[k].kg)))

static func plan(items:Dictionary,rule:Dictionary,source:Dictionary,liquid:Dictionary,
		sent:Dictionary,destination:Dictionary,cells:int,limit:float,bulk_room:int,
		tare:=0.,repack:=false)->Dictionary:
	# A sealed outward box is indivisible. It stays with the ship after
	# unloading. On the way back it can take a fresh load of mixed stacks.
	var load:Dictionary=sent.duplicate(true)
	var space:=destination.duplicate()
	if not repack:add(space,load.boxed)
	var fluid:String=rule.fluid
	var mass:=LIMIT-kg(items,load)-tare
	if fluid:
		var n:=mini(mini(rule.amount,liquid.get(fluid,0)),bulk_room)
		n=mini(n,floori((mass-CELL_TARE)/items[fluid].kg))
		if n>0:
			load.bulk[fluid]=n
			mass-=CELL_TARE+n*items[fluid].kg
	var room:=SLOTS-slots(items,load)
	var keys:Array=rule.filter.keys()
	if rule.fill:
		var ordered:=source.keys()
		ordered.sort()
		for key in ordered:
			if not key in keys:keys.append(key)
	for k in keys:
		if not source.has(k) or not Holds.valid_solid(items,k):continue
		var n:=mini(source[k],int(rule.filter.get(k,100000))-int(load.boxed.get(k,0)))
		n=mini(n,floori((mass+.00001)/items[k].kg))
		if n<1:continue
		if repack and load.box:
			var inside:=mini(n,_space(items,load.boxed,k,16,Holds.BOX_KG))
			if inside>0:
				load.boxed[k]=inside
				n-=inside
				mass-=items[k].kg*inside
		if not room or not n:continue
		var stack:=Holds.size_for(items[k])
		n=mini(mini(room*stack,n),_space(items,space,k,cells,limit))
		if n<=0:continue
		load.loose[k]=n
		space[k]=space.get(k,0)+n
		mass-=items[k].kg*n
		room-=Holds.stacks(n,stack)
	return load

static func load_ok(items:Dictionary,load:Variant,tare:=0.)->bool:
	if not load is Dictionary or not load.get("box") is int or load.box<0:return false
	if not Holds.valid_stock(items,"cargo_bay",load.get("loose")):return false
	if not Holds.valid_stock(items,"cradle",load.get("boxed")) or (not load.box and load.boxed):return false
	if not load.get("bulk") is Dictionary or load.bulk.size()>1:return false
	for k in load.bulk:
		if k not in PERMITTED or not load.bulk[k] is int or load.bulk[k]<1 or load.bulk[k]>CELL_UNITS:return false
	return kg(items,load)+tare<=LIMIT+.001 and slots(items,load)<=SLOTS

static func rule_ok(items:Dictionary,rule:Variant)->bool:
	if not rule is Dictionary or not Bill.valid_filter(items,rule.get("filter")):return false
	if not rule.get("fill") is bool or (rule.get("fluid")!="" and rule.get("fluid") not in PERMITTED):return false
	for k in ["minimum","wait","amount"]:
		if not rule.get(k) is int or rule[k]<0:return false
	return rule.minimum<=1600 and rule.wait<=1800 and rule.amount>=1 and rule.amount<=CELL_UNITS
