extends RefCounted
## The Trip column is a shopping list for one ascent, independent of what
## happens to be in the hold today. Only the dispatcher can move it.
const P:=preload("res://scripts/frontier/orbit/plans.gd")
const M:=preload("res://scripts/frontier/orbit/manifest.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")

const Ship:=preload("res://scripts/frontier/orbit/voyage_parts.gd")

const Trade:=preload("res://scripts/frontier/orbit/trade.gd")
const RECIPES:={"apex_glass":"float","hollow_fibre":"draw","drift_meter":"drift","vacuum_spindle":"spindle"}

static func _design(b)->Dictionary:
	var yard:int=b.context.get("yard",-1)
	if yard>=0 and yard<b.w.orbit.voyage.YARDS.size():return b.w.orbit.voyage.YARDS[yard]
	var index:int=b.context.get("section",-1)
	if index>=0 and index<Ship.SECTIONS.size():return Ship.SECTIONS[index]
	var name:String=b.context.get("design","")
	return {"name":P.TITLE.get(name,"Supplies"),"stock":P.COST.get(name,{})}

# Housekeeping stores breathing time for one watch of three. A refill
# uses one unit only when a full 1,800 seconds will fit. Report that gap
# once for the shared reserve, never charge it to each requested fluid.
static func _reserve(o,fluid:String)->String:
	if fluid not in ["air","water"]:return ""
	var g=o.station.life
	if not g.crew:return ""
	var minutes:float=g.water/(60.*(g.crew/3.))
	var gap:=maxi(0,floori((g.air_cap-g.water)/1800.))
	var note:="Crew air    %.1f min"%minutes
	if gap:note+="    /    %d refill unit%s due now"%[gap,"" if gap==1 else "s"]
	return note+"\nCrew draw air first, then oxygen, then water through powered quarters. Trip covers the ship only. For extra, raise Liquid or gas limit in Route."

static func _quote(b,fluid:="")->Dictionary:
	var w=b.w
	var o=w.orbit
	var s=o.routes
	var pad:int=b.subject()
	var route:Dictionary=s.fleet.get(pad,{})
	var stand:int=route.get("stand",pad)
	var design:=_design(b)
	var bill:Dictionary=design.stock
	var ground:Dictionary=w.net.machines.get(pad,{}).get("stock",{})
	var hold:Dictionary=w.net.machines.get(stand,{}).get("stock",{})
	var rack:Dictionary=o.dry()
	# Refund space and recalled flights count against capacity only.
	var held:=rack.duplicate()
	var booked:Dictionary=s.inbound()
	M.add(held,booked.stock)
	var space:=maxi(0,o.bulk_capacity()-M.sum(o.bulk)-M.sum(booked.bulk))
	var wet:Dictionary=design.get("bulk",{})
	var arriving:={}
	var missing:={}
	var air:={}
	for ship:Dictionary in s.fleet.values():
		if ship.phase in ["climb","approach"] and not ship.recall:
			M.add(air,M.solids(ship.load))
			M.add(arriving,ship.load.bulk)
	for k:String in wet:
		missing[k]=maxi(0,wet[k]-o.bulk.get(k,0)-arriving.get(k,0))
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
	# The physical pad and linked bay are the verifiable lunar sources
	# for an orbital product. Never request more than has come back.
	var lunar:=due.duplicate()
	for k:String in due:
		if k not in RECIPES:continue
		var count:int=hold.get(k,0)
		if stand!=pad:count+=int(ground.get(k,0))
		if count:lunar[k]=mini(count,due[k])
		else:lunar.erase(k)
	if not issue and not lunar:issue="Make the remaining parts at Cairn. Choose their recipes below."
	var old:Dictionary=route.get("up",M.rules(true))
	var rule:=old.duplicate(true)
	rule.filter={} if fluid else lunar
	rule.fill=false
	rule.fluid=fluid
	if fluid:
		issue=""
		if not o.online():issue="Deploy Cairn first."
		elif not missing.get(fluid,0):issue="Enough in storage or on approach."
		elif not space:issue="Clear room in the station tanks."
		rule.amount=clampi(missing.get(fluid,0),1,M.CELL_UNITS)
	var tare:float=s.cargo_capacity(route) if route else 0.
	var flight:=M.plan(w.net.items,rule,lunar,missing,M.fresh(),held,o.cells(),o.limit(),space,tare)
	rule.filter=flight.loose
	if fluid:rule.amount=flight.bulk.get(fluid,0)
	if not issue:
		if not pad in w.port.manifests or not route.get("installed",false):issue="Install an Oriole on this pad."
		elif s.active(pad) or route.request or route.core:issue="Stop service and wait for the shuttle to return."
		elif route.cradle:issue="Disconnect the freight cradle in Route first."
		elif old.fluid and not wet:issue="Clear outbound fluid in Route first."
		elif not M.count(flight):issue="Make room in the station racks." if not fluid else "No tank load fits."
		elif M.count(flight)<rule.minimum:issue="Lower the outbound minimum first."
		elif not M.rule_ok(w.net.items,rule) or not M.load_ok(w.net.items,flight,tare):issue="Check the freight limits."
	return {"bill":bill,"pad":pad,"stand":stand,"rack":rack,"air":air,"short":short,"due":due,
		"ground":ground,"hold":hold,"wet":wet,"arriving":arriving,"missing":missing,"space":space,
		"reserve":_reserve(o,fluid),
		"old":old,"rule":rule,"issue":issue,"stock_issue":stock_issue,
		"weight":M.kg(w.net.items,flight),"slots":M.slots(w.net.items,flight)}

