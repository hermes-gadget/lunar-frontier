extends RefCounted
## The Trip column is a shopping list for one ascent, independent of what
## happens to be in the hold today. Only the dispatcher can move it.
const P:=preload("res://scripts/frontier/orbit/plans.gd")
const M:=preload("res://scripts/frontier/orbit/manifest.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")

static func _quote(b)->Dictionary:
	var w=b.w
	var o=w.orbit
	var s=o.routes
	var pad:int=b.subject()
	var route:Dictionary=s.fleet.get(pad,{})
	var stand:int=route.get("stand",pad)
	var bill:Dictionary=P.COST.get(b.context.design,{})
	var rack:Dictionary=o.dry()
	# Refund space and recalled flights count against capacity only.
	var held:=rack.duplicate()
	M.add(held,s.inbound().stock)
	var air:={}
	for ship:Dictionary in s.fleet.values():
		if ship.phase in ["climb","approach"] and not ship.recall:
			M.add(air,M.solids(ship.load))
	var due:={}
	var short:={}
	for k:String in bill:
		var n:=maxi(0,bill[k]-rack.get(k,0))
		if n:short[k]=n
		n-=int(air.get(k,0))
		if n>0:due[k]=n
	var issue:=""
	if not o.online():issue="Deploy Cairn first."
	elif not due:issue="Wait for the incoming flight." if short else "All parts are on the rack."
	var extra:=held.duplicate()
	M.add(extra,due)
	var stock_issue:=issue
	if not (w.sandbox and w.unlimited):stock_issue="Unlimited sandbox only."
	elif w.port.live_voyage():stock_issue="Wait for the flight to finish."
	elif not stock_issue and not M.Holds.fits(w.net.items,extra,o.cells(),o.limit()):
		stock_issue="Free more rack space for the full balance."
	var old:Dictionary=route.get("up",M.rules(true))
	var rule:=old.duplicate(true)
	rule.filter=due
	rule.fill=false
	rule.fluid=""
	var tare:float=s.cargo_capacity(route) if route else 0.
	var flight:=M.plan(w.net.items,rule,due,{},M.fresh(),held,o.cells(),o.limit(),0,tare)
	rule.filter=flight.loose
	if not issue:
		if not pad in w.port.manifests or not route.get("installed",false):issue="Install an Oriole on this pad."
		elif s.active(pad) or route.request or route.core:issue="Stop service and wait for the shuttle to return."
		elif route.cradle or old.fluid:issue="Disconnect the freight cradle and clear outbound fluid first."
		elif not rule.filter:issue="Make room in the station racks."
		elif M.sum(rule.filter)<rule.minimum:issue="Lower the outbound minimum first."
		elif not M.rule_ok(w.net.items,rule) or not M.load_ok(w.net.items,flight,tare):issue="Check the freight limits."
	return {"bill":bill,"pad":pad,"stand":stand,"rack":rack,"air":air,"short":short,"due":due,
		"ground":w.net.machines.get(pad,{}).get("stock",{}),
		"hold":w.net.machines.get(stand,{}).get("stock",{}),
		"old":old,"rule":rule,"issue":issue,"stock_issue":stock_issue,
		"weight":M.kg(w.net.items,flight),"slots":M.slots(w.net.items,flight)}

static func _offer(q:Dictionary,id:String)->Dictionary:
	if id=="supply":
		return {} if q.issue else {"pad":q.pad,"stand":q.stand,"old":q.old,"rule":q.rule}
	if id=="grant" and not q.stock_issue:return {"grant":q.due}
	return {}

