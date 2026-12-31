extends RefCounted
const TradePanel:=preload("res://scripts/frontier/orbit/trade_panel.gd")
const Holds:=preload("res://scripts/frontier/industry/holds.gd")
const Job:=preload("res://scripts/frontier/sim/field_job.gd")
const OrderTree:=preload("res://scripts/frontier/ui/order_tree.gd")
const Staging:=preload("res://scripts/frontier/industry/parts_staging.gd")
const ProcessSheet:=preload("res://scripts/frontier/ui/process_sheet.gd")
var chain:=OrderTree.new()
const Check:=preload("res://scripts/frontier/ui/machine_check.gd")
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const Workshop:=preload("res://scripts/frontier/ui/workshop.gd")
const Packing:=preload("res://scripts/frontier/ui/packing.gd")
const Operator:=preload("res://scripts/frontier/dig/operator.gd")
const ControlPanel:=preload("res://scripts/frontier/ui/load_control.gd")
const IndustryPanel:=preload("res://scripts/frontier/ui/industry_panel.gd")
const PressureDesk:=preload("res://scripts/frontier/ui/refit_sheet.gd")
const RoomDesk:=preload("res://scripts/frontier/ui/room_desk.gd")
const Relay:=preload("res://scripts/frontier/ui/relay_sheet.gd")
const Capacity:=preload("res://scripts/frontier/ui/line_capacity.gd")
const Trace:=preload("res://scripts/frontier/industry/input_trace.gd")
const CrewSupport:=preload("res://scripts/frontier/ui/crew_support.gd")
const COLOURS:=["Orange","Marine","Ice","Amber","Lilac","Ivory","Graphite"]

func _station(w:Node,key:String)->String:return w.net.cards.get(key,{}).get("name","Field fabricator")

func _recipe(b,r:Dictionary)->void:
	var w:Node=b.w
	var note:=_station(w,r.maker)+"    /    %.1f s"%r.seconds
	var desc:String="Input   /   "+(w.goods(r.inputs) if not r.inputs.is_empty() else "Geological seam")+"\n\nOutput   /   "+w.goods(r.outputs)
	desc+="\n\n%.2f cycles/min    ·    %.2f kW"%[60./r.seconds,r.kw]
	if r.alternate:desc+="\nRecovered field method"
	var known:bool=w.sandbox or (r.era<=w.era() and (not r.alternate or w.net.learned.has(r.id)))
	b.row(r.id,r.name,note,desc,"Plan output" if known else "View requirements","","ERA %02d"%(r.era+1),b.OKAY if known else b.WARN)

func _extraction(w:Node,m:Dictionary)->String:
	var interval:float=w.net.cycle_seconds(m)
	if interval<=0.:return "Select an extraction method."
	var batch:int=w.net.recipes[m.recipe].outputs.get(m.ore,0)
	var units:int=m.stock.get(m.ore,0)
	var lines:="%s   /   %03d\n%d every %.1f s at %d%% speed\n%.2f per minute with a clear outlet"%[w.item(m.ore),m.id,batch,interval,m.pace,batch*60./interval]
	lines+="\n\nOutput    %d / %d\nPower    %.2f kW"%[units,m.capacity,m.kw]
	if m.status=="Output blocked":lines+="\n\nCollect the stock or clear the outgoing belt."
	return lines

func _calibration(b,m:Dictionary,key:String)->void:
	var w:Node=b.w
	var resonant:=key=="crystal"
	var level:int=m.boost if resonant else m.recovery
	var recipe:Dictionary=w.net.recipes[m.recipe]
	var label:="Resonant calibration" if resonant else "Refractory recovery"
	var eligible:bool=resonant or recipe.waste_kg>0.
	var available:int=w.pilot.cargo.get(key,0)
	var note:="%d / 3 fitted    ·    %d in pack"%[level,available]
	var lines:String=recipe.name+"\n"
	if resonant:
		lines+="The drive runs faster at the cost of extra power and heat. Rates include the current speed setting.\n"
	elif eligible:
		var product:String=recipe.outputs.keys()[0]
		lines+="%.2f kg waste per cycle. Each inclusion reclaims a quarter and adds 15%% drive power.\n"%recipe.waste_kg
		lines+="%.2f / %.2f kg towards %s. Up to one extra per cycle.\n"%[m.residue.get(m.recipe,0.)+m.recovered_share*recipe.waste_kg,w.net.items[product].kg,w.item(product)]
	else:
		lines+="No recoverable waste in this recipe. The separator is idle. Select another process before fitting an inclusion.\n"
	if eligible:
		var trial:=m.duplicate()
		for i in 4:
			if resonant:trial.boost=i
			else:trial.recovery=i
			var output:="%.1f s"%w.net.cycle_seconds(trial) if resonant else "%.2f kg"%(.25*i*recipe.waste_kg)
			lines+="\n%s  %d fitted    /    %s per cycle    /    %.2f kW"%["›" if level==i else " ",i,output,w.net.process_kw(trial)]
	var fitted:Array=w.ops._part_ids.get(m.id,{}).get(key,[])
	if not fitted.is_empty():lines+="\n\nRecover returns "+str(fitted.back()).replace("_"," ")+" to your pack."
	var action:="Install" if available and level<3 and eligible else "Finds"
	b.row(key,label,note,lines,action,"Recover" if level else "")

func _removal_row(b,id:int)->void:
	var w:Node=b.w
	var plan:Dictionary=w.works.salvage_plan([id])
	var line:bool=b.page=="line"
	if plan.error:
		b.row("remove","Disconnect" if line else "Dismantle","Keep installed",plan.error,"","","BLOCKED",b.WARN)
		return
	var armed:bool=b.context.get("reviewed")==plan
	var rows:=PackedStringArray()
	for entry in b.Change.recovery_rows(w,plan):rows.append("%s    %s"%entry)
	var details:="\n".join(rows)
	if line:
		details+="\n\nDelivered items stay at the receiver."
		b.row("remove","Disconnect","Refund materials",details,"Confirm" if armed else "Review")
		return
	var p:Dictionary=w.works.sites[id]
	var note:="Recover local materials"
	var vent:bool=b.Change.air_loss(plan)
	if p.kind=="oxy_station":
		note="Release shallow ice"
		details="Probe seated on shallow ice. Removing it stops suit fills and water delivery to connected homes.\n\n"+details
	if vent:
		note="Hull breach" if plan.pressure.has("breach") else "Remaining air will vent"
	elif p.kind=="hearth" and plan.stock.has("cartridge"):
		note="Recover a full cartridge"
		details="Hearth can bottle %.0f units of air.\n\n"%w.hab.START_AIR+details
	elif p.kind in ["digger","bore"] and p.id in w.net.machines:
		var ore:String=w.net.machines[p.id].ore
		var goal:Dictionary=b.haul.extraction(w,ore)
		if goal and goal.left:
			note="%s   ·   %d to extract"%[w.item(ore),goal.left]
			details="Era %02d   /   %d of %d extracted. Only machine output counts. Dismantling keeps your progress.\n\n"%[goal.stage+1,goal.made,goal.target]+details
	var action:="Dismantle"
	if armed:action="Confirm removal"
	elif b.Change.needs_review(plan) or b.context.has("reviewed"):action="Review removal"
	b.row("remove","Dismantle",note,details,action,"","AIR LOSS" if vent else "",b.WARN if vent else b.TEXT)

