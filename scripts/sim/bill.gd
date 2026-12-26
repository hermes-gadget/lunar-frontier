class_name MaterialPlan
extends RefCounted
## Generate a reproducible cutting list from a product request. Excess output
## and by-products from each batch can supply the next step in the same list.
## The stock ledger is private. Looking at a plan never reserves any material.
const Book:=preload("res://scripts/sim/process_book.gd")
const Catalog:=preload("res://scripts/sim/catalog.gd")
const Line:=preload("res://scripts/sim/production.gd")
const DEFAULTS:={"alloy":"alloy","iron":"iron","water":"purifier","oxygen":"electrolyser","hydrogen":"electrolyser"}
static var _sources: Dictionary={}
var phase:=1
var custom: Dictionary={}
var ledger: Dictionary={}
var targets: Dictionary={}
var batches: Dictionary={}
var raw: Dictionary={}
var takes: Dictionary={}
var missing: Dictionary={}
var surplus: Dictionary={}
var seconds: Dictionary={}
var schedule: Array[Dictionary]=[]
var _active: Array[String]=[]


static func alternatives(item: String) -> Array[String]:
	if not _sources.has(item): _sources[item]=Book.sources(item)
	return _sources[item]


static func source_for(item: String, level:=5, override:="") -> String:
	var sources:=alternatives(item)
	var desired: String=override if override!="" else DEFAULTS.get(item,"")
	if desired in sources and Book.RULES[desired][1]<=level: return desired
	for key in sources:
		if Book.RULES[key][1]<=level: return key
	return ""


func calculate(want: Dictionary, available: Dictionary={}, level:=5, choices: Dictionary={}) -> void:
	phase=level
	custom=choices.duplicate()
	targets=want.duplicate()
	ledger=available.duplicate()
	batches.clear()
	raw.clear()
	takes.clear()
	missing.clear()
	surplus.clear()
	seconds.clear()
	schedule.clear()
	_active.clear()
	for item: String in want:
		if want[item]>0: _need(item,want[item])


func _need(k: String, n: int) -> void:
	# Allocate physical stock first. The calculation never treats an item in
	# another recipe's batch as available to the current one.
	var left:=n-Line.move(ledger,takes,k,n)
	if left==0: return
	left-=Line.move(surplus,{},k,left)
	if left==0: return
	var route:=source_for(k,phase,custom.get(k,""))
	if route.is_empty() or k in _active:
		missing[k]=missing.get(k,0)+left
		return
	var rule: Dictionary=Line.RECIPES[route]
	var turns:=ceili(float(left)/rule.output[k])
	_active.append(k)
	for part: String in rule.input:
		_need(part,rule.input[part]*turns)
	_active.pop_back()
	for product: String in rule.output:
		surplus[product]=surplus.get(product,0)+rule.output[product]*turns
	Line.move(surplus,{},k,left)
	if rule.machine=="digger": raw[k]=raw.get(k,0)+left
	if not schedule.is_empty() and schedule.back().id==route: schedule.back().cycles+=turns
	else: schedule.append({"id":route,"cycles":turns})
	batches[route]=batches.get(route,0)+turns
	seconds[rule.machine]=seconds.get(rule.machine,0.)+rule.time*turns


func peak_stock() -> int:
	# Approximate a sequential run in bill order. Every used input and all
	# stock left aside occupy space. Bring unopened seams in as scheduled.
	# In a live row, overlapping production and early deliveries can differ.
	var amount:=Line.count(ledger)+Line.count(takes)
	var peak:=amount
	for step in schedule:
		var rule:Dictionary=Line.RECIPES[step.id]
		amount+=(Line.count(rule.output)-Line.count(rule.input))*int(step.cycles)
		peak=maxi(peak,amount)
	return peak


func duration() -> float:
	var total:=0.
	for span: float in seconds.values(): total+=span
	return total


func machine_count() -> int:
	return seconds.size()


func cycles() -> int:
	return Line.count(batches)


## Discover substitutions from the production tree even if a depot already
## holds an ingredient. Replenishing orders may need to make that item later.
func switches(allowed:Callable=Callable()) -> Dictionary:
	var branches:={}
	var seen:={}
	var queue:=targets.keys()
	while not queue.is_empty():
		var item:String=queue.pop_back()
		if seen.has(item):continue
		seen[item]=true
		var key:=source_for(item,phase,custom.get(item,""))
		if key.is_empty():continue
		var choices:Array[String]=[]
		for candidate:String in alternatives(item):
			if Book.RULES[candidate][1]>phase:continue
			if allowed.is_valid() and not allowed.call(candidate):continue
			choices.append(candidate)
		if choices.size()>1:branches[item]=choices
		queue.append_array(Book.RULES[key][3].keys())
	branches.sort()
	return branches


## Sum the input energy at nominal machine rates. Power lead losses,
## conveyors, idling and partly processed stock sit outside this estimate.
func energy_kwh() -> float:
	var kj:=0.
	for machine:String in seconds:
		kj+=Catalog.CARDS[machine].kw*seconds[machine]
	return kj/3600.
