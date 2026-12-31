extends RefCounted
## Read the same loose stacks as the transfer panel. The result is a
## snapshot for navigation. It grants no access to the cargo it describes.
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const Budget:=preload("res://scripts/frontier/industry/order_budget.gd")
const Holds:=preload("res://scripts/frontier/industry/holds.gd")
const Trace:=preload("res://scripts/frontier/industry/input_trace.gd")
const Readouts:=preload("res://scripts/frontier/ui/readouts.gd")

static func _position(w:Node,id:int)->Vector3:
	if id in w.caches:return w.caches[id].pos
	if id==w.freight.vehicle:return w.freight.rover.position
	return w.works.sites[id].pos

static func _locations(w:Node)->Array:
	var ids:=w.net.machines.keys() as Array
	var vehicle:int=w.freight.vehicle
	if vehicle and not w.freight.driving and w.freight.rover.parked and vehicle not in ids:ids.append(vehicle)
	ids.append_array(w.caches.keys())
	ids.append_array(w.hab.drawers.holds.keys())
	return ids

static func _solid(w:Node,key:String)->bool:
	return key in w.net.items and not w.net.items[key].fluid and not w.ops.is_rare(key)

static func _present(w:Node,id:int)->bool:
	if id==w.freight.vehicle:return id!=0 and not w.freight.driving and w.freight.rover.parked
	return id in w.caches or (id in w.works.sites and (id in w.net.machines or id in w.hab.drawers.holds))

static func _title(w:Node,id:int)->String:
	if id in w.caches:return Readouts.case_title(w.caches[id])
	if id in w.hab.drawers.holds:return w.works.site_name(id)+" drawer"
	return w.works.site_name(id)

static func stock_pin(w:Node,uid:int,item:String)->Dictionary:
	if uid in w.caches:
		var box:Dictionary=w.caches[uid]
		var mark:=Readouts.case_pin(box)
		# Use the same public case number as the atlas. The negative supply
		# ID is still needed to clear this pin when the case is collected.
		if box.get("rescue",false):mark.name+=" · "+item
		elif not box.get("rescue_cache",false):mark.name=item+" · "+Readouts.case_number(box)
		return mark
	return {"name":item+" · %03d"%uid,"pos":_position(w,uid),"site":uid}

static func _kind(w:Node,id:int)->String:
	if id in w.caches:return "case"
	if id==w.freight.vehicle:return "kestrel"
	return w.works.sites[id].kind

static func summary(w:Node,only:="",exclude:=0,fluids:=false)->Dictionary:
	var totals:={}
	for id in _locations(w):
		if id==exclude or not _present(w,id):continue
		var stack:Dictionary=w.ops.stock(id)
		if only!="" and not stack.has(only):continue
		if stack.is_empty():continue
		var distance:float=w.actor.position.distance_to(_position(w,id))
		for key in stack:
			if only!="" and key!=only:continue
			if stack[key]<=0 or not (_solid(w,key) or ((fluids or id in w.caches) and w.net.items[key].fluid)):continue
			var entry:Dictionary=totals.get_or_add(key,{"qty":0,"nearest":INF,"places":0,"id":0})
			entry.qty+=stack[key]
			entry.places+=1
			if distance<entry.nearest:
				entry.nearest=distance
				entry.id=id
	return totals

# A source may be accessible by hand even with its breaker open. Treat
# committed material, cargo secured for flight and units already priced
# into this particular quote separately from physical stock.
static func _counted(w:Node,id:int,distance:float,scope:String)->bool:
	if scope not in ["build","plan"]:return false
	if id in w.caches:return scope=="plan" and w.ops.within_reach(id)
	if id in w.hab.drawers.holds or distance>Supply.RADIUS:return false
	if id==w.freight.vehicle:return true
	var m:Dictionary=w.net.machines[id]
	if scope=="build":return m.kind=="depot"
	return m.kind!="consumer" or m.get("site_kind")=="hearth"