static func populate(b)->void:
	if not b.subject():b.context.id=b.w.port._pad()
	var q:=_quote(b)
	b.heading("Project supplies",P.TITLE[b.context.design],[],false)
	for id:String in ["supply","grant"]:
		var grant:=id=="grant"
		if grant and not (b.w.sandbox and b.w.unlimited):continue
		var offer:=_offer(q,id)
		var confirm:bool=not offer.is_empty() and offer==b.context.get("review",{})
		var title:="Sandbox delivery" if grant else "Outbound filter"
		var note:="Full balance" if grant else "Pad %03d   /   Hold %03d"%[q.pad,q.stand]
		var text:String=q.stock_issue if grant else q.issue
		if not text:
			if grant:text="Add the full missing balance directly to Cairn, excluding incoming parts. No flight required."
			else:
				text="Replace outbound limits with Trip and turn off auto-fill. Return rules stay. Stage parts in Hold, then dispatch once."
				if M.sum(q.due)>M.sum(q.rule.filter):text+=" Replan after arrival for the rest."
				var back:Dictionary=b.w.orbit.routes.fleet[q.pad].back
				for k in q.rule.filter:
					if k in back.filter:
						text+=" Return also requests "+b.w.item(k)+". Check Route before dispatch."
						break
		var action:="Confirm delivery" if grant else "Replace filter"
		var verb:="Back" if not offer else (action if confirm else "Review")
		var status:="%d parts"%M.sum(q.due) if grant else "%d bays   %.1f kg"%[q.slots,q.weight]
		b.row(id,title,note,text,verb,"Cancel" if confirm else "",status,
			D.MINT if offer else Color("ffbb76"),{"offer":offer.duplicate(true),"confirm":confirm})

static func invoke(b,id:String,aux:bool)->void:
	var e:Dictionary=b.current()
	if not e or e.id!=id:return
	var d:Dictionary=e.details
	var prev:Dictionary=b.context.get("review",{})
	b.context.erase("review")
	if aux:b.rebuild();return
	if not d.offer:b.back();return
	var q:=_quote(b)
	var offer:=_offer(q,id)
	if not offer or offer!=d.offer:
		b.rebuild();b.tip("Supply changed. Review again.");return
	if not d.confirm or prev!=offer:
		b.context.review=offer.duplicate(true)
		b.rebuild()
		return
	if id=="grant":M.add(b.w.orbit.dry(),q.due)
	else:b.w.orbit.routes.fleet[q.pad].up=q.rule
	b.back()
	b.tip("Parts delivered" if id=="grant" else "Filter set. Shuttle still idle.")

static func draw(b,r:Rect2,e:Dictionary)->void:
	if not e:return
	var q:=_quote(b)
	D.heading(b,r,P.TITLE[b.context.design]+"   /   "+e.note,e.name,e.readout,D.GREEN)
	var a:=r.grow_individual(0.,-132.,0.,0.)
	var h:=clampf((a.size.y-145.)/(1.+q.bill.size()),28.,47.)
	var step:=a.size.x*.104
	var title:=a.size.x-7.*step
	var grant:bool=e.id=="grant"
	var order:Dictionary=q.due if grant else q.rule.filter
	var values:Array=[q.bill,q.rack,q.short,q.air,q.ground,q.hold,order]
	var labels:=["Need","Rack","Short","In air","Pad","Hold","Add" if grant else "Trip"]
	var i:=0
	var keys:Array=q.bill.keys()
	keys.push_front("")
	for key:String in keys:
		var at:=a.position+Vector2.DOWN*(i*h)
		b.draw_rect(Rect2(at,Vector2(a.size.x,h)),D.DARK if not i else (D.LIGHT if i%2 else D.PAPER))
		at+=Vector2(6.,.5*h)
		D.fit(b,at,b.w.item(key) if i else "Component",21,title-10.,D.INK if i else D.MINT,b.strong)
		for j in 7:
			var n:int=values[j].get(key,0)
			var caption:String=str(n) if i else labels[j]
			var ink:=D.NOTE if not n else (D.RED if j==2 else (D.GREEN if j==6 else D.INK))
			D.fit(b,at+Vector2.RIGHT*(title+step*(j+.5)-6.),caption,21,step-4.,ink if i else D.LIGHT,b.strong,.5)
		i+=1
	var hint:="Pad and Hold share one store." if q.pad==q.stand else "Only Hold feeds this flight."
	var detail:=a.grow_individual(0.,-i*h-12.,0.,0.)
	D.note(b,detail,hint+" Short is before arrivals.\n"+e.description,22,D.INK)
