extends "res://tests/sim/yard.gd"
const Work:=preload("res://scripts/sim/work_orders.gd")
const Line:=preload("res://scripts/sim/production.gd")
const Bill:=preload("res://scripts/sim/bill.gd")
const Orders:=preload("res://scripts/session/orders.gd")
const Archive:=preload("res://scripts/storage/archive.gd")
const SECOND:={"ore":7,"ice":9}
var base:=Vector3.ZERO
var depot:=0
var row:=[]
var feeds:=[]
var sections:=[]
var delivered:=0
var goal:Dictionary=Orders.STAGES[1].goods.duplicate()
var before:={}


func setup_shop() -> void:
	yard.setup(terrain,rocks,true,true)
	base=terrain.site("Departure Terrace")
	for i in 5:
		var id:=install("thermal",base.x-18.+9*i,base.z-12.)
		if failures:return
		yard.units[id].energy=Grid.charge_limit(yard.units[id])
		feeds.append(id)
		if i>0:check(yard.wire(id,feeds[0])>0,"Interconnect deep stores")
	for kind:String in ["depot","press","purifier","smelter","assembler"]:
		add_tool(kind)
		if failures:return
	depot=row.front()
	yard.tick(10.)
	yard.sandbox=false
	yard.unlimited=false
	yard.phase=2
	yard.work_ready.connect(func(id:int,_name:String):
		check(id==depot,"Ready signal identifies the correct controller")
		delivered+=1)
	before=yard.snapshot()


func add_tool(kind:String) -> void:
	var site:=install(kind,base.x-18.+9.*row.size(),base.z)
	if failures:return
	if not row.is_empty():
		var path:=yard.rail(row.back(),site)
		check(path>0,"Rail to %s  %s"%[kind,yard.last_error])
		sections.append(path)
	check(yard.wire(feeds[0],site)>0,"Wire "+kind)
	row.append(site)


func start_stock(items:Dictionary=SECOND) -> void:
	yard.units[depot].stock=items.duplicate()
	check(Work.start(yard,depot,goal,"Beneath the Ice"),"Request "+yard.last_error)
	yard.tick(.75)


func audit(items:Dictionary) -> void:
	for k:String in items:
		var qty:=stock(k)
		for task:Dictionary in yard.jobs.values():
			for stage:Array in task.platforms:
				for parcel:Dictionary in stage:
					if parcel.item==k:qty+=1
		check(qty==items[k],"Ledger %s %d of %d"%[k,qty,items[k]])


func check_warehouse() -> void:
	# At shift change a fully stocked press releases its output, feed,
	# partial batch and two loads travelling towards the intake.
	yard.units[depot].stock={"ice":40}
	yard.units[row[1]].stock={"frame":15,"ore":16}
	yard.units[row[1]].batch={"ore":2}
	for i in 2:yard.lines[sections.front()].cars.append({"id":i,"item":"ore","s":.5+3.*i})
	var layout:=Work.inspect(yard,depot)
	var cargo:=Work.returning(yard,layout)
	var plan:=Bill.new()
	check(cargo=={"frame":15,"ore":20},"Count idle, in-process and returning goods once")
	check(Work.returning(yard,layout)==cargo and yard.units[row[1]].stock.frame==15,"Order preview is read only")
	Line.add(cargo,yard.units[depot].stock)
	plan.calculate({"frame":16},cargo,2)
	check(plan.peak_stock()==75 and plan.raw.is_empty(),"Peak occupancy warns about reclamation")
	check(Work.start(yard,depot,{"frame":16},"Sixteen shells"),"Store partial return on linked decks")
	var task:Dictionary=yard.jobs[depot]
	check(Work._forecast(yard,task)==cargo,"Inventory exactly matches returned stock")
	check(Work.returning(yard,layout).is_empty(),"No duplicate credit for a booked line")
	yard.restore(before)


func check_cancel() -> void:
	start_stock()
	audit(SECOND)
	check(not Work.start(yard,depot,goal,"Duplicate"),"Prevent double booking")
	check(yard.take(row[1],"ore",yard.units[row[1]].position,Vector3.ZERO)==-1,"Station lock")
	check(not yard.choose_recipe(row[1],"anchor"),"Process lock")
	var e:Dictionary=yard.lines[sections[0]]
	check(not e.cars.is_empty(),"First tray is in motion")
	yard.toggle(e.id)
	var stopped:=float(e.cars[0].s)
	yard.tick(2.)
	check(is_equal_approx(stopped,e.cars[0].s),"A paused conveyor holds its load")
	audit(SECOND)
	yard.toggle(e.id)
	yard.tick(.25)
	check(e.cars[0].s>stopped,"Resumed")
	yard.dismantle(e.id)
	check(yard.jobs.is_empty() and not yard.caches.is_empty(),"Reclaiming the line sets down freight")
	check(not yard.units[row[2]].has("owner"),"Release adjoining tools")
	audit(SECOND)
	check(Archive._yard(yard.snapshot()),"Save after dismantling")
	yard.restore(before)