func _control(b,id:int)->void:
	var w:Node=b.w
	if not id in w.works.sites:return
	var p:Dictionary=w.works.sites[id]
	var card:Dictionary=w.works.cards[p.kind]
	b.heading(w.works.site_name(id),card.name+"   /   %03d"%id,["Operation","Network","Service"],false)
	var m:Dictionary=w.net.machines.get(id,{})
	var hab:bool=id in w.hab.pieces
	if b.tab==1:
		if hab and m.is_empty():RoomDesk.network(b,p)
		if m.get("kind","") in ["tank","manifold","pump"]:preload("res://scripts/frontier/ui/life_panel.gd").valves(b,id)
		if not m.is_empty():
			b.row("connect","Route a connection","Power and materials","Select a network type. The first compatible port will be the source.","Connect")
			if p.get("services",[]):
				b.row("services","Service ports","Blueprint connections","Choose external machines and confirm the connection cost.","Reconnect")
			b.row("forecast","Power outlook","Generation, losses and reserves",_forecast(w,id),"All grids")
			Check.row(b,m)
		for link in w.net.links.values():
			if link.a!=id and link.b!=id:continue
			var other:int=link.b if link.a==id else link.a
			var label:String=w.works.site_name(other)
			b.row("line/"+str(link.id),label,"To" if link.a==id else "From",_stats(w,link),"Inspect line","",link.kind.to_upper())
		return
	if b.tab==2:
		if hab:PressureDesk.station(b,p)
		if not m.is_empty():
			if id in w.works.timers:
				b.row("toggle","Breaker","Commissioning   ·   %.0f s"%ceil(w.works.timers[id]),"The breaker closes automatically when commissioning completes.","")
			else:
				b.row("toggle","Breaker","Closed" if m.enabled else "Open","Isolate the machine from the supply. The physical wiring remains.","Switch off" if m.enabled else "Switch on")
			var sequence:="Priority 0 goes first. Priority 3 is the first to lose power in a shortage."
			if m.get("power_floor",0)>0:sequence="Within the automatic loads, 0 goes first and 3 goes last. Normal loads and cabin backup charging always go before them."
			b.row("priority","Grid priority","Level "+str(m.priority),sequence,"Cycle")
			if m.kind in ControlPanel.Rules.APPLIES:
				b.row("rules","Automatic loads",ControlPanel.label(m),"Set a limit on battery use or run on surplus power. Heat guard pauses a hot drive and restarts it after cooling. Both controls keep the current batch.","Set rules")
			if m.recipe!="":
				var meter:Dictionary=w.net.meter_reading(m.id)
				b.row("instrument","Production meter","%.2f / min   ·   rated %.2f"%[meter.rate,meter.rated],"Inspect the last minute of measured production, heat and material losses. Set stock rules or run a five-minute trial.","Inspect")
				var duty:Dictionary=w.net.drive_estimate(m)
				var drive:="%.1f s per run   ·   %.3f kWh before losses\nCurrent temperature   %.1f °C\n"%[duty.seconds,duty.kwh,m.heat]
				for pct in w.net.SPEEDS:
					var row:Dictionary=w.net.drive_estimate(m,"",pct)
					drive+="\n%s  %d%%    /    %.2f kW    /    %.1f °C%s"%["›" if pct==m.pace else " ",pct,row.kw,row.heat,"    TRIP" if row.trip else ""]
				drive+="\n\nSteady temperature with current radiators and no coolant. Trips at 90 °C. Slowing saves peak power but costs more per run. Progress is kept."
				b.row("pace","Drive speed","%.2f kW when running"%w.net.process_kw(m),drive,"Slower","Faster" if m.pace<100 else "","%d%%"%m.pace,b.TEXT,{"minimum":m.pace==25})
				_calibration(b,m,"crystal")
				_calibration(b,m,"inclusion")
			TradePanel.fitting(b,m)
		if w.era()>=3 and w.get("districts") and w.districts.can_assign(id):
			b.row("jurisdiction","Crew district",w.districts.name(w.districts.owner(id)),b.DistrictPanel.ASSIGN,"Review")
		_removal_row(b,id)
		_identify(b,p,hab)
		return
	if Holds.owns(m):
		_storage(b,m)
		return
	if p.kind=="roadheader":
		Operator.station(b,m)
		return
	if hab:
		if p.kind=="sign":
			_identify(b,p,true)
			return
		PressureDesk.station(b,p)
		if PressureDesk.Refit.eligible(p.kind) and not card.rated:return
		var info:Dictionary=w.hab.inspect(id)
		if w.commission.pending.has(id):
			var test:Dictionary=w.commission.hint(id)
			var near:bool=w.commission.at_ramp(id)
			b.row("seal",test.message,"H01   /   Ramp console",test.detail+"\n\nThe liner, regulator and air cartridge are part of the kit. Complete installation at the exterior ramp.","Operate" if near and test.enabled else ("Return to ramp" if near else "Mark ramp"))
			b.row("pressure","Pressure test",info.status,"Volume    %.0f m³\nFill    %.0f%%\nLaunch reserve    %.2f kWh\nBackup    %.2f kWh"%[info.volume,info.pressure*100.,w.commission.flight_kj/3600.,w.hab.state[id].charge/3600.],"")
			return
		if p.kind=="hearth":
			b.row("life","Life support",w.survival.home_status(id),"Check the water feed, oxygen production, power tests and respawn status.","Inspect","","",b.OKAY if w.survival.usable(id) else b.WARN)
		if info.commissioned:RoomDesk.populate(b,p,info)
		var status:String="Volume    %.0f m³     /     Air    %.1f\nReserve    %.1f    /    Capacity    %.1f\nShortfall    %.1f    /    Charge    %.2f kWh\nCirculation    %.2f kW    /    %.1f °C\nOxygen    %.1f%%    /    CO₂    %.0f ppm"%[info.volume,info.air,info.reserve,info.capacity,info.deficit,info.charge,info.kw,info.temperature,info.oxygen*100,info.co2*1000000]
		b.row("hull","Atmosphere",info.status,status,"Track leak" if info.leak is Vector3 else "","",("%.0f%%"%(info.pressure*100)),b.OKAY if info.commissioned else b.WARN)
		if p.kind=="hearth" and info.commissioned:
			if not w.sandbox and w.career.era>0:
				b.row("work_order","Work order",w.career.name_for(),w.career.advice(w),"Open Orders")
			if not w.actor.comfortable:
				b.row("ramp","Airlock entrance","Follow the ramp to cycle the lock.","Mark the foot of the entrance ramp. Walk up to the hatch to cycle it.","Mark ramp")
			b.row("shift","Shift clock","Check sunlight and advance time","Your factory continues to run. Forecast hazards, power cuts and low air can stop a shift.","View forecast")
		if not info.commissioned:RoomDesk.populate(b,p,info)
		var service:bool=(p.kind in PressureDesk.Refit.Kit.DOCKS or p.kind=="airlock") and w.hab.owners.get(id,0)<0 and w.hab._source(id)!=0
		if p.kind in ["hearth","air_plant"] or service:
			var held:bool=p.kind!="hearth" and PressureDesk.recovery_row(b,id)
			if not held:_air_row(b,id,info)
			b.row("cell","Backup power","Portable cell","Connect to external power or use an emergency cell to restore stored energy.","Fit cell")
			if p.kind=="hearth" and not w.sandbox and not w.career.outstanding().is_empty():
				b.row("hand","Hand over goods","Programme deliveries",w.goods(w.career.outstanding()),"Review")
		b.row("research","Settlement research","Home functions",", ".join(info.rooms),"Research")
	elif not m.is_empty():
		var info:Dictionary=w.net.inspect(id)
		var summary:="Drawing %.2f kW    /    %.1f °C"%[m.kw if m.powered else 0.,m.heat]
		if m.recipe!="":summary+="    /    %.1f%% complete"%(m.progress*100.)
		if m.kind=="oxy_station":
			summary+="\nShallow ice tapped    /    "+w.net.Life.melt_note(m)
			summary+="\n\nWater leaves by hose. No cargo needed."
		elif m.capacity>0:summary+="\nStock    "+w.goods(m.stock)
		if not info.demand.is_empty():summary+="\n\nDemand / min    "+w.goods(info.demand)+"\nReceived / min    "+w.goods(info.delivered)
		if not info.output.is_empty():summary+="\nPotential / min    "+w.goods(info.output)
		if m.recipe!="" and m.pace!=100:summary+="\nDrive speed    %d%%"%m.pace
		if p.kind=="cold" and not w.sandbox and w.career.era==6:
			var duty:Dictionary=w.net.cold_reading(m)
			var trial:String="Grid %03d   /   75 kW trial\n"%duty.grid+duty.note
			if duty.reason=="Ridge shadow":
				var light:String=w.daylight.explain(w,id)
				trial+="\n"+light.trim_prefix("Ridge shadow   ")
			summary=trial+"\n\n"+summary
		var pause:Dictionary=b.DistrictPanel.site_pause(w,id)
		var held:bool=m.get("hold_reason","")!="" and pause.is_empty()
		if pause:
			summary=pause.text+"\n\n"+summary
		elif held:
			summary="Automatic pause    /    Service → Automatic loads\n"+summary
		elif m.recipe!="" and m.enabled and not m.powered and not m.tripped:
			summary+="\n\nSee Network → Power outlook. Reduce demand under Service → Drive speed."
		var recipe:String=w.net.recipes[m.recipe].name if m.recipe!="" else card.name
		preload("res://scripts/frontier/ui/utility_sheet.gd").show(b,m)
		var active:bool=not w.net.options(id,w.era(),w.sandbox).is_empty()
		if not m.jobs.is_empty():
			var jobs:="1 order" if m.jobs.size()==1 else "%d orders"%m.jobs.size()
			var left:="1 run" if m.jobs[0].remaining==1 else "%d runs"%m.jobs[0].remaining
			summary=jobs+"    /    "+left+" left on this order\n"+summary
		if p.kind in w.net.Grid.SOURCES or p.kind in w.net.Grid.STORAGE or p.kind=="fuel_cell":
			b.power.station(b,m)
		else:
			var drive_badge:="HELD" if pause or held else "ON" if m.powered else "OFF"
			b.row("config",recipe,m.status,summary,"Recipes and orders" if active else "Inspect power","Crew watch" if pause else "",drive_badge,b.WARN if pause else b.OKAY if m.powered else b.TEXT if held else b.WARN,pause)
		if held:b.row("rules","Automatic loads",ControlPanel.label(m),"The drive resumes automatically when conditions allow. Use Normal supply to permit backup power or turn off the heat guard to stop automatic cooling pauses.","Set rules")
		if m.kind=="oxy_station":
			# This is a fluid-only outlet. The dry-goods exchange has no
			# meaningful operation here. Take the operator back to the valve.
			var service:Dictionary=w.net.life_reading(id)
			b.row("life","Water outlet",service.melt,"One unit of water melts every 30 seconds under grid power. The hose carries it to Hearth automatically. The front valve fills your suit.","Inspect")
		elif m.capacity>0:
			var hold:Dictionary=w.net.manual_buffer(id)
			var space:="%d stored    /    %d free"%[hold.stored,hold.free]
			if hold.processing or hold.incoming:space+="    /    %d reserved"%(hold.processing+hold.incoming)
			var contents:String="Storage    %d slots\nCurrent batch    %d    /    In transit    %d\n\nIn storage    "%[hold.capacity,hold.processing,hold.incoming]+w.goods(m.stock)
			b.row("cargo","Cargo access",space,contents,"Transfer")
		if not info.demand.is_empty():
			var cycle:=Trace.cycle(w.net,m)
			var label:="Inputs in buffer"
			if cycle.complete:label="Order complete"
			elif cycle.paid:label="Inputs in current batch"
			elif not cycle.gap.is_empty():label="Needs "+w.goods(cycle.gap)
			elif not cycle.pending.is_empty():label="In transit"
			var note:String=label
			if not cycle.pending.is_empty():note+="\nOn the way    /    "+w.goods(cycle.pending)
			b.row("trace","Trace inputs",label,note+"\n\nCheck each ingredient, then mark a supplier or blockage on the visor.","Trace supply")
		if p.kind in ["digger","bore"]:b.haul.link(b,m.ore)
		if p.kind=="depot":
			var percent:=roundi(100.*info.used/m.capacity)
			b.row("limits","Intake limits","%d / %d parcels   ·   %d restricted"%[info.used,m.capacity,m.limits.size()],"Keep room for other materials by limiting frequent deliveries. Existing stock stays in storage and cargo already travelling can still arrive.","Set limits","","%d%% full"%percent,b.WARN if percent>=85 else b.TEXT)
			if not w.sandbox and not w.career.outstanding().is_empty():b.row("hand","Programme stock","Hand over requested items",w.goods(w.career.outstanding()),"Review")
		if p.kind=="mast":Relay.row(b,id,true)
		if p.kind=="tank":b.row("fuel","Flight pack","Hydrogen","Fill your EVA pack with up to six batches of hydrogen.","Refuel")
		if p.kind=="battery":
			var qty:int=w.pilot.cargo.get("cell",0)
			var note:="%.2f / 1.40 kWh   ·   %d cell%s carried"%[m.charge,qty,"" if qty==1 else "s"]
			b.row("prime","Emergency input",note,"Transfer one portable cell to the bank for 0.94 kWh. The coupler needs that much free capacity. The bank supplies up to 6 kW. Isolate nonessential loads if needed.","Fit one cell")
	if not m.is_empty():b.row("connect","Add a connection","Power and freight","Pay for wiring from your pack and local stock.","Connect")
	b.row("pin","Pin on visor","Navigation",_extraction(w,m) if p.kind in ["digger","bore"] else card.description,"Mark")

