extends RefCounted
const Drive:=preload("res://scripts/frontier/ui/drive_review.gd")
const Job:=preload("res://scripts/frontier/sim/field_job.gd")
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const Gauge:=preload("res://scripts/vehicles/load_gauge.gd")
const Readouts:=preload("res://scripts/frontier/ui/readouts.gd")
const Forecast:=preload("res://scripts/frontier/industry/parts_forecast.gd")
const Locator:=preload("res://scripts/frontier/ui/locator.gd")

func _drop_stamp(b,key:String,count:int)->Dictionary:
	return {"item":key,"n":b.quantity(),"at":b.selected,"stock":count,
		"family":b.context.get("family",0),"sort":b.context.get("sort",0),"query":b.query}

func _review_drop(b)->void:
	if not b.context.has("drop_confirm"):return
	var row:Dictionary=b.current()
	# A filter or live re-sort can change the tile under the same index.
	# Discard the intent permanently, even if the old view returns.
	if b.tab==0 and row.get("aux","").begins_with("Drop"):
		var key:String=row.id.trim_prefix("stack/")
		if b.context.drop_confirm==_drop_stamp(b,key,row.details.stock):
			row.aux="Confirm "+row.aux.to_lower()
			return
	b.context.erase("drop_confirm")

func _bind_moves(b,id:int)->void:
	# Use the same fit calculation as the focused action, including tool
	# reservations and inbound depot cargo. No machine queue changes here.
	var w:Node=b.w
	var source:int=id if b.tab==0 else 1
	var stock:Dictionary=w.ops.stock(source)
	for row in b.rows:
		if not row.id.begins_with("stack/") or not row.verb.begins_with("Move"):continue
		var preview:Dictionary=b.manifest.projected(b,row)
		row.details={"hold":id,"source":source,"stock":stock[row.id.trim_prefix("stack/")],
			"n":b.quantity(),"move":preview.move,"spare":preview.spare}
		row.disabled=preview.disabled

func _move(b,key:String)->void:
	var w:Node=b.w
	var id:int=b.subject()
	var source:int=id if b.tab==0 else 1
	var amount:int=b.quantity()
	var row:Dictionary=b.current()
	var bound:Dictionary=row.details
	if bound.has("hold"):
		var live:Dictionary=b.manifest.projected(b,row)
		# Quick move rebuilds first, then substitutes the free stack size.
		var quick:bool=amount!=bound.n
		var expected:int=bound.spare if quick else bound.move
		if id!=bound.hold or source!=bound.source or w.ops.stock(source).get(key,0)!=bound.stock or live.move!=expected:
			b.tip("Cargo changed. Review the move.")
			return
		if expected<=0:
			b.tip(live.get("blocked","No room for this item"))
			return
		amount=expected
	b.tip(w.ops.transfer(source,1 if b.tab==0 else id,key,amount))
	if id not in w.caches and id not in w.works.sites:b.back()

func _suit_supply(b,cell:bool)->void:
	var pilot=b.w.pilot
	if cell:
		var count:int=pilot.cargo.get("cell",0)
		var reason:="Cell full" if pilot.charge>.999 else "None carried" if count==0 else ""
		b.row("cell","Emergency cell","%d carried"%count,"Refill your lamp and cutter battery. Your suit also recharges inside a breathable habitat.",reason if reason!="" else "Fit cell")
		if b.rows and b.rows.back().id=="cell":b.rows.back().disabled=reason!=""
		return
	var w:Node=b.w
	var duration:String=w.return_walk.duration(pilot.air_seconds(w.career.has("life"),false,true))
	var fitted:bool=pilot.emergency
	var available:=floori(pilot.reserve_gain()) if fitted else 0
	var action:="Release reserve" if fitted else "Fit cartridge" if w.survival.can_fit_cartridge() else "Find air"
	var upgrade:bool=pilot.tank<2 and w.era()>=2+pilot.tank*2
	var line:="Dock at the valve on shallow ice, or enter a supplied Hearth. Sprinting doubles consumption. A cabin gas cartridge cannot fill your suit."
	if fitted:
		if available<=0:
			action="Tank full"
			line="Tank full. Keep the cartridge for the return."
		elif pilot.reserve_fits():line="Full cartridge fits. Release it for 300 s of stored oxygen."
		else:line="Only %d s fits now. Releasing the cartridge would waste %d s. Wait until all 300 s fit."%[available,int(pilot.EMERGENCY_AIR)-available]
		line+=" Reload at a powered dock."
	elif action=="Find air":
		var walk=w.return_walk
		if walk.refill:
			action="Mark valve" if walk.refill.valve else "Mark refill"
			line=walk.refill_note(w)+"\n\nUse Return on foot for the nearest shelter. A breathable cabin can have a dry suit dock."
		elif not w.actor.comfortable and walk.safe:
			action="Mark shelter"
			line="This shelter has breathable air. Its dock cannot fill a suit. Connect power and water to Hearth or build an ice station."
		elif w.actor.comfortable:
			action="Scan ice"
			line="No working refill found. Restore water and power to Hearth or build a station on shallow ice."
	else:line="Fit the carried cartridge here. Release it separately to add up to five minutes of suit oxygen."
	b.row("gas","Suit oxygen    /    Mk %d"%(pilot.tank+1),duration+" walking   ·   "+("Reserve loaded" if fitted else "No reserve"),line,action,"Tank upgrade" if upgrade else "","",b.TEXT,{"refill":w.return_walk.refill.get("id",0),"shelter":w.return_walk.id,"gain":available})
	if fitted and not available and b.rows and b.rows.back().id=="gas":b.rows.back().disabled=true
	var detail:="Hard landings, serious crashes and contact with hot equipment cause injuries. Eat in a breathable room, or bring medical supplies to a recovery cot."
	var food:=_meal(w)
	var reason:=_food_block(w)
	var name:String=("Eat "+w.item(food).to_lower() if not reason else reason) if food else "Find supplies"
	b.row("health","Health   /   %d of 100"%pilot.health_points(),"%d rations   ·   %d meals   ·   %d produce"%[pilot.cargo.get("ration",0),pilot.cargo.get("meal",0),pilot.cargo.get("produce",0)],detail,name,"","",b.WARN if pilot.health<=50. else b.TEXT,{"food":food})

	if food and reason and b.rows and b.rows.back().id=="health":b.rows.back().disabled=true

func _food_block(w:Node)->String:
	if w.pilot.health>=w.pilot.MAX_HEALTH:return "Health full"
	if w.freight.riding or not w.hab.can_stow(w.actor.position):return "Eat indoors"
	return ""

func _meal(w:Node)->String:
	for key in ["produce","meal","ration"]:
		if w.pilot.cargo.get(key,0)>0:return key
	return ""

func _pack_job(w:Node)->String:
	if Job.opening(w):return Job.label(w) if Job.preparing(w) or w.job_design!="" else "Life support"
	if w.job_design in w.works.cards:return w.works.cards[w.job_design].name
	if not w.pilot.checklist.is_empty():return w.works.target_name(w.pilot.checklist)
	return w.career.name_for()

# A rack opened to deliver supplies should show the relevant carried kit.
# Ordinary Transfer keeps its usual Take tab. Nothing moves on navigation.
func supply_rack(b,id:int)->void:
	b.child("transfer",{"id":id})
	if b.page!="transfer" or b.subject()!=id or b.w.pilot.cargo.get("life_kit",0)<=0:return
	b.change_tab(1-b.tab)
	for i in b.rows.size():
		if b.rows[i].id=="stack/life_kit":
			b.choose(i)
			b._reveal()
			return

