class_name ProcessIndex
extends "res://scripts/ui/instrument.gd"
## A reversible product browser. Open a machine to change its tooling, or
## start with an expedition order and walk upstream to any required seam.
const Bill:=preload("res://scripts/sim/bill.gd")
const GROUPS:=["press","smelter","assembler","purifier","electrolyser","cold","digger"]
const SIZES:=[1,2,5,10,25,50]
var station:=0
var category:=0
var now:=""
var whole:=false
var installation:=""
var quantity_index:=0
var history:Array[Dictionary]=[]
var bill:=Bill.new()
var return_panel:Control
var need:={}
var _last_bill:=""
var _last_tick:=-1.
var _last_bulk:=false
var local_stock:=true
var _stock:={}


func open(id:=0, recipe:="", all_order:=false, install:="") -> void:
	tabs=["Processes","Ingredients","Products","Bill of materials","Work list"]
	heading="Process index"
	return_panel=game.panel
	station=id
	whole=all_order
	installation=install
	main_width=.43
	history.clear()
	now=recipe
	if id!=0 and yard.units.has(id):
		now=Line.recipe_id(yard.units[id])
	if not Line.RECIPES.has(now):
		now=orders.focused if Line.RECIPES.has(orders.focused) else "press"
	category=GROUPS.find(Line.RECIPES[now].machine)
	quantity_index=0
	_last_bill=""
	_last_tick=-1.
	begin(3 if whole else 0)
	if not whole: _locate()


func _locate() -> void:
	for i in rows.size():
		if rows[i].id=="set:"+now:
			selected=i
			first=clampi(i-3,0,maxi(0,rows.size()-PAGE))
			break


func choose(i:int) -> void:
	super.choose(i)
	if tab==0 and selected<rows.size() and rows[selected].id.begins_with("set:"):
		now=rows[selected].id.get_slice(":",1)


func inspect_recipe(key: String, page:=0) -> void:
	if not Line.RECIPES.has(key): return
	if history.size()>48: history.pop_front()
	history.append({"id":now,"page":tab,"selected":selected,"top":first,"whole":whole,"quantity":quantity_index})
	whole=false
	now=key
	category=GROUPS.find(Line.RECIPES[now].machine)
	quantity_index=0
	jump(page)


func back() -> void:
	if not history.is_empty():
		var previous:Dictionary=history.pop_back()
		now=previous.id
		whole=previous.whole
		category=GROUPS.find(Line.RECIPES[now].machine)
		quantity_index=previous.quantity
		jump(previous.page)
		selected=previous.selected
		first=previous.top
		refill()
		return
	effect("back")
	if return_panel!=null and is_instance_valid(return_panel):
		if return_panel==game.terminal and not yard.units.has(station):
			game.close_panel()
			return
		game.show_panel(return_panel)
		return_panel.show()
		if return_panel.has_method("refill"):return_panel.refill()
		else:return_panel.queue_redraw()
	else: game.close_panel()


func jump(index:int) -> void:
	if index<3: whole=false
	super.jump(index)
	if tab==0: _locate()


func shift(by:int) -> void:
	if tab==0:
		category=posmod(category+by,GROUPS.size())
		now=Book.for_station(GROUPS[category])[0]
		whole=false
		first=0
		clear_page()
		effect()
		refill()
	elif tab>=3 and not whole:
		quantity_index=posmod(quantity_index+by,SIZES.size())
		effect()
		refill()
	else: change_tab(by)


func _stock_here() -> Dictionary:
	var result:=yard.pack.duplicate()
	var feet:Vector3=game.actor.position
	if game.pilot.rover.position.distance_to(feet)<=Yard.DOCK_RADIUS:
		Line.add(result,yard.truck)
	for u:Dictionary in yard.units.values():
		if u.kind=="junction" or u.position.distance_to(feet)>Yard.FRAME_RADIUS: continue
		Line.add(result,u.stock)
	return result