func _forecast(w:Node,id:int)->String:
	var f:Dictionary=w.net.forecast(id,180.,w.sunlight)
	if f.is_empty():return "Waiting for the next grid dispatch"
	var sky:String=w.daylight.explain(w,id)
	var weather:String="Particle storm now" if f.event_in==0 else "Particle storm in "+w.daylight.time_text(f.event_in)
	var reserve:String="stable" if f.outage_in<0 else w.daylight.time_text(f.outage_in)
	var bus:Dictionary=w.net.grid.networks[w.net.machines[id].bus]
	var d:Dictionary=w.net.grid.recovery(w.net,bus,w.pilot.cargo.get("cell",0))
	var backup:String="Storage   %.2f / %.2f kWh"%[d.stored,d.capacity]
	if f.capacity==0. and w.works.sites[id].kind=="hearth":
		backup="Cabin backup   %.2f kWh"%w.hab.inspect(id).charge
		if bus.members.size()==1:backup+="   ·   fit a cell or wire external power"
	elif f.capacity==0.:backup="No reserve storage"
	else:
		if f.shed.is_empty():backup+="   ·   "+reserve
		backup+="\nBank draw   %.2f / %.2f kW now   ·   %.2f kW rated"%[d.draw,f.discharge,d.rating]
	if bus.bank_in>.001 or f.accessory>.001:backup+="\nCharging   %.2f kW banks   ·   %.2f kW auxiliary"%[bus.bank_in,f.accessory]
	backup+="\nGrid headroom   %+.2f kW before optional charging"%d.margin
	if d.shed!="" and not (f.capacity==0. and w.works.sites[id].kind=="hearth" and bus.members.size()==1):
		backup+="\n\n"+d.shed+"   ·   Service → Priority 0 served first\n"+d.action+"\n"+d.note
	return "%s\n%s   ·   18%% output for 90 s\n\nGeneration    %.2f kW   /   +3 min    %.2f kW\nLoad   %.2f kW    Served   %.2f kW\n%s\nLoss    %.2f kW    Heat margin    %.1f °C"%[sky,weather,f.generation,f.projected,f.request,f.served,backup,f.loss,f.thermal_margin]

