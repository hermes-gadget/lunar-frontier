extends RefCounted
## Construction balance at a glance, separate from tanker and crew supplies.
## Inspecting a shortage never assigns a recipe or changes the flight filter.
const Bill:=preload("res://scripts/frontier/orbit/construction_bill.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Prints:=preload("res://scripts/frontier/orbit/module_prints.gd")

static func populate(b)->void:
	var w:Node=b.w
	var q:=Bill.quote(w.orbit)
	b.section="Orbital construction    /    %.1f kg to lift"%q.kg
	b.row("cargo/overview","Construction balance","Cairn and Halcyon",
		"Minimum station and ship parts still to send from the Moon.","Refresh","","%.1f t"%(q.kg*.001),
		b.TEXT,{"orbital":q})
	var keys:Array=q.items.keys()
	keys.sort_custom(func(a,c):
		var x:Dictionary=q.items[a]
		var y:Dictionary=q.items[c]
		if bool(x.due)!=bool(y.due):return x.due>0
		if x.has("method")!=y.has("method"):return not x.has("method")
		if x.due and x.due!=y.due:return x.due>y.due
		return w.item(a)<w.item(c))
	for key:String in keys:
		var line:Dictionary=q.items[key]
		var action:="Plan parts"
		var alt:="Find stock"
		var note:="Tank cell" if w.net.items[key].fluid else "Lunar freight"
		if line.has("method"):
			note="Cairn   ·   %d batch%s"%[line.runs,"" if line.runs==1 else "es"]
			action="Industry" if w.orbit.online() else ""
			alt=""
		if not line.due:
			note="On hand or committed"
			action=""
			alt=""
		var mark:="×%d"%line.due if line.due else "Covered"
		b.row("cargo/"+key,w.item(key),note,"Construction supply",action,alt,mark,b.TEXT if line.due else b.OKAY,{"orbital":line,"key":key})

static func invoke(b,id:String,aux:bool)->void:
	if b.current().get("id")!=id or not b.current().details.has("orbital"):return
	if id=="cargo/overview":
		b.rebuild()
		b.tip("Construction balance updated")
		return
	var key:String=b.current().details.key
	var before:Dictionary=b.current().details.orbital
	var now:Dictionary=Bill.quote(b.w.orbit).items.get(key,{})
	if before!=now or not now.get("due",0):
		b.rebuild()
		b.tip("Supply changed   ·   Review the balance")
		return
	if now.has("method"):
		if b.w.orbit.online():Bill.Trip._focus(b,"exchange",now.method)
	elif aux:b.child("sources",{"item":key})
	else:b.child("plan",{"item":key,"n":now.due})

static func _pair(b,r:Rect2,name:String,amount:String,ink:Color=D.INK)->void:
	D.rule(b,r.position,r.size.x,D.RULE)
	D.fit(b,r.position+Vector2.DOWN*r.size.y*.50,name,23,r.size.x*.71,D.NOTE,b.strong)
	D.fit(b,Vector2(r.end.x,r.get_center().y),amount,29,r.size.x*.28,ink,D.TITLE,1.)

static func _overview(b,r:Rect2,q:Dictionary)->void:
	D.heading(b,r,"Orbital construction","Cairn and Halcyon","%.1f kg to lift"%q.kg,D.GREEN)
	var p:=r.position+Vector2.DOWN*132.
	var h:=clampf((r.size.y-335.)*.245,42.,78.)
	var side:=h*3.
	var plate:=Rect2(p,Vector2.ONE*side)
	b.draw_rect(plate,D.DARK)
	Prints.draw(b,"gantry",plate.grow(-10.))
	var left:=p+Vector2.RIGHT*(side+24.)
	var sz:=Vector2(r.end.x-left.x,h)
	_pair(b,Rect2(left,sz),"Station modules",str(q.modules.size()))
	_pair(b,Rect2(left+Vector2.DOWN*h,sz),"Ship sections",str(q.sections))
	_pair(b,Rect2(left+Vector2.DOWN*h*2.,sz),"Orbital batches",str(Bill.M.sum(q.batches)))
	var at:=Vector2(p.x,p.y+side+17.)
	_pair(b,Rect2(at,Vector2(r.size.x,h)),"Cargo types to send from the Moon",str(q.lunar.size()),D.GREEN)
	at.y+=h+12.
	var note:="One of each required module after the core, plus five ship sections. Includes orbital workshop inputs. Extra power, spines, crew supplies, tanks for transport and fuel are separate."
	note+="\n\nDispatch from the pad. Refresh after a change. This estimate moves no cargo."
	D.note(b,Rect2(at,Vector2(r.size.x,r.end.y-at.y)),note,22,D.INK)

static func draw(b,r:Rect2,e:Dictionary)->void:
	var line:Dictionary=e.details.orbital
	if e.id=="cargo/overview":
		_overview(b,r,line)
		return
	var key:String=e.details.key
	var local:=line.has("method")
	var name:="Make at Cairn" if local else "Send from the Moon"
	D.heading(b,r,name,e.name,"%d due"%line.due if line.due else "Covered",D.RED if line.due else D.GREEN)
	var p:=r.position+Vector2.DOWN*133.
	var height:=clampf((r.size.y-290.)/6.,34.,75.)
	var edge:=height*3.
	D.Parts.draw(b,key,Rect2(p,Vector2.ONE*edge).grow(-6.))
	var at:=p+Vector2.RIGHT*(edge+20.)
	var span:=Vector2(r.end.x-at.x,height)
	_pair(b,Rect2(at,span),"Cairn modules",str(line.station))
	_pair(b,Rect2(at+Vector2.DOWN*height,span),"Halcyon sections",str(line.ship))
	_pair(b,Rect2(at+Vector2.DOWN*height*2.,span),"Workshop inputs",str(line.process))
	at=Vector2(p.x,p.y+edge+14.)
	D.rule(b,at,r.size.x,D.INK,2.)
	var width:=r.size.x*.25
	var titles:=["Required","At Cairn","In flight","In work"]
	var values:=[line.need,line.rack,line.flight,line.work]
	for i in 4:
		var start:=at+Vector2.RIGHT*width*i
		D.fit(b,start+Vector2.DOWN*29.,titles[i],22,width-7.,D.NOTE,b.strong)
		D.fit(b,start+Vector2.DOWN*68.,str(values[i]),35,width-7.,D.INK,D.TITLE)
	at.y+=93.
	D.rule(b,at,r.size.x,D.RULE)
	at.y+=18.
	var note:="Only cargo already climbing or on approach counts in flight. The pad, your pack and lunar factories still need a lift."
	if local:
		var job:Dictionary=Bill.Trade.LINES[line.method]
		note=job.title+"   /   %d batches   ·   %d spare"%[line.runs,line.spare]
		if line.runs==1:note=job.title+"   /   1 batch   ·   %d spare"%line.spare
		var inputs:Dictionary=job.stock.duplicate()
		Bill.M.add(inputs,job.bulk)
		note+="\nPer batch    "+b.w.goods(inputs)
		if not b.w.orbit.online():note+="\nDeploy Cairn to start orbital work."
	elif line.due:
		note="%.1f kg of cargo   ·   "%(b.w.net.items[key].kg*line.due)+note
	D.note(b,Rect2(at,Vector2(r.size.x,r.end.y-at.y)),note,22,D.INK)
