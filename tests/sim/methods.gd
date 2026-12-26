extends "res://tests/sim/work_orders.gd"
const Logbook:=preload("res://scripts/sim/polar_archive.gd")


func _run() -> void:
	check(terrain.read(),"Polar region")
	root.add_child(rocks)
	rocks.prepare(terrain,0)
	setup_shop()
	if failures:quit(1);return
	var whole:=Orders.STAGES[4].goods.duplicate()
	var plan:=Bill.new()
	plan.calculate(whole,{},5)
	var baseline:=plan.energy_kwh()
	var freely:=plan.switches()
	var owned:=plan.switches(yard.archives.permits)
	check("snipe" in freely.water and "snipe" not in owned.water,"Closed wash source")
	check("kite" in freely.cable and not owned.has("cable"),"Closed sleeve source")
	check("plover" in freely.clad and not owned.has("clad"),"Closed cladding source")
	check("dry_ti" in freely.titanium,"Vacuum available")
	for item:String in freely:
		for route:String in freely[item]:
			var via:=Bill.new()
			via.calculate(whole,{},5,{item:route})
			check(via.missing.is_empty() and via.energy_kwh()>0.,"Possible campaign via "+route)
			check(via.energy_kwh()==via.energy_kwh(),"Finite energy")
			check(via.switches().has(item),"Alternative after applying "+route)
	check(is_equal_approx(baseline,plan.energy_kwh()),"Material study is read-only")
	plan.calculate({"clad":2},{"clad":2},5)
	check(plan.energy_kwh()==0. and plan.switches().has("clad"),"Plan for future refill with full stock")
	plan.calculate({"clad":2},{},2)
	check(plan.switches().is_empty(),"No bypass before phase")
	yard.phase=5
	for key:String in Logbook.SITES:
		var method:String=Logbook.SITES[key].route
		var product:Dictionary=Line.RECIPES[method].output.duplicate()
		var machine:String=Line.RECIPES[method].machine
		var id:=yard.closest(machine,base)
		var via:={}
		for k:String in product:via[k]=method
		check(not yard.choose_recipe(id,method) and yard.last_error.contains("recorder"),"Machine lock "+method)
		check(not Work.start(yard,depot,product,method,via) and yard.last_error.contains("recorder"),"Order lock "+method)
		check(yard.archives.record(key,Logbook.SCANNED) and yard.archives.record(key,Logbook.RECOVERED),"Read site")
		check(yard.choose_recipe(id,method),"Manual tool recipe "+method)
		var input:Dictionary=Line.RECIPES[method].input
		yard.units[depot].stock=input.duplicate()
		check(Work.start(yard,depot,product,method,via),"Commission "+method+" "+yard.last_error)
		if failures:break
		yard.tick(6.)
		var snap:=yard.snapshot()
		check(Archive._yard(snap),"Store alternative assignment")
		yard.restore(snap)
		var task:Dictionary=yard.jobs[depot]
		check(task.choices==via,"Keep choice through recharge")
		for i in 1000:
			yard.tick(.25)
			if task.completed:break
		print(method," via ",task.turns," operations, ",task.transfers," transfers   ",yard.units[depot].stock)
		check(task.completed and task.turns==1 and yard.units[depot].stock==product,"Run alternative without free stock")
		Work.cancel(yard,depot)
		if failures:break
	var test:=Bill.new()
	test.calculate(whole,{},5,{"water":"snipe","carbon":"snipe","clad":"plover","cable":"kite"})
	print("Default %.2f kWh, revised %.2f kWh  loads " % [baseline,test.energy_kwh()],test.raw)
	check(test.energy_kwh()<baseline,"Alternate campaign can reduce nominal tool energy")
	print("Alternate methods. Checks ",checks,"  Errors ",failures)
	quit(int(failures>0))