func _stats(w:Node,l:Dictionary)->String:
	return "Terminal %d   →   %d\n%s\nPriority %d   /   Tier %d\nFilter    %s\nDelivered    %d   /   In transit    %d\nRate    %.1f/min"%[l.a,l.b,l.status,l.priority,l.tier,w.item(l.filter) if l.filter!="" else "Any",l.delivered,l.packets.size(),l.rate]

func _routing(b,line:Dictionary,flip:bool)->void:
	var w:Node=b.w
	var key:="reverse" if flip else "reroute"
	var title:="Reverse direction" if flip else "Reroute around plant"
	var info:="Swap source and destination." if flip else "Replace all bends with a clear route between the same terminals."
	var room:AABB=b.context.get("clear_room",AABB())
	if room.has_volume():
		title="Reroute around room"
		info="Move this line outside the room preview. Place the room separately."
	var quote:Dictionary=w.works.route_quote(line.id,flip,room)
	if quote.error!="":
		b.row(key,title,"%.1f m"%line.length,info+"\n\n"+quote.error,"Check route","","BLOCKED",b.WARN)
		return
	if not quote.changed:
		b.row(key,title,"%.1f m"%line.length,"The line already follows the automatic route.","Check route","","CLEAR",b.OKAY)
		return
	var route:Dictionary=quote.line
	var length:="%.1f m   →   %.1f m"%[line.length,route.length]
	if route.has("detour") and not room.has_volume():info+="\nBypass station %03d."%route.detour
	var transit:="Transit    %.1f s"%route.transit
	if line.kind=="pipe":transit+="    /    Head left    %+.1f m"%route.head
	var bill:String="No extra parts" if quote.ticket.paid.is_empty() else "Cost    "+w.goods(quote.ticket.paid)
	for debit in quote.ticket.lines:bill+="\n"+w.works.source_names[debit.id]+"    "+w.goods(debit.parts)
	if not quote.refund.is_empty():bill+="\nReturn    "+w.goods(quote.refund)
	if not quote.ticket.missing.is_empty():bill+="\nNeed    "+w.goods(quote.ticket.missing)
	info+="\n\nCargo stays on the line.\n"+transit+"\n\n"+bill
	var verb:="Reverse" if flip else "Reroute"
	if b.context.get("edit",{}).get("key")==key and b.context.edit.review==quote.review:verb="Confirm"
	# Draw the very same geometry as the review receipt. A stale price or
	# changed route retires the pending Confirm action in either view.
	var details:={}
	if room.has_volume():
		details={"bypass":quote.review,"bill":bill,"transit":transit,
			"before":line.length,"after":route.length,"missing":not quote.ticket.missing.is_empty()}
	b.row(key,title,length,info,verb,"","",b.TEXT,details)