static func _offer(q:Dictionary,id:String)->Dictionary:
	if id=="supply" or id.begins_with("tank/"):
		return {} if q.issue else {"pad":q.pad,"stand":q.stand,"old":q.old,"rule":q.rule}
	if id=="grant" and not q.stock_issue:return {"grant":q.due}
	return {}

static func populate(b)->void:
	if not b.subject():b.context.id=b.w.port._pad()
	var q:=_quote(b)
	b.heading("Project supplies",_design(b).name,[],false)
	for id:String in ["supply","grant"]:
		var grant:=id=="grant"
		if grant and not (b.w.sandbox and b.w.unlimited):continue
		var offer:=_offer(q,id)
		var confirm:bool=not offer.is_empty() and offer==b.context.get("review",{})
		var title:="Sandbox delivery" if grant else "Outbound filter"
		var note:="Solid parts only" if grant else "Pad %03d   /   Hold %03d"%[q.pad,q.stand]
		var text:String=q.stock_issue if grant else q.issue
		if not text:
			if grant:text="Add the missing solids directly to Cairn, excluding incoming parts. No flight required."
			else:
				text="Set Trip as dry limits and disable auto-fill. Stage parts in Hold, then send once."
				if q.old.fluid:text+=" Clears the "+b.w.item(q.old.fluid)+" cell."
				if M.sum(q.due)>M.sum(q.rule.filter):text+=" Replan after arrival."
				for k in q.rule.filter:
					if k in RECIPES:
						text+=" Move returned "+b.w.item(k)+" into Hold to send it back up."
						break
				var back:Dictionary=b.w.orbit.routes.fleet[q.pad].back
				for k in q.rule.filter:
					if k in back.filter or back.fill:
						text+=" Return also requests "+b.w.item(k)+". Check Route before dispatch."
						break
		var action:="Confirm delivery" if grant else "Replace filter"
		var verb:="Back" if not offer else (action if confirm else "Review")
		var status:="%d parts"%M.sum(q.due) if grant else "%d bays   %.1f kg"%[q.slots,q.weight]
		b.row(id,title,note,text,verb,"Cancel" if confirm else "",status,
			D.MINT if offer else Color("ffbb76"),{"offer":offer.duplicate(true),"confirm":confirm})

	if q.wet:
		var stores:={}
		for tank:Dictionary in b.w.port._sources(q.pad):
			if tank.kind=="tank" and not tank.get("lashed",false):M.add(stores,tank.stock)
		for key:String in q.wet:_tank(b,key,stores)
	var products:=[]
	for key:String in q.bill:_include(products,key)
	for key:String in products:
		var recipe:Dictionary=Trade.LINES[RECIPES[key]]
		var bench:="Lab" if recipe.kind=="lab" else "Workshop"
		var badge:="%d due"%q.due.get(key,0) if q.bill.has(key) else "Input"
		var explanation:String=recipe.title+" at Cairn. Use the order to check materials and power."
		explanation+=" Only orbital products already at the pad or selected hold appear in Trip."
		b.row("make/"+key,b.w.item(key),bench+"   /   "+recipe.title,explanation,"View order","",badge,Color("91d9df"),
			{"product":key})
	if q.wet:
		var advice:="Send once for each fluid. Recheck stocks after docking."
		if q.wet.has("air") or q.wet.has("water"):advice+=" Crew can use stored air and water until assembly starts."
		b.row("service","Shuttle service","Route and dispatch",advice,"Open")

static func _include(products:Array,key:String)->void:
	if not RECIPES.has(key) or products.has(key):return
	products.append(key)
	for ingredient:String in Trade.LINES[RECIPES[key]].stock:_include(products,ingredient)