static func _reserved(w:Node,m:Dictionary)->Dictionary:
	if not m:return {}
	if m.jobs:return w.net._queue_cost(m)
	if m.kind=="consumer" and not Holds.owns(m):
		# Preserve provisions for the crew. Spent kits are returns.
		var provision:Dictionary=m.stock.duplicate()
		provision.erase("spent_kit")
		return provision
	if not m.limited and m.recipe in w.net.recipes:
		# Keep the next automatic cycle running. The paid batch already
		# sits outside m.stock, so it cannot be withdrawn or counted here.
		return w.net.recipes[m.recipe].inputs
	return {}

# Compute this once per book refresh, never in a draw call. Include every
# location for inspection. Promote useful sources only on ingredient paths.
static func inventory(w:Node,wanted:Dictionary={},scope:="",exclude:=0,fluids:=false)->Dictionary:
	var result:={}
	var near:={}
	for id:int in _locations(w):
		if not _present(w,id):continue
		var distance:float=w.actor.position.distance_to(_position(w,id))
		var m:Dictionary=w.net.machines.get(id,{})
		if m and distance<=Supply.RADIUS:near[id]=true
		if id==exclude:continue
		var stock:Dictionary=w.ops.stock(id)
		if not stock:continue
		var own:=_reserved(w,m)
		var secured:bool=m.get("lashed",false)
		var offline:bool=not m.is_empty() and (not m.enabled or m.tripped or id in w.net.held or not m.get("commissioned",true) or (m.kw>0. and not m.powered))
		var counted:=_counted(w,id,distance,scope)
		for key:String in stock:
			if wanted and not wanted.has(key):continue
			if stock[key]<1 or key not in w.net.items:continue
			if not _solid(w,key) and not ((fluids or id in w.caches) and w.net.items[key].fluid):continue
			var entry:Dictionary=result.get_or_add(key,{"qty":0,"free":0,"sources":[]})
			entry.qty+=stock[key]
			entry.sources.append({"id":id,"qty":stock[key],"distance":distance,"counted":counted,
				"secured":secured,"offline":offline,"held":own.get(key,0)})
	var claims:=Budget.source_claims(w.net,result,near,exclude)
	for key:String in result:
		var entry:Dictionary=result[key]
		for source:Dictionary in entry.sources:
			source.held=mini(source.qty,source.held+claims.get(key,{}).get(source.id,0))
			source.available=0 if source.secured or source.counted else source.qty-source.held
			entry.free+=source.available
		entry.sources.sort_custom(func(a,c):
			if scope!="" and (a.available>0)!=(c.available>0):return a.available>0
			return a.distance<c.distance if a.distance!=c.distance else a.id<c.id)
	return result

static func can_scan(w:Node,key:String)->bool:
	return key in w.net.book.RAW and (w.sandbox or w.era()>=w.net.book.PULSE_ERA.get(key,99))

# Finding a seam and operating its extractor can be different milestones.
# Keep both dates on the bill without revealing undiscovered deposits.
static func survey_gate(w:Node,key:String)->int:
	return -1 if can_scan(w,key) else w.net.book.PULSE_ERA.get(key,-1)

static func survey_hint(w:Node,key:String)->String:
	if key not in w.net.book.RAW:return ""
	if w.net.hand_mineable(key):return "Scan for a hand sample or a seam."
	var gate:=survey_gate(w,key)
	var rig:String=w.net.cards[w.net.extractor_for(key)].name
	var available:int=w.net.extraction_era(key)
	var note:String="Survey now." if gate<0 else "Survey in "+w.career.ERAS[gate]+"."
	if not w.sandbox and w.era()<available:
		note+=" "+rig+" extraction starts in "+w.career.ERAS[available]+"."
	else:note+=" Mine the seam with a "+rig.to_lower()+"."
	return note

