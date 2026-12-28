extends RefCounted
## The active bill is a view of local, spendable stock. Queued work is shown
## separately so it can never authorise placement or payment.
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const SHELL:=["frame","plate","tiles","seal","liner","regulator","cartridge"]
const LINE:=["digger","press","depot","solar"]

static func hearth(w:Node)->Dictionary:
	var bill:Dictionary=w.works.cards.hearth.cost.duplicate()
	if not w.home_site.is_empty():
		Supply.add(bill,w.works.landing_cost(w.home_site))
	return bill

static func parts(w:Node)->Dictionary:
	if not w.sandbox and w.career.era==0 and not w.works.count("hearth"):return hearth(w)
	if w.job_design in w.works.cards:
		return w.works.cards[w.job_design].cost.duplicate()
	if not w.pilot.checklist.is_empty():
		return w.works.target_items(w.pilot.checklist)
	if w.sandbox:return {}
	return w.career.outstanding()

static func stock(w:Node)->Dictionary:
	var pos:Vector3=w.actor.position
	if not w.home_site.is_empty() and w.career.era==0:pos=w.home_site.pos
	return w.works.available(pos)

static func ready(w:Node)->bool:
	return not w.works.count("hearth") and Supply.shortfall(hearth(w),stock(w)).is_empty()

static func pending(w:Node,item:String)->int:
	var batch:Dictionary=w.ops.forge
	if batch.is_empty():return 0
	return int(batch.remaining)*int(w.net.recipes[batch.key].outputs.get(item,0))

static func recipe(w:Node,item:String)->String:
	var key:="field_"+item
	if w.net.recipes.has(key) and w.net.recipes[key].maker=="field":return key
	for r in w.net.recipes.values():
		if r.maker=="field" and r.outputs.has(item):return r.id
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
	var bill:=hearth(w)
	var log_key:String=w.controls.hint("log")
	var craft_key:String=w.controls.hint("craft") if not w.controls.pad else ""
	if craft_key in ["","—"]:craft_key=log_key+" → Craft"
	var missing:=Supply.shortfall(bill,have)
	if missing.is_empty():
		return ["Place Hearth",log_key+"   Build at your site or choose clear ground"]
	if not w.ops.forge.is_empty():
		var job:Dictionary=w.ops.forge
		var output:String=w.net.recipes[job.key].outputs.keys()[0]
		return ["Making "+w.item(output),"%d in progress   ·   %s   Parts list"%[pending(w,output),log_key]]
	if have.get("frame",0)==0 and have.get("ore",0)>=2 and w.job_part in ["","frame"]:return []
	if not missing.has(w.job_part):
		if have.get("frame",0)>0:
			return ["Frame ready" if have.frame==1 else "Finish Hearth",log_key+"   Choose next part   ·   %d types left"%missing.size()]
		return []
	var item:String=w.job_part
	var key:=recipe(w,item)
	var goal:="%s   %d/%d"%[w.item(item),have.get(item,0),bill[item]]
	if key=="":return [goal,log_key+"   Parts list"]
	var inputs:Dictionary=w.net.recipes[key].inputs
	var short:=Supply.shortfall(inputs,w.pilot.cargo)
	if short.is_empty():return [goal,craft_key+"   Resume "+w.item(item)]
	if short.has(w.pilot.preferred) and w.resume_recipe==key:
		return [goal,scan_text(w,w.pilot.preferred)]
	return [goal,craft_key+"   Choose ingredient to scan"]