func run_second() -> void:
	start_stock({"ice":9})
	yard.tick(3.)
	check(yard.jobs[depot].raw.get("ore")==7,"Supply request subtracts staged stock")
	yard.units[depot].stock.ore=7
	var restored:=false
	var reverse:=false
	var saw_offline:=false
	var began:=yard.time
	for i in 10000:
		yard.tick(.25)
		var task:Dictionary=yard.jobs[depot]
		var mid:=false
		for eid:int in task.edges:
			var e:Dictionary=yard.lines[eid]
			if e.cars.is_empty():continue
			var c:Dictionary=e.cars.front()
			check(c.s>=0 and c.s<=e.path.length,"Physical tray on rail")
			mid=mid or (c.s>.5 and c.s<e.path.length-.5)
			reverse=reverse or c.to==0
		if mid and not restored and task.turns>=2:
			var snap:=yard.snapshot()
			check(Archive._yard(snap),"Archive accepts a valid job")
			var broken:=snap.duplicate(true)
			broken.jobs[depot].nodes[2]=depot
			check(not Archive._yard(broken),"Broken station chain rejected")
			yard.restore(snap)
			check(yard.jobs[depot].turns==snap.jobs[depot].turns,"Mid-run save")
			restored=true
		if restored and not saw_offline:
			yard.toggle(depot)
			yard.tick(1.)
			check(yard.jobs[depot].status=="Depot offline","Trace absent depot power")
			yard.toggle(depot)
			saw_offline=true
		if task.completed:break
	var job:Dictionary=yard.jobs[depot]
	print("ORDER 2  %.1f s  %d operations  %d transfers  %s  "%[yard.time-began,job.turns,job.transfers,job.status],yard.units[depot].stock)
	check(job.completed and delivered==1,"Order reaches physical completion once")
	check(job.turns==35 and job.runs==35,"35 exact runs")
	check(reverse and saw_offline,"Reversible sled and recovery")
	check(Line.has_all(yard.units[depot].stock,goal),"Every product arrived")
	check(Archive._yard(yard.snapshot()),"Save after completing")
	yard.tick(1.)
	check(delivered==1,"No stale messages")
	Work.cancel(yard,depot)
	yard.restore(before)


func test_continuous() -> void:
	var inlet:=install("depot",base.x-27.,base.z)
	if failures:return
	check(yard.wire(feeds[0],inlet)>0,"Supply bus")
	var approach:=yard.rail(inlet,depot)
	check(approach>0,"Upstream line")
	yard.units[inlet].stock={"silica":3,"ore":50}
	check(Work.start(yard,depot,{"ceramic":4},"Ceramic reserve",{},true),"Begin automatic refill")
	yard.tick(86.)
	var task:Dictionary=yard.jobs[depot]
	check(task.ready and not task.completed and task.cycle_count==1,"Maintain target level")
	check(yard.units[inlet].stock=={"silica":3,"ore":49},"Do not over-order raw material")
	check(yard.take(depot,"ceramic",yard.units[depot].position,Vector3.ZERO,false,3)==3,"Collect from the fulfilled order")
	yard.tick(94.)
	check(task.cycle_count==2 and task.turns==2,"One replacement run")
	check(yard.units[inlet].stock.ore==48 and yard.units[depot].stock.ceramic==5,"Keep surplus")
	Work.cancel(yard,depot)
	check(not yard.units[depot].has("requisition"),"Release incoming line")
	yard.restore(before)


func advanced(stage:int) -> void:
	yard.phase=stage
	yard.sandbox=true
	yard.unlimited=true
	var request:Dictionary=Orders.STAGES[stage-1].goods
	var estimate:=Bill.new()
	estimate.calculate(request,{},stage)
	check(estimate.missing.is_empty(),"All processes unlocked")
	check(yard.improve(depot)>0 and yard.improve(depot)>0,"Expand storage")
	if failures:return
	yard.tick(3.)
	yard.units[depot].stock=estimate.raw.duplicate()
	check(Work.start(yard,depot,request,"Advanced build"),"Commission work")
	yard.tick(2.)
	check("electrolyser" in yard.jobs[depot].missing,"Identify missing tool")
	add_tool("electrolyser")
	if stage==5:
		add_tool("cold")
		for i in 4:
			var bank:=install("thermal",base.x-18.+i*9,base.z+11.)
			if bank<1:return
			yard.units[bank].energy=Grid.charge_limit(yard.units[bank])
			check(yard.wire(bank,feeds[0])>0,"Cryoplant reserves")
	if failures:return
	yard.sandbox=false
	yard.unlimited=false
	var demand:=0.
	var at:=yard.time
	var job:Dictionary=yard.jobs[depot]
	for i in 50000:
		yard.tick(.25)
		demand=maxf(demand,yard.grid.bus_for(depot).request)
		if job.completed:break
	print("ORDER ",stage,"  %.1f s  %d operations  %d transfers  %.1f kW peak  %s  "%[yard.time-at,job.turns,job.transfers,demand,job.status],job.raw)
	check(job.completed,"Order %s can actually be manufactured from quoted feed"%stage)
	if not job.completed:
		print(estimate.raw," in  ",yard.units[depot].stock," left  ",job.waiting,"  ",job.missing)
	check(Line.has_all(yard.units[depot].stock,request),"Final inventory")
	check(Archive._yard(yard.snapshot()),"Advanced workshop archive")
	yard.restore(before)
	row.resize(5)
	sections.resize(4)


func _run() -> void:
	if not terrain.read():
		quit(1)
		return
	root.add_child(rocks)
	rocks.prepare(terrain,0)
	setup_shop()
	if failures==0:check_warehouse()
	if failures==0:check_cancel()
	if failures==0:run_second()
	if failures==0:test_continuous()
	for stage in [3,4,5]:
		if failures==0:advanced(stage)
	print("WORKSHOP  Checks ",checks,"  Errors ",failures)
	quit(1 if failures else 0)
