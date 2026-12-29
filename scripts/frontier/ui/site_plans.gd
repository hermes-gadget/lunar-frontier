extends RefCounted
## The tracing table works on the actual saved slot numbers. Only
## the final button submits an immutable receipt to the construction ledger.
const Section:=preload("res://scripts/frontier/ui/habitat_section.gd")
const Survey:=preload("res://scripts/frontier/ui/foundation_sheet.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Sheet:=preload("res://scripts/frontier/ui/work_order.gd")
const Service:=preload("res://scripts/frontier/ui/section_panel.gd")
const LINES:=["belt","lift","pipe","power"]
const TYPES:={"belt":Color("3d876c"),"lift":Color("6e7c29"),"pipe":Color("3983af"),"power":Color("c57732")}

static func begin(b)->void:
	var kit=b.w.work
	if kit._active.is_empty() or kit.installed:
		b.tip("Aim at a new site first")
		return
	b.child("outlines",{"mode":"trace","parts":kit._active.duplicate(true),"links":kit._wires.duplicate(true),
		"paths":kit._proposal.get("paths",[]).duplicate(),"remote":kit.remote,"cost":kit._proposal.get("cost",{}),"missing":kit.shortage()})

static func open(b,id:int)->void:
	b.child("outlines",{"mode":"plan","plan":id,"remote":b.w.work.remote,"selected":[],"connect":true})

static func _name(w,p:Dictionary,i:int)->String:
	return "%03d    %s"%[i+1,w.works.cards[p.parts[i].kind].name]

static func _item(b,key:String,title:String,note:String,verb:String)->void:
	b.row(key,title,note,"",verb)

static func _refresh(b)->void:
	var c:Dictionary=b.context
	c.erase("armed")
	c.erase("sheet")
	c.quote=b.w.works.plan_quote(c.plan,c.selected,c.remote,c.connect)

static func _queued(w,q:Dictionary)->String:
	var shared:Dictionary=q.get("shared_parts",{})
	if not shared:return ""
	var buyer:="Station %03d needs"%shared.destination if shared.orders==1 else "%d stations need"%shared.orders
	return "%s %d × %s"%[buyer,shared.units,w.item(shared.item)]

static func _nodes(b,p:Dictionary)->Array:
	var nodes:=[]
	for i in p.parts.size():
		var kind:String=p.parts[i].kind
		if kind in b.w.net.cards or kind in ["air_plant","hearth"]:nodes.append(i)
	return nodes

static func _name_port(value:String,c:Dictionary,index:int)->String:
	var ports:Array=c.plan_data.outside.duplicate(true)
	for i in c.get("names",{}):ports[i].name=c.names[i]
	var issue:=Service.Service.rename(value,ports,index)
	if not issue:c.get_or_add("names",{})[index]=ports[index].name
	return issue

static func populate(b)->void:
	var w:Node=b.w
	var c:Dictionary=b.context
	b.capacity=6
	b.heading("Site plans","Construction",[],false)
	if c.remote!=w.work.remote:
		_item(b,"close","Survey link changed","Reopen the design library","Back")
		return
	if c.mode in Service.MODES:
		Service.populate(b)
		return
	if c.mode=="copy":
		var design:Dictionary=c.plan_data
		b.heading("Check blueprint","Construction",[],false)
		_item(b,"copy","Save blueprint","%d pieces    /    %d internal lines"%[design.parts.size(),design.links.size()],"Save")
		_item(b,"edit","Edit selection","Add or remove individual pieces","Return")
		for line in design.links:
			var label:="%s    %03d  →  %03d"%[line.kind.capitalize(),line.a+1,line.b+1]
			_item(b,"wire/%d"%b.rows.size(),label,"Tier %d    /    %s"%[line.tier,w.item(line.filter) if line.filter else "No filter"],"Internal")
		for i in design.outside.size():
			var line:Dictionary=design.outside[i]
			var name:String=c.get("names",{}).get(i,line.name)
			_item(b,"edge/%d"%i,name,_name(w,design,line.part)+"   ·   "+Service._summary(line),"Rename")
		return
	if c.mode in Survey.PAGES:
		Survey.populate(b)
		return
	if c.mode=="trace":
		_item(b,"save/0","New site plan","Keep a visible outline here","Save")
		for p in w.works.plans.values():
			_item(b,"save/%d"%p.id,"Add to "+p.name,"%d pieces    /    %d lines"%[p.parts.size(),p.links.size()],"Append")
		return
	var p:Dictionary=w.works.plans.get(c.plan,{})
	if p.is_empty():
		_item(b,"close","Plan no longer available","Return to the field","Close")
		return
	b.heading(p.name,"Construction",[],false)
	if not c.has("quote"):_refresh(b)
	var q:Dictionary=c.quote
	if c.mode=="parts":
		_item(b,"done","Review section","%d selected    /    Empty selects all"%c.selected.size(),"Review")
		_item(b,"all","All remaining","Clear custom selection","Select")
		for i in p.parts.size():
			if i in p.built:continue
			var pos:Vector3=p.parts[i].pos-p.parts[0].pos
			_item(b,"part/%d"%i,_name(w,p,i),"E %+.1f    N %+.1f    Height %+.1f m"%[pos.x,-pos.z,pos.y],"Remove" if i in c.selected else "Add")
		return
	if c.mode=="route":
		var nodes:=_nodes(b,p)
		if nodes.size()<2:
			_item(b,"done","Add two machines first","Append projections to this plan","Back")
			return
		_item(b,"type","Line type",c.kind.capitalize(),"Cycle")
		_item(b,"from","From    /    Output",_name(w,p,c.a),"Cycle")
		_item(b,"to","To    /    Input",_name(w,p,c.b),"Cycle")
		_item(b,"route","Trace connection","Review the line on the drawing","Add")
		_item(b,"done","Return to estimate","Keep the existing routes","Back")
		return
	var count:="%d pieces    /    %d lines"%[q.parts.size(),q.routes.size()]
	_item(b,"parts","Choose section",count if c.selected else "Entire remaining plan","Select")
	_item(b,"build","Build section",count,"Confirm" if c.get("armed")=="build" else "Review")
	_item(b,"refresh","Recheck supplies","Update quote and verify terrain","Refresh")
	_item(b,"wires","Include ready routes","Connect supplied endpoints" if c.connect else "Structures and equipment only","On" if c.connect else "Off")
	if _nodes(b,p).size()>1:_item(b,"link","Add connection","Belt, lift, pipe or power line","Trace")
	var warning:=_queued(w,q)
	_item(b,"bill","Materials","Queued work    /    "+warning if warning else "Check total, shortages and sources","Details")
	for part in p.parts:
		if part.kind in w.hab.catalog:
			_item(b,"air","Check enclosure","Vacuum by default","Inspect")
			break
	_item(b,"discard","Discard outline","Installed pieces stay in place","Confirm" if c.get("armed")=="discard" else "Review")

static func _endpoint(c:Dictionary,key:String,slot:int)->void:
	var other:="b" if key=="a" else "a"
	if c[other]==slot:c[other]=c[key]
	c[key]=slot

static func adjust(b,delta:int)->void:
	var c:Dictionary=b.context
	if c.mode=="pattern":Survey.adjust(b,delta);return
	if c.mode!="route":return
	var p:Dictionary=b.w.works.plans.get(c.plan,{})
	if not p:return
	var nodes:=_nodes(b,p)
	match b.current().id:
		"type":c.kind=LINES[posmod(LINES.find(c.kind)+delta,LINES.size())]
		"from","to":
			var key:="a" if b.current().id=="from" else "b"
			# With only two terminals, the opposite end is the sole
			# alternative. Swap them just as a drawing selection would.
			if nodes.size()>2:nodes.erase(c.b if key=="a" else c.a)
			if nodes.size()>1:_endpoint(c,key,nodes[posmod(nodes.find(c[key])+delta,nodes.size())])
	b.rebuild()

static func _mode(b,mode:String)->void:
	b.context.mode=mode
	b.context.erase("armed")
	b.message=""
	b.clear_page(0)
	b.rebuild(false)

static func invoke(b,id:String)->void:
	var c:Dictionary=b.context
	var w:Node=b.w
	var kit=w.work
	if id=="close" or kit.remote!=c.remote:
		b.close()
		return
	if c.mode in Service.MODES:
		Service.invoke(b,id)
		return
	if c.mode=="copy":
		if id=="edit":b.close()
		elif id.begins_with("edge/"):
			var i:=id.get_slice("/",1).to_int()
			var label:String=c.get("names",{}).get(i,c.plan_data.outside[i].name)
			b.lettering.begin(b,"Service port",label,24,_name_port.bind(c,i))
		elif id=="copy":
			var err:String=w.works.record(c.ids,c.plan_data,c.get("names",{}))
			if err:b.tip(err)
			else:
				kit.cancel(false)
				b.finish("Saved to design library")
		elif id.begins_with("wire/"):b.tip("Internal lines are included. Select a named external port to rename it.")
		return
	if c.mode in Survey.PAGES:
		Survey.invoke(b,id)
		return
	if id.begins_with("save/"):
		var result:Dictionary=w.works.stage(c.parts,c.links,c.remote,id.get_slice("/",1).to_int())
		if result.error:b.tip(result.error)
		else:
			kit.cancel(false)
			b.close()
			b.open("outlines",{"mode":"plan","plan":result.id,"remote":kit.remote,"selected":[],"connect":true})
		return
	var p:Dictionary=w.works.plans.get(c.plan,{})
	if p.is_empty():b.close();return
	if c.get("armed")!=id:c.erase("armed")
	b.message=""
	match id:
		"air":Survey.study(b,"air",p.parts,p.links,c.remote)
		"done":_mode(b,"plan")
		"parts":_mode(b,"parts")
		"all":
			c.selected.clear()
			_refresh(b)
		"build","discard":
			if id=="build" and c.quote.error:
				b.tip(c.quote.error)
				return
			if not c.has("armed"):
				c.armed=id
				var warning:=_queued(w,c.quote) if id=="build" else ""
				if warning:b.tip("Queued work    /    "+warning+"    ·    Confirm to spend anyway")
				else:b.tip("Confirm to spend the materials shown" if id=="build" else "Confirm to remove only the unbuilt outline")
				return
			var err:String=w.works.build_plan(c.quote) if id=="build" else w.works.discard_plan(c.plan)
			c.erase("armed")
			if err:
				_refresh(b)
				b.tip(err)
			elif c.plan not in w.works.plans:
				kit.cancel(false)
				b.finish("Construction complete" if id=="build" else "Outline removed")
			else:
				c.selected.clear()
				_refresh(b)
				b.tip("Section built    /    Remaining work shown")
		"wires":
			c.connect=not c.connect
			_refresh(b)
		"refresh":_refresh(b)
		"link":
			var nodes:=_nodes(b,p)
			if nodes.size()<2:return
			c.kind="belt"
			c.a=nodes[0]
			c.b=nodes[1]
			_mode(b,"route")
		"type","from","to":adjust(b,1)
		"route":
			var line:={"kind":c.kind,"a":c.a,"b":c.b,"tier":1,"filter":"","via":[],"automatic":true}
			var result:Dictionary=w.works.stage([],[line],c.remote,c.plan)
			if result.error:b.tip(result.error)
			else:
				_refresh(b)
				_mode(b,"plan")
		"bill":
			var rows:=[]
			var warning:=_queued(w,c.quote)
			if warning:rows.append(["Queued work",warning])
			for key in c.quote.cost:
				rows.append([w.item(key),"%d required    /    %d missing"%[c.quote.cost[key],c.quote.missing.get(key,0)]])
			for debit in c.quote.receipt.lines:rows.append([w.works.source_names.get(debit.id,"Store %d"%debit.id),w.goods(debit.parts)])
			if rows:b.child("change",{"operation":"summary","name":"Section supplies","summary":rows})
			else:b.tip("No supplies quoted")
		_:
			if id.begins_with("part/"):
				var i:=id.get_slice("/",1).to_int()
				if i in p.built or i<0 or i>=p.parts.size():return
				if i in c.selected:c.selected.erase(i)
				else:c.selected.append(i)
				_refresh(b)
	b.rebuild()

static func _point(pos:Vector3,origin:Vector3,zoom:float,centre:Vector2)->Vector2:
	return centre+Vector2(pos.x-origin.x,pos.z-origin.z)*zoom

# Partial estimates return only the selected routes. Map those back to
# drawing slots and keep the current path of any paid connection.
static func _paths(w,p:Dictionary,q:Dictionary)->Array:
	var paths:Array=p.get("paths",[]).duplicate()
	paths.resize(p.links.size())
	for i in q.get("paths",[]).size():paths[q.connections[i]]=q.paths[i]
	for slot in p.get("wired",{}):
		var uid:int=p.wired[slot]
		if uid in w.net.links:paths[slot]=w.net.links[uid].path
	for slot in paths.size():
		if paths[slot]!=null:continue
		var link:Dictionary=p.links[slot]
		paths[slot]=PackedVector3Array([p.parts[link.a].pos]+link.via+[p.parts[link.b].pos])
	return paths

static func _map(b,p:Dictionary,r:Rect2)->void:
	if Section.projected(b,r):return
	var c:Dictionary=b.context
	var works=b.w.works
	var box:AABB=works.box(p.parts[0])
	for part in p.parts:box=box.merge(works.box(part))
	var paths:=_paths(b.w,p,c.get("quote",{}))
	for path in paths:
		for point in path:box=box.expand(point)
	var zoom:=minf((r.size.x-70.)/maxf(box.size.x,1.),(r.size.y-60.)/maxf(box.size.z,1.))
	var origin:=box.get_center()
	var centre:=r.get_center()
	b.draw_rect(r,Color("24373e"))
	for i in range(1,14):
		var x:=r.position.x+r.size.x*i/14.
		b.draw_line(Vector2(x,r.position.y),Vector2(x,r.end.y),Color("32474d"))
	for i in range(1,10):
		var y:=r.position.y+r.size.y*i/10.
		b.draw_line(Vector2(r.position.x,y),Vector2(r.end.x,y),Color("32474d"))
	b.copy(r.position+Vector2(12.,18.),"N ↑",19,Sheet.PAPER,b.strong)
	var focus:String=b.current().get("id","")
	for i in p.parts.size():
		var part:Dictionary=p.parts[i]
		var bounds:AABB=works.box(part)
		var pt:=_point(bounds.get_center(),origin,zoom,centre)
		var ext:=Vector2(maxf(4.,bounds.size.x*zoom-3.),maxf(4.,bounds.size.z*zoom-3.))
		var rect:=Rect2(pt-ext*.5,ext)
		var paid:bool=i in p.get("built",{})
		var selected:bool=c.get("selected",[]).is_empty() or i in c.get("selected",[])
		var live:bool=focus=="part/%d"%i or (c.mode=="route" and i in [c.a,c.b])
		var ink:=Sheet.SIGNAL if live else Sheet.MINT if paid else Sheet.PAPER if selected else Color("97b1bb")
		b.draw_rect(rect,Color("44786d") if paid else Color("475f69") if selected else Color("30434b"))
		b.draw_rect(rect,ink,false,2.8 if live else 1.6)
		if minf(ext.x,ext.y)>54. and part.kind in b.w.net.cards:
			D.Prints.draw(b,part.kind,rect.grow(-8.))
		if ext.x>39. and ext.y>23.:
			b.draw_rect(Rect2(rect.position,Vector2(39.,23.)),ink)
			b.copy(rect.position+Vector2(19.,11.),str(i+1),18,Sheet.INK,b.strong,.5)
		if c.mode=="route" or (not paid and c.mode in ["parts","plan"]):b.area(rect,"cell/%d"%i)
	for point in c.get("points",[]):
		var mark:=_point(point,origin,zoom,centre).clamp(r.position+Vector2.ONE*11.,r.end-Vector2.ONE*11.)
		b.draw_circle(mark,12.,Sheet.INK)
		for dir in [Vector2(7.,7.),Vector2(-7.,7.)]:b.draw_line(mark-dir,mark+dir,Sheet.SIGNAL,4.)
	for idx in p.links.size():
		var link:Dictionary=p.links[idx]
		var path:PackedVector3Array=paths[idx]
		var prev:=_point(path[0],origin,zoom,centre)
		for i in range(1,path.size()):
			var end:=_point(path[i],origin,zoom,centre)
			b.draw_line(prev,end,Sheet.INK,9.,true)
			b.draw_line(prev,end,TYPES[link.kind].lightened(.3),4.,true)
			prev=end
		b.draw_circle(prev,7.,Sheet.PAPER)
	if c.mode=="route":
		var a:=_point(p.parts[c.a].pos,origin,zoom,centre)
		var z:=_point(p.parts[c.b].pos,origin,zoom,centre)
		b.draw_dashed_line(a,z,Sheet.SIGNAL,5.,13.)
		b.draw_circle(z,9.,Sheet.SIGNAL)

static func draw(b)->void:
	var c:Dictionary=b.context
	var size:=Vector2(minf(1680.,b.span.x-65.),minf(976.,b.span.y-60.))
	var r:=Rect2(b.center-size*.5,size)
	b.draw_rect(Rect2(Vector2.ZERO,b.span),Color(.019,.032,.041,.72))
	b.draw_rect(r,Sheet.DESK)
	var at:=r.position+Vector2(32.,54.)
	D.fit(b,at,b.title,41,size.x*.49,Sheet.PAPER,b.strong)
	var lead:String={"trace":"Save unbuilt outline","plan":"Construction estimate","parts":"Select on drawing or list","route":"Route preview"}.get(c.mode,Survey.PAGES.get(c.mode,""))
	if c.mode in Service.MODES:lead=Service.LEAD[c.mode]
	D.fit(b,Vector2(r.get_center().x+10.,at.y),lead,27,size.x*.5-222.,Sheet.MINT,b.strong)
	Sheet.button(b,Rect2(r.end.x-196.,at.y-27.,167.,55.),"back","Back")
	at.y+=59.
	var rail:float=b.rail_width() if b.rows.size()>6 else 24.
	var column:=size.x*.47
	var width:=column-(rail-24.)
	var pitch:=(size.y-213.)/6.
	for i in range(b.top,mini(b.top+6,b.rows.size())):
		var item:Dictionary=b.rows[i]
		var rect:=Rect2(at+Vector2(0,(i-b.top)*pitch),Vector2(width,pitch-8.))
		var active:bool=b.selected==i
		var id:String="row/"+item.id
		b.area(rect,id,i)
		b.draw_rect(rect,Color("3a5057") if active else Color("22343b"))
		if active:b.draw_rect(Rect2(rect.position,Vector2(6.,rect.size.y)),Sheet.SIGNAL)
		if b.hovered==id:b.draw_rect(rect,Sheet.PAPER,false,2.)
		var mid:=rect.get_center().y
		D.fit(b,Vector2(rect.position.x+21.,mid-17.),item.name,27,width-203.,Sheet.PAPER,b.strong)
		D.fit(b,Vector2(rect.position.x+21.,mid+18.),item.note,21,width-203.,b.TEXT)
		var button:=Rect2(rect.end.x-164.,mid-29.,146.,58.)
		b.draw_rect(button,Sheet.SIGNAL if active else Color("364a51"))
		D.fit(b,button.get_center(),item.verb,24,134.,Sheet.INK if active else Sheet.PAPER,b.strong,.5)
	if b.rows.size()>6:b.scrollbar(Rect2(at.x+width+2.,at.y,rail,pitch*6.),b.top,6,b.rows.size())
	var page:=Rect2(at+Vector2(column+36.,0),Vector2(size.x-column-100.,pitch*6.-8.))
	var p:Dictionary=c if c.has("parts") else b.w.works.plans.get(c.get("plan",0),{})
	if c.mode=="copy":p=c.plan_data
	if c.mode in Service.MODES and c.remote==b.w.work.remote:Service.draw(b,page)
	elif p:
		var plot:=page.grow_individual(0.,0.,0.,-205.)
		_map(b,p,plot)
		var label:=Rect2(page.position.x,plot.end.y,page.size.x,205.)
		b.draw_rect(label,Sheet.PAPER)
		var q:Dictionary=c.get("quote",{"cost":{},"missing":{}} if c.mode=="copy" else c)
		var status:="%d pieces    /    %d connections"%[p.parts.size(),p.links.size()]
		if c.mode!="copy" and not c.has("parts"):status="%d / %d installed    ·    %d / %d connected"%[p.built.size(),p.parts.size(),p.wired.size(),p.links.size()]
		var point:=label.position+Vector2(22.,33.)
		var space:=label.size.x-44.
		var bill:String="Parts    "+b.w.goods(q.cost) if q.cost else "No parts quoted"
		var summary:String=q.get("problem","")
		if not summary and q.missing:summary="Short    "+b.w.goods(q.missing)
		var warning:=_queued(b.w,q)
		if not summary and warning:summary="Queued work    /    "+warning
		if not summary:summary="No materials reserved" if c.mode=="trace" else "Supplied    ·    Review before building"
		var alert:bool=q.missing or q.get("problem","") or warning
		if c.mode=="copy":
			bill="%d external connections to restore"%p.outside.size()
			summary="Recipes and settings copy with the machines. Stored cargo stays here."
		if c.mode in Survey.PAGES:
			var facts:=Survey.summary(c)
			if facts:
				status=facts[0]
				bill=facts[1]
				summary=facts[2]
				alert=facts[3]
		D.fit(b,point,status,27,space,Sheet.INK,b.strong)
		D.fit(b,point+Vector2(0,42.),bill,24,space,Sheet.STEEL,b.strong)
		for line in b.wrap_text(summary,24,space).slice(0,3):
			point.y+=30.
			b.copy(point+Vector2(0,61.),line,24,D.RED if alert else Color("206252"),b.strong)
	var help:="Select a row    /    Enter to act    ·    Save an outline without spending"
	if c.mode in Service.MODES:help=Service.HELP[c.mode]
	if c.mode=="copy":help="Name the external ports now or later in the design library. Confirm connections at the new site."
	if c.mode=="pattern":help="Left / right    Change size     ·     Select Build to spend or Save outline to supply later."
	if c.mode=="supports":help="Orange crosses mark unsupported plates. Fitting jacks also builds the floor."
	if c.mode=="grade":help="Only the marked area changes. Check the price before confirming."
	if c.mode=="air":help="Orange crosses mark openings or service crossings. No air or power has been reserved."
	if c.mode=="plan":help="Select a section on the drawing, or choose Build section for all remaining work."
	if c.mode=="parts":help="Choose pieces to include. Select Review section to see the new price."
	if c.mode=="route":help="Select endpoints on the drawing or cycle rows with left and right."
	D.fit(b,Vector2(at.x,r.end.y-54.),b.message if b.message!="" else help,24,size.x-66.,Sheet.MINT)

static func cell(b,i:int)->void:
	var c:Dictionary=b.context
	if not c.has("plan"):return
	var p:Dictionary=b.w.works.plans.get(c.plan,{})
	if p.is_empty() or i<0 or i>=p.parts.size():return
	if c.mode=="route":
		if i not in _nodes(b,p):return
		var from:bool=b.current().id!="to"
		_endpoint(c,"a" if from else "b",i)
		b.rebuild()
		b.choose(2 if from else 3)
		b.queue_redraw()
	else:
		invoke(b,"part/%d"%i)