func populate() -> void:
	if yard.time!=_last_tick or _last_bulk!=local_stock:
		_stock=_stock_here()
		_last_tick=yard.time
		_last_bulk=local_stock
	if tab==0:
		footer="Machine"
		var list:=Book.for_station(GROUPS[category])
		kicker="%s    /    %d PROCESSES"%[Book.MAKERS[GROUPS[category]].to_upper(),list.size()]
		var fitted:String=Line.recipe_id(yard.units[station]) if yard.units.has(station) else ""
		for key in list:
			var spec:Dictionary=Line.RECIPES[key]
			var open_now:bool=yard.sandbox or spec.phase<=yard.phase
			var tag:="%.0f s"%spec.time
			if not open_now: tag="Phase %d"%spec.phase
			elif not yard.research_lock(key).is_empty():
				open_now=false
				tag=yard.research_lock(key)
			elif key==fitted: tag="In use"
			elif key==orders.focused: tag="Pinned"
			entry("set:"+key,_title(spec),tag,OKAY if key in [fitted,orders.focused] else (TEXT if open_now else FAINT))
		action_word="Unpin" if orders.focused==now else "Pin recipe"
		help="Choose to fit this process. Open Ingredients to follow each input, or Products to see where the output goes." if station else "Open an entry to trace it back to raw material. Change machine to browse a different line."
		return
	if tab>=3:
		_account()
		return
	var rule:Dictionary=Line.RECIPES[now]
	kicker=Book.MAKERS[rule.machine].to_upper()+"    /    "+_title(rule).to_upper()
	action_word="Unpin" if orders.focused==now else "Pin recipe"
	if tab==1:
		help="Select a process to inspect the next ingredient. Back retraces your choices."
		empty="Extraction is the start of this chain. Find "+Catalog.SEAMS.get(rule.output.keys()[0],"its seam")+" on the region map."
		for part:String in rule.input:
			for source in Bill.alternatives(part):
				var make:Dictionary=Line.RECIPES[source]
				var qty:int=make.output[part]
				var site:String=Catalog.SEAMS.get(part,Book.MAKERS[make.machine])
				var cap:="Phase %d"%make.phase if make.phase>yard.phase and not yard.sandbox else site
				if not yard.research_lock(source).is_empty():cap=yard.research_lock(source)
				entry("see:"+source+":"+part,_title(make),cap,Catalog.CARGO[part].tone,
					"One batch produces "+Catalog.freight(part,qty)+". "+("You need %d per cycle."%rule.input[part]))
		return
	help="Select a use to see how it is made."
	empty="This is a finished component. Check the order and installation catalogue for direct uses."
	for part:String in rule.output:
		for next in Book.uses(part):
			var uses:Dictionary=Line.RECIPES[next]
			var text:String=Book.MAKERS[uses.machine]
			if not yard.sandbox and uses.phase>yard.phase: text="Phase %d"%uses.phase
			if not yard.research_lock(next).is_empty():text=yard.research_lock(next)
			entry("see:"+next+":"+part,_title(uses),text,Catalog.CARGO[part].tone,
				"Uses "+Catalog.freight(part,uses.input[part])+" per batch.")


func _account() -> void:
	need.clear()
	var choices:={}
	var step:int=yard.phase if not yard.sandbox else 5
	if whole and installation!="":
		need=Catalog.CARDS[installation].parts.duplicate()
		step=maxi(step,Catalog.CARDS[installation].unlock)
	elif whole:
		for item:String in orders.stage().goods:
			var short:=orders.pending(item)
			if short>0: need[item]=short
	else:
		var rule:Dictionary=Line.RECIPES[now]
		var it:String=rule.output.keys()[0]
		need[it]=rule.output[it]*SIZES[quantity_index]
		choices[it]=now
		step=maxi(step,rule.phase)
		footer="Batches"
	kicker="INCLUDES LOCAL STOCK" if local_stock else "FULL REQUIREMENTS"
	action_word="Ignore stock" if local_stock else "Use stock"
	var supply:Dictionary=_stock if local_stock else {}
	var ticket:="%d/%d/%d/%s"%[hash(need),hash(supply),step,now]
	if ticket!=_last_bill:
		bill.calculate(need,supply,step,choices)
		_last_bill=ticket
	if tab==3:
		help="Net feed before assembly. Local stock includes loose bins within 22 m, your pack and Kestrel within 12 m. Stock stays where it is."
		empty="Everything required is already in stock or delivered."
		for item:String in bill.missing:
			entry("base:"+item,Catalog.noun(item),"Locked",WARN)
		for item:String in bill.raw:
			entry("base:"+item,Catalog.noun(item),"Mine  × %d"%bill.raw[item],Catalog.CARGO[item].tone,
				Catalog.SEAMS[item]+"    /    %.0f kg total. Choose to see the extraction process."%(Catalog.CARGO[item].kg*bill.raw[item]))
		for item:String in bill.takes:
			entry("stock:"+item,Catalog.noun(item),"On hand  × %d"%bill.takes[item],OKAY)
	else:
		help="Each row totals all cycles of a process. View a row to inspect or set its recipe."
		empty="No new production required."
		for key:String in bill.batches:
			var r:Dictionary=Line.RECIPES[key]
			var times:int=bill.batches[key]
			entry("see:"+key,_title(r),"× %d     %d s"%[times,roundi(times*r.time)],Catalog.CARGO[r.output.keys()[0]].tone,
				Book.MAKERS[r.machine]+"    /    "+quantities(r.input)+" per cycle" if not r.input.is_empty() else Catalog.SEAMS[r.id])