# Keep a remote cache from pre-empting a short local survey. The comparison
# is read-only. No discovery, scan target or contact is recorded here.
static func offers(w:Node,stock:Dictionary)->Dictionary:
	var result:={}
	var covered:={}
	for site:Dictionary in w.works.sites.values():
		if site.has("seam"):covered[site.seam]=true
	for key:String in stock:
		if not stock[key].free or not _solid(w,key):continue
		var first:Dictionary=stock[key].sources[0]
		if first.distance>Supply.RADIUS:
			if can_scan(w,key) and w.geo.has_method("nearest"):
				var hits:Array=w.geo.nearest(key,w.actor.position,1,"",covered)
				if hits and w.actor.position.distance_to(hits[0].pos)<first.distance:continue
			elif first.distance>300.:continue
		result[key]=first
	return result

static func where(w:Node,source:Dictionary)->String:
	var id:int=source.id
	return "%s %s   ·   %s"%[_title(w,id),Readouts.source_number(w,id),Readouts.Sounding.distance(source.distance)]

static func find(b,key:String,need:int,scope:String,recipe:="")->void:
	b.child("sources",{"item":key,"need":need,"scope":scope,"recipe":recipe})

# Report work separately from stock. Another line may use these outputs
# first, and two buyers must never both get credit for the same order.
static func _producers(w:Node,wanted:Dictionary,exclude:int)->Dictionary:
	var result:={}
	for m:Dictionary in w.net.machines.values():
		if m.id==exclude or m.id not in w.works.sites or m.recipe=="":continue
		var seen:={}
		for i in (m.jobs.size() if m.limited else 1):
			var recipe:Dictionary=w.net.recipes[m.jobs[i].recipe if m.limited else m.recipe]
			for item in recipe.outputs:
				if item in seen or item not in wanted:continue
				seen[item]=true
				var running:bool=i==0 and m.running and m.powered and m.progress>0.
				var rank:=0 if running else 1 if i>0 else 2
				var status:String="Producing   ·   %d%%"%floori(100.*m.progress) if running else "Queued   ·   order %02d"%(i+1) if i else m.status
				var distance:float=w.actor.position.distance_to(m.pos)
				var rows:Array=result.get_or_add(item,[])
				rows.append({"id":m.id,"rank":rank,"distance":distance,"status":status,"units":recipe.outputs[item],"recipe":recipe.name})
	for matches:Array in result.values():
		matches.sort_custom(func(a,b):
			if a.rank!=b.rank:return a.rank<b.rank
			return a.distance<b.distance if a.distance!=b.distance else a.id<b.id)
	return result

