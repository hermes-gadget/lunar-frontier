extends RefCounted
## A crop belongs to its tray. One cutting dresses supper for the whole
## watch. A ripe crop waits indefinitely, with no inventory or upkeep.
const GROW := 120.
const SERVE := 75.
const WATER := .25
var dry := {}
var greenhouse_teams:={}
const PLANTS := ["Basil","Radish","Red sorrel"]
const DISHES := ["Basil and tomato soup","Radish dumplings","Buckwheat with red sorrel"]
var beds := {}
var servings := {}
var harvests := 0

func install(p:Dictionary)->void:
	if p.kind in ["greenhouse","workshop"]:
		beds[p.id]={"growth":0.,"crop":0,"next":0}

func remove(id:int)->void:
	beds.erase(id)
	dry.erase(id)
	servings.erase(id)

func grow(trays:Array,dt:float,supply:=Callable(),sources:=[])->void:
	for id:int in trays:
		var bed:Dictionary=beds[id]
		var boost:=1.25 if sources and sources[0] in greenhouse_teams else 1.
		var seconds:=clampf(GROW-bed.growth,0.,dt*boost)
		if seconds<=0.:continue
		if not supply.is_valid() or not supply.call(sources,seconds*WATER/GROW):
			dry[id]=true
			continue
		dry.erase(id)
		bed.growth=minf(GROW,bed.growth+seconds)

func clear_table(dt:float)->void:
	for table:int in servings.keys():
		servings[table].time-=dt
		if servings[table].time<=0.:servings.erase(table)

func keep_place(table:int,seconds:float)->void:
	# A long walk or a lift crossing can outlast the normal serving window.
	# Hold the existing dish until the last guest has finished their break.
	if servings.has(table):servings[table].time=maxf(servings[table].time,minf(seconds,SERVE))

func choose(id:int,direction:int)->void:
	if not beds.has(id):return
	var bed:Dictionary=beds[id]
	# A new planting never throws away a crop already growing.
	bed.next=posmod(bed.next+direction,PLANTS.size())
	if not bed.growth:bed.crop=bed.next

func ripe(id:int)->bool:
	return beds.has(id) and beds[id].growth>=GROW

func serve(id:int,table:int)->String:
	if not ripe(id) or servings.has(table):return ""
	var bed:Dictionary=beds[id]
	servings[table]={"time":SERVE,"crop":bed.crop}
	pick(id)
	return DISHES[servings[table].crop]

func pick(id:int)->void:
	if not ripe(id):return
	harvests+=1
	beds[id].growth=0.
	beds[id].crop=beds[id].next

func snapshot()->Dictionary:
	return {"beds":beds.duplicate(true),"servings":servings.duplicate(true),"harvests":harvests}

func _time(value:Variant,limit:float)->float:
	if (value is int or value is float) and is_finite(value):return clampf(value,0.,limit)
	return 0.

func _plant(value:Variant)->int:
	return value if value is int and value>=0 and value<PLANTS.size() else 0

func restore(h,data:Variant)->void:
	servings.clear()
	dry.clear()
	harvests=0
	if not data is Dictionary:return
	if data.get("harvests") is int:harvests=maxi(0,data.harvests)
	var saved:Dictionary=data.beds if data.get("beds") is Dictionary else {}
	for id in beds:
		if not saved.get(id) is Dictionary:continue
		var old:Dictionary=saved[id]
		beds[id].growth=_time(old.get("growth"),GROW)
		beds[id].crop=_plant(old.get("crop"))
		beds[id].next=_plant(old.get("next"))
	if not data.get("servings") is Dictionary:return
	for id in data.servings:
		if not data.servings[id] is Dictionary or h.pieces.get(id,{}).get("kind") not in ["mess","crew_wing"]:continue
		var plate:Dictionary=data.servings[id]
		var time:=_time(plate.get("time"),SERVE)
		if time>0.:servings[id]={"time":time,"crop":_plant(plate.get("crop"))}
