extends RefCounted
## A suggestion never installs a recipe or moves cargo. Each station takes
## its own orders, from the operator at the console.
const Forecast:=preload("res://scripts/frontier/industry/parts_forecast.gd")
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const Paths:=preload("res://scripts/frontier/industry/input_trace.gd")

static func _count(m:Dictionary,key:String)->int:
	var n:=0
	for job in m.jobs:
		if job.recipe==key:n+=job.remaining
	return n

static func _description(w:Node,m:Dictionary,r:Dictionary,n:int,held:Dictionary={})->String:
	var inputs:={}
	var outputs:={}
	Supply.add(inputs,r.inputs,n)
	Supply.add(outputs,r.outputs,n)
	var load:String="Input\n"+(w.goods(inputs) if inputs else "Geological seam")
	if held:
		Supply.add(inputs,held,-1)
		load="In process   ·   "+w.goods(held)
		if inputs:load+="\nLater runs   ·   "+w.goods(inputs)
	var duty:Dictionary=w.net.drive_estimate(m,r.id)
	var drive:="%.1f s   /   %.2f kW at %d%% speed\n%.3f kWh for %d full %s before losses"%[duty.seconds*n,duty.kw,m.pace,duty.kwh*n,n,"run" if n==1 else "runs"]
	if duty.trip:drive+="\nHeat trip on sustained runs. Check Service → Drive speed."
	return load+"\n\nOutput\n"+w.goods(outputs)+"\n\n"+drive

static func _move_page(b,m:Dictionary)->void:
	var net=b.w.net
	var index:int=net.order_index(m.id,b.context.moving)
	if index<1:
		b.heading("Move order","Station %03d"%m.id,[],false)
		b.row("return","Order already finished" if index<0 else "Already first in line","","The queue changed while you were deciding.","Back to queue")
		return
	var job:Dictionary=m.jobs[index]
	var recipe:Dictionary=net.recipes[job.recipe]
	b.heading(recipe.name,"Move order   /   %02d of %02d"%[index+1,m.jobs.size()],[],false)
	var active:bool=m.progress>0.
	var lead:String=net.recipes[m.recipe].name
	var desc:="Finish the current run of "+lead+" first." if active else "Move ahead of "+lead+" immediately."
	if active and m.jobs[0].remaining>1:desc+=" The rest of that order resumes afterwards."
	desc+="\n\n"+_description(b.w,m,recipe,job.remaining)
	b.row("next","Run next","After the active run" if active else "First in the queue",desc,"Run next","Queue inputs")
	for i in m.jobs.size():
		if i==index:continue
		var anchor:Dictionary=m.jobs[i]
		var dest:int=i+1 if i>index else i+2
		var name:String=net.recipes[anchor.recipe].name
		var note:="Position %02d   ·   after all remaining runs"%dest
		var detail:="Keep this order together. Start after "+name+" finishes all its runs."
		b.row("after/"+str(anchor.id),"After %02d    %s"%[i+1,name],note,detail+"\n\n"+_description(b.w,m,recipe,job.remaining),"Move to %02d"%dest,"Queue inputs")

static func _move(b,m:Dictionary,k:String)->void:
	var order:int=b.context.moving
	var net=b.w.net
	var reason:String="" if k=="return" else net.move_order(m.id,order,0 if k=="next" else int(k.trim_prefix("after/")))
	b.back()
	for i in b.rows.size():
		if b.rows[i].id=="job/"+str(order):b.choose(i)
	if reason!="":b.tip(reason)
	elif k!="return":
		var position:int=net.order_index(m.id,order)+1
		var label:String=net.recipes[m.jobs[position-1].recipe].name
		b.tip(label+"   ·   "+("After the current run" if k=="next" and position==2 else "Queue position %02d"%position))

