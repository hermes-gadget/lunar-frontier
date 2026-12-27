extends RefCounted
## The tool index previews what a command will use, copy or recover.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Design:=preload("res://scripts/frontier/ui/design_pages.gd")
const Library:=preload("res://scripts/frontier/ui/blueprint.gd")
const Route:=preload("res://scripts/frontier/ui/route_sheet.gd")
const Trim:=preload("res://scripts/frontier/hab/catalog.gd")

static func undo(b,r:Rect2,e:Dictionary)->void:
	var ids:Array=e.details.ids
	if e.details.has("refit"):
		var order:Dictionary=e.details.refit
		var frame:=r.grow_individual(0,0,0,-218.)
		Library.removal(b,frame,e,ids)
		D.rule(b,Vector2(r.position.x,frame.end.y+12.),r.size.x,D.INK,2.)
		var issue:String=b.w.works.Retrofit.check_undo(b.w,order)
		var summary:="Restore %d panel%s in place"%[ids.size(),"" if ids.size()==1 else "s"]
		D.fit(b,Vector2(r.position.x,frame.end.y+59.),summary,30,r.size.x,D.INK,D.TITLE)
		var lines:=[]
		if issue:lines.append(issue)
		if order.returning:lines.append("Put back    "+b.w.goods(order.returning))
		if order.cost:lines.append("Recover    "+b.w.goods(order.cost))
		if not lines:lines.append("No stock changes")
		D.note(b,r.grow_individual(0,-frame.size.y-78.,0,0),"\n".join(lines),21,D.RED if issue else D.INK)
		return
	if ids.is_empty():
		var symbol:=Rect2(r.get_center()-Vector2(95.,201.),Vector2.ONE*190.)
		D.Marks.draw(b,"back",symbol,D.NOTE)
		b.copy(r.get_center()+Vector2.DOWN*34.,e.note,34,D.INK,D.TITLE,.5)
		b.copy(r.get_center()+Vector2.DOWN*93.,"Place a piece or connect a line first.",23,D.NOTE,null,.5)
		return
	if not e.has("_recovery"):e._recovery=b.w.works.salvage_plan(ids)
	var plan:Dictionary=e._recovery
	var parts:=ids.filter(func(id):return b.w.works.sites.has(id))
	var panel:=r.grow_individual(0,0,0,-191.)
	if parts:Library.removal(b,panel,e,parts)
	elif ids.front() in b.w.net.links:
		var line:Dictionary=b.w.net.links[ids.front()]
		Route.diagram(b,panel,line.kind,line.a,"",line.b)
	D.rule(b,Vector2(r.position.x,panel.end.y+16.),r.size.x,D.INK,2.)
	var text:String=plan.error
	var result:="Cannot undo"
	if not text:
		var effects:=[]
		if parts:effects.append("Remove %d piece%s"%[parts.size(),"" if parts.size()==1 else "s"])
		if plan.links:effects.append("Disconnect %d line%s"%[plan.links.size(),"" if plan.links.size()==1 else "s"])
		if plan.hearth_vent>.001:effects.push_front("Vent %.1f units of air"%plan.hearth_vent)
		result="    /    ".join(effects)
		if plan.cost:text="Recover    "+b.w.goods(plan.cost)
		if plan.stock:text+=("\n" if text else "")+"Stored or in transit    "+b.w.goods(plan.stock)
		if not text:text="No materials to recover."
	D.fit(b,Vector2(r.position.x,panel.end.y+56.),result,30,r.size.x,D.RED,D.TITLE)
	D.note(b,r.grow_individual(0,-r.size.y+98.,0,0),text,23,D.INK)