static func _queue(b)->void:
	var w:Node=b.w
	var id:int=b.subject()
	var order:int=b.context.get("order",0)
	var window:Dictionary=w.net.queue_window(id) if order else {}
	var due:Dictionary=window.get("due",{}) if order else w.net.queue_missing(id)
	b.heading("Order #%03d"%order if order else "Queue inputs","%s   %03d    /    Outstanding quantities"%[_title(w,id),id],[])
	if order and window.get("order",0)!=order:
		b.row("ready","Order changed","Review the current queue","Return to the machine for the next order.","Return")
		return
	if due.is_empty():
		b.row("ready","Order supplied" if order else "Queue supplied","No inputs outstanding","Previous orders, existing stock and parcels on their way cover the remaining work.","Return")
		return
	# The queue bill has already subtracted everything in this machine,
	# including useful outputs and inbound parcels. Count each once.
	var elsewhere:=inventory(w,due,"queue",id,true)
	var making:=_producers(w,due,id)
	for key in due:
		var stock:Dictionary=elsewhere.get(key,{})
		var fluid:bool=w.net.items[key].fluid
		var stored:int=stock.get("free",0)
		var carried:int=0 if fluid else w.pilot.cargo.get(key,0)
		var short:=maxi(0,due[key]-carried-stored)
		var raw:bool=key in w.net.book.RAW
		var note:="%d needed   ·   %d carried   ·   %d free"%[due[key],carried,stored]
		var tag:="PIPE" if fluid else "IN PACK" if carried>=due[key] else "IN STOCK"
		var gate:=survey_gate(w,key)
		if short:tag=("LATER" if gate>=0 else "MINE" if raw else "MAKE")+" ×%d"%short
		var detail:="The queue already counts this buffer, arrivals and parts from earlier orders."
		if stock:
			var source:Dictionary=stock.sources[0]
			detail+="\n\n%s\n%d × %s free"%[where(w,source),source.available,w.item(key)]
			if source.offline:detail+="   ·   Offline"
			if source.secured:detail+="   ·   Secured for flight"
			elif source.held:detail+="   ·   %d committed"%source.held
			var held:int=stock.qty-stored-(source.qty-source.available)
			if held:detail+="\n%d committed or secured elsewhere."%held
		if short:detail+="\n\n%d still needed after collecting stock."%short
		if key in making:
			var job:Dictionary=making[key][0]
			if short:tag=["RUNNING","QUEUED","CHECK"][job.rank]
			detail+="\n%s %03d   /   %s"%[_title(w,job.id),job.id,job.status]
		if fluid:detail+="\n\nSupply by pipe. Mark a source to plan the route."
		elif carried:detail+="\n\nReturn to Store queued inputs to unload from your pack."
		if short and raw and not w.net.hand_mineable(key):detail+="\n\n"+survey_hint(w,key)
		var alternate:="See unlock" if gate>=0 else "Scan seam" if can_scan(w,key) else "View methods"
		var trace:bool=not stock.is_empty() or key in making
		b.row(key,w.item(key),note,detail,"Locations" if trace else alternate,alternate if trace else "",tag,b.WARN if short else b.OKAY,
			{"required":due[key],"carried":carried,"stored":stored,"short":short})

static func _needed(b)->void:
	var w:Node=b.w
	var wanted:Dictionary=b.context.wanted
	var inventory_now:=inventory(w,wanted,"pack")
	# The forecast priced only unpaid branches and already subtracted the
	# pack. Recover this bill's total once, so a pickup followed by Back
	# lowers the shortfall without inflating the order on each redraw.
	var totals:Dictionary=b.context.get_or_add("order_totals",{})
	b.heading("Order stock","Choose a material to collect in person",[],false)
	for key:String in wanted:
		var carried:int=w.pilot.cargo.get(key,0)
		var required:int=totals.get_or_add(key,wanted[key]+carried)
		var stock:Dictionary=inventory_now.get(key,{})
		if not stock.get("free",0):continue
		var source:Dictionary=stock.sources[0]
		var note:="%d total   ·   %d at %s"%[required,source.available,b.distance_text(source.distance)]
		var details:="Nearest   /   "+where(w,source)
		if source.offline:details+="   ·   Offline"
		details+="\nMark its location or open a hold within reach. Taking ingredients does not finish the order."
		b.row(key,w.item(key),note,details,"Locations","Plan parts","×%d"%stock.free,b.TEXT,
			{"nearest":source.id,"stored":stock.free,"carried":carried,
				"required":required,"short":maxi(0,required-carried-stock.free)})
	if not b.rows:b.row("moved","Stock moved","Check the order again","No free units remain at the listed locations.","Return")

static func _list(b)->void:
	if b.context.has("wanted"):
		_needed(b)
		return
	var w:Node=b.w
	var totals:=summary(w)
	b.heading("Stock finder","Stored goods    /    %d materials"%totals.size(),[])
	var keys:=totals.keys()
	keys.sort_custom(func(a,c):return w.item(a)<w.item(c))
	for key in keys:
		var item:Dictionary=totals[key]
		var note:="%s away   /   %d location%s"%[b.distance_text(item.nearest),item.places,"s" if item.places!=1 else ""]
		var text:="In your pack    %d\nStored elsewhere    %d\n\nChoose a location to mark it on your visor. Machine stock changes as orders and shipments run."%[w.pilot.cargo.get(key,0),item.qty]
		if w.net.items[key].fluid:text+="\n\nOnly sealed cases are shown. Recover the contents into a nearby reservoir."
		b.row(key,w.item(key),note,text,"Locations","Plan parts","×%d"%item.qty,b.TEXT,
			{"nearest":item.id,"stored":item.qty,"places":item.places,"carried":w.pilot.cargo.get(key,0)})
	if totals.is_empty():b.row("empty","No stored materials","Your pack is separate","Stock a depot or machine, park a loaded rover or drop a case to find it here.","")