static func _helpers(w:Node,m:Dictionary)->Array:
	var sources:=[]
	if m.jobs.size()<2 or m.progress>0.:return sources
	var missing:=Supply.shortfall(w.net.recipes[m.recipe].inputs,m.stock)
	for i in range(1,m.jobs.size()):
		for key in w.net.recipes[m.jobs[i].recipe].outputs:
			if missing.has(key):
				sources.append(i)
				break
	return sources

static func _amount(b,k:String,recipe:Dictionary,count:int,track:=false)->void:
	var w:Node=b.w
	var m:Dictionary=w.net.machines[b.subject()]
	var booked:=_count(m,k)
	var status:=("1 run" if count==1 else "%d runs"%count)+"   /   %.1f s"%(w.net.cycle_seconds(m,k)*count)
	var more:=maxi(0,count-booked) if track else count
	var description:=_description(w,m,recipe,count)
	if booked>0:description+=("\n1 run already queued" if booked==1 else "\n%d runs already queued"%booked)
	var guidance:="Includes drives belted to a local depot. Only nearby stock and arrivals count. Check the route." if track else ""
	if track:description+="\n\n"+guidance
	b.row(k,recipe.name,status,description,"Queue ×%d"%more if more else "Review queue","","×%d"%booked if booked else "ADD",b.OKAY if booked else b.TEXT,{"guidance":guidance})

# An enqueue or promotion sets Ready before the next grid dispatch. During
# that interval use the same one-cycle quote shown below the work diagram.
static func head_state(net:RefCounted,m:Dictionary)->String:
	if m.status!="Ready" or m.jobs.is_empty():return m.status
	if not m.enabled:return "Isolated"
	if not m.commissioned:return "Awaiting commissioning"
	if m.tripped:return "Thermal trip"
	if m.progress>0. or m.batch:return "In process"
	var window:Dictionary=net.queue_window(m.id)
	if window.blocked>0:return "Output blocked"
	if window.gap.size()>1:return "Needs %d materials"%window.gap.size()
	if window.gap:
		var item:String=window.gap.keys()[0]
		return "Needs %d × %s"%[window.gap[item],net.items[item].name]
	if Supply.shortfall(net.recipes[m.recipe].inputs,m.stock):return "Inputs en route"
	return "Ready" if m.powered else "Waiting for power"