func populate(b)->void:
	var w:Node=b.w
	var id:int=b.subject()
	match b.page:
		"station":_control(b,id)
		"retrofit","reline":PressureDesk.populate(b,id)
		"capacity":Capacity.tiers(b,id)
		"rules":ControlPanel.populate(b,id)
		"industry_panel":IndustryPanel.populate(b,id)
		"limits","intake":_intake(b,id)
		"line":
			if not w.net.links.has(id):return
			var l:Dictionary=w.net.links[id]
			b.heading(l.kind.capitalize()+"   /   %03d"%id,"Route control",[],false)
			if b.context.has("clear_room"):
				_routing(b,l,false)
				return
			b.row("switch","Isolation",l.status,_stats(w,l),"Stop" if l.enabled else "Resume")
			if l.kind!="power":
				b.row("filter","Cargo filter",w.item(l.filter) if l.filter!="" else "Any",_stats(w,l),"Set filter")
				b.row("priority","Output priority",str(l.priority),"Serve 0 first. Lines at the same priority share output. Use 3 for overflow.","Cycle")
				_routing(b,l,true)
				_routing(b,l,false)
				Capacity.row(b,l)
			_removal_row(b,id)
		"configure":Workshop.populate(b)
		"catalog":
			if b.context.has("output"):
				var product:String=b.context.output
				b.heading(w.item(product),"Process index    /    Methods for this material",[])
				var locked:=false
				for r in w.net.recipes.values():
					if not r.outputs.has(product):continue
					if b.context.get("unlocked_only",false) and not w.sandbox and (r.era>w.era() or r.alternate and not w.net.learned.has(r.id)):
						locked=true
						continue
					_recipe(b,r)
				if b.rows.is_empty() and b.query.is_empty():
					if locked:b.row("none","No method unlocked","Production unavailable","Check later orders and research for this material.","")
					else:b.row("none","No production method","Field acquisition","Look for this item while exploring.","")
				return
			var labels:=["All","Unlocked","Recovered"]
			var areas:=[]
			for r in w.net.recipes.values():
				if not r.maker in areas:
					areas.append(r.maker)
					labels.append(_station(w,r.maker))
			b.heading("Process index","%d methods"%w.net.recipes.size(),labels)
			for r in w.net.recipes.values():
				if b.context.get("unlocked_only",false) and (r.era>w.era() or r.alternate and not w.sandbox and not w.net.learned.get(r.id,false)):continue
				if b.tab==1 and (r.era>w.era() or r.alternate and not w.net.learned.has(r.id)):continue
				if b.tab==2 and not r.alternate:continue
				if b.tab>=3 and areas[b.tab-3]!=r.maker:continue
				_recipe(b,r)
		"plan":
			var title:String=w.works.target_name(b.context)
			var label:="Parts planner" if not b.has_amount() else "Parts planner   /   ×%d"%b.quantity()
			b.heading(title,label,["Bill","Components","Processes","Capacity","On site"],false)
			var local:Dictionary=w.works.workshop_stock(w.actor.position)
			var available:Dictionary=local.forecast
			var goals:Dictionary=w.works.target_items(b.context)
			var portable:bool=b.context.get("portable",false)
			var plan:Dictionary=chain.Methods.plan(w,local,b.context,goals)
			var offers:={}
			if b.tab in [0,1] and plan.missing:
				offers=b.Locator.offers(w,b.Locator.inventory(w,plan.missing,"plan"))
			if b.tab==0:
				var need:int=w.net.total(goals)
				var make:int=w.net.total(plan.required)
				var summary:="%d wanted    /    %d covered    /    %d to make"%[need,need-make,make]
				var action:="Stop tracking" if w.pilot.checklist==b.context else "Track on visor"
				var info:String="Using stock\n"+w.goods(plan.used)+"\n\nStill needed\n"+w.goods(plan.missing)+"\n\nProcess energy    %.2f kWh"%(plan.kw_seconds/3600.)
				if not plan.unavailable.is_empty():info+="\nSome ingredients need a discovery or a later era."
				var pickups:={}
				for item in goals:
					var take:=OrderTree.pickup(w,local,item,goals[item])
					if take:pickups[item]=take
				b.row("bill","Field recipes first" if portable else "Production plan",summary,info,action,"Auto select" if portable else "Use field recipes","",b.TEXT,{"goals":goals,"local":local,"plan":plan,"pickups":pickups,"offers":offers})
				var first_home:bool=Job.opening(w) and b.context.get("design") in Job.PROJECTS
				if not first_home:chain.rows(b,plan,local,offers)
				for k in plan.missing:
					var raw:bool=b.Locator.can_scan(w,k)
					var gate:int=b.Locator.survey_gate(w,k)
					var method_action:="See unlock" if gate>=0 else "Scan" if raw else "Index"
					var summary_line:="×"+str(plan.missing[k])
					if gate>=0:summary_line+="   ·   Survey in "+w.career.ERAS[gate]
					var note:String=b.Locator.survey_hint(w,k) if raw or gate>=0 else "Check the method index for ingredients or a later unlock."
					if k=="ice":note+=" For an oxygen station, scan for shallow ice instead."
					var source:Dictionary=offers.get(k,{})
					if source:
						summary_line="%d needed   ·   %d at %s"%[plan.missing[k],source.available,b.distance_text(source.distance)]
						note=b.Locator.where(w,source)+"\n"+summary_line
						if source.offline:note+="\nOffline. Stock can be collected by hand."
						note+="\n\nFind stock to inspect this location. Mark it or collect in person."
					var scan_name:String=w.item(k)
					if first_home and raw:scan_name=("Find" if source else "Scan")+"   /   "+scan_name
					b.row("scan/"+k,scan_name,summary_line,note,"Find stock" if source else method_action,method_action if source else "Find stock","",b.TEXT,{"offer":source,"need":plan.missing[k]})
				if first_home:chain.rows(b,plan,local,offers)
				if b.context.has("packing"):
					b.row("packing","Edit packing list","Buildings and supplies","Review quantities or load your equipment here.","Open list")
				elif b.context.has("design") or b.context.has("item"):
					var line:String="design/"+b.context.design if b.context.has("design") else "item/"+b.context.item
					if not w.works.packing_parts(line).is_empty():
						var note:="%d on list   ·   %.2f kg for this order"%[w.pilot.packing.get(line,0),w.pilot.mass(goals)]
						b.row("add/"+line,"Add to packing list",note,"Keep this order with other buildings and supplies. Open the combined plan from Orders → Tools.","Add ×%d"%b.quantity(),"Open list")
			elif b.tab==1:
				# A named part is already an individual order. Show its current
				# method and ingredients without opening a copy of the same plan.
				# Once the forecast covers it, retain the allocation and pickup
				# panel. Incoming parcels cannot be used until they arrive.
				if b.context.has("item") and b.context.item in plan.required and b.context.item in plan.tree:
					chain.rows(b,plan,local,offers)
					return
				for k in goals:
					var ready:bool=not plan.required.has(k)
					var collect:bool=ready and local.immediate.get(k,0)<goals[k]
					var detail:="Stock is counted once for the whole order. Collect parts in cases and machines before building. Wait for incoming parcels to arrive."
					if k in local.cases:detail+="\n\n%d in cases within reach    /    Inventory → Nearby"%local.cases[k]
					var tag:="IN PROGRESS" if collect and local.free.get(k,0)<goals[k] else "COLLECT" if collect else "READY" if ready else "×%d short"%plan.required[k]
					var covered:int=goals[k]-plan.required.get(k,0)
					var single:bool=b.context.get("item","")==k
					b.row("part/"+k,w.item(k),"%d covered   /   %d required"%[covered,goals[k]],detail,"Find stock" if single else "Plan separately","" if single else "Find stock",tag,b.OKAY if ready and not collect else b.WARN,{"goals":goals,"local":local,"plan":plan})
			elif b.tab==2:
				var staging:=Staging.estimate(w,local,plan)
				for row:Dictionary in staging.rows:
					var k:String=row.recipe
					var r:Dictionary=w.net.recipes[k]
					var count:int=plan.runs[k]
					var source:={}
					var output:={}
					Supply.add(source,r.inputs,count)
					Supply.add(output,r.outputs,count)
					var batch:String=("Inputs for 1 run\n" if count==1 else "Inputs for %d runs\n"%count)+w.goods(source)+"\n\nProducts\n"+w.goods(output)+"\n\n%.1f s at nominal speed"%(r.seconds*count)
					var parts:=chain.Methods.outputs(plan,k)
					var station:=_station(w,r.maker)
					var detail:={"runs":count,"parts":parts}
					var tint:Color=b.TEXT
					var stock:=""
					var caption:="1 batch" if count==1 else "%d batches"%count
					if r.maker!="field":
						if row.site:station+=" %03d"%row.site
						caption="%d / %d"%[row.runs,count]
						tint=b.OKAY if row.runs==count else b.WARN
						var supply:=ProcessSheet.summary(w,row)
						detail.merge({"staging":row,"staged":staging.staged,"scheduled":staging.workshop})
						stock=ProcessSheet.find_item(row)
						batch=supply+"\n\n"+batch
					detail.find_stock=stock
					var extra:="Find stock" if stock else ""
					if row.reason=="no_maker":
						if row.nearest:
							extra="Pin machine"
						elif row.maker in w.works.cards and w.works.cards[row.maker].era<=w.era():
							extra="View design"
							detail.design=row.maker
					b.row(k,r.name,station,batch,"Compare methods",extra,caption,tint,detail)
			elif b.tab==3:
				var nearby:={}
				for m in w.net.machines.values():
					if m.kind in plan.machines and m.pos.distance_squared_to(w.actor.position)<=Supply.RADIUS*Supply.RADIUS:
						nearby[m.kind]=int(nearby.get(m.kind,0))+1
				for k in plan.machines:
					var seats:int=1 if k=="field" else nearby.get(k,0)
					var quantity_hint:="One tool" if k=="field" else "×%d"%plan.machines[k]
					var rates:={}
					if k!="field":
						for method in plan.runs:
							var recipe:Dictionary=w.net.recipes[method]
							if recipe.maker==k:rates[method]=chain.Methods.rates(w,method,recipe.outputs.keys()[0])
					b.row(k,_station(w,k),"%.1f s of work"%plan.seconds[k],"Nominal work time without transport or other orders.","","",quantity_hint,b.TEXT,{"plan":plan,"nearby":seats,"rates":rates})
			else:
				var items:Array=available.keys()
				for key in local.committed:
					if not key in items:items.append(key)
				for k in items:
					var used:int=plan.used.get(k,0)
					var details:="%d free    /    %d committed    /    %d incoming"%[local.free.get(k,0),local.committed.get(k,0),local.arriving.get(k,0)]
					b.row(k,w.item(k),"%d used by this plan"%used,details,"Find stock","","×%d"%available.get(k,0),b.TEXT,{"local":local,"used":used})
		"grid":b.power.rows(b)
		"loads":b.power.loads(b)
		"sites":
			b.heading("Field stations",w.sector(),["All","Masts","Home","Machinery"])
			for site in w.works.sites.values():
				var card:Dictionary=w.works.cards[site.kind]
				var distance:float=w.actor.position.distance_to(site.pos)
				if (b.tab==1 and site.kind!="mast") or (b.tab==2 and not site.id in w.hab.pieces) or (b.tab==3 and not site.kind in w.net.cards):continue
				if site.kind=="mast":
					Relay.row(b,site.id)
					continue
				var note:String=card.category+"    /    %03d"%site.id
				var description:String=card.description
				if w.net.machines.has(site.id):
					var machine:Dictionary=w.net.machines[site.id]
					note=w.works.site_state(site.id)
					if site.kind in ["digger","bore"]:
						note=w.item(machine.ore)+"    /    "+note
						description=_extraction(w,machine)
				b.row(str(site.id),w.works.site_name(site.id),note,description,"Mark","Inspect" if distance<=10. else "","%.0f m"%distance)
			if b.tab==1 and not b.rows and b.query=="":
				var hint:="A powered survey mast gives you a local camera within 36 m. Approach within 16 m to register your visit."
				hint+="\n\nTo operate from a breathable room, research Robotics and power a depot within 22 m of the mast."
				b.row("design/mast","Survey relay","No masts installed",hint,"Plan mast","","ERA 02" if w.era()<w.works.cards.mast.era else "")

