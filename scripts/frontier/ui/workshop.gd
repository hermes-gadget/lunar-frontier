extends RefCounted
## A suggestion never installs a recipe or moves cargo. Each station takes
## its own orders, from the operator at the console.
const Supply:=preload("res://scripts/frontier/sim/supply.gd")

static func _count(m:Dictionary,key:String)->int:
	var n:=0
	for job in m.jobs:
		if job.recipe==key:n+=job.remaining
	return n

static func _description(w:Node,r:Dictionary,n:int)->String:
	var inputs:={}
	var outputs:={}
	Supply.add(inputs,r.inputs,n)
	Supply.add(outputs,r.outputs,n)
	return "Input\n"+(w.goods(inputs) if inputs else "Geological seam")+"\n\nOutput\n"+w.goods(outputs)+"\n\n%.1f s   /   %.2f kW at nominal speed"%[r.seconds*n,r.kw]

static func _amount(b,k:String,recipe:Dictionary,count:int,track:=false)->void:
	var w:Node=b.w
	var m:Dictionary=w.net.machines[b.subject()]
	var booked:=_count(m,k)
	var status:=("1 run" if count==1 else "%d runs"%count)+"   /   %.1f s"%(recipe.seconds*count)
	var more:=maxi(0,count-booked) if track else count
	var description:=_description(w,recipe,count)
	if booked>0:description+=("\n1 run already queued" if booked==1 else "\n%d runs already queued"%booked)
	if track:description+="\n\nCounts nearby machines and incoming parcels. Transfer stock by hand or connect lines."
	b.row(k,recipe.name,status,description,"Queue ×%d"%more if more else "Review queue","","×%d"%booked if booked else "ADD",b.OKAY if booked else b.TEXT)

static func populate(b)->void:
	var w:Node=b.w
	var id:int=b.subject()
	if id not in w.net.machines:return
	var m:Dictionary=w.net.machines[id]
	var card:Dictionary=w.net.cards[m.kind]
	var jobs:="1 order" if m.jobs.size()==1 else "%d orders"%m.jobs.size()
	b.heading(card.name,"Station %03d    /    "%id+jobs,["Repeat","Batch","Tracked","Queue"])
	if b.tab==3:
		if m.jobs.is_empty():
			var note:="Idle until the next order" if m.limited else "Continuous operation"
			b.row("empty","No queued orders",note,"Choose a finite number of runs on Batch. Use Repeat to run continuously. Track a design in Construction to see suggested orders.","Choose batch")
		for i in m.jobs.size():
			var job:Dictionary=m.jobs[i]
			var r:Dictionary=w.net.recipes[job.recipe]
			var name:="%02d    %s"%[i+1,r.name]
			var state:String=m.status if i==0 else "Waiting"
			var key:="job/"+str(job.id)
			var confirm:bool=b.context.get("cancel","")==key
			var note:=_description(w,r,job.remaining)+"\n\nCancelling returns unfinished inputs to this station. Finished products stay in its output."
			b.row(key,name,state,note,"Confirm cancel" if confirm else "Cancel order","Queue inputs","%d / %d"%[job.total-job.remaining,job.total],b.OKAY if i==0 else b.SUB)
		return
	if b.tab==2:
		var pinned:Dictionary=w.pilot.checklist
		if pinned.is_empty():
			b.row("empty","No tracked list","Track a design from Construction","Select Plan on a building, shipment or recipe, then Track on visor. Only steps suitable for this machine appear here.","")
			return
		# Keep the estimate stable while the player inspects the list. A
		# fresh visit recomputes it from the pilot's current location.
		if not b.context.has("runs"):
			var plan:Dictionary=w.net.plan_bundle(w.works.target_items(pinned),w.era(),w.works.workshop_stock(w.actor.position).total,pinned.get("preferred",{}),w.sandbox,pinned.get("portable",false))
			b.context.runs=plan.runs
		var runs:Dictionary=b.context.runs
		var eligible:Array=w.net.options(id,w.era(),w.sandbox)
		var found:=false
		for k in runs:
			if k not in eligible:continue
			found=true
			_amount(b,k,w.net.recipes[k],runs[k],true)
		if not found:b.row("empty","No steps for this machine",w.works.target_name(pinned),"Local stock, nearby machine buffers and incoming parcels count first. Check On site in the parts planner. Move required goods to a depot or your pack.","")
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
		var desc:=_description(w,r,1)
		if not m.jobs.is_empty():desc+="\n\nRepeat replaces all %d queued orders. Select twice to confirm."%m.jobs.size()
		b.row(k,r.name,"%.1f s   /   %.2f cycles per minute"%[r.seconds,60./r.seconds],desc,verb,"","SET" if selected else "",b.OKAY if selected else b.TEXT)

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
			b.tip("%d orders added to this station"%pending.size())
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
	elif b.tab==3:
		if aux and k!="empty":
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
