class_name WorkshopConsole
extends "res://scripts/ui/instrument.gd"
## Operates a row of ordinary machines from its head depot. Preparing a
## request never debits stock. Only complete input sets leave the warehouse.
const Work:=preload("res://scripts/sim/work_orders.gd")
const Bill:=preload("res://scripts/sim/bill.gd")
const RUN:=0
const LINE:=1
const MATERIAL:=2
const PRODUCT:=3
const KIT:=4
const QUANTITIES:=[1,2,3,4,5,6,8,10,12,16,20,24,32,48,64]
const GROUPS:=["press","purifier","smelter","assembler","electrolyser","cold"]
const HINT:="Lead a conveyor from an orange output to a blue intake. Join each machine to the next and connect them all to power."
var depot:=0
var hub:Dictionary
var layout_info:Dictionary
var task:Dictionary
var plan:=Bill.new()
var incoming:Dictionary={}
var projected:=0
var title:=""
var requested:={}
var choices:={}
var review:=false
var category:=0
var quantity_index:=0
var repeat:=false
var label:=""
var multiplier:=false
var confirm:=0.
var _stamp:=0
var _last:int=-1
var _goods:={}


func open(id:int) -> void:
	if not yard.units.has(id):
		game.close_panel()
		return
	heading="Work orders"
	tabs=["Workshop","Machine row","Supply","Products","Installation kits"]
	depot=id
	hub=yard.units[id]
	kicker=Catalog.noun(hub.kind).to_upper()+"     ·     "+game.fabricator.tag(id).to_upper()
	review=false
	quantity_index=0
	category=0
	confirm=0.
	_stamp=0
	_last=-1
	begin()


func jump(index:int) -> void:
	game.shift.stop()
	review=false
	confirm=0.
	super.jump(index)


func back() -> void:
	if game.shift.remaining>0.:
		game.shift.stop("Returned to normal speed.")
		return
	if review:
		jump(tab)
		return
	effect("back")
	if yard.units.has(depot):game.terminal.open(depot)
	else:game.close_panel()


func shift(by:int) -> void:
	if review and multiplier:
		quantity_index=posmod(quantity_index+by,QUANTITIES.size())
		effect()
		refill()
	elif tab==PRODUCT and not review:
		for i in GROUPS.size():
			category=posmod(category+by,GROUPS.size())
			if not Book.for_station(GROUPS[category],_phase()).is_empty():break
		clear_page()
		first=0
		refill()
		effect()
	else:change_tab(by)


func secondary() -> void:
	if review:
		repeat=not repeat
		effect()
	elif tab==PRODUCT and selected<rows.size():
		game.open_recipe(0,rows[selected].id.get_slice(":",1))
	elif not task.is_empty():game.terminal.open(depot,1)
	else:game.open_recipe()


func _phase() -> int:
	return 5 if yard.sandbox else yard.phase


func _stage() -> Dictionary:
	var due:={}
	if not yard.sandbox and not orders.postflight:
		for k:String in orders.stage().goods:
			if orders.pending(k)>0:due[k]=orders.pending(k)
	return due


func _prepare(targets:Dictionary,caption:String,scale:bool,via:Dictionary={}) -> void:
	requested=targets.duplicate()
	label=caption
	choices=via.duplicate()
	multiplier=scale
	quantity_index=0
	review=true
	repeat=false
	_stamp=0
	first=0
	clear_page()
	refill()
	effect("submit")


func _recipe(route:String) -> void:
	var recipe:Dictionary=Line.RECIPES[route]
	var name_of:String=recipe.name
	if name_of=="":name_of=Catalog.noun(recipe.output.keys()[0])
	var method:={}
	for k:String in recipe.output:method[k]=route
	_prepare(recipe.output,name_of,true,method)


func _targets() -> Dictionary:
	var target:=requested.duplicate() if review else _stage()
	if review and multiplier:
		for k:String in target:target[k]*=QUANTITIES[quantity_index]
	return target


