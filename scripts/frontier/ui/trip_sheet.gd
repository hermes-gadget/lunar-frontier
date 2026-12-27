extends RefCounted
## The manifest is based on carried cargo only. The work-order planner
## can count local machines; this page answers what can leave on foot.
const Art:=preload("res://scripts/frontier/ui/studies.gd")
const F:=preload("res://scripts/frontier/ui/folio.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Supply:=preload("res://scripts/frontier/sim/supply.gd")

static func _weigh(w:Node,lines:Dictionary)->Dictionary:
	var bill:Dictionary=w.works.packing_bill(lines)
	var gap:=Supply.shortfall(bill,w.pilot.cargo)
	var missing:float=w.pilot.mass(gap)
	var mass:float=w.pilot.mass(bill)
	var free:float=w.pilot.load_limit-w.pilot.load_kg()
	var items:=gap.keys()
	for key:String in bill:
		if key not in gap:items.append(key)
	return {"items":items,"bill":bill,"gap":gap,"kg":mass,"missing":missing,"free":free}

static func _equipment(b,box:Rect2,lines:Dictionary)->void:
	var visible:=mini(lines.size(),3)
	if not visible:return
	var step:=box.size.x/visible
	var side:=minf(step*.98,box.size.y)
	if visible==1:side=minf(box.size.x,box.size.y)
	var x:=box.position.x+step*.5
	for i in visible:
		var code:String=lines.keys()[i]
		var key:=code.get_slice("/",1)
		var pos:=Vector2(x,box.get_center().y)
		var area:=Rect2(pos-Vector2.ONE*side*.5,Vector2.ONE*side)
		if code.begins_with("design/"):D.Prints.draw(b,key,area)
		elif visible==1 and side>=112.:Art.study(b,area,key)
		else:Art.specimen(b,key,pos,side*.95)
		x+=step

static func example(b,r:Rect2,e:Dictionary)->void:
	var lines:Dictionary=e.details.lines
	var after:float=e.details.after
	var fits:bool=after<=b.w.pilot.load_limit-b.w.pilot.reserved_kg+.0001
	D.heading(b,r,e.note,e.name,"Fits an empty pack" if fits else "Split the load",D.GREEN if fits else D.RED)
	var h:=minf(235.,(r.size.y-129.)*.28)
	var art:=Rect2(r.position.x,r.position.y+126.,r.size.x*.43,h)
	_equipment(b,art,lines)
	var x:=art.end.x+26.
	var width:=r.end.x-x
	var y:=art.get_center().y
	D.fit(b,Vector2(x,y-51.),"Full list after adding",22,width,D.NOTE,b.strong)
	D.fit(b,Vector2(x,y-7.),"%.2f kg"%after,41,width,D.INK,D.TITLE)
	D.fit(b,Vector2(x,y+43.),"Already on your list" if e.readout!="" else "Adds only missing entries",22,width,D.GREEN if e.readout!="" else D.NOTE,b.strong)
	var p:=Vector2(r.position.x,art.end.y+14.)
	var note_lines:int=b.wrap_text(e.description,23,r.size.x).size()
	var step:=minf(86.,(r.end.y-p.y-76.-minf(106.,30.*note_lines))/lines.size())
	var columns:=[.64,.815,.987]
	D.rule(b,p,r.size.x)
	b.copy(p+Vector2(5,23),"Equipment",22,D.NOTE,b.strong)
	for i in 3:
		b.copy(p+Vector2(r.size.x*columns[i],23),["Kit","On list","Add"][i],22,D.NOTE,b.strong,1.)
	p.y+=46.
	for code:String in lines:
		var need:int=lines[code]
		var have:int=b.w.pilot.packing.get(code,0)
		var delta:=maxi(0,need-have)
		var key:=code.get_slice("/",1)
		var machine:=code.begins_with("design/")
		var row:=p+Vector2.DOWN*step*.5
		D.rule(b,p,r.size.x,D.RULE)
		_equipment(b,Rect2(p+Vector2(4.,2.),Vector2(step-4.,step-4.)),{code:1})
		var label:String=b.w.works.cards[key].name if machine else b.w.item(key)
		D.fit(b,row+Vector2(step+14.,0),label,24,r.size.x*.54-step-26.,D.INK,b.strong)
		b.copy(row+Vector2.RIGHT*(r.size.x*columns[0]),str(need),26,D.INK,D.TITLE,1.)
		b.copy(row+Vector2.RIGHT*(r.size.x*columns[1]),str(have),26,D.INK,D.TITLE,1.)
		b.copy(row+Vector2.RIGHT*(r.size.x*columns[2]),"+%d"%delta if delta else "—",26,D.GREEN,D.TITLE,1.)
		p.y+=step
	D.rule(b,p,r.size.x)
	p.y+=19.
	D.note(b,Rect2(p,Vector2(r.size.x,r.end.y-p.y)),e.description,23,D.INK)

static func draw(b,r:Rect2,e:Dictionary)->void:
	var data:=_weigh(b.w,e.details.lines)
	var done:bool=data.gap.is_empty()
	var okay:bool=data.missing<=data.free+.0001
	var label:="All in pack" if done else "Fits in pack" if okay else "Split the load"
	var tag:="Tracked" if e.readout!="" else "Reusable list" if e.id=="price" else "Trip preview"
	D.heading(b,r,tag,e.name,label,D.GREEN if okay else D.RED)
	var space:=r.size.y-129.
	var h:=minf(245.,space*.336)
	var art:=Rect2(r.position.x,r.position.y+126.,r.size.x*.41,h)
	_equipment(b,art,e.details.lines)
	var x:=art.end.x+27.
	var width:=r.end.x-x
	var y:=art.get_center().y
	D.fit(b,Vector2(x,y-68.),"Carried for this list",22,width,D.NOTE,b.strong)
	var weight:="%.2f / %.2f kg"%[data.kg-data.missing,data.kg]
	D.fit(b,Vector2(x,y-27.),weight,37,width,D.INK,D.TITLE)
	F.band(b,Rect2(x,y+7.,width,13.),1.-data.missing/maxf(.001,data.kg),D.GREEN)
	D.fit(b,Vector2(x,y+53.),"%.2f kg free in pack"%maxf(0.,data.free),22,width,D.NOTE,b.strong)
	var block:=Rect2(r.position.x,art.end.y+10.,r.size.x,space-h-12.)
	var height:=minf(314.,block.size.y*.685)
	var table:=Rect2(block.position,Vector2(block.size.x,height))
	var top:=_manifest(b,table,data)+19.
	D.note(b,Rect2(r.position.x,top,r.size.x,r.end.y-top),e.description,23,D.INK)

static func _manifest(b,r:Rect2,data:Dictionary)->float:
	var p:=r.position
	var width:=r.size.x
	D.rule(b,p,width)
	var columns:=[.636,.815,.987]
	b.copy(p+Vector2(6,23),"Combined parts",22,D.NOTE,b.strong)
	for i in 3:
		b.copy(p+Vector2(width*columns[i],23),["Need","In pack","Missing"][i],22,D.NOTE,b.strong,1.)
	p.y+=46.
	var room:=r.size.y-46.
	var count:=mini(data.items.size(),maxi(2,floori(room/51.)))
	var extra:bool=data.items.size()>count
	var step:=minf(88.,(room-(34. if extra else 0.))/maxi(1,count))
	for i in count:
		var key:String=data.items[i]
		var required:int=data.bill[key]
		var due:int=data.gap.get(key,0)
		var held:int=b.w.pilot.cargo.get(key,0)
		D.rule(b,p,width,D.RULE)
		var row:=p+Vector2.DOWN*step*.5
		var side:=minf(step-6.,74.)
		Art.specimen(b,key,row+Vector2(side*.5+7.,0),side)
		D.fit(b,row+Vector2(side+18.,0),b.w.item(key),24,width*.53-side-26.,D.INK,b.strong)
		b.copy(row+Vector2.RIGHT*(width*columns[0]),str(required),26,D.INK,D.TITLE,1.)
		b.copy(row+Vector2.RIGHT*(width*columns[1]),str(held),26,D.INK,D.TITLE,1.)
		b.copy(row+Vector2.RIGHT*(width*columns[2]),str(due) if due else "—",26,D.RED if due else D.GREEN,D.TITLE,1.)
		p.y+=step
	if extra:
		D.rule(b,p,width,D.RULE)
		D.fit(b,p+Vector2(6.,17.),"+%d more   /   Open the plan for all parts"%(data.items.size()-count),21,width-12.,D.NOTE,b.strong)
		p.y+=34.
	D.rule(b,p,width)
	return p.y