# A finished batch accepts no more ingredients. Offer a visit to Batch
# with a compatible process selected. Never enqueue or transfer on entry.
func _batch_choices(w:Node,id:int)->Dictionary:
	var m:Dictionary=w.net.machines.get(id,{})
	if m.get("recipe","")=="" or not m.limited or not m.jobs.is_empty():return {}
	if not w.ops.within_reach(id) or w.net.refuge_recipes.has(id):return {}
	var result:={}
	var inputs:Dictionary=w.net.recipes[m.recipe].inputs
	var scores:={}
	for k in w.net.options(id,w.era(),w.sandbox):
		var r:Dictionary=w.net.recipes[k]
		# Prefer the last process, then an ingredient of that process.
		var priority:=2 if k==m.recipe else (1 if r.outputs.keys().any(func(item):return inputs.has(item)) else 0)
		for key in r.inputs:
			if w.net.items[key].fluid or priority<=scores.get(key,-1):continue
			result[key]=k
			scores[key]=priority
	return result

func _visit_batch(b,key:String,quote:Dictionary)->void:
	var w:Node=b.w
	var id:int=b.subject()
	if b.tab!=1 or id!=quote.site or not w.pilot.cargo.get(key,0) or _batch_choices(w,id).get(key)!=quote.batch or w.net.manual_space(id,key)>0:
		b.tip("Orders or cargo changed   ·   Check Store")
		return
	b.child("configure",{"id":id,"n":1})
	if b.page!="configure" or b.subject()!=id:return
	b.change_tab(1-b.tab)
	for i in b.rows.size():
		if b.rows[i].id==quote.batch:
			b.choose(i)
			b._reveal()
			return

func _stock(b,source:int,destination:int)->void:
	var w:Node=b.w
	var stock:Dictionary=w.ops.stock(source)
	var targets:=Job.parts(w) if b.page=="inventory" else {}
	var job:=_pack_job(w) if not targets.is_empty() else ""
	var focus:=Job.recipe(w,Job.next_part(w)) if not targets.is_empty() else ""
	var window:Dictionary=w.net.queue_window(source)
	var choices:=_batch_choices(w,destination) if b.page=="transfer" and source==1 else {}
	var keys:Array=b.manifest.sorted_keys(b,stock)
	for key in keys:
		var data:Dictionary=w.net.items[key]
		var desc:="Each unit weighs %.2f kg.   /   %.2f kg total."%[data.kg,data.kg*stock[key]]
		var summary:="%.2f kg   /   %s"%[stock[key]*data.kg,b.manifest.family_label(w,key)]
		var room:Dictionary=window.get("room",{}).get(key,{})
		if not room.is_empty():
			summary="%d next   ·   %d later   ·   %d free"%[room.next,room.later,room.free]
			desc+="\n\n"+summary+"\n"
			if room.order>0:desc+="%d reserved for %s. "%[room.order,w.net.recipes[window.recipe].name]
			if data.fluid:
				if room.free<stock[key]:desc+="Draining reserved fluid can stall this order."
				else:desc+="No units reserved for an order."
			elif room.free<stock[key]:desc+="Taking reserved parts can stall the queue."
			else:desc+="You can take this stack without interrupting an order."
		if key in choices and not w.net.manual_space(destination,key) and not w.ops.is_rare(key):
			var recipe:String=choices[key]
			var name:String=w.net.recipes[recipe].name
			desc+="\n\nQueue a batch of "+name+" before loading "+w.item(key).to_lower()+". Your stack stays in the pack."
			b.row("stack/"+key,w.item(key),"No order   ·   "+name,desc,"View batch","Plan parts","× %d"%stock[key],b.WARN,{"site":destination,"batch":recipe})
			continue
		var action:="Move" if destination else "Drop"
		if data.fluid:
			if source in w.caches:
				desc+="\n\nSealed salvage. Stand within 9 m of this case and 12 m of a compatible fluid reservoir. Choose a tank to recover the selected amount."
				b.row("stack/"+key,w.item(key),summary,desc,"Recover fluid","Review drain","× %d"%stock[key])
				continue
			desc+="\n\nUse a pipe to move this fluid. Drain only if you can afford to lose it."
			if source in w.net.machines:
				var station:Dictionary=w.net.machines[source]
				if key in w.net.VAPOUR:
					var remaining:float=w.net.boil_time(station)
					desc+="\n\n%s   /   next boil-off in %s at current power."%["Insulated" if station.powered else "No power",w.daylight.time_text(remaining)]
				b.row("stack/"+key,w.item(key),summary,desc,"Plan parts","Review drain","× %d"%stock[key])
				if not room.is_empty() and not b.rows.is_empty() and b.rows.back().id=="stack/"+key:b.rows.back().room=room
				continue
			action=""
		elif w.ops.is_rare(key) and not (destination==1 and source in w.caches and w.caches[source].get("specimens",{}).values().has(key)):
			desc+="\n\nRecovered equipment. Keep it in your pack until you reach a lab or machine."
			action=""
		elif destination:desc+="\n\nMove the selected quantity to "+("the field pack" if destination==1 else "local storage")+". Only available space is used."
		else:desc+="\n\nLeave the selected quantity in a cargo case at your feet."
		var amount:int=mini(b.quantity(),stock[key])
		if source==1 and destination in w.net.machines and action!="":
			var space:Dictionary=w.ops.depot_room(destination,key,amount)
			if not space.is_empty():
				desc+="\n\n%d stored   ·   %d inbound   ·   %d spaces free\nIntake limit   %d    /    room for %d"%[space.held,space.arriving,space.free,space.limit,space.room]
				if space.reason!="":
					var edit:bool=space.raise_to>0
					var note:="Raise the limit to accept this delivery. Goods stay in your pack until you move them." if edit else "Clear space before moving this cargo."
					b.row("stack/"+key,w.item(key),space.reason,desc+"\n\n"+note,"Edit limit" if edit else "","Plan parts","× %d"%stock[key],b.WARN)
					if not b.rows.is_empty() and b.rows.back().id=="stack/"+key:b.rows.back().intake=space.raise_to
					continue
				amount=mini(amount,space.room)
		if b.page=="inventory":
			var method:=Job.recipe(w,key)
			if focus!="" and key in w.net.recipes[focus].inputs:method=focus
			var verb:String="View uses" if method=="" else "Craft "+w.net.recipes[method].name.to_lower()
			if key in w.pilot.FOOD:
				var reason:=_food_block(w)
				verb=reason if reason else "Eat"
				desc+="\n\n"+("Restores 35 health." if key=="produce" else "Restores full health.")+" Eat only in breathable air."
			if key in ["tank_mk2","tank_mk3","oxygen_pack"]:verb="Fit at dock"
			b.row("stack/"+key,w.item(key),summary,desc,verb,action+"  ×%d"%amount if action!="" else "","× %d"%stock[key],b.TEXT,
				{"recipe":method,"stock":stock[key],"amount":amount,"goal":targets.get(key,0),"job":job})
			if key in w.pilot.FOOD and verb!="Eat" and b.rows and b.rows.back().id=="stack/"+key:b.rows.back().disabled=true
			continue
		b.row("stack/"+key,w.item(key),summary,desc,action+"  ×%d"%amount if action!="" else "Plan parts","Plan parts" if action!="" else "","× %d"%stock[key])
		if not room.is_empty() and not b.rows.is_empty() and b.rows.back().id=="stack/"+key:b.rows.back().room=room

# The ordinary walk-up quote can include a depot supplying a live order.
# Never present a bulk action for a held share. Explicit manual transfer
# remains possible in the hold, with the source and warning in view.
static func _claimed(w:Node,quote:Dictionary,stock:Dictionary)->bool:
	for line in quote.get("lines",[]):
		if line.id not in w.net.machines:continue
		for key:String in line.parts:
			var sources:Array=stock.get(key,{}).get("sources",[])
			var at:=sources.find_custom(func(source):return source.id==line.id)
			if at<0 or sources[at].available<line.parts[key]:return true
	return false