static func _tank(b,key:String,stores:Dictionary)->void:
	var q:=_quote(b,key)
	var id:="tank/"+key
	var offer:=_offer(q,id)
	var confirm:bool=not offer.is_empty() and offer==b.context.get("review",{})
	var text:String=q.issue
	if not text:
		text="Replace the outward order with this tank only. Solids and auto-fill off. Send once."
		if q.rule.amount<q.missing[key]:text+=" Replan for the rest."
		if stores.get(key,0)<q.rule.amount:text+=" Supply a powered tank within 110 m."
		if b.w.orbit.routes.fleet[q.pad].back.fluid==key:text+=" Return also asks for this fluid."
	var action:="Set tank" if confirm else "Review" if offer else "Back"
	var link:="Tank cell" if q.pad in b.w.port.manifests else ""
	var note:="%d left to send   /   %d free at Cairn"%[q.missing[key],q.space]
	b.row(id,"Tank   /   "+b.w.item(key),note,text,action,"Cancel" if confirm else link,
		"%d units"%q.rule.amount if offer else "Hold" if q.missing[key] else "Covered",
		D.MINT if offer else Color("91d9df"),{"offer":offer.duplicate(true),"confirm":confirm,"fluid":key,"stores":stores})

static func _focus(b,mode:String,key:String)->void:
	b.child("orbit",{"id":b.subject(),"mode":mode})
	for i in b.rows.size():
		var id:String=b.rows[i].id
		if id==key or (mode=="exchange" and id.begins_with("trade/order/") and id.ends_with("/"+key)):
			b.choose(i)
			b._reveal()
			break

static func invoke(b,id:String,aux:bool)->void:
	var e:Dictionary=b.current()
	if not e or e.id!=id:return
	var d:Dictionary=e.details
	var prev:Dictionary=b.context.get("review",{})
	b.context.erase("review")
	if aux:
		if e.aux=="Tank cell":_focus(b,"up","fluid")
		else:b.rebuild()
		return
	if id=="service":_focus(b,"port","course");return
	if d.has("product"):_focus(b,"exchange",RECIPES[d.product]);return
	if not d.offer:b.back();return
	var q:=_quote(b,d.get("fluid",""))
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
	var fluid:String=e.details.get("fluid","")
	var q:=_quote(b,fluid)
	D.heading(b,r,_design(b).name+"   /   "+e.note,e.name,e.readout,D.GREEN)
	var a:=r.grow_individual(0.,-132.,0.,0.)
	var lines:int=q.wet.size() if fluid else q.bill.size()
	var h:=clampf((a.size.y-145.)/(1.+lines),28.,47.)
	var step:=a.size.x*.104
	var title:=a.size.x-7.*step
	var grant:bool=e.id=="grant"
	var order:Dictionary=q.due if grant else q.rule.filter
	var values:Array=[q.bill,q.rack,q.short,q.air,q.ground,q.hold,order]
	var labels:=["Need","Rack","Short","In air","Pad","Hold","Add" if grant else "Trip"]
	var i:=0
	var keys:Array=q.bill.keys()
	var hint:="Pad and Hold share one store." if q.pad==q.stand else "Only Hold feeds this flight."
	if fluid:
		keys=q.wet.keys()
		values=[q.wet,b.w.orbit.bulk,q.arriving,q.missing,e.details.stores,{}]
		values[5][fluid]=q.rule.amount
		labels=["Need","Here","In air","Due","Pad","Trip"]
		hint="One fluid per trip. Pad counts nearby powered tanks."
		if q.reserve:hint=q.reserve+"\nPad counts nearby powered tanks."
		title=a.size.x-6.*step
	elif q.wet:
		hint+=" Choose a Tank row for fluids."
	if a.size.x<780. or a.size.y<145.+28.*(1+lines):
		var summary:String=hint+"\n"+e.description if q.reserve else e.description+"\n"+hint
		for k:String in keys:
			summary+="\n"+b.w.item(k)+"   /   "
			for j in labels.size():summary+=labels[j]+" "+str(values[j].get(k,0))+"   "
		D.note(b,a,summary,22,D.INK)
		return
	keys.push_front("")
	for key:String in keys:
		var at:=a.position+Vector2.DOWN*(i*h)
		b.draw_rect(Rect2(at,Vector2(a.size.x,h)),D.DARK if not i else (D.LIGHT if i%2 else D.PAPER))
		at+=Vector2(6.,.5*h)
		D.fit(b,at,b.w.item(key) if i else "Component",21,title-10.,D.INK if i else D.MINT,b.strong)
		for j in labels.size():
			var n:int=values[j].get(key,0)
			var caption:String=str(n) if i else labels[j]
			var gap:=3 if fluid else 2
			var ink:=D.NOTE if not n else (D.RED if j==gap else (D.GREEN if j==labels.size()-1 else D.INK))
			if i and j==6 and not grant and key in RECIPES and not n and key in q.due:
				caption="Lab" if Trade.LINES[RECIPES[key]].kind=="lab" else "Shop"
				ink=D.GREEN
			D.fit(b,at+Vector2.RIGHT*(title+step*(j+.5)-6.),caption,21,step-4.,ink if i else D.LIGHT,b.strong,.5)
		i+=1
	var detail:=a.grow_individual(0.,-i*h-12.,0.,0.)
	D.note(b,detail,hint+("\n" if fluid else " Short is before arrivals.\n")+e.description,22,D.INK)