static func _sources(b)->void:
	var w:Node=b.w
	var key:String=b.context.item
	var fluid:bool=w.net.items[key].fluid
	var exclude:int=b.context.get("exclude",0)
	var scope:String=b.context.get("scope","queue" if exclude else "")
	var need:int=b.context.get("need",0)
	var stock:Dictionary=inventory(w,{key:1},scope,exclude,b.context.has("exclude")).get(key,{})
	var locations:Array=stock.get("sources",[])
	var count:int=stock.get("qty",0)
	var section:="Stock finder    /    %d stored    ·    %d in pack"%[count,w.pilot.cargo.get(key,0)]
	if need:
		var heading:="Still need %d" if scope=="pack" else "%d needed"
		section=(heading+"   ·   %d free to collect   ·   %d in pack")%[need,stock.get("free",0),w.pilot.cargo.get(key,0)]
	b.heading(w.item(key),section,[],need==0)
	for source in locations:
		var id:int=source.id
		var sealed:bool=fluid and id in w.caches
		var local:bool=not source.secured and (not fluid or sealed) and w.ops.within_reach(id)
		var kind:=_kind(w,id)
		var title:=_title(w,id)
		var range_text:String=b.distance_text(source.distance)
		var serial:=Readouts.source_number(w,id)
		var state:="Sealed case" if sealed else "Pipe connection" if fluid else "Within reach" if local else "Collect on site"
		if source.secured:state="Secured for flight"
		elif source.counted:state="Already counted"
		elif source.held:state="%d free"%source.available if source.available else "Committed"
		if source.offline and not source.secured:state="Offline   ·   "+state
		var note:="%s    /    %s    ·    %s"%[range_text,serial,state]
		var text:="%s    ×%d\n%.1f kg    /    %s away\n\n"%[w.item(key),source.qty,w.net.items[key].kg*source.qty,range_text]
		if source.secured:text+="Cargo is secured for flight. Wait for the vehicle to return."
		elif source.counted:text+="Already included in the local quote. Moving this stack won’t cover the shortfall."
		elif source.held:text+="%d committed. Taking these units can interrupt an order or life support."%source.held
		elif sealed:text+="Use Recover fluid while standing near the case and a compatible reservoir. Pipe it from the reservoir."
		elif fluid:text+="Use a pipe to supply this fluid. Check flow direction and pressure at the destination."
		elif kind in ["depot","kestrel"]:
			text+="Supplies construction within 22 m of the build anchor."
			if source.distance<=Supply.RADIUS:text+=" This stock is available to build here."
		elif kind=="case" and key=="ration":text+="Collect the ration into your pack. Eat it in a pressurised room to restore health."
		elif kind=="case":text+="Carry the goods back to a vehicle or depot, or collect them into your pack."
		elif Holds.owns(w.net.machines.get(id,{})):text+="Move these parts into your pack or a local depot to build with them."
		elif kind=="bunk":text+="Personal storage. Collect supplies by hand from this berth."
		else:text+="Machine buffer    /    "+str(w.net.machines[id].status)+"\nRemoving inputs can interrupt production."
		if not source.secured:
			if source.offline:
				text+="\nOffline. Restore service to supply the pipe." if fluid and not sealed else "\nOffline. You can still collect by hand."
			text+="\n\n"+("Open this hold to choose a quantity." if local else "Mark and collect in person. This does not reserve stock.")
		b.row(str(id),title,note,text,"Open cargo" if local else "Mark on visor","Mark on visor" if local else "","×%d"%source.qty,b.OKAY if local else b.TEXT,
			{"site":id,"kind":kind,"qty":source.qty,"pos":_position(w,id),"loose":count,"fluid":fluid,
				"source":source,"need":need,"free":stock.free})
	var suppliers:Array=[]
	if b.context.has("exclude"):
		suppliers=_producers(w,{key:1},b.context.exclude).get(key,[])
	for job:Dictionary in suppliers:
		var title:String=_title(w,job.id)+"   %03d"%job.id
		var note:String=job.status+"   /   "+b.distance_text(job.distance)
		var text:="%s\n%d × %s per cycle\n\n%s\n\nThis output may serve another order. It counts as stock only when ready to collect."%[job.recipe,job.units,w.item(key),job.status]
		b.row("making/"+str(job.id),title,note,text,"Mark on visor","",["RUNNING","QUEUED","CHECK"][job.rank],b.OKAY if job.rank==0 else b.WARN,
			{"site":job.id,"kind":_kind(w,job.id),"pos":_position(w,job.id),"job":job,"loose":count,"fluid":fluid})
	if need:
		# Keep a deliberate alternative even when stock covers the whole
		# shortage. Returning to the parent first preserves Craft's resume path.
		if locations.is_empty():
			b.row("moved","Stock moved","Check the order again","No loose units remain at the listed locations.","Return")
		var pulse:=can_scan(w,key) and scope!="build"
		var gate:=survey_gate(w,key) if scope!="build" else -1
		var label:="See unlock" if gate>=0 else "Scan for deposits" if pulse else "View recipe" if scope in ["build","craft"] else "View methods"
		var note:="Geological survey" if pulse or gate>=0 else "Production options"
		var text:=survey_hint(w,key) if pulse or gate>=0 else "Review production options for this part without collecting any stock."
		if pulse:text+=" A survey keeps the current map pin and tracked order."
		b.row("alternative",label,note,text,"Scan" if pulse else label,"","",b.TEXT,{"alternative":true,"gate":gate})
		# Keep the deliberate survey one step away on a stocked colony.
		if b.rows.size()>2:b.rows.insert(1,b.rows.pop_back())
		return
	var held:int=w.pilot.cargo.get(key,0)
	if held>0 and not fluid:
		b.row("carried","Field pack","Already carried","These parts travel with you. Open the pack to review this stack.","Open pack","","×%d"%held,b.OKAY,
			{"carried":held,"loose":count})
	elif locations.is_empty() and suppliers.is_empty():
		var advice:="No loose units in storage. Goods in transit and active batches stay with their orders."
		if fluid:advice="No fluid available in a reservoir or machine. Use a separate pipe for each fluid."
		var raw:=can_scan(w,key)
		var gate:=survey_gate(w,key)
		if raw or gate>=0:advice+="\n\n"+survey_hint(w,key)
		b.row("empty",w.item(key),"None in storage",advice,"See unlock" if gate>=0 else "Scan for seams" if raw else "View recipes","Stock finder")