func invoke(b,k:String,aux:bool)->void:
	var w:Node=b.w
	var id:int=b.subject()
	if b.page in ["station","line"] and k!="remove":b.context.erase("reviewed")
	if b.page=="station" and k.begins_with("utility/"):
		preload("res://scripts/frontier/ui/utility_sheet.gd").activate(b,id,k,aux)
		return
	if b.page=="station" and k.begins_with("valve/"):
		preload("res://scripts/frontier/ui/life_panel.gd").valve(b,k,aux)
		return
	match b.page:
		"configure":Workshop.invoke(b,k,aux)
		"rules":ControlPanel.invoke(b,k,id)
		"industry_panel":IndustryPanel.invoke(b,id,k,aux)
		"retrofit","reline":PressureDesk.invoke(b,id,k)
		"capacity":Capacity.invoke(b,id,aux)
		"limits":
			var m:Dictionary=w.net.machines[id]
			if k=="catalogue":b.change_tab(2-b.tab)
			elif aux:
				if m.limits.has(k):w.net.set_limit(id,k,-1)
				else:w.net.set_limit(id,k,0)
			else:
				var start:int=m.limits.get(k,m.stock.get(k,0))
				b.child("intake",{"id":id,"item":k,"n":maxi(1,start)})
		"intake":
			var limit:int=b.quantity() if k=="set" else -1 if k=="clear" else 0 if k=="stop" else int(k)
			if w.net.set_limit(id,b.context.item,limit):
				b.back()
				b.tip("Intake unrestricted" if limit<0 else "Intake stopped" if limit==0 else "Intake limit set to %d"%limit)
		"station":
			var details:Dictionary=b.current().get("details",{})
			if details.has("room_op") or details.has("supply"):
				RoomDesk.invoke(b,details,aux)
				return
			if k.begins_with("mole/"):
				Operator.operate(b,id,k)
				return
			if k.begins_with("line/"):
				b.child("line",{"id":int(k.substr(5))})
				return
			match k:
				"config":
					if aux and details.has("home"):b.DistrictPanel.visit_pause(b,id,details.home)
					elif not w.net.options(id,w.era(),w.sandbox).is_empty():b.child("configure",{"id":id})
					else:ControlPanel.forecast(b,id)
				"work_order":b.child("desk")
				"services":b.SitePlans.Service.begin(b,[id],"services")
				"ramp":_pin(b,id)
				"shift":b.child("shift")
				"connect":b.child("links",{"source":id})
				"forecast":ControlPanel.forecast(b,id)
				"fault":Check.invoke(b,w.net.machines.get(id,{}))
				"rules":b.child("rules",{"id":id})
				"orbit_fit":TradePanel.fit(b,id)
				"instrument":b.child("industry_panel",{"id":id})
				"retrofit":b.child("retrofit",{"id":id})
				"reclaim":PressureDesk.reclaim(b,id)
				"fit_lock","fit_plant":PressureDesk.equip(b,k)
				"feed","release":
					var machine:Dictionary=w.net.machines[id]
					if Holds.owns(machine) and machine.kind!="field_crate":
						machine[k]=not machine.get(k,true)
						b.rebuild()
				"cargo":b.child("transfer",{"id":id})
				"trace":b.child("trace",{"id":id})
				"haul":b.haul.open(b,w.net.machines[id].ore)
				"limits":b.child("limits",{"id":id})
				"research":b.child("research")
				"hand":b.review_delivery(id)
				"seal":
					if w.commission.at_ramp(id):w.commission.use(id)
					else:w.pilot.pin={"name":"Hearth · airlock","pos":w.works.site_pin(id).pos,"id":id}
					b.close()
				"mast":Relay.invoke(b)
				"pin":_pin(b,id)
				"toggle":
					if id not in w.works.timers:
						w.net.machines[id].enabled=not w.net.machines[id].enabled
						b.power.invalidate()
				"priority":
					w.net.faults.priority(w.net,w.net.machines[id])
					w.net.machines[id].priority=(w.net.machines[id].priority+1)%4
					b.power.invalidate()
				"pace":
					var m:Dictionary=w.net.machines[id]
					var index:int=w.net.SPEEDS.find(m.pace)
					if not aux and m.pace==25:
						b.tip("Minimum drive speed   /   X   Faster")
						return
					var delta:=-1 if aux else 1
					var value:int=w.net.SPEEDS[clampi(index+delta,0,w.net.SPEEDS.size()-1)]
					if w.net.set_pace(id,value):b.tip("Drive set to %d%%   /   %.2f kW active"%[value,w.net.process_kw(m)])
				"crystal","inclusion":
					if not aux and b.current().verb=="Finds":
						b.child("research")
						b.change_tab(2-b.tab)
					else:b.tip(w.ops.calibrate(id,k,aux))
				"cell","air":_supply(b,k,aux)
				"rename":b.lettering.begin(b,"Wayfinding sign" if w.works.sites[id].kind=="sign" else "Site name",w.works.site_name(id),24,w.works.rename.bind(id))
				"paint":w.works.paint_site(id,-1 if aux else 1)
				"fuel":b.tip(w.ops.fuel(id))
				"prime":b.tip(w.ops.prime(id))
				"hull":
					w.pilot.pin={"name":"Leak","pos":w.hab.inspect(id).leak}
					b.close()
				"remove":_remove(b,id)
		"line":
			var l:Dictionary=w.net.links[id]
			if k!=b.context.get("edit",{}).get("key"):b.context.erase("edit")
			match k:
				"switch":
					l.enabled=not l.enabled
					if l.enabled:w.net.faults.connection(w.net,l)
				"filter":b.child("filter",{"id":id,"kind":l.kind})
				"priority":l.priority=(l.priority+1)%4
				"reverse","reroute":
					var room:AABB=b.context.get("clear_room",AABB())
					var quote:Dictionary=w.works.route_quote(id,k=="reverse",room)
					var edit:Dictionary=b.context.get("edit",{})
					b.context.erase("edit")
					if quote.error!="":b.tip(quote.error)
					elif not quote.changed:b.tip("Route already clear")
					elif not quote.ticket.missing.is_empty():b.tip("Need "+w.goods(quote.ticket.missing))
					elif not edit:
						b.context.edit={"key":k,"review":quote.review.duplicate(true)}
						b.tip("Confirm to replace the current route")
					else:
						var error:String=w.works.change_route(id,k=="reverse",edit.review,room)
						if error=="" and room.has_volume():
							b.close()
							w.report("Route updated","Check placement before building")
						else:b.tip(error if error!="" else "Route updated")
				"upgrade":b.child("capacity",{"id":id})
				"remove":_remove(b,id)
		"catalog":
			var r:Dictionary=w.net.recipes[k]
			var key:String=b.context.get("output",r.outputs.keys()[0])
			if r.era>w.era() or (r.alternate and not w.net.learned.has(k) and not w.sandbox):b.tip("Requires "+w.career.ERAS[r.era]+(" and instrument analysis" if r.alternate else ""))
			else:b.child("plan",{"item":key,"preferred":{key:k}})
		"plan":
			if b.tab==2 and b.current().details.has("parts"):
				var detail:Dictionary=b.current().details
				var item:String=detail.get("find_stock","")
				if not aux:b.MethodReview.open(b,detail.parts)
				elif item!="":b.child("sources",{"item":item,"exclude":0})
				elif detail.has("design"):b.Objectives.inspect_machine(b,detail.design)
				elif detail.get("staging",{}).get("nearest",{}):
					_pin_maker(b,k,detail.staging)
				return
			if b.tab==4:
				if k in w.net.items:b.child("sources",{"item":k,"exclude":0})
				return
			if k.begins_with("chain/"):
				chain.invoke(b,k,aux)
				return
			if k=="packing" or k.begins_with("add/"):
				if aux or k=="packing":b.child("packing")
				else:b.tip(Packing.change(w,k.substr(4),b.quantity()))
				return
			if k=="bill":
				if aux:
					if b.context.get("portable",false):b.context.erase("portable")
					else:b.context.portable=true
					b.tip("Field-kit recipes preferred" if b.context.get("portable",false) else "Choose usable methods automatically")
					return
				if b.context==w.pilot.checklist:
					w.pilot.checklist={}
					b.tip("Tracking stopped")
				else:
					w.pilot.checklist=b.context.duplicate(true)
					b.tip("List pinned · reopen from Orders")
				return
			var key:=k.substr(5)
			if k.begins_with("scan/") and b.current().details.get("offer",{}):
				if not aux:b.Locator.find(b,key,b.current().details.need,"plan")
				elif b.Locator.survey_gate(w,key)>=0:b.Seam.unlock(b,b.Locator.survey_gate(w,key))
				elif b.Locator.can_scan(w,key):scan_bill(b,key)
				else:b.child("catalog",{"output":key,"unlocked_only":true})
				return
			if aux or (k.begins_with("part/") and b.context.get("item","")==key):
				b.child("sources",{"item":key,"exclude":0})
				return
			if k.begins_with("part/"):
				var goals:Dictionary=w.works.target_items(b.context)
				var part:={"item":key,"n":goals.get(key,1)}
				if b.context.get("portable",false):part.portable=true
				if b.context.has("preferred"):part.preferred=b.context.preferred.duplicate()
				b.child("plan",part)
				b.change_tab(1-b.tab)
				return
			if b.Locator.survey_gate(w,key)>=0:b.Seam.unlock(b,b.Locator.survey_gate(w,key))
			elif b.Locator.can_scan(w,key):
				scan_bill(b,key)
			else:b.child("catalog",{"output":key,"unlocked_only":true})
		"grid":
			if aux:_pin(b,int(k))
			else:b.child("loads",{"id":int(k)})
		"sites","loads":
			if k=="design/mast":
				b.child("plan",{"design":"mast","n":1})
				return
			var uid:=int(k)
			if uid not in w.works.sites:
				b.tip("Site no longer installed")
				return
			if not aux:_pin(b,uid)
			elif b.page=="sites" and b.current().details.has("relay"):Relay.invoke(b)
			else:
				b.close()
				w.inspect(uid)