func _title(rule: Dictionary) -> String:
	return rule.name if not rule.name.is_empty() else Catalog.noun(rule.output.keys()[0])


func secondary() -> void:
	if tab>=3:
		local_stock=not local_stock
		effect()
		return
	orders.focused="" if orders.focused==now else now
	tip("Recipe unpinned." if orders.focused=="" else "Pinned to the field desk.")
	effect("submit")


func activate(key:String) -> void:
	var part:=key.get_slice(":",1)
	match key.get_slice(":",0):
		"stock","base": inspect_recipe(Bill.source_for(part),1)
		"see": inspect_recipe(part)
		"set":
			now=part
			var rule:Dictionary=Line.RECIPES[part]
			if station==0 or not yard.units.has(station):
				jump(1)
				return
			if rule.machine!=yard.units[station].kind:
				say("Fit this process at "+Book.MAKERS[rule.machine]+".")
				return
			if not game.can_reach(station):
				say("Relay signal lost. Return to the machine.")
				return
			if not yard.choose_recipe(station,part):
				say(yard.last_error)
				return
			history.clear()
			back()
			game.terminal.tip("Process set. "+_title(rule))
			game.audio.one("submit","Interface")


func describe(r:Rect2) -> void:
	var p:=r.position
	var w:=r.size.x
	var h:=r.size.y
	if tab>=3:
		if whole and installation!="":
			header(p,w,"Installation parts",Catalog.noun(installation))
		else:header(p,w,"Order materials" if whole else "Production plan",orders.stage().name if whole else _title(Line.RECIPES[now]))
		strip(p+Vector2(0,145),w,"Processes",str(bill.batches.size()))
		strip(p+Vector2(0,185),w,"Total machine cycles",str(bill.cycles()))
		strip(p+Vector2(0,225),w,"Unboosted machine time","%.1f min"%(bill.duration()/60.),OKAY)
		line(p+Vector2(0,257),p+Vector2(w,257))
		var j:=0
		for machine:String in bill.seconds:
			strip(p+Vector2(0,291.+j*34.),w,Book.MAKERS[machine],"%.0f s"%bill.seconds[machine],TEXT,21)
			j+=1
		if not whole: options(r,"%d batches"%SIZES[quantity_index] if quantity_index else "1 batch")
		elif installation!="":
			copy(p+Vector2(0,h-34.),"Also bring %s."%Catalog.counted(Catalog.CARDS[installation].cost,"structural frame"),20,SUB)
		else: copy(p+Vector2(0,h-34.),"Only undelivered goods are included.",20,SUB)
		return
	var spec:Dictionary=Line.RECIPES[now]
	var lock:String=yard.research_lock(spec.id)
	var planned:bool=spec.phase>yard.phase and not yard.sandbox
	header(p,w,"Phase %d     /     "%spec.phase+Book.MAKERS[spec.machine],_title(spec),WARN if planned else OKAY)
	var seconds:float=spec.time
	if yard.units.has(station) and spec.machine==yard.units[station].kind: seconds/=yard.units[station].multiplier
	strip(p+Vector2(0,144),w,"Run time","%.1f s     /     %.1f cycles per min"%[seconds,60./seconds])
	var y:=193.
	copy(p+Vector2(0,y),"INPUT    /    PER CYCLE",18,SUB,SMALL)
	y+=36.
	for item:String in spec.input:
		var have:int=_stock.get(item,0)
		strip(p+Vector2(0,y),w,Catalog.noun(item),"Need %d    ·    Here %d"%[spec.input[item],have],OKAY if have>=spec.input[item] else WARN)
		y+=34.
	if spec.input.is_empty():
		copy(p+Vector2(0,y),Catalog.SEAMS.get(now,""),24,COPPER,strong)
		y+=35.
	y+=29.
	copy(p+Vector2(0,y),"OUTPUT    /    RATE",18,SUB,SMALL)
	for item:String in spec.output:
		y+=36.
		strip(p+Vector2(0,y),w,Catalog.freight(item,spec.output[item]),"%.2f / min"%(spec.output[item]*60./seconds),Catalog.CARGO[item].tone)
	if tab==0: options(r,Book.MAKERS[GROUPS[category]])
	else:
		var text:="Available in phase %d"%spec.phase if planned else "Process available"
		if not lock.is_empty():text="Recover the "+lock+" recorder"
		copy(p+Vector2(0,h-32.),text,21,WARN if planned or not lock.is_empty() else OKAY)