static func _collect(w:Node,quote:Dictionary)->String:
	if quote.get("parts",{}) and _claimed(w,quote,Locator.inventory(w,quote.parts,"pack")):
		return "Stock changed or committed. Check the hold."
	return w.ops.collect_tracked(quote)

# Prefer the finished articles. If none can be taken, use the same bill as
# the planner, including raw materials credited to a reachable loose case.
# This is navigation only. Never rewrite the tracked list or its receipt.
static func _ingredients(w:Node,order:Dictionary,stock:Dictionary,due:Dictionary)->Dictionary:
	var offers:=Locator.offers(w,stock)
	if not offers:return {}
	var wanted:={}
	for key:String in due:
		if key in offers:wanted[key]=due[key]
	var finished:=not wanted.is_empty()
	if not finished:
		var local:Dictionary=w.works.workshop_stock(w.actor.position)
		var plan:=Forecast.plan(w,local,order,w.works.target_items(order))
		for key:String in offers:
			var n:int=plan.missing.get(key,0)+plan.used.get(key,0)-w.pilot.cargo.get(key,0)
			n-=local.arriving.get(key,0)+local.pending.get(key,0)
			if n>0:wanted[key]=n
	if not wanted:return {}
	var keys:=wanted.keys()
	keys.sort_custom(func(a,c):
		var x:Dictionary=offers[a]
		var y:Dictionary=offers[c]
		if x.distance!=y.distance:return x.distance<y.distance
		return a<c)
	var sorted:={}
	for key in keys:sorted[key]=wanted[key]
	return {"wanted":sorted,"finished":finished,"first":offers[keys.front()],"key":keys.front()}

func collect_row(b,deck:=false,packing:=false)->void:
	var w:Node=b.w
	var order:Dictionary={"packing":true} if packing else w.pilot.checklist
	if order.is_empty() or w.works.target_items(order).is_empty():return
	var quote:Dictionary=w.ops.tracked_load(deck,packing)
	if quote.is_empty():return
	var stock:=Locator.inventory(w,{},"pack")
	var claimed:=_claimed(w,quote,stock)
	var count:int=0 if claimed else w.net.total(quote.parts)
	var title:String=w.works.target_name(order)
	var target:="cargo deck" if deck else "pack"
	var note:="Already on the cargo deck" if deck else "Already in pack"
	if not quote.missing.is_empty():note="No matching parts in reach"
	if claimed:note="Supply committed to another order"
	var details:=title+"\n"
	if count>0:
		note="%d %s   ·   %.2f kg   ·   %d nearby %s"%[count,"part" if count==1 else "parts",quote.kg,quote.lines.size(),"hold" if quote.lines.size()==1 else "holds"]
		details+=("\nLoad now    /    " if deck else "\nPack now    /    ")+w.goods(quote.parts)
		for line in quote.lines:
			var name:="Pack" if line.id==1 else "Kestrel" if line.id==w.freight.vehicle else "Case" if line.id in w.caches else "Depot"
			if line.id!=1:name+=" "+Readouts.source_number(w,line.id)
			details+="\n"+name+"    /    "+w.goods(line.parts)
	if quote.limited:
		if not count:note=target.capitalize()+" full"
		details+="\n\nFree "+target+" space for the rest."
	if not quote.missing.is_empty():details+="\n\nStill needed    /    "+w.goods(quote.missing)
	if claimed:details+="\n\nBulk collection would divert a queued order. Check the hold before taking parts."
	else:details+="\n\nTakes only listed quantities from "+("your pack" if deck else "the parked rover")+", depots and cases in reach. Machine buffers stay untouched."
	var id:="stow" if deck else "collect"
	var label:="Load Kestrel" if deck else "Pack the list" if packing else "Collect tracked parts"
	if order.has("trip"):label="Load trip kit" if deck else "Pack for trip"
	var tag:="CARGO" if deck else "EVA" if packing else title.to_upper() if title.length()<=18 else "TRACKED"
	var action:=("Load " if deck else "Pack ")+"%.2f kg"%quote.kg
	var suggestion:={}
	if not deck and not count and not quote.limited and b.page in ["inventory","packing"]:
		var due:Dictionary=Supply.shortfall(w.works.target_items(order),w.pilot.cargo) if claimed else quote.missing
		if due:suggestion=_ingredients(w,order,stock,due)
	if suggestion:
		var key:String=suggestion.key
		var first:Dictionary=suggestion.first
		note="%d × %s   ·   %s"%[first.available,w.item(key),b.distance_text(first.distance)]
		var heading:="Finished parts" if suggestion.finished else "Ingredients for this order"
		var route:="%s\n%d × %s   ·   %s"%[heading,first.available,w.item(key),Locator.where(w,first)]
		if first.offline:route+="   ·   Offline"
		if suggestion.wanted.size()>1:route+="\n%d materials available to collect."%suggestion.wanted.size()
		details=route+"\n\n"+details
		action="Find parts" if suggestion.finished else "Find inputs"
	b.row(id,label,note,details,action if count or suggestion else "","Find stock",tag,b.OKAY if count or suggestion else b.SUB,suggestion)
	if not b.rows.is_empty() and b.rows.back().id==id:b.rows.back().quote=quote

func _near(b,id:int,label:String,where:Vector3,case:bool)->void:
	var w:Node=b.w
	if not w.ops.within_reach(id):return
	var stock:Dictionary=w.ops.stock(id)
	# Put the matching stack first on the short line. The complete list
	# remains searchable, including items beyond the visible text.
	var contents:={}
	for key in stock:
		if not b.query.is_empty() and w.item(key).to_lower().contains(b.query.to_lower()):contents[key]=stock[key]
	contents.merge(stock)
	var note:String="Empty" if stock.is_empty() else w.goods(contents)
	var distance:float=w.actor.position.distance_to(where)
	var detail:="%.2f kg total"%w.pilot.mass(stock)
	for key in contents:detail+="\n%d × %s     %.2f kg"%[contents[key],w.item(key),w.net.items[key].kg*contents[key]]
	b.row("near/"+str(id),label+"   "+Readouts.source_number(w,id),note,detail,"Open" if case else "Transfer","","%.1f m"%distance)

func _parts(w:Node,bill:Dictionary)->String:
	var parts:={}
	for key in bill:
		if parts.size()==4:break
		parts[key]=bill[key]
	var more:=bill.size()-parts.size()
	return w.goods(parts)+("   + %d more"%more if more else "")

