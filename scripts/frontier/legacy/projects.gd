extends Node3D
## Free play works and dispatch. Shipments, passenger arrivals, physical
## stock, habitable space and survey returns stay with their original owners.
const C:=preload("res://scripts/frontier/legacy/charters.gd")
const Record:=preload("res://scripts/frontier/legacy/record.gd")
const Standing:=preload("res://scripts/frontier/legacy/standing.gd")
const Exchange:=preload("res://scripts/frontier/legacy/exchange.gd")
const Telescope:=preload("res://scripts/frontier/legacy/observatory.gd")
const Fields:=preload("res://scripts/frontier/legacy/sky_fields.gd")
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const Budget:=preload("res://scripts/frontier/industry/order_budget.gd")

var w:Node
var state:=Record.fresh()
var _dish:Telescope

func setup(owner_world:Node)->void:
	w=owner_world
	name="ContinuingWorks"

func unlocked()->bool:
	return w!=null and (w.sandbox or w.career.era>=9)

func snapshot()->Dictionary:
	if not unlocked():return {}
	return state.duplicate(true)

func restore(saved:Dictionary)->void:
	state=Record.fresh() if saved.is_empty() else saved.duplicate(true)
	_release_dish()

func delivered(goods:Dictionary)->void:
	# Called once per actual admission to the orbital rack. Only dry cargo
	# marked on the accepted order counts, never a dispatch or a replay.
	if unlocked() and state.order.active and not w.port.live_voyage():
		Exchange.admit(state.order,goods)

func tender()->Dictionary:
	return Exchange.quote(w,state) if unlocked() else {}

func _away()->bool:
	return w.orbit.away() or w.port.live_voyage() or w.freight.riding or w.work.mast!=0 or (w.get("expeditions") and w.expeditions.driving)

func _near(id:int)->bool:
	return not _away() and w.actor.position.distance_to(w.works.sites[id].pos)<=Supply.RADIUS

func _missing(key:String,q:Dictionary)->Dictionary:
	if q.level>=3:return {}
	return Supply.shortfall(C.stage(key,q.level)[1],q.paid)

func suggest(key:String)->int:
	if not unlocked() or key not in C.KEYS:return 0
	var id:int=state.jobs[key].site
	if Standing.present(w,key,id):return id
	var choices:=Standing.candidates(w,key)
	for candidate:Dictionary in choices:
		if not Standing.issue(w,key,candidate.id):return candidate.id
	return choices[0].id if choices else 0

func _project_quote(key:String,id:int,q:Dictionary,info:Dictionary)->Dictionary:
	var due:=_missing(key,q)
	var result:={"due":due,"offer":{},"sources":[],"ticket":{},"issue":"","near":false}
	var old:int=q.site
	if old!=id and Standing.present(w,key,old):
		result.issue="Already installed at site %03d."%old
		return result
	result.issue=Standing.issue(w,key,id)
	if result.issue:return result
	result.near=_near(id)
	if old==id and not due:
		result.issue=info.issue
		return result
	if not result.near:
		result.issue="Approach on foot within 22 m of site %03d."%id
		return result
	var stamp:={"key":key,"id":id,"old":old,"level":q.level,"paid":q.paid.duplicate()}
	if old and old!=id:
		# Reconnect after demolition. The paid works stay in the ledger.
		# A new site must demonstrate its own uptime.
		stamp.op="relocate"
		result.ticket=stamp
		return result
	var at:Vector3=w.works.sites[id].pos
	var sources:Array=w.works.sources(at)
	var take:=due.duplicate()
	if not w.unlimited:
		var missing:Dictionary=Supply.preview(due,sources).missing
		Supply.add(take,missing,-1)
	if take.is_empty():
		result.issue="Bring parts to this site. Partial deliveries are welcome."
		return result
	var receipt:=Supply.preview(take,sources,w.unlimited)
	var jobs:=Budget.diversions(w.net,receipt.lines)
	if jobs:
		result.issue="Order %03d already needs this stock. Supply it first."%jobs[0].order
		return result
	for row:Dictionary in receipt.lines:
		result.sources.append("%s   /   %s"%[w.works.source_names[row.id],w.goods(row.parts)])
	result.offer=take
	stamp.op="install"
	stamp.receipt=receipt
	stamp.offer=take
	result.ticket=stamp
	return result

func inspect(key:String,id:int)->Dictionary:
	if not unlocked() or key not in C.KEYS:return {}
	var q:Dictionary=state.jobs[key]
	var info:=Standing.read(w,key,q,id)
	var result:=_project_quote(key,id,q,info)
	result.site=id
	result.level=q.level
	result.watch=q.watch
	result.reading=info
	result.phase=C.stage(key,q.level)
	result.funded=result.due.is_empty() and id==q.site and id>1
	return result

