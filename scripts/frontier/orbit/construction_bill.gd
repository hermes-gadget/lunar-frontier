extends RefCounted
## One read-only bill across Cairn's minimum installed modules and all
## remaining ship sections. A paid job owns its inputs. Only its promised
## output can contribute to another line, once, even in repeat mode.
const Designs:=preload("res://scripts/frontier/orbit/plans.gd")
const Trip:=preload("res://scripts/frontier/orbit/resupply.gd")
const Ship:=Trip.Ship
const M:=Trip.M
const Trade:=Trip.Trade
const MODULES:=["spine","wing","radiator","rack","dock","lab","workshop","habitat","farm","wheel","gantry"]
# Consumers first. Pool both programmes before rounding a shared lab batch.
const PRODUCTS:=["drift_meter","vacuum_spindle","hollow_fibre","apex_glass"]

static func _demand(o)->Dictionary:
	var station:={}
	var hull:={}
	var unbuilt:=[]
	var paid:String=o.station.project.get("piece",{}).get("kind","")
	for kind:String in MODULES:
		if o.station.count(kind)>0 or paid==kind:continue
		unbuilt.append(kind)
		M.add(station,Designs.COST[kind])
	var from:int=o.voyage.sections+int(not o.voyage.job.is_empty())
	for i in range(from,Ship.SECTIONS.size()):
		M.add(hull,Ship.SECTIONS[i].stock)
		M.add(hull,Ship.SECTIONS[i].bulk)
	return {"station":station,"hull":hull,"modules":unbuilt,"sections":Ship.SECTIONS.size()-from}

static func _promised(o)->Dictionary:
	var stock:Dictionary=o.dry().duplicate()
	M.add(stock,o.bulk)
	var inbound:={}
	var benches:={}
	for route:Dictionary in o.routes.fleet.values():
		if route.phase not in ["climb","approach"] or route.recall:continue
		M.add(inbound,M.solids(route.load))
		M.add(inbound,route.load.bulk)
	for job:Dictionary in o.trade.jobs.values():
		if job.stage not in ["working","ready"]:continue
		M.add(benches,Trade.LINES[job.key].goods)
		M.add(benches,Trade.LINES[job.key].fluid)
	return {"stock":stock,"inbound":inbound,"benches":benches}

static func _line(key:String,d:Dictionary,s:Dictionary,feed:Dictionary)->Dictionary:
	var station:int=d.station.get(key,0)
	var ship:int=d.hull.get(key,0)
	var process:int=feed.get(key,0)
	var need:=station+ship+process
	var rack:int=s.stock.get(key,0)
	var flight:int=s.inbound.get(key,0)
	var work:int=s.benches.get(key,0)
	return {"station":station,"ship":ship,"process":process,"need":need,
		"rack":rack,"flight":flight,"work":work,"due":maxi(0,need-rack-flight-work)}

static func quote(o)->Dictionary:
	var demand:=_demand(o)
	var stores:=_promised(o)
	var feed:={}
	var items:={}
	var lunar:={}
	var batches:={}
	for key:String in PRODUCTS:
		var part:=_line(key,demand,stores,feed)
		if not part.need:continue
		var method:String=Trip.RECIPES[key]
		var recipe:Dictionary=Trade.LINES[method]
		var runs:=ceili(float(part.due)/recipe.goods[key])
		if runs:
			batches[method]=runs
			for input:Dictionary in [recipe.stock,recipe.bulk]:
				for raw:String in input:feed[raw]=feed.get(raw,0)+runs*input[raw]
		part.method=method
		part.runs=runs
		part.spare=runs*recipe.goods[key]-part.due
		items[key]=part
	var kg:=0.
	for group:Dictionary in [demand.station,demand.hull,feed]:
		for key:String in group:
			if key in items:continue
			var part:=_line(key,demand,stores,feed)
			items[key]=part
			if not part.due:continue
			lunar[key]=part.due
			kg+=float(o.w.net.items[key].kg)*part.due
	return {"modules":demand.modules,"sections":demand.sections,"items":items,
		"lunar":lunar,"batches":batches,"kg":kg}