func _queued(b,id:int,window:Dictionary)->void:
	var w:Node=b.w
	var proposal:Dictionary=w.ops.queue_load(id)
	var buffer:Dictionary=proposal.buffer
	var count:int=w.net.total(proposal.ready)
	var note:String=proposal.reason if not count else "Pack can supply %d of %d needed"%[count,w.net.total(proposal.due)]
	var description:="Buffer    /    %d of %d slots used"%[buffer.capacity-buffer.free,buffer.capacity]
	description+="\n%d stored   ·   %d in process   ·   %d inbound"%[buffer.stored,buffer.processing,buffer.incoming]
	if count:description+="\n\nLoad now    /    "+_parts(w,proposal.ready)
	if not proposal.due.is_empty():description+="\n\nQueue still needs    /    "+_parts(w,proposal.due)
	if window.blocked:description+="\n\nFree %d slots to start the next run."%window.blocked
	elif not window.gap.is_empty():description+="\n\nNext run needs    /    "+w.goods(window.gap)
	var action:="Load from pack" if count else "Check sources" if not proposal.due.is_empty() else ""
	b.row("supply","Store queued inputs",note,description,action,"Check sources" if count else "","%d free"%buffer.free,b.OKAY if count or proposal.due.is_empty() else b.WARN)
	if not window.order:return
	proposal=w.ops.queue_load(id,true)
	count=w.net.total(proposal.ready)
	var product:String=w.net.recipes[window.recipe].name
	description=product+"    /    "+("1 run remaining" if window.runs==1 else "%d runs remaining"%window.runs)
	description+="\n\nNext run    /    "+(w.goods(window.gap) if not window.gap.is_empty() else "Inputs covered")
	if not proposal.due.is_empty():description+="\nThis order    /    "+w.goods(proposal.due)
	if count:description+="\n\nLoad now    /    "+w.goods(proposal.ready)
	elif not proposal.due.is_empty():description+="\n\n"+proposal.reason
	description+="\n\nLeaves parts for other orders in your pack."
	action="Load this order" if count else "Check sources" if not proposal.due.is_empty() else ""
	note="%s    ·    %d to load"%[product,count] if count else product+"    ·    "+proposal.reason
	b.row("supply_next","Store next order only",note,description,action,"Check sources" if count else "","#%03d"%window.order,b.OKAY if count or proposal.due.is_empty() else b.WARN)
	if not b.rows.is_empty() and b.rows.back().id=="supply_next":b.rows.back().order=window.order

func _relief(b,id:int,window:Dictionary)->void:
	if not window.get("blocked",0):return
	var w:Node=b.w
	var quote:Dictionary=w.ops.relief_quote(id)
	var product:String=w.net.recipes[window.recipe].name
	var detail:="%s    /    %d more slots needed for one run"%[product,window.blocked]
	if not window.gap.is_empty():detail+="\nNext run    /    "+w.goods(window.gap)
	if quote.is_empty():
		b.row("make_room","Make room for "+product,"No safe transfer to pack",detail+"\n\nFree pack space, clear outputs or pipe away spare fluids.","","","BLOCKED",b.WARN)
		return
	var count:int=w.net.total(quote.parts)
	detail+="\n\nMove to pack   ·   %.2f kg\n"%quote.kg+w.goods(quote.parts)
	detail+="\n\nThe next run keeps its inputs. Use Store next order only after collecting the missing parts."
	b.row("make_room","Make room for "+product,"Free %d slots   ·   %.2f kg to pack"%[count,quote.kg],detail,"Take %d"%count,"","1 run" if quote.runs==1 else "%d runs"%quote.runs,b.WARN)
	if not b.rows.is_empty() and b.rows.back().id=="make_room":b.rows.back().quote=quote

func _decant(b)->void:
	var w:Node=b.w
	var key:String=b.context.key
	var label:String=w.item(key)
	b.heading("Recover "+label,"Field case %03d   /   choose a reservoir"%b.subject(),[],false)
	for q:Dictionary in b.context.options:
		var distance:float=w.actor.position.distance_to(w.net.machines[q.tank].pos) if q.tank in w.net.machines else INF
		var note:="%d spaces free    /    %.1f m away"%[q.free,distance]
		var info:="%s    × %d\n%.2f kg to reservoir %03d\n%d left in the case"%[label,q.units,w.net.items[key].kg*q.units,q.tank,q.source.held-q.units]
		if q.units<q.source.units:info+="\n\nOnly part of the selected amount fits. The rest stays sealed."
		info+="\n\nSpace for incoming pipes and freight is reserved."
		b.row("tank/"+str(q.tank),w.works.site_name(q.tank),note,info,"Transfer %d"%q.units,"","× %d"%q.units,b.OKAY,{"quote":q})
	if b.context.options.is_empty():
		b.row("keep","No tank in reach","Keep the sealed fluid","Stand within 9 m of the case and 12 m of a fluid reservoir. It must be empty or compatible with "+label+". Allow room for arriving cargo.","Return to case")

func _drain(b)->void:
	var w:Node=b.w
	var q:Dictionary=b.context.quote
	var name:String=w.item(q.key)
	var available:int=w.ops.stock(q.id).get(q.key,0)
	var detail:="Lose %d × %s    /    %.2f kg\nRemaining    %d of %d"%[q.units,name,q.kg,q.held-q.units,q.held]
	if q.ground:detail+="\n\nDraining is permanent. Choose Keep fluid to recover it into a nearby reservoir instead."
	else:detail+="\n\nThis cannot be recovered. Active batches and cargo in transit stay in place. Isolate incoming pipes to prevent refilling."
	if available!=q.held:detail+="\n\nStock changed. Return to cargo to review the amount."
	b.heading("Drain "+name,("Field case" if q.ground else "Station")+" %03d   /   loss preview"%q.id,[],false)
	b.row("keep","Keep fluid","Return to cargo",detail,"Cancel")
	b.row("discard","Drain %d × %s"%[q.units,name],"Lose %.2f kg"%q.kg,detail,"Confirm drain","","LOSS",b.WARN)