func confirm(ticket:Dictionary)->String:
	if not unlocked() or not ticket:return "Review a current project."
	if ticket.get("op") in ["accept","exchange"]:return Exchange.confirm(w,state,ticket)
	if ticket.get("key") not in C.KEYS or not ticket.get("id") is int:return "Review a current site."
	var key:String=ticket.key
	var id:int=ticket.id
	var quote:=inspect(key,id)
	if quote.ticket!=ticket:return "Site or cargo changed. Review goods again."
	var q:Dictionary=state.jobs[key]
	if ticket.op=="relocate":
		q.site=id
		q.watch=0.
		if key=="rail":q.meters.clear()
		if key=="array":q.erase("sky")
		return "Reconnected. Site readings will restart."
	var sources:Array=w.works.sources(w.works.sites[id].pos)
	if not Supply.commit(ticket.receipt,sources):return "Stock changed. No goods taken."
	q.site=id
	Supply.add(q.paid,ticket.offer)
	if not w.unlimited:w.pilot.credit_supplies(ticket.offer)
	if key=="rail" and q.level==0 and not q.meters:
		q.meters=Standing.railway(w,id).meters
	if not _missing(key,q):return "Installation paid. Check service requirements."
	return "Partial delivery recorded."

func _progress(key:String,seconds:float)->void:
	var q:Dictionary=state.jobs[key]
	if not Standing.present(w,key,q.site) or q.level>=3:return
	var network:={}
	if key=="rail":
		network=Standing.railway(w,q.site)
		Standing.sample_trains(q,network.meters)
	var phase:=C.stage(key,q.level)
	if q.paid!=phase[1]:return
	var info:=Standing.read(w,key,q,q.site,network)
	if key=="array":_update_dish(q,info)
	if not info.live:return
	q.watch+=seconds
	if q.watch<phase[2]:return
	q.watch=0.
	q.paid.clear()
	q.level+=1
	if key=="rail" and q.level==3:q.meters.clear()
	if not w.orbit.away() and w.has_method("report"):
		w.report(C.NAMES[key],phase[0]+" commissioned")

func _release_dish()->void:
	if is_instance_valid(_dish):
		_dish.hide()
		_dish.queue_free()
	_dish=null

func _update_dish(q:Dictionary,info:Dictionary)->void:
	if not is_inside_tree() or DisplayServer.get_name()=="headless":return
	if not Standing.present(w,"array",q.site) or (not q.level and not q.paid):
		_release_dish()
		return
	if not is_instance_valid(_dish):
		_dish=Telescope.new()
		add_child(_dish)
	_dish.field=q.get("sky",{}).get("field",-1)
	_dish.mount(w,q.site,q.level,info.live,w.orbit.away())

func observe(id:int,index:int)->String:
	var q:Dictionary=state.jobs.array
	if not unlocked() or id!=q.site or q.level!=3:return "Check the commissioned array."
	if index<0 or index>=Fields.FIELDS.size():return "Choose a field."
	if not Standing.read(w,"array",q,id).live:return "Restore array service first."
	var sky:Dictionary=q.get_or_add("sky",Fields.fresh())
	if sky.exposure[index]>=Fields.FIELDS[index][3]:return "Field already measured."
	if sky.field==index:return "Tracking this field."
	sky.field=index
	sky.settle=Fields.SETTLE
	return "Dish moving. Earlier exposures are safe."

func step(dt:float)->void:
	if not unlocked() or dt<=0. or not is_finite(dt):return
	state.fraction+=dt
	if state.fraction<Record.SAMPLE:return
	# A paid stage can finish at most once. Its successor waits for a
	# separate delivery, so a large time step cannot advance two stages.
	var seconds:=floorf(state.fraction/Record.SAMPLE)*Record.SAMPLE
	state.fraction-=seconds
	for key:String in C.KEYS:
		if state.jobs[key].site:_progress(key,seconds)
	var tower:Dictionary=state.jobs.array
	if tower.site and (tower.level>=3 or tower.paid!=C.stage("array",tower.level)[1]):
		var info:=Standing.read(w,"array",tower,tower.site)
		if tower.has("sky") and tower.sky.field>=0:
			var index:int=tower.sky.field
			if Fields.advance(tower.sky,int(seconds),info.live) and not w.orbit.away() and w.has_method("report"):
				var note:="Nearest seam chart ready" if Fields.solved(tower.sky) else "Check the Sky tab"
				w.report(Fields.FIELDS[index][0]+" measured",note)
		_update_dish(tower,info)

# Array interferometry ranks the actual unoccupied seams by grade. It
# neither registers an assay nor changes the player's scanner selection.
func chart(nearest:=false)->Dictionary:
	var q:Dictionary=state.jobs.array
	if nearest and not Fields.solved(q.get("sky",{})):return {}
	if not unlocked() or q.level<3 or not Standing.read(w,"array",q,q.site).live:return {}
	var covered:={}
	for site:Dictionary in w.works.sites.values():
		if site.has("seam"):covered[site.seam]=true
	var hits:={}
	var at:Vector3=w.works.sites[q.site].pos
	for sample:Dictionary in w.geo.deposits:
		if sample.kind!="seam" or sample.id in covered or sample.amount==0:continue
		if sample.item not in w.net.book.RAW:continue
		var prior:Dictionary=hits.get(sample.item,{})
		var grade:int=sample.get("grade",100)
		var distance:=at.distance_to(sample.pos)
		if prior:
			if nearest:
				if prior.distance<distance or (prior.distance==distance and prior.grade>=grade):continue
			elif prior.grade>grade or (prior.grade==grade and prior.distance<=distance):continue
		hits[sample.item]={"name":w.item(sample.item),"id":sample.id,"pos":sample.pos,"grade":grade,"distance":distance}
	return hits
