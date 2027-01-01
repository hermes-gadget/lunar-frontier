extends RefCounted
## Field book entry point. Selection is local to the book. Only confirmed
## immutable receipts go to the works ledger or the orbital exchange.
const C:=preload("res://scripts/frontier/legacy/charters.gd")
const Standing:=preload("res://scripts/frontier/legacy/standing.gd")
const Fields:=preload("res://scripts/frontier/legacy/sky_fields.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Plate:=preload("res://scripts/frontier/legacy/mural.gd")
const BRIGHT:=Color("a1e5cc")
const AMBER:=Color("efbf8d")

static func _pin(b,site:int)->void:
	var w:Node=b.w
	if site not in w.works.sites:
		b.tip("Site removed. Choose another location.")
		return
	w.pilot.pin={"name":w.works.site_name(site),"pos":w.works.sites[site].pos,"site":site}
	b.close()

static func _focus(b,id:String)->void:
	for i in b.rows.size():
		if b.rows[i].id==id:
			b.choose(i)
			b._reveal()
			return

static func _site_list(b,key:String)->void:
	var w:Node=b.w
	b.heading("Project location",C.NAMES[key],[],false)
	for candidate:Dictionary in Standing.candidates(w,key):
		var id:int=candidate.id
		var issue:=Standing.issue(w,key,id)
		var name:String=w.works.site_name(id)
		var note:="%03d   /   %s"%[id,b.distance_text(sqrt(candidate.d))]
		var explanation:String=issue if issue else "Select the location to prepare its installation receipt."
		explanation+="\n\n"+C.SITING[key]+"\n\nBring supplies within 22 m of the selected base."
		b.row("choose/"+str(id),name,note,explanation,"Select" if not issue else "","Mark", "Check" if issue else "Site",AMBER if issue else BRIGHT,{"site":id,"key":key})
	if not b.rows:
		b.row("design","Plan a "+C.SITE_NAMES[key],"No sites installed",C.SITING[key],"Plan parts","","",b.TEXT,{"key":key})

static func _site_text(b,key:String,id:int)->String:
	if not Standing.present(b.w,key,id):return "No "+C.SITE_NAMES[key]+" installed"
	var p:Vector3=b.w.works.sites[id].pos
	return "%s %03d   /   %s"%[b.w.works.site_name(id),id,b.distance_text(b.w.actor.position.distance_to(p))]

static func _material(b,item:String,qty:int,progress:String,text:String)->void:
	b.row("need/"+item,b.w.item(item),progress,text,"Plan parts","Find stock","×%d"%qty,b.TEXT,{"item":item,"qty":qty})

static func _review(b)->void:
	var paper:Dictionary=b.context.review
	var stamp:Dictionary=paper.stamp
	var title:="Confirm delivery"
	var desc:String=paper.copy
	match stamp.op:
		"accept":
			title="Accept tender"
			desc+="\n\nThis order stays open across saves. It only counts goods reaching the station after you accept."
		"exchange":
			title="Release cargo"
			desc+="\n\nGive these solids to the orbital crew. Payment takes their place in the orbital racks."
		"relocate":
			title="Reconnect site"
			desc+="\n\nThe old site has been removed. Materials stay paid. The new site begins a fresh service watch."
			if stamp.key=="array":desc+=" Calibrate all three fields again at the new dish."
		"install":
			desc+="\n\nParts become permanent fittings on site %03d. Removing the site will not refund them."%stamp.id
	b.heading("Review",paper.title,[],false)
	b.row("approve",title,paper.title,desc,"Confirm","Cancel","",AMBER,{"ticket":stamp})

static func _offer(b,entry:Dictionary,ticket:Dictionary)->void:
	var q:Dictionary=entry.details
	var receipt:={"stamp":ticket.duplicate(true),"title":entry.name,"copy":q.review}
	b.child("legacy",{"review":receipt})

static func _watch(key:String,level:int)->String:
	match key:
		"vault":return "Connect furnished rooms by clear, pressurised aisles. Invite teams in Districts. People in transit count after arrival."
		"rail":return "Only connected rail services count. Ride to a terminus. Deliver separate loaded parcels. Earlier traffic is excluded from the first payment."
		"array":
			if level==0:return "Power the relay. The dish rotates in azimuth and elevation as the drives come online."
			if level==1:return "Power a second relay at least 400 m from the primary. The baseline is measured across the surface."
			return "Build a 1.5 km baseline. A third powered relay must sit at least 300 m off the line between the dish and its farthest partner."
	return ""

static func _field_note(sky:Dictionary,i:int)->String:
	var f:Array=Fields.FIELDS[i]
	var progress:="%d / %d s exposed"%[sky.exposure[i],f[3]]
	if sky.field==i and sky.settle:return "Slewing   ·   %d s"%sky.settle
	if sky.field==i:return "Tracking   ·   "+progress
	return progress

static func _sky(b,q:Dictionary)->void:
	var sky:Dictionary=q.get("sky",Fields.fresh())
	var info:=Standing.read(b.w,"array",q,q.site)
	for i in Fields.FIELDS.size():
		var f:Array=Fields.FIELDS[i]
		var done:bool=sky.exposure[i]==f[3]
		var note:="Bearing %03d°    /    Elevation %d°"%[f[1],f[2]]
		var copy:="Select one field. Allow 28 s to aim, then %d s to expose. Power all three relays. Switching fields or losing power saves exposed seconds.\n\nFinish all three to mark the nearest open seam of each material."%f[3]
		if not info.live:copy=info.issue+"\n\nRestore service to resume. Recorded exposures are safe."
		elif done:
			copy="Live geometry to the farthest relay\n"+Fields.result(i,info.baseline)
			if Fields.solved(sky):copy+="\n\nUse Nearest on a material below."
		var action:="Observe" if info.live and not done and sky.field!=i else "Refresh"
		b.row("field/"+str(i),f[0],note,copy,action,"","Filed" if done else _field_note(sky,i),
			BRIGHT if done else AMBER,{"field":i,"relay":q.site,"observe":action=="Observe"})

static func _goal(b,key:String,id:int)->void:
	var w:Node=b.w
	var x=w.legacy
	var view:Dictionary=x.inspect(key,id)
	var q:Dictionary=x.state.jobs[key]
	var phase:Array=view.phase
	var level:int=view.level
	var current:=mini(3,level+1)
	var live:bool=view.reading.live
	var here:=_site_text(b,key,id)
	var installed:=Standing.present(w,key,q.site)
	var done:=level==3
	var ticket:Dictionary=view.ticket
	var launch:="Review cargo" if ticket else "Conditions"
	var action:="conditions"
	var group:="Phase %d of 3   /   %s"%[current,phase[0]]
	var status:="%d / 3"%level
	var review:=""
	var copy:=here+"\n"
	if ticket:
		action="review"
		if ticket.op=="relocate":
			launch="Reconnect"
			review="Old site %03d   →   %s"%[q.site,here]
		else:
			review="%s\n%s\n\n"%[here,phase[0]]
			if w.unlimited:review+="Unlimited sandbox supplies\n"+w.goods(view.offer)
			else:review+="\n".join(view.sources)
		copy+=review.trim_prefix(here+"\n")
	elif done:
		group="Commissioned   /   "+view.reading.facts
		status="Online" if live else "Offline"
		copy+=C.SERVICE[key]
		if key=="array":copy+="\n\nChoose a sky field below. Calibrate all three to unlock the nearest seam chart."
	elif view.funded:
		status="%d / %d s"%[floori(view.watch),int(phase[2])]
		copy+="Installation complete. The service watch advances during qualifying work and pauses during outages."
	else:
		copy+=C.SITING[key]+"\n\nStill to deliver   /   "+w.goods(view.due)
		if not id:
			launch="Plan site"
			action="design"
		elif not installed and not view.near:
			launch="Choose site"
			action="sites"
		elif view.due:
			launch="Plan next"
			action="first"
	if view.issue:copy+="\n\n"+view.issue
	if not installed and not ticket and id and Standing.issue(w,key,id):
		launch="Choose site"
		action="sites"
	var top:={"key":key,"site":id,"level":level,"ticket":ticket,"review":review,"action":action,
		"online":live and (done or view.funded),"group":group,"plate":key}
	b.row("project",C.NAMES[key],group,copy,launch,"Mark" if id else "",status,BRIGHT if live else b.TEXT,top)
	var why:String=view.reading.issue if view.reading.issue else "Service conditions met."
	var detail:=why+"\n\n"+_watch(key,level)
	if not done:detail+="\n\nFund the full stage, then run for %d s. Watch time survives interruptions."%int(phase[2])
	b.row("conditions","Service watch",view.reading.facts,detail,"Project","","Ready" if live else "Check",BRIGHT if live else AMBER,
		{"readings":view.reading.rows,"group":C.NAMES[key]})
	if not installed:
		b.row("sites","Choose a site",here,C.SITING[key],"Locations","","",b.TEXT,{"key":key})
	b.row("design","Plan a "+C.SITE_NAMES[key],here,C.SITING[key],"Plan parts","Mark" if id else "","",b.TEXT,{"key":key,"site":id})
	for item:String in view.due:
		var supplied:int=q.paid.get(item,0)
		var due:int=view.due[item]
		var note:="%d of %d installed"%[supplied,phase[1][item]]
		var usage:="%s\n%s\n\nBring %d × %s to the site. Use the pack, a parked vehicle or a local depot. Deliver in batches from the project row."%[here,phase[0],due,w.item(item)]
		_material(b,item,due,note,usage)
	if key=="rail":
		if id in w.freight.transit.stops and not w.orbit.away():
			b.row("dispatch","Rail timetable",here,"Set up services, review transfer stations and inspect freight. Passenger rides are counted on arrival at a terminus.","Dispatch","","",b.TEXT,{"site":id})
		for line_id:int in view.reading.get("lines",[]):
			var line:Dictionary=w.freight.transit.lines[line_id]
			var route:String=w.freight.transit.label(line.a)+"   →   "+w.freight.transit.label(line.b)
			var label:="Line %03d    /    %.2f km"%[line_id,line.length*.001]
			var info:="Lifetime on this line\n%d passenger rides    ·    %d parcels delivered\n\nProject totals begin with the first installation payment."%[line.get("passengers",0),Standing._total(line)]
			b.row("line/"+str(line_id),label,route,info,"Dispatch" if not w.orbit.away() else "","","",b.TEXT,{"route":line_id})
	if key=="array" and done:_sky(b,q)
	if key=="array" and done and live:
		var chart:Dictionary=x.chart()
		var closest:Dictionary=x.chart(true)
		for item:String in chart:
			var seam:Dictionary=chart[item]
			var note:="%d%% grade    /    %s from array"%[seam.grade,b.distance_text(seam.distance)]
			var desc:="Highest grade open seam measured by Long Night. On a tie, the closer seam takes priority.\n\nMark on the visor. A field core and an extractor still require a visit."
			var near:Dictionary=closest.get(item,{})
			if near:desc+="\n\nNearest to array   /   %d%% grade    ·    %s"%[near.grade,b.distance_text(near.distance)]
			b.row("beam/"+item,seam.name,note,desc,"Mark seam","Nearest" if near else "","",BRIGHT,{"beam":seam,"item":item,"near":near})
	var steps:=[]
	for i in 3:
		var spec:=C.stage(key,i)
		steps.append("%d   %s   ·   %d s\n%s"%[i+1,spec[0],int(spec[2]),w.goods(spec[1])])
	b.row("future","All phases","Three permanent installations","\n\n".join(steps),"Project")
	b.row("returns","Service income","Paid with orbital handovers",C.SERVICE[key],"Exchange")

static func _exchange(b)->void:
	var w:Node=b.w
	var x=w.legacy
	var quote:Dictionary=x.tender()
	var job:Dictionary=quote.job
	var order:Dictionary=x.state.order
	var ticket:Dictionary=quote.ticket
	var status:="Open" if order.active else "Offered"
	var group:="Tender %03d    /    %d %s"%[job.number+1,job.lots,"lot" if job.lots==1 else "lots"]
	var desc:String=job.text+"\n\nCargo   /   "+w.goods(job.bill)
	var review:String="Cargo   /   "+w.goods(job.bill)+"\n\nPayment   /   "+w.goods(quote.fees)
	if order.active:
		if quote.awaiting:desc+="\n\nAwaiting   /   "+w.goods(quote.awaiting)
		elif quote.missing:desc+="\n\nRestore   /   "+w.goods(quote.missing)
		else:desc+="\n\nPayment   /   "+w.goods(quote.fees)
	else:desc+="\n\nPayment   /   "+w.goods(quote.fees)
	if quote.issue:desc+="\n"+quote.issue
	var action:="Review order" if not order.active else "Review handover"
	if not ticket:action="Services"
	elif order.active:status="Arrived"
	b.row("tender",job.title,group,desc,action,"Services",status,BRIGHT if ticket else AMBER,
		{"ticket":ticket,"review":review,"group":group,"plate":"exchange","online":order.active,"level":0})
	for item:String in job.bill:
		var qty:int=job.bill[item]
		var arrived:int=order.landed.get(item,0)
		var amount:int=w.orbit.dry().get(item,0)
		var need:=maxi(qty-arrived,qty-amount)
		var note:="%d / %d arrived   ·   %d stored"%[arrived,qty,amount]
		var usage:="Only newly landed orbital cargo counts. Keep the full amount in the rack for handover. Stock spent elsewhere must be replaced."
		if need:_material(b,item,need,note,usage)
		else:b.row("paid/"+item,w.item(item),note,usage,"Services","","Ready",BRIGHT)
	var bonuses:String="\n".join(quote.services) if quote.services else "Commission an installation and maintain service to earn more."
	var ledger:String="Base fee   /   "+w.goods(job.fees)+"\n\nOperating works\n"+bonuses+"\n\nTotal payment   /   "+w.goods(quote.fees)
	b.row("fees","Station payment","%d completed tenders"%order.number,ledger,"Services")
	b.row("flights","Supply flights","Load the orbital racks","Build a shuttle service. Deliver the requested solids, then exchange them here. Full racks and space reserved for arrivals can delay handover.","Services")

static func populate(b)->void:
	var x=b.w.legacy
	if not x.unlocked():
		b.heading("Continuing works","Lunar programme",[],false)
		b.row("leave","Free play","Complete the programme","Return after the Mars departure.","Back")
		return
	if b.context.has("review"):
		_review(b)
		return
	if b.context.has("sites"):
		_site_list(b,b.context.sites)
		return
	b.heading("Continuing works","Lunar programme   /   Free play",C.TABS,false)
	if b.tab==3:
		_exchange(b)
		return
	var key:String=C.KEYS[b.tab]
	var selected:int=b.context.get("base/"+key,0)
	if not Standing.present(b.w,key,selected):selected=x.suggest(key)
	_goal(b,key,selected)

static func invoke(b,id:String,aux:bool)->void:
	var x=b.w.legacy
	var e:Dictionary=b.current()
	if id!=e.get("id"):return
	var data:Dictionary=e.details
	if id=="leave":
		b.back()
		return
	if not x.unlocked():return
	if id=="approve":
		var text:String="Review cancelled." if aux else x.confirm(data.ticket)
		b.back()
		b.rebuild()
		b.tip(text)
		return
	if data.has("site") and aux:
		_pin(b,data.site)
		return
	if id.begins_with("choose/"):
		if Standing.issue(b.w,data.key,data.site):
			b.tip("Select a suitable site.")
			return
		b.back()
		b.context["base/"+str(data.key)]=data.site
		b.rebuild(false)
		_focus(b,"project")
		return
	if id=="project":
		match data.action:
			"review":_offer(b,e,data.ticket)
			"sites":b.child("legacy",{"sites":data.key})
			"design":b.child("plan",{"design":C.ANCHORS[data.key],"n":1})
			"first":
				for row:Dictionary in b.rows:
					if row.id.begins_with("need/"):
						b.child("plan",{"item":row.details.item,"n":row.details.qty})
						break
			_:_focus(b,"conditions")
	elif id in ["conditions","future"]:_focus(b,"project")
	elif id=="sites":b.child("legacy",{"sites":data.key})
	elif id=="design":b.child("plan",{"design":C.ANCHORS[data.key],"n":1})
	elif id.begins_with("need/"):
		if aux:b.child("sources",{"item":data.item})
		else:b.child("plan",{"item":data.item,"n":data.qty})
	elif id=="returns":b.change_tab(3-b.tab)
	elif id=="dispatch" and data.site in b.w.freight.transit.stops and not b.w.orbit.away():
		b.child("dispatch",{"id":data.site})
	elif id.begins_with("line/") and data.route in b.w.freight.transit.lines and not b.w.orbit.away():
		b.child("dispatch",{"line":data.route})
	elif id.begins_with("field/"):
		var response:String=x.observe(data.relay,data.field) if data.observe else ""
		b.rebuild()
		_focus(b,id)
		if response:b.tip(response)
	elif id.begins_with("beam/"):
		var beam:Dictionary=data.near if aux else data.beam
		if not beam or x.chart(aux).get(data.item)!=beam:
			b.tip("Reading changed. Check the array.")
			return
		b.w.pilot.pin={"name":beam.name,"pos":beam.pos,"id":beam.id}
		b.close()
	elif id=="tender" and not aux and data.ticket:_offer(b,e,data.ticket)
	elif id in ["fees","flights","tender"] or id.begins_with("paid/"):b.child("orbit")

static func draw(b,r:Rect2,e:Dictionary)->bool:
	if b.page!="legacy" or e.is_empty():return false
	var q:Dictionary=e.details
	var readout:String=e.readout
	if q.has("field"):
		var sky:Dictionary=b.w.legacy.state.jobs.array.get("sky",Fields.fresh())
		readout=_field_note(sky,q.field)
	D.heading(b,r,q.get("group",e.note),e.name,readout,e.tint.darkened(.54) if readout else D.NOTE)
	var body:=r.grow_individual(0.,-142.,0.,0.)
	if q.has("plate") and body.size.y>295.:
		var h:=clampf(body.size.y*.34,112.,204.)
		var frame:=Rect2(body.position,Vector2(body.size.x,h))
		Plate.new().paint(b,frame,q.plate,q.level,q.online)
		body=body.grow_individual(0.,-h-20.,0.,0.)
	if q.get("readings",[]) and body.size.y>296.:
		var room:=minf(58.,(body.size.y-136.)/q.readings.size())
		for row:Array in q.readings:
			var at:=body.position+Vector2.DOWN*room*.5
			D.fit(b,at,row[0],23,body.size.x*.57,D.INK,b.strong)
			D.fit(b,at+Vector2.RIGHT*body.size.x,row[1],23,body.size.x*.43,D.GREEN if row[2] else D.RED,b.strong,1.)
			D.rule(b,body.position+Vector2.DOWN*room,body.size.x)
			body=body.grow_individual(0.,-room,0.,0.)
		body=body.grow_individual(0.,-16.,0.,0.)
	D.note(b,body,e.description,23,D.INK)
	return true