func populate(b)->void:
	var w:Node=b.w
	var kg:float=w.pilot.load_kg()
	var summary:="%.1f / %.0f kg"%[kg,w.pilot.load_limit]
	if w.pilot.reserved_kg>.001:summary+="   ·   %.1f kg in tool"%w.pilot.reserved_kg
	match b.page:
		"decant":_decant(b)
		"drain":_drain(b)
		"vehicle":
			if b.context.has("drive_review"):
				Drive.populate(b)
				return
			if b.context.has("trip_cargo"):
				Drive.trip(b)
				return
			b.heading("Kestrel S6","Vehicle    /    %d%% charge"%roundi(w.freight.energy*100.),[],false)
			if w.freight.swing.active:
				var arc=w.freight.swing
				var state:="Retracting" if arc.returning else "Lifting"
				var detail:="Keep clear of the wheels. Hold to stop the pump."
				if arc.held:
					state="Held"
					detail="The pump is stopped. Continue to retract the jacks." if arc.returning else "The pump is stopped. Continue to finish righting Kestrel."
				elif not arc.obstacle.is_empty():
					state="Blocked"
					detail=arc.obstacle+". The pump restarts when clear. Hold to keep it stopped."
				detail+="\n\nResume lift to reverse the retraction." if arc.returning else "\n\nCancel to return to the original footing."
				detail+=" The pump has used %.2f kWh."%w.freight.JACK_KWH
				b.row("jack_cycle","Righting Kestrel",state+"   ·   %d%%"%roundi(100.*arc.phase),detail,
					"Continue" if arc.held else "Hold","Resume lift" if arc.returning else "Cancel lift")
				return
			b.row("board","Driver seat","Six-wheel drive","Brake to a stop before stepping out. Change view switches between the cabin and chase camera.","Board" if not w.freight.driving else "Leave")
			if not w.freight.driving:
				b.row("cargo","Cargo deck","%s / %.0f kg"%[Gauge.kg_text(w.pilot.mass(w.freight.cargo)),w.freight.capacity()],"Transfer goods to or from the parked rover. Within 22 m it can also supply construction.","Transfer")
				b.row("charge","Traction pack","%.2f / 18 kWh"%(w.freight.energy*w.freight.PACK_KWH),"One emergency cell restores 0.94 kWh. The pack needs room for the whole cell.","Use cell")
				var grid=w.net.grid
				var state:="Full" if w.freight.energy>=1. else "No bank in reach" if not grid.plug else "Waiting for power" if w.freight.use_reserve else "No surplus"
				var detail:="Park within 12 m. Kestrel takes power from the nearest bank that can supply it. Surplus only protects stored energy. Use reserve allows a draw from any bank in reach after site loads."
				if w.freight.charging:
					state="%.2f kW in"%grid.shore_kw
					detail="Charging from bank %03d.\n\n"%grid.plug+detail
				b.row("dock","Shore power",state+"  ·  "+("Use reserve" if w.freight.use_reserve else "Surplus only"),detail,"Switch mode")
				b.row("upgrade","Cargo suspension","1,600 kg rover deck","Strengthen the suspension with one rim upgrade kit. The rover deck fills before the trailer.","Install" if not w.freight.upgrade else "")
				if w.freight.carrier:
					var towed:float=maxf(0.,w.pilot.mass(w.freight.cargo)-w.freight.deck_capacity())
					var text:="The deck and trailer share one cargo list. Allow more braking distance. Reverse slowly and pull forward if the drawbar reaches its limit."
					if towed>0.:text+="\n\nUnload %.1f kg to pack the trailer."%towed
					elif w.freight.carrier.paid:text+="\n\nPack to reclaim one chassis before using the jacks."
					b.row("carrier","Outrider R2 trailer","%.1f / 900 kg towed"%towed,text,"Pack trailer")
				else:
					b.row("carrier","Outrider R2 trailer","+900 kg   ·   1 rover chassis","Park on level ground with 6 m clear behind Kestrel. Fit a two-wheel trailer from one modular rover chassis. More inertia, 9 m/s towing limit.","Attach","Plan chassis")
				var raised:bool=w.freight.rover.jacked and not w.freight.tipped()
				if raised:
					var rock:Dictionary=w.ops.keel_rock()
					if not rock.is_empty():
						var confirm:bool=b.context.get("keel")==rock.id
						b.row("keel","Split trapped boulder","Jacks at full travel    /    %.1f m rock"%rock.width,
							"Guide the suit cutter through the jack port to the rock under the chassis. Clear its full width before driving.\n\nCutter    %d%% cost    /    %d%% available"%[rock.cost,roundi(w.pilot.charge*100.)],
							"Confirm cut" if confirm else "Connect cutter","","BLOCKED",b.WARN)
					else:
						b.row("jacks","Recovery jacks","Raised","Drive straight clear. The suspension lowers after %d m."%ceili(w.freight.rover.jack_remaining),"")
				elif not w.freight.rover.high_centered and not w.freight.tipped():
					b.row("jacks","Recovery jacks","Stowed","The tyres support the chassis. Try low range to pull away. Use the jacks if the underside rests on a rock or Kestrel tips over.","")
				else:
					var text:="Lift a grounded chassis. Board and crawl straight clear. The suspension lowers after 7 m."
					if w.freight.tipped():text="Step clear of the cab. Right the rover on this spot if both tracks have firm ground. Beside a ledge the pump can ease it onto one axle."
					b.row("jacks","Deploy jacks","Field recovery · %.2f kWh"%w.freight.JACK_KWH,text,"Deploy")
			var f=w.freight
			var deck:="%s / %.0f kg"%[Gauge.kg_text(w.pilot.mass(f.cargo)),f.capacity()]
			b.row("trip","Trip cargo",deck+"   ·   "+Drive.charge(f),"Aboard   "+deck+"\nTraction   "+Drive.charge(f)+"\n\nCompare loads on Kestrel with the field pack and depots within 22 m.","Inspect")
			if f.stretch.active():
				var cut=f.stretch
				if f.recording:b.row("record","Recording stretch",cut.trace.measure(),"Stop within 3 m of the end marker. The original drive stays in place until you review both joins.","Stop")
				b.row("inspect_drive","Review stretch","%.0f to %.0f m"%[f.trace.offsets[cut.first],f.trace.offsets[cut.last]],"Review the selected stretch or discard it to return to the original recording.","Review")
				return
			var recorded:bool=w.freight.has_recording()
			var stopped:bool=not w.freight.recording and not w.freight.trail.is_empty()
			var label:String=w.freight.trace.measure()+"   ·   %d sample%s"%[w.freight.trail.size(),"" if w.freight.trail.size()==1 else "s"]
			var note:="Record a drive between powered Tern exchanges. Start and stop within 40 m. Either direction works.\n\nBring a Tern drive kit to the cargo origin. Commission there in Freight."
			var replace:bool=stopped and b.context.get("replace_trail",-1)==w.freight.trail_id
			if replace:note="Replace drive %02d? This erases your recording. Existing services keep their routes.\n\nChoose Resume to continue from this end instead."%w.freight.trail_id
			elif stopped:note="Choose Resume to extend this drive. A new recording replaces it after confirmation. Existing Terns keep their routes."
			elif w.freight.recording:note="Step out or select Stop to finish. You can resume at the same end after a break.\n\nFinish within 40 m of a powered exchange for Tern service."
			b.row("record","Route recorder",label,note,"Stop" if w.freight.recording else "Replace" if replace else "New drive" if stopped else "Record","Plan drive kit" if w.era()>=3 else "")
			if stopped:
				var gap:float=w.freight.rover.position.distance_to(w.freight.trail.back())
				var reason:String=w.freight.resume_reason(w.freight.trail_id)
				var text:="Continue from the last sample." if w.freight.driving else "Resume here, then board Kestrel to continue."
				text+=" Step out to finish.\n\nResume within %.0f m of the same end. Existing Terns keep their routes."%w.freight.trace.RESUME_RADIUS
				var point:=""
				if reason!="":
					text=reason+". The start and all earlier samples stay in place."
					if recorded:
						point="Mark end"
						text+="\n\nMark the end to guide Kestrel back to the last sample."
				b.row("resume","Resume recording","Drive %02d   ·   %.1f m to end"%[w.freight.trail_id,gap],text,"Resume" if reason=="" else "",point,
					"READY" if reason=="" else "ON HOLD",b.TEXT if reason=="" else b.WARN,{"trail_id":w.freight.trail_id})
			if recorded:
				b.row("inspect_drive","Inspect recording",w.freight.trace.measure(),"Check road clearance and grade. Choose two samples to re-drive the stretch between them.","Inspect")
				var a:Dictionary=w.freight.trail_pin(true)
				var z:Dictionary=w.freight.trail_pin(false)
				var back:bool=w.freight.rover.position.distance_to(z.pos)<=w.freight.rover.position.distance_to(a.pos)
				var selected:int=w.pilot.pin.get("trace",0)
				if selected:back=selected<0
				var forward:="To "+str(z.name)
				var reverse:="To "+str(a.name)
				var desc:="Follow the bends of your last drive. You steer and brake. Change direction here or select either end on the Freight map.\n\nStart    /    %s\nEnd      /    %s"%[a.name,z.name]
				b.row("follow","Follow recording",w.freight.trace.measure(),desc,"Clear route" if selected else reverse if back else forward,forward if back else reverse)
		"transfer":
			var id:int=b.subject()
			var window:Dictionary=w.net.queue_window(id)
			var name:String=w.works.cards[w.works.sites[id].kind].name if id in w.works.sites else "Cargo case"
			if id in w.hab.drawers.holds:name=w.works.site_name(id)+" drawer"
			if id in w.caches:name=Readouts.case_title(w.caches[id])
			var local_hold:bool=id in w.caches or id==w.freight.vehicle or w.net.machines.get(id,{}).get("kind")=="depot"
			if local_hold:name+=" "+Readouts.source_number(w,id)
			if not window.get("gap",{}).is_empty():summary+="   /   Next run needs "+w.goods(window.gap)
			b.heading(name,"Cargo    /    "+summary,["Take","Store"] if not w.caches.has(id) else ["Take"])
			if b.tab==1 and not window.is_empty():
				_queued(b,id,window)
				_relief(b,id,window)
			_stock(b,id if b.tab==0 else 1,1 if b.tab==0 else id)
			if local_hold:_bind_moves(b,id)
			if b.tab==0:_relief(b,id,window)
			if b.tab==0 and local_hold:collect_row(b)
		"inventory","equipment":
			b.heading("Field inventory","Pilot 01    /    "+summary,["Contents","Equipment","Nearby"])
			if b.tab!=0:b.context.erase("drop_confirm")
			if b.tab==0:
				_stock(b,1,0)
				_review_drop(b)
			elif b.tab==1:
				w.return_walk.update(w,true)
				_suit_supply(b,true)
				_suit_supply(b,false)
				b.row("thrust","Flight pack","%.0f / 180 s"%w.pilot.propellant,"Research orbital engineering. Carry up to 90 kg. Refuel within 12 m of a hydrogen tank. Jump climbs, Precision descends. The white mark reserves fuel for landing.","Toggle flight","Refuel")
				b.row("craft","Portable fabricator","Hand tooling","Make basic parts from rock samples.","Fabricate")
				b.row("walk","Return on foot",w.return_walk.summary(),w.return_walk.detail(w),"Mark entrance" if w.return_walk.safe else "Mark landmark")
			else:
				collect_row(b)
				collect_row(b,true)
				for p in w.works.sites.values():
					if p.kind=="bunk":_near(b,p.id,w.works.site_name(p.id)+" drawer",p.pos,false)
					if p.kind=="kestrel" or (p.id in w.net.machines and w.net.machines[p.id].capacity>0):
						_near(b,p.id,w.works.cards[p.kind].name,w.freight.rover.position if p.kind=="kestrel" else p.pos,false)
				for cache in w.caches.values():
					_near(b,cache.id,Readouts.case_title(cache),cache.pos,true)
				b.row("locator","Stock finder","Search other sites","Find stores beyond arm’s reach. Mark a location or open a nearby hold.","Locate cargo")
		"craft":
			b.heading("Fabricator","Portable tools    /    "+summary,["For this job","All recipes","Emergency","Batch"])
			# Default to the useful quantity for the tracked job, rounded to
			# whole runs and capped by what the pack can pay for. One run is
			# still valid; a deliberate adjust replaces this default.
			var goals:=Job.parts(w)
			var available_now:=Job.stock(w)
			# Show the housing's makeable inputs on the same job tab.
			if goals.get("oxy_housing",0)>available_now.get("oxy_housing",0)+Job.pending(w,"oxy_housing"):
				var missing:int=goals.oxy_housing-available_now.get("oxy_housing",0)-Job.pending(w,"oxy_housing")
				Supply.add(goals,w.net.recipes.field_oxy_housing.inputs,missing)
			var todo:=Supply.shortfall(goals,available_now)
			if not b.context.has("n"):b.context.n=_useful_runs(w,b,todo)
			if b.tab==3:
				if w.ops.forge.is_empty() and not w.ops.receipt.is_empty() and w.net.recipes.has(w.ops.receipt.get("key","")):
					# A finished batch is a real row here so Confirm reaches its
					# own destination: Build when the part completes the job,
					# otherwise back to the recipes.
					var rr:Dictionary=w.net.recipes[w.ops.receipt.key]
					var rpart:String=rr.outputs.keys()[0]
					var rn:int=int(w.ops.receipt.get("n",1))
					b.row("receipt",rr.name,"Batch complete","%d of %d runs delivered\n%d added to Pack"%[rn,rn,rn*rr.outputs[rpart]],"Return to Build" if Job.ready(w) else "Return to recipes","","COMPLETE",b.OKAY,{"craft_op":"receipt"})
				elif w.ops.forge.is_empty():b.row("idle","Ready","No batch running","Choose a field process to begin crafting.","")
				else:
					var f:Dictionary=w.ops.forge
					var recipe:Dictionary=w.net.recipes[f.key]
					# Confirm returns to the recipes; cancelling is a separate,
					# deliberate secondary action bound to its own drawn button.
					b.row("batch",recipe.name,"%d remaining"%f.remaining,"Unused inputs\n"+w.goods(f.escrow),"Return to recipes","Cancel batch","CANCEL",b.OKAY,{"craft_op":"cancel"})
				return
			var stock:=Locator.inventory(w,{},"craft")
			var offers:=Locator.offers(w,stock)
			var busy:bool=not w.ops.forge.is_empty()
			var rate:float=w.ops.craft_rate()
			var next_runs:int=1 if not busy and not w.ops.receipt.is_empty() else b.quantity()
			for r in w.net.recipes.values():
				if r.maker!="field" or r.era>w.era():continue
				if b.tab==2 and r.id not in ["field_cell","field_liner","field_cartridge","field_regulator"]:continue
				if b.tab==0 and r.outputs.keys()[0] not in todo and r.id!=w.ops.receipt.get("key","") and r.id!=w.ops.forge.get("key",""):continue
				var cost:={}
				Supply.add(cost,r.inputs,next_runs)
				var missing:=Supply.shortfall(cost,w.pilot.cargo)
				var part:String=r.outputs.keys()[0]
				var active:Dictionary=w.ops.forge
				var in_progress:bool=active.get("key")==r.id
				var count:int=active.get("total",active.remaining) if in_progress else next_runs
				var quantity:int=count*r.outputs[part]
				var seconds:float=r.seconds*count/rate
				var note:="Makes %d    ·    %d run%s"%[quantity,count,"" if count==1 else "s"]
				var desc:=""
				var tag:="%.0f s"%seconds
				if in_progress:
					note="In production    ·    "+note
					desc="Reserved in the tool\n"+w.goods(active.escrow)+"\n\nYour pack keeps room for the finished parts."
					tag="MAKING"
				else:
					if busy:note="Suit busy    ·    "+note
					desc="Ingredients    /    carried and required"
					for ingredient in cost:
						var have:int=w.pilot.cargo.get(ingredient,0)
						desc+="\n%s     %d / %d"%[w.item(ingredient),have,cost[ingredient]]
						if ingredient in missing:desc+="   ·   %d short"%missing[ingredient]
				var needed:int=goals.get(part,0)
				if needed:desc+="\n\nCurrent job    /    %d of %d available"%[available_now.get(part,0),needed]
				var colour:Color=b.OKAY if in_progress or missing.is_empty() else b.WARN
				# Looking for the next mineral is independent of the running job.
				# A busy row can only navigate, never transfer or purchase.
				var op:String="batch" if busy else "make"
				if busy and not in_progress and not missing.is_empty() and missing.keys().all(_can_scan):
					op="scan"
				var bound_n:int=active.get("total",1) if in_progress else next_runs
				var collect:Dictionary={}
				if not busy and not missing.is_empty() and w.ops.receipt.is_empty():
					collect=w.ops.tracked_load(false,false,cost)
					if _claimed(w,collect,stock):collect={"committed":true}
					elif not collect.parts.is_empty():op="collect"
				var details:={"craft_op":op,"n":bound_n,"short":not missing.is_empty(),"missing":missing,"collect":collect,"offers":offers,"needed":needed,"available":available_now.get(part,0)}
				var verb:="Scan" if op=="scan" else "Current batch" if busy else "Collect missing" if op=="collect" else "Fabricate"
				if op in ["scan","make"] and missing and missing.keys().front() in offers:verb="Find stock"
				var choose_input:bool=op!="batch" and (missing.size()>1 or op=="collect")
				b.row(r.id,r.name,note,desc,verb,"Choose input" if choose_input else "",tag,colour,details)