static func _alternative(b)->void:
	if not b.history or not b.current().details.get("alternative",false):return
	var key:String=b.context.item
	var scope:String=b.context.scope
	var recipe:String=b.context.recipe
	var gate:int=b.current().details.gate
	var parent:String=b.history.back()[6]
	b.back()
	if b.current().get("id","")!=parent:
		b.tip("Order changed. Review the ingredients.")
		return
	if gate>=0:b.Seam.unlock(b,gate)
	elif b.page=="craft" and scope=="craft" and recipe==parent:
		b.stores.ingredient(b,"ingredient/"+recipe+"/"+key,true)
	elif b.page=="build" and scope=="build":
		b.projects.open_part(b,key)
	elif b.page=="plan" and scope=="plan" and can_scan(b.w,key):
		b.maker.scan_bill(b,key)
	elif can_scan(b.w,key):
		b.close()
		b.w.pilot.preferred=key
		b.w.wheel.seam=false
		b.w.focus={}
		b.w.scan()
	else:b.child("catalog",{"output":key})

static func _advice(w,info:Dictionary,key:String)->String:
	var focus:Dictionary=w.net.machines[info.focus]
	match info.why:
		"Depot full":
			var most:=""
			for item in focus.stock:
				if most=="" or focus.stock[item]>focus.stock[most]:most=item
			var note:="Move some stock out, then lower a frequent delivery under Intake limits."
			if most!="":note+=" Largest stack   ·   %d × %s."%[focus.stock[most],w.item(most)]
			return note
		"Intake limit":return "Raise the %d parcel limit for this material at the receiving depot."%focus.limits[key]
		"Line closed":return "Open the line from the station’s Network tab."
		"Breaker open","Source offline":return "Check the breaker and the power outlook at the marked station."
		"Insufficient head":return "Fit a booster or lower the highest point on the pipe."
		"Filter excludes input":return "Check the line’s cargo filter or add a dedicated line."
		"Different fluid in tank","Different fluid in pipe":return "Route the other fluid to a separate reservoir."
		"Buffer full":return "Clear the receiving buffer. Check the outgoing lines for a blockage."
		"On the way":return "%d in transit. Next parcel reaches the end of this span in about %.0f s."%[info.count,ceil(info.eta)]
		"In stock":return "%d available for dispatch. Other lines can draw from the same stock."%info.count
		"Producing":return "The marked machine is making this ingredient. Check its output once the cycle ends."
		"Waiting for cargo":return "The feeder has none to send. Load it or choose a recipe that makes this ingredient."
		"Held for production":return "A local order is using this part. Check the source queue before collecting it."
	return "Inspect production and storage at the marked source."