func populate() -> void:
	if not yard.units.has(depot):
		game.close_panel()
		return
	hub=yard.units[depot]
	task=yard.jobs.get(depot,{})
	if _last!=yard.revision:
		layout_info=Work.inspect(yard,depot)
		_last=yard.revision
	_goods=_targets()
	incoming=Work.returning(yard,layout_info) if review and task.is_empty() else {}
	var stamp:=hash([_goods,hub.stock,incoming,_phase(),choices,review])
	if stamp!=_stamp:
		var available:Dictionary=hub.stock.duplicate()
		Line.add(available,incoming)
		plan.calculate(_goods,available,_phase(),choices if review else {})
		projected=plan.peak_stock()
		_stamp=stamp
	var active:=not task.is_empty()
	action_word="Cargo" if active else "Process index"
	title=task.label if active else "Connect your tools"
	if not active and layout_info.nodes.size()>1:title="Workshop available"
	if review:
		_review()
		return
	match tab:
		RUN:_workshop()
		LINE:_stations()
		MATERIAL:_supply()
		PRODUCT:_products()
		KIT:_kits()


func _workshop() -> void:
	if not task.is_empty():
		if game.shift.remaining>0.:
			entry("stop","End wait","%d s left at 24×"%ceili(game.shift.remaining/game.shift.SPEED),COPPER)
			help="Processing and storage continue at 24×. A new outage, suit warning or completed order ends the wait."
			return
		if task.completed or task.get("ready",false):
			entry("cargo","Collect products","Cargo",OKAY,"Use the field pack or a nearby vehicle. Finished parts stay here until collected.")
		else:
			entry("advance","Wait for production","24×",COPPER,"Advance up to fifteen minutes. A manual stop, new outage, crew alert or completed order interrupts the wait.")
		entry("supply","Check supplies",task.status,OKAY if task.raw.is_empty() else WARN)
		entry("line","Inspect machines","%d tools"%task.edges.size(),TEXT)
		if task.completed:
			entry("release","Finish order","Release machines",OKAY,"Leave products at this depot and return the tools to their previous processes.")
		else:
			entry("abort","Stop work" if confirm<clock else "Confirm stop","Release machines",WARN,
				"Returns reserved inputs at their current positions. Recover any moving loads from cases along the track.")
		for k:String in task.goal:
			var n:int=hub.stock.get(k,0)
			entry("item:"+k,Catalog.noun(k),"%d  /  %d"%[n,task.goal[k]],OKAY if n>=task.goal[k] else SUB,
				"Target quantity in this depot. Select to review the process.")
		return
	if not _goods.is_empty():
		entry("stage",orders.stage().name,"Review order",COPPER,
			"Prepare all outstanding cargo using stock at this depot. No stock is reserved until you confirm.")
	if Line.RECIPES.has(orders.focused) and Line.RECIPES[orders.focused].machine!="digger" and Line.RECIPES[orders.focused].phase<=_phase():
		entry("pin","Pinned process",Catalog.noun(Line.RECIPES[orders.focused].output.keys()[0]),OKAY,
			"Set a batch count or maintain a finished stock level, including by-products.")
	entry("products","Make a product","Browse recipes",OKAY,"Choose a machine and recipe to set up a single run or replenishment.")
	entry("kits","Installation parts","Browse kits",TEXT,"Build parts for advanced installations. The field kit supplies structural frames separately.")
	entry("line","Inspect connections","%d tools"%layout_info.edges.size(),TEXT,HINT)
	entry("rail","Extend machine row","Start conveyor",TEXT,"Start at the last machine in the row and finish on the next tool.")
	entry("cargo","Load materials","Cargo",TEXT,"Deposit feedstock or partially built parts to shorten the run.")