static func populate(b)->void:
	var w:Node=b.w
	var id:int=b.subject()
	if id not in w.net.machines:return
	var m:Dictionary=w.net.machines[id]
	if b.context.has("moving"):
		_move_page(b,m)
		return
	var card:Dictionary=w.net.cards[m.kind]
	var jobs:="1 order" if m.jobs.size()==1 else "%d orders"%m.jobs.size()
	b.heading(card.name,"Station %03d    /    "%id+jobs,["Repeat","Batch","Tracked","Queue"])
	if b.tab==3:
		if m.jobs.is_empty():
			var note:="Idle until the next order" if m.limited else "Continuous operation"
			b.row("empty","No queued orders",note,"Choose a finite number of runs on Batch. Use Repeat to run continuously. Track a design in Construction to see suggested orders.","Choose batch")
		var helpers:=_helpers(w,m)
		var relief:=Paths.relieve(w.net,m) if helpers.is_empty() else {}
		for i in m.jobs.size():
			var job:Dictionary=m.jobs[i]
			var r:Dictionary=w.net.recipes[job.recipe]
			var name:="%02d    %s"%[i+1,r.name]
			var state:=head_state(w.net,m) if i==0 else "Waiting"
			if job.id==m.run_next:state="Next after this run"
			if i in helpers:state="Supplies order 01"
			var clears:bool=relief.get("helper",-1)==i
			if clears:state="Clears feeder %03d"%relief.site
			var key:="job/"+str(job.id)
			var confirm:bool=b.context.get("cancel","")==key
			var note:=_description(w,m,r,job.remaining,m.batch if i==0 else {})
			var advice:=""
			if confirm:advice="Cancelling returns unfinished inputs to this station. Finished products stay in its output."
			elif clears or i==0 and relief:
				var nameplate:String=w.works.site_name(relief.site)
				var stock:="%s × %d"%[w.item(relief.item),relief.qty]
				var action:="Use Run next" if clears else "Review order %02d and choose Run next"%(relief.helper+1)
				advice="%s is blocking %s %03d. %s to free space for %s."%[stock,nameplate,relief.site,action,w.item(relief.input).to_lower()]
			elif i>0:advice="Use Run next to promote this order or choose its place in the queue. Queue inputs is also available there."
			elif not helpers.is_empty():
				var pos:int=helpers.front()
				advice="Select %02d    %s → Run next to make missing parts here."%[pos+1,w.net.recipes[m.jobs[pos].recipe].name]
			elif m.run_next:advice="Order 02 runs after this cycle. Remaining runs resume afterwards."
			elif m.jobs.size()>1:advice="Select a waiting order to run it next or move it."
			if advice:note+="\n\n"+advice
			var alert:bool=i==0 and (not relief.is_empty() or (m.status=="Ready" and state not in ["Ready","In process","Inputs en route"]))
			var tint:Color=b.WARN if clears or i in helpers or alert else b.OKAY if i==0 else b.SUB
			var detail:={"guidance":advice,"relieves":clears}
			if not confirm and i==0 and relief:
				detail.release=m.jobs[relief.helper].id
				detail.index=relief.helper
			b.row(key,name,state,note,"Confirm cancel" if confirm else "Cancel order","Queue inputs" if i==0 else "Run next / Move","%d / %d"%[job.total-job.remaining,job.total],tint,detail)
		return
	if b.tab==2:
		var pinned:Dictionary=w.pilot.checklist
		if pinned.is_empty():
			b.row("empty","No tracked list","Track a design from Construction","Select Plan on a building, shipment or recipe, then Track on visor. Only steps suitable for this machine appear here.","")
			return
		# Keep the estimate stable while the player inspects the list. A
		# fresh visit recomputes it from the pilot's current location.
		if not b.context.has("runs"):
			b.context.runs=_station_runs(w,m,pinned)
		var runs:Dictionary=b.context.runs
		var eligible:Array=w.net.options(id,w.era(),w.sandbox)
		var found:=false
		for k in runs:
			if k not in eligible:continue
			found=true
			_amount(b,k,w.net.recipes[k],runs[k],true)
		if not found:b.row("empty","No steps for this machine",w.works.target_name(pinned),"Reachable cases, local stock, nearby machine buffers and incoming parcels count first. Check On site in the parts planner. Move required goods to a depot or your pack.","")
		var pending:=_pending(b,m)
		if pending.size()>1:
			var confirm:bool=b.context.get("group",{})==pending
			var caption:=("Confirm %d steps" if confirm else "Queue %d listed")%pending.size()
			for entry in b.rows:entry.aux=caption
		return
	for k in w.net.options(id,w.era(),w.sandbox):
		var r:Dictionary=w.net.recipes[k]
		if b.tab==1:
			_amount(b,k,r,b.quantity())
			continue
		var selected:bool=m.recipe==k and not m.limited
		var confirm:bool=b.context.get("replace","")==k
		var verb:="Replace queue" if confirm else "Run continuously"
		var desc:=_description(w,m,r,1)
		var seconds:float=w.net.cycle_seconds(m,k)
		var guidance:=""
		if not m.jobs.is_empty():
			guidance="Repeat replaces all %d queued orders. Select twice to confirm."%m.jobs.size()
			desc+="\n\n"+guidance
		b.row(k,r.name,"%.1f s   /   %.2f cycles per minute"%[seconds,60./seconds],desc,verb,"","SET" if selected else "",b.OKAY if selected else b.TEXT,{"guidance":guidance})

