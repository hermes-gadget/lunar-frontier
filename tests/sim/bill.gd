extends SceneTree
## Exercise each product, its alternatives and the five whole expedition orders.
const Plan:=preload("res://scripts/sim/bill.gd")
const Orders:=preload("res://scripts/session/orders.gd")
const Line:=preload("res://scripts/sim/production.gd")
const Catalog:=preload("res://scripts/sim/catalog.gd")
var checks:=0
var errors:=0


func check(ok: bool, what: String) -> void:
	checks+=1
	if not ok:
		errors+=1
		push_error(what)


func verify(plan: Plan, name: String) -> void:
	check(plan.missing.is_empty(),"Missing path "+name+" "+str(plan.missing))
	var bins:=plan.takes.duplicate()
	var duration:=0.
	for task: Dictionary in plan.schedule:
		var row: Dictionary=Line.RECIPES[task.id]
		check(row.phase<=plan.phase and task.cycles>0,name+" availability "+task.id)
		for item: String in row.input:
			var count: int=row.input[item]*task.cycles
			check(Line.move(bins,{},item,count)==count,name+" consumes missing "+item)
		for item: String in row.output: bins[item]=bins.get(item,0)+row.output[item]*task.cycles
		duration+=row.time*task.cycles
	for item: String in plan.targets:
		check(Line.move(bins,{},item,plan.targets[item])==plan.targets[item],name+" target "+item)
	check(bins==plan.surplus,name+" excess "+str(bins))
	check(is_equal_approx(plan.duration(),duration),name+" time")


func _initialize() -> void:
	var plan:=Plan.new()
	for key: String in Line.RECIPES:
		var rule: Dictionary=Line.RECIPES[key]
		for item: String in rule.output:
			var stock:={"iron":2,"ore":1,"resin":3,"valves":1}
			stock.erase(item)
			var previous:=stock.duplicate()
			plan.calculate({item:5},stock,rule.phase,{item:key})
			check(stock==previous,"Read only")
			check(plan.batches.has(key),"Use selected recipe "+key)
			verify(plan,key)
	plan.calculate({"water":3,"brine":2},{},2,{"water":"brine"})
	check(plan.raw=={"ice":2},"Use both condensed fractions")
	plan.calculate({"water":1},{"ice":2},1)
	check(plan.missing=={"water":1},"Show an unopened production step")
	for n in 5:
		var stage: Dictionary=Orders.STAGES[n]
		plan.calculate(stage.goods,{},n+1)
		verify(plan,stage.name)
		print(stage.name,"   ",plan.cycles()," cycles   ",plan.batches.size()," steps   ",plan.raw,"   machine seconds ",plan.seconds)
	print("Material planner. Checks ",checks,"  Errors ",errors)
	quit(int(errors>0))