static func _can_scan(part:String)->bool:
	return part in ["ore","basalt","silica"]

# Recipe navigation never starts production or changes the player's pinned plan.
func ingredient(b,id:String,explicit_method:=false)->void:
	var k:=id.get_slice("/",1)
	var part:=id.get_slice("/",2)
	if id.begins_with("ingredient/strip/"):
		var to:int=id.get_slice("/",2).to_int()
		if b.page=="craft" and b.tab!=3 and to>=0 and to<b.rows.size():b.choose(to)
		return
	var e:Dictionary=b.current()
	if b.page!="craft" or b.tab==3 or e.get("id","")!=k or not b.w.ops.receipt.is_empty():return
	if not b.w.ops.forge.is_empty() and (e.details.get("craft_op")!="scan" or b.w.ops.forge.key==k or not _can_scan(part)):return
	var cost:={}
	Supply.add(cost,b.w.net.recipes[k].inputs,b.quantity())
	var short:=Supply.shortfall(cost,b.w.pilot.cargo)
	if short!=e.details.get("missing",{}) or not short.has(part) or b.quantity()!=e.details.n:
		b.rebuild()
		b.tip("Ingredients changed. Review the recipe.")
		return
	if not explicit_method and e.details.offers.has(part):
		Locator.find(b,part,short[part],"craft",k)
	elif _can_scan(part):
		b.w.scan_for_recipe(part,k)
	else:
		var method:=Job.recipe(b.w,part)
		if method!="":b.w.open_recipe(method,true)
		else:b.child("catalog",{"output":part})