static func sample(b,r:Rect2,e:Dictionary)->void:
	var copy:bool=e.id=="sample"
	var card:Dictionary=b.w.works.cards.press
	var panel:=r.grow_individual(0,0,0,-166.)
	var y:=panel.get_center().y-28.
	var left:=Vector2(r.position.x+r.size.x*.215,y)
	var right:=Vector2(r.end.x-r.size.x*.215,y)
	var side:=minf(r.size.x*.355,panel.size.y-100.)
	var sheet:=Vector2.ONE*side
	D.Prints.draw(b,"press",Rect2(left-sheet*.5,sheet))
	var guide:=Vector2(panel.get_center().x,y)
	b.line(guide-Vector2.RIGHT*33.,guide+Vector2.RIGHT*29.,D.RED,4.)
	b.chevron(guide+Vector2.RIGHT*21.,Vector2.RIGHT,12.,D.RED,4.)
	if copy:
		var box:=Rect2(right-sheet*.5,sheet)
		D.Prints.draw(b,"press",box,Color(.51,.89,.85,.69))
		for corner:Vector2 in [Vector2.ONE,Vector2.LEFT+Vector2.DOWN,-Vector2.ONE,Vector2.RIGHT+Vector2.UP]:
			var at:=right+corner*side*.5
			b.line(at,at-Vector2.RIGHT*corner.x*32.,D.GREEN,4.)
			b.line(at,at-Vector2.DOWN*corner.y*32.,D.GREEN,4.)
	else:
		var row:=minf(110.,(panel.size.y-101.)/card.cost.size())
		var x:=r.position.x+r.size.x*.595
		for i in card.cost.size():
			var item:String=card.cost.keys()[i]
			var p:=Vector2(x,y+row*(i-(card.cost.size()-1)*.5))
			D.Parts.draw(b,item,Rect2(p-Vector2.DOWN*row*.45,Vector2.ONE*row*.9))
			D.fit(b,p+Vector2.RIGHT*(row+6.),"%d × "%card.cost[item]+b.w.item(item),25,r.end.x-x-row-9.,D.INK,b.strong)
	var height:=panel.end.y-28.
	D.fit(b,Vector2(left.x,height),card.name,29,r.size.x*.4,D.INK,D.TITLE,.5)
	D.fit(b,Vector2(right.x,height),"New projection" if copy else "Paid materials",29,r.size.x*.4,D.INK,D.TITLE,.5)
	D.rule(b,Vector2(r.position.x,panel.end.y+11.),r.size.x,D.INK,2.)
	D.note(b,r.grow_individual(0,-r.size.y+127.,0,0),e.description,25,D.INK)

static func presets(b,r:Rect2,e:Dictionary)->void:
	var kit=b.w.work
	var cut:float=b.w.hab_view._cut
	var rows:=[
		["structure","Build pattern",kit.style.capitalize(),"Single"],
		["furnishings","Trim",Design.COLOURS[kit.paint],Design.COLOURS[0]],
		["pace","Line tier","Tier %d"%kit.tier,"Tier 1"],
		["filter","Product filter",b.w.item(kit.filter) if kit.filter else "Any product","Any product"],
		["floor","Section cut","All floors" if is_inf(cut) else "Below %.1f m"%cut,"All floors"]]
	if kit.tool=="earth":
		var size:Vector3=kit.size_m
		if kit.kind in ["dig","fill"]:rows.append(["earth","Diameter","%.1f m"%size.x,"2.0 m"])
		else:
			rows.append(["earth","Profile","%d × %d × %d m"%[size.x,size.y,size.z],"6 × 5 × 8 m"])
			rows.append(["earth","Grade","%+.0f%%"%(kit.slope*100.),"0%"])
	if kit.tool=="link":
		rows.append(["lift","Support height","%.2f m"%kit.waypoint_height(),"4.45 m" if kit.kind=="power" else "1.00 m"])
	elif Design.uses_offset(kit.tool):
		var offsets:="%+.2f / %+.2f / %+.2f"%[kit.nudge.x,0.-kit.nudge.z,kit._offset]
		rows.append(["pin","East / north / up (m)",offsets,"0 / 0 / −0.5" if kit.kind=="tunnel" else "0 / 0 / 0"])
	var step:=(r.size.y-197.)/rows.size()
	var p:=r.position+Vector2.DOWN*23.
	var x:=r.position.x+r.size.x*.386
	var width:=r.size.x*.335
	b.copy(p,"Setting",29,D.INK,D.TITLE)
	b.copy(Vector2(x,p.y),"Current",29,D.INK,D.TITLE)
	b.copy(Vector2(r.end.x,p.y),"After reset" if e.id=="reset" else "Default",29,D.NOTE,D.TITLE,1.)
	p.y+=32.
	for row in rows:
		D.rule(b,p,r.size.x)
		var y:=p.y+step*.5
		var icon:=minf(50.,step-8.)
		var tile:=Rect2(p.x+3.,y-icon*.5,icon,icon)
		if row[0]=="furnishings":b.draw_rect(tile.grow(-4.),Color(Trim.PAINT[kit.paint]))
		else:D.Marks.draw(b,row[0],tile,D.NOTE)
		D.fit(b,Vector2(p.x+62.,y),row[1],23,x-p.x-76.,D.INK,b.strong)
		D.fit(b,Vector2(x,y),row[2],25,width,D.INK,D.TITLE)
		D.fit(b,Vector2(r.end.x,y),row[3],25,r.size.x*.248,D.NOTE,D.TITLE,1.)
		p.y+=step
	D.rule(b,p,r.size.x,D.INK,2.)
	D.note(b,r.grow_individual(0,-r.size.y+116.,0,0),e.description,24,D.INK)