func scan_bill(b,key:String)->void:
	var w:Node=b.w
	if not b.Locator.can_scan(w,key):return
	if Job.opening(w) and b.context.get("design") in Job.PROJECTS:
		var design:String=b.context.design
		if design!=Job.project(w):w.survival.select_project(design)
		var method:=Job.mineral_recipe(w,Job.project_bill(w,design),Job.stock(w),key)
		if method!="":
			w.scan_for_recipe(key,method,true)
			return
	b.close()
	w.pilot.preferred=key
	w.focus={}
	w.wheel.seam=false
	w.scan()

func _identify(b,p:Dictionary,paintable:bool)->void:
	var display:String=b.w.works.site_name(p.id)
	b.row("rename","Sign text" if p.kind=="sign" else "Site name",display,"Shown in the field and the map register. Clear the text to restore the default name.","Edit text")
	if paintable and p.kind not in ["hearth","crew_wing","workshop","shaft"]:
		b.row("paint","Accent colour",COLOURS[p.get("color",0)],"Change the finish on installed trim. Your designs keep their own copy of the colour.","Next colour","Previous")

func _pin_maker(b,recipe:String,step:Dictionary)->void:
	var w:Node=b.w
	var id:int=step.nearest.id
	var m:Dictionary=w.net.machines.get(id,{})
	var valid:bool=recipe==step.recipe and id in w.works.sites and m.get("kind")==step.maker
	if valid and step.maker in ["digger","bore"]:
		valid=m.ore in w.net.recipes[recipe].outputs
	if not valid:
		b.rebuild()
		b.tip("The machine changed. Check the process again.")
		return
	var point:Dictionary=w.works.site_pin(id)
	point.name+="   /   %03d"%id
	w.pilot.pin=point
	b.close()


func _pin(b,id:int)->void:
	var p:Dictionary=b.w.works.sites[id]
	var label:String=b.w.works.site_name(id)
	if p.kind in ["digger","bore"] and not p.has("label"):
		label=b.w.item(b.w.net.machines[id].ore)+"   /   %03d"%id
	elif p.kind in ["mast","depot"] and not p.has("label"):
		label+="   /   %03d"%id
	b.w.pilot.pin=b.w.works.site_pin(id) if p.kind in ["hearth","airlock"] else {"name":label,"pos":p.pos,"site":id}
	b.close()

func _remove(b,id:int)->void:
	var plan:Dictionary=b.w.works.salvage_plan([id])
	var previous:Dictionary=b.context.get("reviewed",{})
	b.context.erase("reviewed")
	if plan.error:
		b.tip(plan.error)
		return
	# A hall can fill or a complete Hearth cartridge can be consumed
	# between presses. Always open the cancel-first review for air loss.
	if b.Change.air_loss(plan):
		if b.Change.open_remove(b.w,[id]) and b.Change.air_changed(previous,plan):
			b.tip(b.Change.AIR_CHANGED)
		return
	if previous!=plan and (previous or b.Change.needs_review(plan)):
		b.context.reviewed=plan.duplicate(true)
		if previous:b.tip("Contents or connections changed. Review again or stop busy lines.")
		else:b.tip("Check the returns, then confirm removal")
		return
	var error:String=b.w.works.dismantle(id)
	if error!="":b.tip(error)
	else:b.finish("Supplies recovered")

