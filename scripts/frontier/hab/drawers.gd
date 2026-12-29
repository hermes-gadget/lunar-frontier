extends RefCounted
## Twelve ordinary parcels under a freestanding berth. A mechanical catch
## stays operable in an outage. Contents belong to this fixture alone, never
## to a design, construction radius, factory queue or sealed specimen drawer.
const CAPACITY:=12
const Catalog:=preload("res://scripts/frontier/industry/catalog.gd")
const Survey:=preload("res://scripts/frontier/geo/survey.gd")
static var _items:={}
var holds:={}

func space(id:int)->int:
	if not holds.has(id):return 0
	var left:=CAPACITY
	for count in holds[id].values():left-=count
	return maxi(0,left)

func accessible(h,id:int,feet:Vector3)->bool:
	if not holds.has(id) or not h.pieces.has(id):return false
	var here:int=h.zone_at(feet)
	var room:int=h.owners.get(id,0)
	if here!=room:return false
	# An unsealed platform or factory can lose its pressure volume. The
	# drawer is still there, on its own deck and within reach of its front.
	var pos:Vector3=h.pieces[id].pos
	if absf(feet.y-pos.y)>.52:return false
	if not room and feet.distance_to(pos)>=2.7:return false
	return h.fittings.can_reach(room,id,feet)

func deposit(id:int,key:String,count:int)->int:
	var accepted:=mini(space(id),count)
	if accepted<=0:return 0
	var stock:Dictionary=holds[id]
	stock[key]=stock.get(key,0)+accepted
	return accepted

func snapshot()->Dictionary:
	var contents:={}
	for id in holds:
		if not holds[id].is_empty():contents[id]=holds[id].duplicate()
	return contents

func restore(contents:Dictionary)->void:
	for id in contents:
		if holds.has(id):holds[id]=contents[id].duplicate()

static func valid(state:Dictionary)->bool:
	var saved:Variant=state.hab.get("drawers",{})
	if not saved is Dictionary:return false
	if saved.is_empty():return true
	if not state.hab.get("pieces") is Dictionary or not state.construction.get("sites") is Dictionary:return false
	if _items.is_empty():_items=Catalog.new().items
	for id in saved:
		if not id is int or id<2 or id>=state.next_id:return false
		for ledger in [state.hab.pieces,state.construction.sites]:
			if not ledger.get(id) is Dictionary or ledger[id].get("kind")!="bunk":return false
		if not saved[id] is Dictionary:return false
		var left:=CAPACITY
		for key in saved[id]:
			if not _items.has(key) or _items[key].fluid or key in Survey.FIELD or key in Survey.Probes.SITES:return false
			var count:Variant=saved[id][key]
			if not count is int or count<1 or count>left:return false
			left-=count
	return true
