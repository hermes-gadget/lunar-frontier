extends RefCounted
## The tracing table also services installed sections. All edits are tentative
## until the operator reviews a priced selection and confirms it.
const Service:=preload("res://scripts/frontier/sim/section_service.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const MODES:=["upgrades","services","socket"]
const LEAD:={"upgrades":"One tier per stage","services":"External connections","socket":"Choose a terminal"}
const HELP:={"upgrades":"Select lines to improve. Belts, lifts and pipes keep their cargo and positions.",
	"services":"Select the endpoints to reconnect. Other ports stay open for manual routing.",
	"socket":"Choose an installed endpoint to preview a route. Back leaves the selection unchanged."}

static func _name(w:Node,id:int)->String:
	return "%s  ·  %03d"%[w.works.site_name(id),id] if id in w.works.sites else "Open"

static func _summary(socket:Dictionary)->String:
	if socket.kind=="power":return "Power lead"
	return "%s   /   %s   /   T%d"%[socket.kind.capitalize(),"Output" if socket.out else "Input",socket.tier]

static func _refresh(w:Node,c:Dictionary)->void:
	c.armed=false
	if c.mode=="services":
		c.ports=Service.ports(w,c.ids)
		c.quote=Service.connect_quote(w,c.ids,c.choices,c.remote)
	else:
		c.tracks=Service.tracks(w,c.ids)
		c.quote=Service.upgrade_quote(w,c.ids,c.chosen,c.remote)

static func _affordable(w:Node,c:Dictionary)->void:
	c.chosen=[]
	if not c.ids or c.ids[0] not in w.works.sites:return
	var at:Vector3=w.works.sites[c.ids[0]].pos
	var stock:Dictionary=w.works.available(at,c.remote)
	# Prefer internal runs over connections to neighbouring plants.
	for inside in [true,false]:
		for uid in c.tracks:
			var step:=Service.step_offer(w,uid)
			if step.error or inside!=(step.a in c.ids and step.b in c.ids):continue
			if Service.Supply.shortfall(step.cost,stock):continue
			Service.Supply.add(stock,step.cost,-1)
			c.chosen.append(uid)

static func begin(b,ids:Array,mode:String)->void:
	var c:={"mode":mode,"ids":ids.duplicate(),"remote":b.w.work.remote,"choices":{},"chosen":[]}
	if mode=="upgrades":
		c.tracks=Service.tracks(b.w,c.ids)
		for id in c.tracks:
			var step:=Service.step_offer(b.w,id)
			if not step.error and step.a in ids and step.b in ids:c.chosen.append(id)
	_refresh(b.w,c)
	b.open("outlines",c,b.visible)

static func populate(b)->void:
	var w:Node=b.w
	var c:Dictionary=b.context
	if c.mode=="socket":
		var socket:Dictionary=c.socket
		b.heading(socket.name,"Service terminal",[],false)
		b.row("unplug","Leave open","Run this line later by hand","","Skip")
		for target in c.targets:
			if target.target not in w.works.sites:continue
			var note:="%.1f m   ·   "%target.distance+_summary(socket)
			b.row("pick/"+str(target.target),_name(w,target.target),note,"","Select","","",b.TEXT,{"target":target.target})
		return
	var upgrade:bool=c.mode=="upgrades"
	b.heading("Upgrade section" if upgrade else "Connect services","Installed equipment",[],false)
	var count:int=c.chosen.size() if upgrade else c.choices.size()
	var note:="%d selected    /    %s"%[count,"Paid in place" if upgrade else "New lines"]
	var verb:="Confirm" if c.armed else "Review"
	b.row("commit","Apply one stage" if upgrade else "Connect selected",note,"",verb)
	if upgrade:
		b.row("funded","Fit local stock","Select the lines you can supply now","","Select")
		b.row("clear","Clear selection","Leave all installed ratings unchanged","","Clear")
		for uid in c.tracks:
			var line:Dictionary=w.net.links.get(uid,{})
			if not line:continue
			var step:=Service.step_offer(w,uid)
			var label:="%s  %03d   ·   T%d"%[line.kind.capitalize(),uid,line.tier]
			if not step.error:label+="  →  T%d"%step.after
			var ends:="%03d  →  %03d    /    %.1f m"%[line.a,line.b,line.length]
			if line.a not in c.ids or line.b not in c.ids:ends+="   ·   External"
			var toggle:="Check" if step.error else "Remove" if uid in c.chosen else "Add"
			b.row("track/"+str(uid),label,step.error if step.error else ends,"",toggle,"","",b.TEXT,{"uid":uid,"step":step})
	else:
		for key in c.ports:
			var port:Dictionary=c.ports[key]
			var target:int=c.choices.get(key,0)
			var label:=_name(w,target) if target else _summary(port)
			b.row("port/"+key,port.name,label,"","Change" if target else "Choose","","",b.TEXT,{"key":key,"target":target})
	b.row("refresh","Recheck supplies","Review stock and installed lines","","Refresh")

static func invoke(b,id:String)->void:
	var c:Dictionary=b.context
	var w:Node=b.w
	if c.mode=="socket":
		var key:String=c.key
		var target:=0 if id=="unplug" else id.get_slice("/",1).to_int()
		b.back()
		if b.visible and b.page=="outlines" and b.context.mode=="services":
			c=b.context
			if target:c.choices[key]=target
			else:c.choices.erase(key)
			_refresh(w,c)
		return
	if id.begins_with("port/"):
		var key:=id.trim_prefix("port/")
		if key not in c.ports:b.tip("The installation changed");return
		var socket:Dictionary=c.ports[key]
		var targets:=Service.candidates(w,c.ids,socket,c.remote)
		c.armed=false
		b.child("outlines",{"mode":"socket","ids":c.ids,"socket":socket,"key":key,"remote":c.remote,"targets":targets})
		return
	if id.begins_with("track/"):
		var uid:=id.get_slice("/",1).to_int()
		if uid in c.chosen:c.chosen.erase(uid)
		else:
			var step:=Service.step_offer(w,uid)
			if step.error:b.tip(step.error);return
			c.chosen.append(uid)
	elif id=="commit":
		if not c.armed:
			_refresh(w,c)
			if c.quote.error:b.tip(c.quote.error);return
			if c.quote.receipt.missing:b.tip("Need "+w.goods(c.quote.receipt.missing));return
			c.armed=true
			b.tip("Confirm to pay and apply this selection")
			return
		var issue:=Service.upgrade(w,c.quote) if c.mode=="upgrades" else Service.connect_selected(w,c.quote)
		if issue:
			_refresh(w,c)
			b.tip(issue)
			return
		if c.mode=="upgrades":
			var n:int=c.chosen.size()
			c.chosen.clear()
			_refresh(w,c)
			b.tip("Stage complete   ·   %d lines improved"%n)
		else:
			var n:int=c.choices.size()
			b.back()
			if b.visible:b.tip("%d service lines connected"%n)
			else:w.report("Services connected","%d lines installed"%n)
		return
	elif id=="funded":_affordable(w,c)
	elif id=="clear":c.chosen.clear()
	_refresh(w,c)
	b.message=""

static func _machine(b,id:int,mid:Vector2,side:float)->void:
	var w:Node=b.w
	var box:=Rect2(mid-Vector2.ONE*side*.5,Vector2.ONE*side)
	if id and w.works.sites.has(id):D.Prints.draw(b,w.works.sites[id].kind,box)
	else:
		b.draw_arc(mid,side*.28,0.,TAU,48,D.RULE,4.)
		b.copy(mid,"?",36,D.NOTE,b.strong,.5)
	D.fit(b,mid+Vector2.DOWN*(side*.5+16.),_name(w,id),23,side*1.27,D.INK,b.strong,.5)

static func _illustrate(b,r:Rect2,entry:Dictionary)->void:
	var c:Dictionary=b.context
	var w:Node=b.w
	var a:=0
	var dest:=0
	var kind:=""
	var readout:=""
	if c.mode=="upgrades":
		var uid:int=entry.get("uid",c.chosen.front() if c.chosen else c.tracks.front() if c.tracks else 0)
		var line:Dictionary=w.net.links.get(uid,{})
		if line:
			a=line.a
			dest=line.b
			kind=line.kind
			var step:=Service.step_offer(w,uid)
			readout=step.error if step.error else "%d → %d units/min    ·    %d in transit"%[step.limit,step.target,line.packets.size()]
	else:
		var key:String=entry.get("key",c.ports.keys().front() if c.get("ports") else "")
		var port:Dictionary=c.socket if c.mode=="socket" else c.ports.get(key,{})
		if port:
			var peer:int=entry.get("target",c.get("choices",{}).get(key,0))
			a=port.site if port.out else peer
			dest=peer if port.out else port.site
			kind=port.kind
			readout=_summary(port)
			if port.filter:readout+="   ·   "+w.item(port.filter)
	var left:=Vector2(r.position.x+r.size.x*.216,r.position.y+r.size.y*.38)
	var right:=left+Vector2.RIGHT*r.size.x*.568
	var size:=minf(r.size.x*.31,r.size.y*.57)
	var ink:Color={"pipe":Color("28618a"),"power":Color("a65723")}.get(kind,Color("236452"))
	_machine(b,a,left,size)
	_machine(b,dest,right,size)
	var p:=left+Vector2.RIGHT*size*.53
	var q:=right-Vector2.RIGHT*size*.53
	b.line(p,q,ink,6.)
	for dy in [-11.,11.]:
		b.line(q,q+Vector2(-14.,dy),ink,4.)
		if kind=="power":b.line(p,p+Vector2(14.,dy),ink,4.)
	D.fit(b,Vector2(r.get_center().x,r.position.y+r.size.y*.86),readout,25,r.size.x-24.,ink,b.strong,.5)

static func draw(b,r:Rect2)->void:
	var c:Dictionary=b.context
	var e:Dictionary=b.current()
	if not e:return
	b.draw_rect(r,D.PAPER)
	var x:=r.position.x+27.
	var width:=r.size.x-54.
	var top:=Vector2(x,r.position.y+37.)
	D.fit(b,top,e.name,32,width,D.INK,b.strong)
	var divider:=r.position.y+r.size.y*.61
	_illustrate(b,Rect2(x,top.y+28.,width,divider-top.y-28.),e.details)
	D.rule(b,Vector2(x,divider),width)
	var point:=Vector2(x,divider+35.)
	if c.mode=="socket":
		var caption:String="No compatible installations in reach." if not c.targets else "Only compatible terminals appear here."
		D.fit(b,point,caption,26,width,D.INK,b.strong)
		b.paragraph(point+Vector2.DOWN*36.,"Your choice adds this line to the estimate. Review all the endpoints and materials together before you confirm.",24,width,D.NOTE)
		return
	var quote:Dictionary=c.quote
	var caption:String="No materials selected" if not quote.cost else b.w.goods(quote.cost)
	if b.w.unlimited and (c.choices or c.chosen):caption="Unlimited materials"
	D.fit(b,point,caption,26,width,D.INK,b.strong)
	var notice:String=quote.error
	var ink:=D.RED
	if not notice:
		var receipt:Dictionary=quote.receipt
		if receipt.missing:notice="Short    "+b.w.goods(receipt.missing)
		else:
			var providers:PackedStringArray=[]
			for line in receipt.lines:providers.append(b.w.works.source_names.get(line.id,"Depot %03d"%line.id))
			notice="Supplied by   "+", ".join(providers) if providers else "No stock required"
			ink=Color("236452")
	D.fit(b,point+Vector2.DOWN*43.,notice,24,width,ink,b.strong)
	var details:="Review the selected lines before payment. Each line gains one tier and keeps its cargo."
	if c.mode=="services":details="Review the cost and the new routes before paying. Leave any unused connection open."
	elif c.mode=="socket":details="Selecting a terminal adds it to the estimate. Review all new routes together."
	if c.armed:details="Confirm to pay for this stage. Installed lines keep their cargo."
	if c.armed and c.mode=="services":details="Confirm to install and pay for these new connections. Existing routes will stay in place."
	b.paragraph(point+Vector2.DOWN*84.,details,23,width,D.NOTE)
