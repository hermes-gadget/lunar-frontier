extends RefCounted
## The active bill is a view of local, spendable stock. Queued work is shown
## separately so it can never authorise placement or payment.
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const FirstLine:=preload("res://scripts/frontier/sim/first_line.gd")
const SHELL:=["frame","plate","tiles","seal","liner","regulator","cartridge"]
const PROJECTS:=["oxy_station","hearth"]
const PROJECT_NAMES:={"oxy_station":"Oxygen station","hearth":"Hearth"}
const LINE:=["digger","press","depot","solar"]

static func opening(w:Node)->bool:
	return not w.sandbox and w.career.era==0

static func project(w:Node)->String:
	return w.pilot.project if w.pilot.project in PROJECTS else "oxy_station"

static func label(w:Node)->String:
	if w.job_design in w.works.cards and w.job_design not in PROJECTS:return w.works.cards[w.job_design].name
	return PROJECT_NAMES[project(w)] if opening(w) else "Current job"

static func hearth(w:Node)->Dictionary:
	var bill:Dictionary=w.works.cards.hearth.cost.duplicate()
	if not w.home_site.is_empty():
		Supply.add(bill,w.works.landing_cost(w.home_site))
	return bill

static func project_bill(w:Node,design:="")->Dictionary:
	if design=="":design=project(w)
	return hearth(w) if design=="hearth" else w.works.cards[design].cost.duplicate()

static func station_plan(w:Node)->Dictionary:
	# Use the same yield and batching rules as the player's bill, with an
	# empty backpack to show the full raw cost independently of their stock.
	return w.net.plan_bundle(project_bill(w,"oxy_station"),0,{}, {},false,true)

static func preparing(w:Node)->bool:
	return opening(w) and not w.survival.proven() and not w.works.count(project(w))

static func parts(w:Node)->Dictionary:
	if w.job_design in w.works.cards:return project_bill(w,w.job_design)
	if preparing(w):return project_bill(w)
	if opening(w) and not w.survival.proven():
		var setup:={}
		var home:int=w.works.nearest("hearth",w.actor.position)
		var station:int=w.works.nearest("oxy_station",w.actor.position)
		if home and station:
			for part in ["solar","battery"]:
				if not w.works.count(part):Supply.add(setup,w.works.cards[part].cost)
			var estimate:Dictionary=w.works.service_cost(home,station)
			for part in ["cable","wire"]:
				if estimate[part]>0:Supply.add(setup,{part:estimate[part]})
		return setup
	if not w.pilot.checklist.is_empty():
		return w.works.target_items(w.pilot.checklist)
	if w.sandbox:return {}
	return w.career.outstanding()

static func stock(w:Node)->Dictionary:
	var pos:Vector3=w.actor.position
	if not w.home_site.is_empty() and opening(w) and project(w)=="hearth" and w.job_design in ["","hearth"]:pos=w.home_site.pos
	return w.works.available(pos)

static func ready(w:Node)->bool:
	return preparing(w) and w.job_design in ["",project(w)] and Supply.shortfall(project_bill(w),stock(w)).is_empty()

static func has_hose(w:Node)->bool:
	for l in w.net.links.values():
		if l.kind!="pipe" or not l.enabled or l.filter not in ["","water"]:continue
		if w.works.sites.get(l.a,{}).get("kind")=="oxy_station" and w.works.sites.get(l.b,{}).get("kind")=="hearth":return true
	return false

static func pending(w:Node,item:String)->int:
	var batch:Dictionary=w.ops.forge
	if batch.is_empty():return 0
	return int(batch.remaining)*int(w.net.recipes[batch.key].outputs.get(item,0))

static func recipe(w:Node,item:String)->String:
	if item=="":return ""
	var key:="field_"+item
	if w.net.recipes.has(key) and w.net.recipes[key].maker=="field":return key
	for r in w.net.recipes.values():
		if r.maker=="field" and r.outputs.has(item):return r.id
	return ""