func _review() -> void:
	action_word="Refill" if not repeat else "One run"
	if multiplier:footer="Batches"
	var lead:="Maintain stock" if repeat else "Start work order"
	entry("start",lead,"%d loads"%Line.count(_goods),COPPER,"Books the linked machines and their conveyors. Work starts as soon as a complete set of inputs arrives.")
	entry("mode","When target is met","Keep topped up" if repeat else "Stop production",OKAY,"Replenishment starts again when you collect supplies or build with the products.")
	if projected>Line.capacity(hub):
		entry("cargo","Make space at depot","Open cargo",WARN,"Take spare stock out of storage. Upgrade the depot to increase its capacity. The figure includes returning loads.")
	for k:String in _goods:
		entry("item:"+k,Catalog.noun(k),"%d ready   /   %d wanted"%[hub.stock.get(k,0)+incoming.get(k,0),_goods[k]],Catalog.CARGO[k].tone,"Select to inspect this process. Return to resume preparation.")
	for k:String in plan.raw:
		entry("item:"+k,"Bring "+Catalog.noun(k).to_lower(),"%d   /   %s"%[plan.raw[k],Catalog.SEAMS[k]],WARN,
			"Drop loads at the depot or use its incoming conveyor. An upstream mine only sends as much as the order needs.")
	for k:String in plan.seconds:
		if k=="digger":continue
		var have:int=layout_info.machines.get(k,0)
		entry("tool:"+k,Book.MAKERS[k],"%d linked"%have if have else "Connect tool",OKAY if have else WARN,HINT)
	entry("cancel","Return to list","Back",SUB)


func _stations() -> void:
	help=HINT
	entry("rail","Extend machine row","%d  /  %d"%[layout_info.edges.size(),Work.MAX_TOOLS],COPPER,HINT)
	for i in layout_info.nodes.size():
		var id:int=layout_info.nodes[i]
		var u:Dictionary=yard.units[id]
		var status:String=Line.STATUS[u.duty]
		var note:String=Catalog.CARDS[u.kind].note
		if i>0 and u.get("working",false):
			var rule:=Line.recipe(u)
			status=Catalog.noun(rule.output.keys()[0])+"   %d%%"%roundi(u.phase*100.)
			note="Inputs reserved. "+quantities(rule.input)+"."
		entry("tool:"+u.kind+":"+str(id),"%02d     %s"%[id,Catalog.noun(u.kind)],status,OKAY if u.powered else WARN,note)
		if i<layout_info.edges.size():
			var e:Dictionary=yard.lines[layout_info.edges[i]]
			var flow:="Free"
			if not e.enabled:flow="Paused"
			elif not e.cars.is_empty():
				flow=Catalog.noun(e.cars[0].item)
				flow+=("   IN" if e.cars[0].get("to",1)==0 else "   OUT")
			entry("belt:"+str(e.id),"      Conveyor %02d    ·    %.1f m"%[e.id,e.path.length],flow,SUB if e.enabled else WARN,
				"Switch this section on or off. A paused sled holds its load until both ends are powered again.")


func _supply() -> void:
	var due:Dictionary=plan.raw if task.is_empty() else task.raw
	var absent:Array=[] if task.is_empty() else task.missing
	for k:String in absent:entry("tool:"+k,"Connect "+Book.MAKERS[k].to_lower(),"Tool missing",WARN,HINT)
	for k:String in due:
		entry("item:"+k,Catalog.noun(k),"Need %d    /    %s"%[due[k],Catalog.SEAMS[k]],WARN,
			"Deposit the indicated amount at this depot. Incoming freight and by-products count on arrival.")
	entry("cargo","Deposit or collect","%d / %d"%[Line.count(hub.stock),Line.capacity(hub)],OKAY,
		"Stock is local. Use a conveyor, road delivery or your own vehicle to supply the workshop.")
	for k:String in hub.stock:
		entry("item:"+k,Catalog.noun(k),"%d stored"%hub.stock[k],Catalog.CARGO[k].tone,"Open the process index to see sources and uses.")


func _products() -> void:
	footer="Machine"
	action_word="Process index"
	help="Set up a run. The order includes all upstream production. Change machine with the side arrows."
	for route:String in Book.for_station(GROUPS[category],_phase()):
		var spec:Dictionary=Line.RECIPES[route]
		var product:String=spec.output.keys()[0]
		entry("make:"+route,spec.name if spec.name!="" else Catalog.noun(product),"%d s   ·   %d out"%[spec.time,Line.count(spec.output)],Catalog.CARGO[product].tone)