static func _useful_runs(w,b,todo:Dictionary)->int:
	var list:Array=[]
	for r in w.net.recipes.values():
		if r.maker!="field" or r.era>w.era():continue
		if b.tab==2 and r.id not in ["field_cell","field_liner","field_cartridge","field_regulator"]:continue
		if b.tab==0 and r.outputs.keys()[0] not in todo and r.id!=w.ops.receipt.get("key","") and r.id!=w.ops.forge.get("key",""):continue
		list.append(r)
	if list.is_empty():return 1
	var r:Dictionary=list[clampi(b.selected,0,list.size()-1)]
	var part:String=r.outputs.keys()[0]
	var per:int=r.outputs[part]
	var outstanding:int=todo.get(part,0)
	if outstanding<=0:return 1
	var afford:int=100
	for k in r.inputs:afford=mini(afford,int(w.pilot.cargo.get(k,0)/r.inputs[k]))
	if afford<1:return 1
	return clampi(mini(afford,int(ceil(float(outstanding)/float(per)))),1,100)

func invoke(b,k:String,aux:bool)->void:
	var w:Node=b.w
	if b.page=="vehicle":
		if b.context.has("drive_review"):
			Drive.invoke(b,k,aux)
			return
		if b.context.has("trip_cargo"):
			Drive.transfer(b,k,aux)
			return
		if k=="trip":
			b.child("vehicle",{"id":w.freight.vehicle,"trip_cargo":true})
			return
		if k=="inspect_drive":
			Drive.inspect(b)
			return
	if b.page in ["drain","decant"]:
		if aux:return
		var id:int=b.subject()
		var note:=""
		if k=="discard":note=w.ops.drain(b.context.quote)
		elif k.begins_with("tank/"):note=w.ops.recover_fluid(b.current().details.quote)
		b.back()
		if id not in w.caches and id not in w.net.machines:
			if b.page=="transfer" and b.subject()==id:
				b.query=""
				b.back()
		if note!="":
			if b.visible:b.tip(note)
			else:w.report("Field kit",note)
		return
	if k!="record" or aux:b.context.erase("replace_trail")
	if k!="keel" or aux:b.context.erase("keel")
	if b.page=="craft":
		var bound:Dictionary=b.current().get("details",{})
		var op:String=bound.get("craft_op","")
		if aux and b.tab==3:
			# Deliberate cancellation from the batch view only.
			if w.ops.forge.is_empty():b.tip("No batch running")
			else:
				w.ops.cancel_craft()
				b.tip("Unused inputs returned")
			return
		if not w.ops.receipt.is_empty():
			# A receipt owns Confirm: confirming reviews it and never spends.
			# A single component cannot authorise placement of a whole kit.
			var done:=Job.ready(w)
			var was_batch:bool=b.tab==3
			w.ops.receipt={}
			b.context.erase("n")
			if done:b.WorkOrder.inspect_design(b,Job.project(w))
			elif was_batch:
				# "Return to recipes" really switches tabs.
				b.tab=0
				b.rebuild(false)
			else:b.rebuild(false)
			return
		if k=="batch":
			if w.ops.forge.is_empty():b.tip("Batch complete")
			else:
				for i in 4:
					if b.tab==0:break
					b.change_tab(-1)
		elif k=="cancel":
			if w.ops.forge.is_empty():b.tip("No batch running")
			else:
				w.ops.cancel_craft()
				b.tip("Unused inputs returned")
		elif aux:
			var options:Array=bound.get("missing",{}).keys()
			if options.is_empty():return
			var last:int=b.context.get("ingredient_index",0) if b.context.get("input_recipe","")==k else 0
			var focus:int=posmod(last+1,options.size()+(1 if op=="collect" else 0))
			b.context.ingredient_index=focus
			b.context.input_recipe=k
			b.queue_redraw()
		elif op=="batch" or (op=="" and not w.ops.forge.is_empty()):
			# The drawn control names the running batch. It can open that
			# batch view but must never become a fresh paid run, even if the
			# batch finished between the draw and the activation.
			if w.ops.forge.is_empty():
				b.tip("Batch complete")
				b.rebuild(false)
			else:
				for i in 4:
					if b.tab==3:break
					b.change_tab(1)
		elif op in ["scan","collect","make"] and bound.get("short",false):
			var options:Array=bound.missing.keys()
			var pick:int=b.context.get("ingredient_index",0) if b.context.get("input_recipe","")==k else 0
			pick=posmod(pick,options.size()+(1 if op=="collect" else 0))
			if op=="collect" and pick==0:
				if int(bound.n)!=b.quantity() or not w.ops.forge.is_empty():
					b.tip("Batch changed. Review the ingredients.")
				else:
					b.tip(_collect(w,bound.collect))
			else:
				pick-=1 if op=="collect" else 0
				if pick>=0 and pick<options.size():ingredient(b,"ingredient/"+k+"/"+str(options[pick]))
				else:b.tip("Ingredients changed. Review the recipe.")
		elif op=="make":
			if not w.ops.forge.is_empty():
				b.tip("Fabricator busy")
				for i in 4:
					if b.tab==3:break
					b.change_tab(1)
			elif int(bound.get("n",-1))!=b.quantity():
				b.tip("Supply changed. Review the amount.")
				b.rebuild(false)
			else:b.tip(w.ops.craft(k,b.quantity()))
		else:
			# No operation was bound to the visible row: never spend.
			b.tip("Choose the recipe again.")
		return
	if k.begins_with("near/"):
		var id:=int(k.substr(5))
		if b.current().get("id")!=k or not w.ops.within_reach(id):
			b.tip("Hold unavailable. Review nearby cargo.")
			return
		b.child("transfer",{"id":id})
		return
	if k=="locator":
		b.child("locator")
		return
	if k.begins_with("stack/"):
		if b.current().get("id")!=k:
			b.context.erase("drop_confirm")
			b.tip("Selection changed. Review the stack.")
			return
		var item:=k.substr(6)
		if not aux and b.page=="transfer" and b.current().details.has("batch"):
			_visit_batch(b,item,b.current().details)
			return
		if not aux and b.current().get("intake",0)>0:
			b.child("intake",{"id":b.subject(),"item":item,"n":b.current().intake})
			return
		if not aux and b.page=="transfer" and b.tab==0 and b.subject() in w.caches and w.net.items[item].fluid:
			var options:Array=w.ops.recovery_options(b.subject(),item,b.quantity())
			b.child("decant",{"id":b.subject(),"key":item,"options":options})
			return
		if aux and b.page=="transfer" and b.tab==0 and w.net.items[item].fluid:
			var quote:Dictionary=w.ops.drain_quote(b.subject(),item,b.quantity())
			if quote.is_empty():b.tip("Stand by the cargo and check its stock")
			else:b.child("drain",{"id":b.subject(),"quote":quote})
			return
		if b.page=="inventory":
			var bound:Dictionary=b.current().details
			if not aux:
				b.context.erase("drop_confirm")
				if item in w.pilot.FOOD or item in ["tank_mk2","tank_mk3","oxygen_pack"]:
					if w.pilot.cargo.get(item,0)!=bound.stock:b.tip("Inventory changed. Review the stack.")
					elif b.current().get("disabled",false):b.tip(b.current().verb)
					elif item in w.pilot.FOOD:b.tip(w.survival.eat(item))
					else:b.tip(w.survival.equip(item))
				elif bound.recipe!="":b.w.open_recipe(bound.recipe,true)
				else:b.manifest.control(b,"use_index")
				return
			var n:int=w.pilot.cargo.get(item,0)
			if b.current().aux=="" or bound.stock!=n or bound.amount!=mini(b.quantity(),n):
				b.context.erase("drop_confirm")
				b.tip("Stack changed. Check the quantity.")
				return
			var stamp:=_drop_stamp(b,item,n)
			if b.context.get("drop_confirm",{})!=stamp or not b.current().aux.begins_with("Confirm"):
				b.context.drop_confirm=stamp
				var left:int=n-bound.amount
				var note:="Drop %s × %d? %d left in pack."%[w.item(item),bound.amount,left]
				if left<bound.goal:note+=" Job needs %d."%bound.goal
				b.tip(note)
			else:
				b.context.erase("drop_confirm")
				b.tip(w.ops.drop(item,bound.amount))
		elif aux or b.current().verb=="Plan parts":b.child("plan",{"item":item})
		else:_move(b,item)
		return
	if not aux and k in ["cell","gas","health"] and b.current().get("disabled",false):
		b.tip(b.current().verb)
		return
	match k:
		"collect","stow":
			if aux:b.child("locator")
			elif b.current().details.has("wanted"):
				var suggestion:Dictionary=b.current().details
				if suggestion.wanted.size()==1:Locator.find(b,suggestion.key,suggestion.wanted[suggestion.key],"pack")
				else:b.child("locator",{"wanted":suggestion.wanted})
			else:
				var message:String=_collect(w,b.current().get("quote",{}))
				if b.page=="transfer" and b.subject() not in w.caches and b.subject() not in w.works.sites:b.back()
				b.tip(message)
		"make_room":b.tip(w.ops.relieve(b.current().get("quote",{})))
		"supply","supply_next":
			var order:int=b.current().get("order",0)
			if aux or b.current().verb=="Check sources":b.child("inputs",{"id":b.subject(),"order":order})
			else:b.tip(w.ops.load_queue(b.subject(),order))
		"board":
			b.close()
			if w.freight.driving:w.freight.leave()
			else:w.freight.board(w.freight.vehicle)
		"cargo":b.child("transfer",{"id":w.freight.vehicle})
		"record":
			if aux and w.era()>=3:b.child("plan",{"item":"hauler","n":1})
			elif not w.freight.recording and not w.freight.trail.is_empty() and b.context.get("replace_trail",-1)!=w.freight.trail_id:
				b.context.replace_trail=w.freight.trail_id
				b.tip("Select Replace to erase the recorded drive")
			else:
				w.freight.record()
				b.close()
		"resume":
			var serial:int=b.current().details.get("trail_id",-1)
			if aux:
				if serial==w.freight.trail_id and w.freight.has_recording():
					w.pilot.pin=w.freight.trail_pin(false)
					b.tip("Marked   /   "+w.pilot.pin.name)
				return
			var result:String=w.freight.resume_recording(serial)
			if result!="":b.tip(result)
			else:b.close()
		"follow":
			if not w.freight.has_recording():return
			var pin:Dictionary=w.pilot.pin
			if pin.has("trace") and not aux:
				w.pilot.pin={}
				b.tip("Route cleared")
				return
			var path:Array=w.freight.trail
			var point:Vector3=w.freight.rover.position
			var back:bool=point.distance_to(path.back())<=point.distance_to(path.front())
			if pin.has("trace"):back=pin.trace<0
			w.pilot.pin=w.freight.trail_pin(back!=aux)
			b.tip("Following   /   "+w.pilot.pin.name)
		"charge":b.tip(w.freight.fit_cell())
		"dock":w.freight.use_reserve=not w.freight.use_reserve
		"upgrade":b.tip(w.freight.fit_suspension())
		"carrier":
			if aux:b.child("plan",{"item":"chassis","n":1})
			else:b.tip(w.freight.change_carrier())
		"keel":
			var rock:Dictionary=w.ops.keel_rock()
			if rock.is_empty():b.tip("No boulder supporting the jacks")
			elif b.context.get("keel")!=rock.id:
				b.context.keel=rock.id
				b.tip("Confirm to split the rock under Kestrel")
			else:
				var result:String=w.ops.cut_keel(rock.id)
				b.context.erase("keel")
				if result.begins_with("Boulder split"):b.finish(result)
				else:b.tip(result)
		"jacks":
			var reason:String=w.freight.recover()
			if reason!="":b.tip(reason)
			elif w.freight.swing.active:b.finish("Lifting Kestrel · inspect to hold or cancel")
			elif w.freight.rover.jacked:b.finish("Jacks deployed · board and drive straight clear")
			else:b.finish("Kestrel upright")
		"jack_cycle":
			if not w.freight.swing.active:return
			w.freight.control_jacks(aux)
			if aux:b.finish("Retracting jacks" if w.freight.swing.returning else "Continuing lift")
		"craft":b.child("craft")
		"walk":
			w.return_walk.mark(w)
			b.close()
		"cell":
			if w.pilot.charge>.999:b.tip("Cell at capacity")
			elif w.pilot.consume("cell",1):w.pilot.charge=1.
			else:b.tip("Need an emergency cell")
		"health":
			var food:String=b.current().details.get("food","")
			if food=="":b.child("locator",{"item":"ration"})
			elif food!=_meal(w):b.tip("Supplies changed   ·   Review your pack")
			else:b.tip(w.survival.eat(food))
		"gas":
			if aux:
				if w.pilot.tank<2 and w.era()>=2+w.pilot.tank*2:w.open_recipe("field_tank_mk%d"%(w.pilot.tank+2),true)
			elif b.current().verb=="Release reserve":b.tip(w.survival.use_reserve(b.current().details.gain))
			elif b.current().verb=="Fit cartridge":b.tip(w.survival.equip("oxygen_pack"))
			elif b.current().verb in ["Mark refill","Mark valve"]:
				if w.return_walk.mark_refill(w,b.current().details.refill):b.close()
				else:b.tip("Supply changed   ·   Check the new route")
			elif b.current().verb=="Mark shelter":
				var target:int=b.current().details.shelter
				w.return_walk.update(w,true)
				if not w.return_walk.safe or w.return_walk.id!=target:b.tip("Shelter changed   ·   Check the new route")
				else:
					w.return_walk.mark(w)
					b.close()
			else:
				b.close()
				w.pilot.preferred="frost"
				w.wheel.seam=false
				w.scan()
		"thrust":
			if aux:b.tip(w.ops.fuel())
			else:
				b.close()
				w.tool_command("jet")