# Resolve a nested bill (housing → wire → iron) to the next suit recipe that
# actually consumes the selected mineral. Never descend into a paid part.
static func mineral_recipe(w:Node,due:Dictionary,have:Dictionary,raw:String)->String:
	var todo:Array=[w.job_part]+due.keys()
	var seen:={}
	while not todo.is_empty():
		var part:String=todo.pop_front()
		if part in seen or part=="":continue
		seen[part]=true
		if due.has(part) and due[part]<=have.get(part,0)+pending(w,part):continue
		var method:=recipe(w,part)
		if method=="":continue
		var inputs:Dictionary=w.net.recipes[method].inputs
		if raw in inputs:return method
		for ingredient in inputs:
			if inputs[ingredient]>have.get(ingredient,0)+pending(w,ingredient):todo.append(ingredient)
	return ""

static func next_part(w:Node)->String:
	var bill:=parts(w)
	var have:=stock(w)
	if w.job_part!="" and int(bill.get(w.job_part,0))>int(have.get(w.job_part,0)):
		return w.job_part
	for key in bill:
		if int(bill[key])>int(have.get(key,0))+pending(w,key) and recipe(w,key)!="":return key
	return ""

static func scan_text(w:Node,item:String)->String:
	if w.focus.get("item","")==item:
		var metres:float=w.focus.pos.distance_to(w.actor.position)
		if metres<6.:return "Hold %s to mine %s"%[w.controls.hint("use"),w.item(item)]
		return "%s   ·   %d m   ·   Follow the bearing"%[w.item(item),roundi(metres)]
	return "%s   Scan for %s"%[w.controls.hint("survey"),w.item(item)]

static func advice(w:Node)->Array:
	var have:=stock(w)
	var bill:=project_bill(w)
	var log_key:String=w.controls.hint("log")
	var missing:=Supply.shortfall(bill,have)
	if not w.ops.forge.is_empty():
		var job:Dictionary=w.ops.forge
		var output:String=w.net.recipes[job.key].outputs.keys()[0]
		return ["Making "+w.item(output),"%d in progress   ·   %s   Parts list"%[pending(w,output),log_key]]
	if w.job_design in w.works.cards and w.job_design not in PROJECTS:
		var selected:Dictionary=w.works.cards[w.job_design]
		var gap:=Supply.shortfall(selected.cost,have)
		if gap.is_empty():return ["Parts ready",log_key+"   Build   ·   Place "+selected.name]
		if w.job_part in gap:return field_step(w,w.job_part,have,selected.cost)
		return [selected.name,craft_control(w)+"   Craft "+w.item(gap.keys()[0])]
	if not preparing(w):return []
	if missing.is_empty():
		if project(w)=="hearth":return ["Place Hearth",log_key+"   Build at your site or choose clear ground"]
		if w.focus.get("item")=="frost":return ["Place on shallow ice",log_key+"   Oxygen station   ·   Place"]
		return ["Find shallow ice",log_key+"   Oxygen station   ·   Scan ice"]
	if w.resume_recipe!="" and w.job_part!="" and w.job_part not in bill and w.resume_recipe==recipe(w,w.job_part):
		# A player scanning for an ingredient of the housing must be able to
		# resume that ingredient instead of being pushed back to the frame.
		for part in missing:
			var method:=recipe(w,part)
			if method=="" or w.job_part not in w.net.recipes[method].inputs:continue
			var needed:Dictionary=w.net.recipes[method].inputs
			if needed[w.job_part]>have.get(w.job_part,0):return field_step(w,w.job_part,have,needed)
	if have.get("frame",0)==0 and have.get("ore",0)>=2 and w.job_part in ["","frame"]:return []
	if not missing.has(w.job_part):
		if have.get("frame",0)>0:
			return ["Frame ready" if have.frame==1 and w.job_part=="" else "Finish "+label(w),log_key+"   Choose next part   ·   %d left"%missing.size()]
		return []
	return field_step(w,w.job_part,have,bill)

static func craft_control(w:Node)->String:
	var action:String=w.controls.hint("craft") if not w.controls.pad else ""
	if action in ["","—","Unbound","None"]:return w.controls.hint("log")+" → Craft"
	return action