func _air_row(b,id:int,info:Dictionary)->void:
	var w:Node=b.w
	var count:int=w.pilot.cargo.get("cartridge",0)
	var unit:float=w.hab.AIR_PACK.cartridge
	var pump:=CrewSupport.tank(w,id)
	var source:int=w.hab._source(id)
	var space:float=w.hab._capacity(source)-w.hab.state[source].reserve if source else 0.
	var packs:=mini(w.net.machines[pump].stock.air,floori(space/w.hab.AIR_PACK.air)) if pump else 0
	var note:="For full pressure    %d cartridge%s"%[info.cartridges,"" if info.cartridges==1 else "s"]
	if info.cartridges==0:note="Enough air for full pressure" if info.powered else "Power circulation to fill rooms"
	var gas:="Connected rooms    %.0f units short\nCartridges to fill    %d\nWith 25%% reserve    %d total\n\nOne gas cartridge supplies %.0f units of cabin air. Suit oxygen packs cannot fill a room."%[info.fill_gap,info.cartridges,info.with_reserve,unit]
	if packs:gas+="\nPump %d air pack%s from tank %03d."%[packs,"" if packs==1 else "s",pump]
	elif not pump:gas+="\nTo pump air, supply a tank within 22 m."
	if count and space<unit:gas+="\nNo space for another cartridge."
	var primary:="Pump air" if packs else "Plan gas" if info.cartridges>count else ""
	var secondary:="Use cartridge" if count and space>=unit else ""
	b.row("air","Air reserve",note,gas,primary,secondary,"%d IN PACK"%count,b.OKAY if count>=info.cartridges else b.WARN,{"pump":pump,"packs":packs})

func _supply(b,k:String,aux:bool)->void:
	var w:Node=b.w
	var id:int=b.subject()
	if k=="cell" or aux:
		var key:="cell" if k=="cell" else "cartridge"
		if not w.pilot.cargo.get(key,0):b.tip("Not in pack")
		elif w.hab.supply(id,key,1):
			w.pilot.consume(key,1)
			if key=="cartridge":b.tip("Added %.0f units of breathing air"%w.hab.AIR_PACK.cartridge)
			else:b.tip("Added 1 kWh of backup power")
		else:b.tip("No capacity")
	elif b.current().verb=="Plan gas":
		var needed:int=w.hab.inspect(id).cartridges
		if needed>w.pilot.cargo.get("cartridge",0):b.child("plan",{"item":"cartridge","n":needed,"portable":true})
		else:b.tip("Already supplied")
	elif b.current().verb=="Pump air":
		var pump:=CrewSupport.tank(w,id)
		var offer:Dictionary=b.current().details
		if not pump or offer.pump!=pump or w.net.machines[pump].stock.air<offer.packs:
			b.rebuild()
			b.tip("Air supply changed. Review the tank.")
			return
		var n:int=w.hab.supply(id,"air",offer.packs)
		if n:w.net.withdraw(pump,"air",n)
		b.tip("Transferred %d air packs"%n if n else "No capacity")

func _storage(b,m:Dictionary)->void:
	var w:Node=b.w
	var data:=Holds.ledger(w.net,m.id)
	var title:="%d / %d slots"%[data.stored,data.capacity]
	var details:="Storage stays separate from construction stock.\n"+Holds.payload(data)
	if data.units:details+="\nOn the way    "+w.goods(data.units)
	if m.stock:details+="\n\n"+w.goods(m.stock)
	if Holds.has_box(m):
		if m.kind=="cradle":title="Box %03d    /    "%m.box_id+title
		b.row("cargo",title,Holds.payload(data),details,"Transfer","","FULL" if data.free==0 else str(data.free)+" free",b.WARN if data.free==0 else b.OKAY)
	else:b.row("empty","Empty cradle","Container in transit","Intake waits for the next container.","")
	if m.kind!="field_crate":
		b.row("connect","Add a connection","Belts    /    Power","Feed the left port from a mine or machine. The right port supplies the next line. The belts need %.2f kW here. Hand access works without power."%m.kw,"Connect","","ON" if m.powered else "OFF",b.OKAY if m.powered else b.WARN)
		if Holds.has_box(m):
			b.row("limits","Intake limits","%d restricted"%m.limits.size(),"Limit a frequent delivery or close one material. Parcels in transit still arrive.","Set limits")
		for key in ["feed","release"]:
			var flag:bool=m.get(key,true)
			b.row(key,"Input belt" if key=="feed" else "Output belt","Open" if flag else "Closed","Close the gate to stop dispatch on this side. Parcels already on the belt still arrive. Hand loading stays available.","Close" if flag else "Open")
	b.row("pin","Pin on visor","Navigation",details,"Mark")

func _intake(b,id:int)->void:
	var w:Node=b.w
	if not w.net.machines.has(id):return
	var m:Dictionary=w.net.machines[id]
	var incoming:Dictionary=w.net.incoming(id)
	var title:String="Depot" if m.kind=="depot" else w.works.cards[w.works.sites[id].kind].name
	w.net.merge(incoming,w.net.freight_reserved(id))
	var note:="Parcels already on the way can still arrive. Existing stock stays available. New deliveries resume when the count falls below the limit."
	if b.page=="intake":
		var selected:String=b.context.item
		var status:="%d stored   /   %d inbound"%[m.stock.get(selected,0),incoming.get(selected,0)]
		var maximum:=Holds.ceiling(w.net.items,m,selected)
		b.heading(w.item(selected),title+" %03d   /   "%id+status,[],false)
		b.row("set","Set parcel limit","Limit   %d of %d"%[b.quantity(),maximum],note,"Apply   ×%d"%b.quantity())
		for percent in [25,50,75]:
			var n:=maxi(1,roundi(maximum*percent/100.))
			b.row(str(n),"%d%% of capacity"%percent,"Limit   %d of %d"%[n,maximum],note,"Apply   ×%d"%n)
		b.row("stop","Stop intake","Keep existing goods",note,"Stop")
		b.row("clear","Remove limit","Allow unrestricted deliveries",note,"Clear")
		return
	var remaining:="%d free"%(m.capacity-w.net.total(m.stock)) if m.kind=="depot" else "%d slots free"%Holds.ledger(w.net,id).free
	b.heading("Intake limits",title+" %03d    /    "%id+remaining,["On site","Restricted","All solids"])
	var keys:Array=[]
	for key in w.net.items:
		if not w.net.accepts(m,key) or w.ops.is_rare(key):continue
		if b.tab==0 and not (key in m.stock or key in incoming):continue
		if b.tab==1 and not m.limits.has(key):continue
		keys.append(key)
	keys.sort_custom(func(a,c):return w.item(a)<w.item(c))
	if keys.is_empty():
		b.row("catalogue","Select a material","All solids","Set a limit before the first delivery arrives.","Browse")
	for key in keys:
		var cap:int=m.limits.get(key,-1)
		var existing:int=m.stock.get(key,0)
		var amount:="No cap" if cap<0 else "Closed" if cap==0 else "Max %d"%cap
		var status:="%d stored   /   %d inbound"%[existing,incoming.get(key,0)]
		var hint:=note+"\n\n"+("No limit set." if cap<0 else "Intake stopped." if cap==0 else "Accept up to %d parcels."%cap)
		b.row(key,w.item(key),status,hint,"Edit limit","Stop intake" if cap<0 else "Remove limit",amount,b.WARN if cap>=0 and existing>=cap else b.OKAY)