static func _station_runs(w:Node,m:Dictionary,pinned:Dictionary)->Dictionary:
	var local:Dictionary=w.works.workshop_stock(w.actor.position)
	var plan:=Forecast.plan(w,local,pinned,w.works.target_items(pinned))
	# A funded order is already in the shared forecast. The console
	# displays a gross target and subtracts this station's queue once.
	if m.jobs and not w.net.queue_missing(m.id):
		for key in plan.runs:
			plan.runs[key]+=_count(m,key)
	return plan.runs

static func _pending(b,m:Dictionary)->Dictionary:
	var pending:={}
	for entry in b.rows:
		if entry.id=="empty":continue
		var remaining:int=b.context.runs[entry.id]-_count(m,entry.id)
		if remaining>0:pending[entry.id]=remaining
	return pending

static func invoke(b,k:String,aux:bool)->void:
	var w:Node=b.w
	var id:int=b.subject()
	var m:Dictionary=w.net.machines[id]
	if b.context.has("moving"):
		if aux:
			b.child("transfer",{"id":id})
			b.change_tab(1)
		else:_move(b,m,k)
		return
	if b.tab==2 and b.context.has("runs") and k!="empty":
		var updated:=_station_runs(w,m,w.pilot.checklist)
		var changed:bool=updated.get(k,0)!=b.context.runs.get(k,0)
		if aux:
			for method in w.net.options(id,w.era(),w.sandbox):
				if updated.get(method,0)!=b.context.runs.get(method,0):changed=true
		if changed:
			b.context.erase("group")
			b.context.runs=updated
			b.rebuild()
			b.tip("Supply or orders changed. Review the updated quantities.")
			return
	if b.tab==2 and aux:
		var pending:=_pending(b,m)
		if pending.is_empty():return
		if b.context.get("group",{})!=pending:
			b.context.group=pending
			b.tip("Confirm %d listed processes here · supply inputs by hand or connect lines"%pending.size())
			return
		b.context.erase("group")
		var error:String=w.net.enqueue_list(id,pending,w.era(),w.sandbox)
		if error!="":b.tip(error)
		else:
			b.change_tab(1)
			b.tip("1 order added to this station" if pending.size()==1 else "%d orders added to this station"%pending.size())
		return
	b.context.erase("group")
	if b.tab==0:
		if not m.jobs.is_empty() and b.context.get("replace","")!=k:
			b.context.replace=k
			b.tip("Select the same process again to replace the queue")
			return
		var err:String=w.net.configure(id,k)
		if err!="":b.tip(err)
		else:
			b.query=""
			b.back()
			if w.get("districts"):
				w.districts.refresh()
				if w.net.held.has(id):
					var district:int=w.districts.owner(id)
					var tip:String=w.districts.hold(id)
					if k=="life_kit" and w.districts.refuge(district):tip="Return to "+w.districts.name(district)+"   ·   District watch → Relief"
					b.tip(tip)
	elif b.tab==3:
		if aux and k!="empty":
			b.context.erase("cancel")
			var order:=int(k.trim_prefix("job/"))
			var index:int=w.net.order_index(id,order)
			if index<0:b.tip("Order has already finished")
			elif index>0:b.child("configure",{"id":id,"moving":order})
			else:
				b.child("transfer",{"id":id})
				b.change_tab(1)
			return
		if k=="empty":
			b.change_tab(-2)
			return
		if b.context.get("cancel","")!=k:
			b.context.cancel=k
			b.tip("Confirm to return unfinished ingredients")
			return
		b.context.erase("cancel")
		for i in m.jobs.size():
			if m.jobs[i].id==int(k.substr(4)):
				var err:String=w.net.cancel_order(id,i)
				b.tip("Order cancelled" if err=="" else err)
				return
		b.tip("Order has already finished")
	else:
		var count:int=b.quantity()
		if b.tab==2:
			count=b.context.runs.get(k,0)-_count(m,k)
			if count<=0:
				b.change_tab(1)
				return
		var err:String=w.net.enqueue(id,k,count,w.era(),w.sandbox)
		if err!="":b.tip(err)
		else:b.tip("Queued   /   %d × "%count+w.net.recipes[k].name)