static func field_step(w:Node,item:String,have:Dictionary,bill:Dictionary)->Array:
	var key:=recipe(w,item)
	var goal:="%s   %d/%d"%[w.item(item),have.get(item,0),bill[item]]
	if key=="":return [goal,w.controls.hint("log")+"   Parts list"]
	var inputs:Dictionary=w.net.recipes[key].inputs
	var short:=Supply.shortfall(inputs,w.pilot.cargo)
	var action:=craft_control(w)
	if short.is_empty():return [goal,action+"   "+("Resume " if w.resume_recipe==key else "Craft ")+w.item(item)]
	if short.has(w.pilot.preferred) and w.resume_recipe==key:
		return [goal,scan_text(w,w.pilot.preferred)]
	if short.size()==1:
		var part:String=short.keys()[0]
		if part in ["ore","basalt","silica"]:
			if w.pilot.preferred==part and not w.wheel.seam:return [goal,scan_text(w,part)]
			return [goal,action+"   Craft   ·   Find "+w.item(part)]
	if item=="oxy_housing":return [goal,action+"   Open the plate or wire recipe"]
	return [goal,action+"   Choose ingredient to scan"]

static func foundations(w:Node)->Array:
	var log:String=w.controls.hint("log")
	var near:=stock(w)
	var due:Dictionary=w.career.outstanding()
	var design:String=w.job_design
	if design=="" and w.pilot.checklist.get("design","") in LINE:
		design=w.pilot.checklist.design
	if not w.ops.forge.is_empty():
		var output:String=w.net.recipes[w.ops.forge.key].outputs.keys()[0]
		return ["Making "+w.item(output),"%d in progress   ·   %s   Orders"%[pending(w,output),log]]
	if design in w.works.cards and design!="hearth":
		var cost:Dictionary=w.works.cards[design].cost
		var gap:=Supply.shortfall(cost,near)
		if gap.is_empty():
			return ["Parts ready",log+"   Place "+w.works.cards[design].name]
		if w.job_part in gap:return field_step(w,w.job_part,near,cost)
		var part:String=gap.keys()[0]
		return [w.works.cards[design].name,craft_control(w)+"   Craft "+w.item(part)+"   ×"+str(gap[part])]
	if w.job_part=="tiles" and due.get("tiles",0)>near.get("tiles",0):
		return field_step(w,"tiles",near,due)
	var fault:=FirstLine.outage(w.net)
	if fault and fault.panel and w.net.produced.get("frame",0)<12:
		return ["Ridge shadow",log+"   Shift clock   ·   Check sunlight"]
	if w.net.produced.get("ore",0)==0:
		for m in w.net.machines.values():
			if m.kind=="digger" and m.recipe=="ore":
				if m.running:return ["Mining iron",log+"   Surface miner   ·   First parcel"]
				if m.powered:return ["Check the iron miner",log+"   Surface miner   ·   Inspect the breaker"]
				return ["Power the iron miner",log+"   Power lead   ·   Miner breaker"]
		if w.focus.get("item")=="ore" and w.focus.get("kind")=="seam":
			return ["Reach the iron seam",log+"   Surface miner   ·   Inspect parts"]
		for d in w.returns:
			if d.get("item")=="ore" and d.get("kind")=="seam" and w.actor.position.distance_to(d.pos)<26.:
				return ["Build on the seam",log+"   Surface miner   ·   Choose a part"]
		return ["Start the first line",log+"   Foundations   ·   Find an iron seam"]
	if fault and w.net.produced.get("frame",0)<12:
		return [fault.name+"   ·   No power",log+"   Check grid %03d"%fault.bus]
	if w.career.counts.get("stored",0)>0 and due.get("tiles",0)>near.get("tiles",0):
		var missing:int=due.tiles-near.get("tiles",0)
		return ["Make %d more tile%s"%[missing,"" if missing==1 else "s"],"%s   Tile options   ·   Frames shipped %d/12"%[log,w.career.deliveries.get("frame",0)]]
	return []