static func _trace(b)->void:
	var w:Node=b.w
	var id:int=b.subject()
	b.heading("Supply trace","%s   %03d    /    Current recipe"%[_title(w,id),id],[],false)
	var m:Dictionary=w.net.machines[id]
	var inputs:Dictionary=w.net.recipes[m.recipe].inputs
	var cycle:=Trace.cycle(w.net,m)
	var due:Dictionary=w.net.queue_missing(id) if m.limited else {}
	b.context.targets={}
	for key:String in inputs:
		# An inlet is a possible future route, not provenance. A cell
		# commonly makes its own subassemblies earlier in the same queue.
		var local:bool=key not in cycle.gap and key not in cycle.pending
		var info:Dictionary={"focus":0,"source":0,"path":[],"why":"","rank":99} if local else Trace.find(w.net,id,key)
		var note:="%d per cycle   ·   %d in buffer"%[inputs[key],m.stock.get(key,0)]
		if cycle.paid:note="%d in batch   ·   %d in buffer"%[m.batch.get(key,0),m.stock.get(key,0)]
		var noun:String="pipe" if w.net.items[key].fluid else "belt"
		if not local and not info.focus:
			b.row(key,w.item(key),note,"No incoming "+noun+" for this ingredient. Find stock nearby or plan a connection.","Locations","","NO LINE",b.WARN)
			continue
		var focus:int=id if local else info.focus
		var start:int=info.source if info.source else id
		var reason:String=info.why
		var advice:=""
		if local:
			if cycle.complete:
				reason="Complete"
				advice="This order has finished. No further inputs are due."
			elif cycle.paid:
				reason="In batch"
				advice="Already committed to the current run."
			else:
				reason="In buffer"
				advice="This run has its full supply."
				if not cycle.gap.is_empty():advice="Still needed for this run    /    "+w.goods(cycle.gap)
				elif not cycle.pending.is_empty():advice="On the way    /    "+w.goods(cycle.pending)
			if due.has(key):
				advice+="\nLater orders need %d more. Check Locations for stock and active jobs."%due[key]
			elif not m.limited:
				advice+="\nCheck Locations for supplies for the next run."
		else:
			advice=_advice(w,info,key)
			if key in cycle.gap and key in cycle.pending:
				advice+="\n%d more needed after delivery."%cycle.gap[key]
		var detail:="%s   ·   %s %03d\n"%[reason,_title(w,focus),focus]+advice
		var route:="%03d"%start
		var length:=0.
		for link_id:int in info.path:
			var link:Dictionary=w.net.links[link_id]
			length+=link.length
			route+=" → %03d"%link.b
		var action:="Locations"
		if info.focus:
			detail+="\n\n%s   /   %.1f m\n%s"%[noun.capitalize(),length,route]
			b.context.targets[key]=info.focus
			action="Mark on visor"
		var label:String=reason if local else reason.to_upper()
		if not local and key in cycle.gap and key in cycle.pending:label="Partial"
		b.row(key,w.item(key),note,detail,action,"Locations" if info.focus else "",label,b.OKAY if local or (info.rank<3 and label!="Partial") else b.WARN,
			{"focus":focus,"path":info.path,"start":start,"reason":reason,"length":length,"advice":advice})