func _kits() -> void:
	help="Prepare the installation hardware in one operation. Structural frames are collected separately."
	if yard.unlocked("dispatch"):
		entry("roadkit","Road exchange and Tern","9 frames   +   3 parts",COPPER,
			"Make the drive kit, rail stock and motor at one workshop. Collect nine structural frames for the exchange.")
		entry("veh","Tern drive kit","1 part",OKAY,"Produce the vehicle kit for an existing exchange.")
	for key:String in Catalog.CARDS:
		var card:Dictionary=Catalog.CARDS[key]
		if card.has("parts") and yard.unlocked(key):
			entry("kit:"+key,card.name,"%d frames   +   %d parts"%[card.cost,Line.count(card.parts)],TEXT)
	empty="Installation hardware unlocks with the next orders. You can still make individual products."


func activate(key:String) -> void:
	var code:=key.get_slice(":",0)
	var part:=key.get_slice(":",1)
	if not yard.units.has(depot):return
	if not game.can_reach(depot):
		say("Move closer to the depot or restore the relay link.")
		return
	match code:
		"stage":_prepare(_stage(),orders.stage().name,false)
		"pin":_recipe(orders.focused)
		"make":_recipe(part)
		"roadkit":_prepare({"railstock":1,"motor":1,"hauler":1},"Road exchange and Tern",true)
		"veh":_prepare({"hauler":1},"Tern drive kit",true)
		"kit":_prepare(Catalog.CARDS[part].parts,Catalog.noun(part),true)
		"products":jump(PRODUCT)
		"kits":jump(KIT)
		"line":jump(LINE)
		"supply":jump(MATERIAL)
		"cargo":game.terminal.open(depot,1)
		"cancel":jump(tab)
		"item":game.open_recipe(0,Bill.source_for(part,_phase(),choices.get(part,"") if review else ""))
		"tool":
			var id:=key.get_slice(":",2).to_int()
			if id and game.can_reach(id):game.terminal.open(id)
			elif layout_info.machines.has(part):jump(LINE)
			else:say("Add a "+Book.MAKERS[part].to_lower()+" to the row. Connect power and the last conveyor.")
		"rail":
			if layout_info.edges.size()>=Work.MAX_TOOLS:say("Maximum length reached.")
			elif not game.can_reach(layout_info.nodes.back()):say("Move within relay range of the last machine.")
			else:game.equip("rail",layout_info.nodes.back())
		"belt":yard.toggle(part.to_int())
		"mode":secondary()
		"advance":
			if game.shift.start(900.):game.shift.until_job=depot
		"stop":game.shift.stop("Returned to normal speed.")
		"start":
			if Work.start(yard,depot,_goods,label,choices,repeat):
				jump(RUN)
				effect("submit")
			else:say(yard.last_error)
		"abort","release":
			if code=="abort" and confirm<clock:
				confirm=clock+5.
				say("Select Stop work again to release all machines immediately.")
				return
			Work.cancel(yard,depot)
			jump(RUN)
			say("Conveyors and tools released.")