static func populate(b)->void:
	if b.page=="locator":_list(b)
	elif b.page=="trace":_trace(b)
	elif b.page=="inputs":_queue(b)
	else:_sources(b)

static func invoke(b,id:String,aux:bool)->void:
	if b.page=="trace":
		var target:int=b.context.targets.get(id,0)
		if aux or not target:
			b.child("sources",{"item":id,"exclude":b.subject()})
		elif _present(b.w,target):
			b.w.pilot.pin=stock_pin(b.w,target,b.w.item(id))
			b.close()
		else:b.tip("Route changed")
		return
	if b.page=="inputs":
		if id=="ready":
			b.back()
		elif not aux and b.current().verb=="Locations":
			b.child("sources",{"item":id,"exclude":b.subject()})
		elif survey_gate(b.w,id)>=0:b.Seam.unlock(b,survey_gate(b.w,id))
		elif can_scan(b.w,id):
			b.w.pilot.preferred=id
			b.w.wheel.seam=true
			b.close()
			b.w.scan()
		else:b.child("catalog",{"output":id})
		return
	if b.page=="locator":
		if id=="moved":b.back()
		elif not aux and b.context.has("wanted"):
			var remaining:=maxi(0,b.context.order_totals[id]-b.w.pilot.cargo.get(id,0))
			find(b,id,remaining,"pack")
		else:b.child("plan" if aux else "sources",{"item":id})
		return
	if id=="alternative":
		_alternative(b)
		return
	if id=="moved":
		b.back()
		return
	if id=="carried":
		var held:String=b.context.item
		if not b.w.pilot.cargo.has(held):
			b.tip("Stock has moved")
			return
		b.child("inventory")
		for i in b.rows.size():
			if b.rows[i].id=="stack/"+held:
				b.choose(i)
				b._reveal()
				break
		return
	if id=="empty":
		if not aux:
			var supply:String=b.context.item
			var gate:=survey_gate(b.w,supply)
			if gate>=0:b.Seam.unlock(b,gate)
			elif can_scan(b.w,supply):
				b.w.pilot.preferred=supply
				b.w.wheel.seam=true
				b.close()
				b.w.scan()
			else:b.child("catalog",{"output":supply})
		elif not b.history.is_empty() and b.history.back()[0]=="locator":b.back()
		else:b.child("locator")
		return
	var producer:=id.begins_with("making/")
	var uid:=int(id.get_slice("/",1)) if producer else int(id)
	var w:Node=b.w
	var key:String=b.context.item
	if not _present(w,uid) or (not producer and w.ops.stock(uid).get(key,0)<1):
		b.tip("Stock has moved")
		return
	if not producer and not aux and b.current().verb=="Open cargo":
		if not w.ops.within_reach(uid) or w.net.machines.get(uid,{}).get("lashed",false):
			b.tip("Hold no longer accessible")
			return
		b.child("transfer",{"id":uid})
		for i in b.rows.size():
			if b.rows[i].id=="stack/"+key:
				b.choose(i)
				b._reveal()
				break
		return
	w.pilot.pin=stock_pin(w,uid,w.item(key))
	b.close()