func describe(r:Rect2) -> void:
	var p:=r.position
	var w:=r.size.x
	var size_y:=r.size.y
	if review:
		header(p,w,"Order review   /   "+("Replenish" if repeat else "Single run"),label)
		var needed:PackedStringArray=[]
		for k:String in plan.seconds:
			if k!="digger" and not layout_info.machines.has(k):needed.append(Book.MAKERS[k])
		strip(p+Vector2(0,148),w,"Machine cycles",str(plan.cycles()-Line.count(plan.raw)))
		strip(p+Vector2(0,190),w,"Raw loads to deliver",str(Line.count(plan.raw)),OKAY if plan.raw.is_empty() else WARN)
		strip(p+Vector2(0,232),w,"Connected tools",str(layout_info.edges.size()))
		var tight:=projected>Line.capacity(hub)
		strip(p+Vector2(0,274),w,"Est. peak storage","%d / %d"%[projected,Line.capacity(hub)],WARN if tight else TEXT)
		line(p+Vector2(0,310),p+Vector2(w,310))
		var text:="All inputs are here. Finished loads return by conveyor to this depot."
		if not plan.raw.is_empty():
			text="To finish, bring "+quantities(plan.raw).to_lower()+". Work can start as soon as the first inputs are here."
		if not incoming.is_empty():
			text="%d loads will return from the row. "%Line.count(incoming)
			if not plan.raw.is_empty():text+="Bring "+quantities(plan.raw).to_lower()+"."
			else:text+="All required materials are on site."
		if tight:text+="\n\nAllow room for %d more loads. Collect unused stock or upgrade this depot."%(projected-Line.capacity(hub))
		if not needed.is_empty():text="Connect these tools to finish the run.\n\n"+", ".join(needed)
		if not task.is_empty() and not task.completed:text="Stop the current run before commissioning another order at this depot."
		paragraph(p+Vector2(0,352),text,23,w,OKAY if not tight and needed.is_empty() and plan.raw.is_empty() else WARN)
		if multiplier:options(r,"1 batch" if quantity_index==0 else str(QUANTITIES[quantity_index])+" batches")
		return
	if tab==PRODUCT:
		header(p,w,"Machine   /   %02d"%(category+1),Book.MAKERS[GROUPS[category]])
		if selected<rows.size():
			var process:Dictionary=Line.RECIPES[rows[selected].id.get_slice(":",1)]
			var y:=158.
			for flow in ["input","output"]:
				copy(p+Vector2(0,y),flow.to_upper(),18,SUB,SMALL)
				y+=40.
				for k:String in process[flow]:
					strip(p+Vector2(0,y),w,Catalog.noun(k),str(process[flow][k]),Catalog.CARGO[k].tone)
					y+=35.
				y+=23.
		options(r,"Machine    /    "+Book.MAKERS[GROUPS[category]])
		return
	if task.is_empty():
		header(p,w,"Depot   /   %02d"%depot,title)
		strip(p+Vector2(0,151),w,"Tools connected",str(layout_info.edges.size()))
		strip(p+Vector2(0,196),w,"Storage","%d / %d"%[Line.count(hub.stock),Line.capacity(hub)])
		bar(p+Vector2(0,232),w,Line.fill(hub))
		copy(p+Vector2(0,291),"LAY OUT A WORKSHOP",18,COPPER,SMALL)
		paragraph(p+Vector2(0,339),"1   Start at this depot. Run a conveyor to a machine, then from one machine to the next.\n\n2   Wire every station to power. Deposit raw material at the depot.\n\n3   Start a work order. The same track brings finished products home.",22,w,TEXT)
		return
	header(p,w,"Depot   /   %02d    ·    "%depot+("Auto refill" if task.repeat else "Single run"),task.label)
	strip(p+Vector2(0,146),w,"Operations","%d / %d"%[task.turns,task.total])
	bar(p+Vector2(0,183),w,float(task.turns)/maxi(1,task.total))
	strip(p+Vector2(0,233),w,"Pallet transfers",str(task.transfers))
	strip(p+Vector2(0,275),w,"Total run time","%d min  %02d s"%[floori(task.time/60.),int(task.time)%60])
	strip(p+Vector2(0,316),w,"Storage","%d / %d"%[Line.count(hub.stock),Line.capacity(hub)])
	strip(p+Vector2(0,357),w,"Raw loads missing",str(Line.count(task.raw)),WARN if not task.raw.is_empty() else OKAY)
	line(p+Vector2(0,397),p+Vector2(w,397))
	copy(p+Vector2(0,441),"WORKSHOP STATUS",18,SUB,SMALL)
	paragraph(p+Vector2(0,484),task.status,26,w,OKAY if task.raw.is_empty() else WARN,strong)
	if game.shift.remaining>0.:
		bar(p+Vector2(0,size_y-30),w,1.-game.shift.remaining/game.shift.period,COPPER)
