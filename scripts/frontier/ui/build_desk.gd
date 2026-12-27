extends RefCounted
## Construction binder. Keep the existing field desk's navigation,
## focus memory and action IDs. Its left rail is a parts index and its
## right-hand leaf holds the working drawing for the current selection.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Sheet:=preload("res://scripts/frontier/ui/assembly_sheet.gd")
const Tools:=preload("res://scripts/frontier/ui/tool_plate.gd")
const Library:=preload("res://scripts/frontier/ui/blueprint.gd")

static func draw(b)->bool:
	if b.page not in ["build","tools","links","earth","blueprints","selection","template"]:return false
	b.draw_rect(Rect2(Vector2.ZERO,b.span),Color(.01,.015,.02,.65))
	var dim:=Vector2(minf(1812.,b.span.x-48.),minf(1010.,b.span.y-54.)).floor()
	var body:=Rect2((b.center-dim*.5).round(),dim)
	var width:=floorf(dim.x*(.398 if b.page=="build" else .368))
	var index:=Rect2(body.position,Vector2(width,dim.y))
	var page:=body.grow_individual(-width,0,0,0)
	b.draw_rect(index,D.DARK)
	_index(b,index)
	D.face(b,page)
	var r:=page.grow_individual(-41.,-31.,-40.,-34.)
	if not b.rows:
		_empty(b,r)
		return true
	var e:Dictionary=b.current()
	if b.page=="build" and e.id in b.w.works.cards:Sheet.draw(b,r,e)
	elif b.page in ["template","selection"] or (b.page=="blueprints" and e.id.is_valid_int()):Library.card(b,r,e)
	else:Tools.draw(b,r,e)
	return true

static func _symbol(b,c:Vector2)->void:
	# Exploded floor and datum, drawn from the same diamond on all faces.
	for z in [1,0]:
		var point:=c+Vector2.DOWN*(15. if z else -9.)
		var face:=PackedVector2Array([point-Vector2(28.,0.),point-Vector2(0.,14.),point+Vector2(28.,0.),point+Vector2(0.,14.)])
		if not z:
			b.draw_colored_polygon(face,D.ORANGE)
			b.line(point-Vector2(12.,6.),point+Vector2(13.,6.5),D.DARK,2.2)
			b.line(point-Vector2(-12.,6.),point+Vector2(-13.,6.5),D.DARK,2.2)
		else:
			face.append(face[0])
			b.draw_polyline(face,D.PAPER,2.5,true)
			for i in [0,2,3]:b.line(face[i],face[i]-Vector2.DOWN*16.,D.PAPER,2.5)

static func _index(b,r:Rect2)->void:
	var build:bool=b.page=="build"
	var margin:=26.
	var inner:=r.grow_individual(-margin,0,-margin,0)
	var top:=inner.position+Vector2(0.,53.)
	_symbol(b,top+Vector2.RIGHT*29.)
	var search:=minf(inner.size.x*.41,285.) if b.searchable else 0.
	D.fit(b,top+Vector2.RIGHT*78.,b.title,42,inner.size.x-search-89.,D.LIGHT,D.TITLE)
	if search>0.:
		_search(b,Rect2(inner.end.x-search,top.y-27.,search,56.))
	elif b.tabs.size()>1:
		for i in 2:
			var x:=inner.end.x-97.+52.*i
			var id:="prev_tab" if i==0 else "next_tab"
			var tile:=Rect2(x-7.,top.y-27.,50.,54.)
			b.area(tile,id)
			if b.hovered==id:b.draw_rect(tile,D.STEEL)
			var cap:=("LB" if i==0 else "RB") if b.inputs.pad else ("Q" if i==0 else "E")
			D.key(b,Vector2(x,top.y),cap,true)
	D.rule(b,inner.position+Vector2.DOWN*100.,inner.size.x,D.STEEL)
	var area:=inner.grow_individual(0,-113.,0,-69.)
	if build and not b.context.has("assign_slot"):
		_slots(b,Rect2(area.position.x,area.end.y-110.,area.size.x,117.))
		area=area.grow_individual(0,0,0,-126.)
	if build:
		var width:=minf(area.size.x*.327,222.)
		_rail(b,Rect2(area.position,Vector2(width,area.size.y)))
		area=area.grow_individual(-width-17.,0,0,0)
	if not build and b.tabs:
		var width:float=area.size.x/b.tabs.size()
		b.tab_area=Rect2(area.position,Vector2(area.size.x,61.))
		for i in b.tabs.size():
			var label:Rect2=Rect2(area.position+Vector2.RIGHT*i*width,Vector2(width-4.,59.))
			var id:="tab/"+str(i)
			b.area(label,id)
			if b.hovered==id:b.draw_rect(label,D.LIFT)
			var current:bool=b.tab==i
			D.fit(b,label.get_center(),b.tabs[i],24,width-9.,D.LIGHT if current else D.SILVER,b.strong if current else null,.5)
			if current:D.rule(b,label.end-Vector2(label.size.x,3.),label.size.x,D.ORANGE,4.)
		_entries(b,area.grow_individual(0,-81.,0,0))
		_foot(b,Rect2(inner.position.x,r.end.y-57.,inner.size.x,47.))
		return
	var name:String=b.tabs[b.tab] if b.tabs.size()>0 else b.section
	if b.query!="":name="Matches"
	var annotation:="Designs" if build else name
	var count:="%02d / %02d"%[b.selected+1,b.rows.size()] if b.rows else "0"
	var inspect:bool=b.page in ["earth","links"] and b.rows.size()>1
	D.fit(b,area.position+Vector2(8.,17.),annotation,23,area.size.x-(212. if inspect else 100.),D.SILVER)
	if inspect:
		# In these two lists a row click equips immediately. The arrows let
		# the mouse inspect a profile without equipping it and closing the kit.
		var at:=Vector2(area.end.x-100.,area.position.y+17.)
		b.copy(at,count,23,D.SILVER,D.TITLE,.5)
		for side in [-1,1]:
			var tile:=Rect2(at+Vector2(side*73.-26.,-23.),Vector2(52.,46.))
			var id:="tool/browse/"+str(side)
			b.area(tile,id)
			if b.hovered==id:b.draw_rect(tile,D.STEEL)
			b.chevron(tile.get_center(),Vector2.RIGHT*side,7.,D.LIGHT,2.6)
	else:b.copy(Vector2(area.end.x,area.position.y+17.),count,23,D.SILVER,D.TITLE,1.)
	_entries(b,area.grow_individual(0,-49.,0,0))
	_foot(b,Rect2(inner.position.x,r.end.y-57.,inner.size.x,47.))

static func _search(b,r:Rect2)->void:
	b.area(r,"search")
	var active:bool=b.searching or b.hovered=="search"
	if active:b.draw_rect(r,D.LIFT)
	D.rule(b,Vector2(r.position.x,r.end.y-2.),r.size.x,D.ORANGE if active else D.STEEL,2.)
	D.Marks.draw(b,"search",Rect2(r.position+Vector2(4.,12.),Vector2.ONE*31.),D.SILVER)
	var live:bool=not b.query.is_empty() or b.searching
	var value:String=b.query+("▏" if b.searching else "") if live else "Search"
	var max_width:=r.size.x-96.
	while live and b.measure(value,23)>max_width and value.length()>1:value=value.substr(1)
	D.fit(b,Vector2(r.position.x+43.,r.get_center().y),value,23,max_width,D.LIGHT if live else D.SILVER)
	if live:
		if b.query!="":
			var box:=Rect2(r.end.x-53.,r.position.y,53.,r.size.y)
			b.area(box,"clear_search")
			D.Marks.draw(b,"close",Rect2(box.get_center()-Vector2.ONE*14.,Vector2.ONE*28.),D.ORANGE if b.hovered=="clear_search" else D.LIGHT)
	else:D.key(b,Vector2(r.end.x-37.,r.get_center().y),"Y" if b.inputs.pad else "/",true)

static func _rail(b,r:Rect2)->void:
	b.tab_area=r
	var count:int=b.tabs.size()
	var top:=r.position+Vector2(0.,17.)
	b.copy(top,"Group",22,D.SILVER)
	for i in 2:
		var id:="prev_tab" if i==0 else "next_tab"
		var p:=Vector2(r.end.x-87.+43.*i,top.y)
		var tile:=Rect2(p-Vector2(5.,23.),Vector2(42.,46.))
		b.area(tile,id)
		if b.hovered==id:b.draw_rect(tile,D.ORANGE)
		var key:=("LB" if i==0 else "RB") if b.inputs.pad else ("Q" if i==0 else "E")
		D.key(b,p,key,true)
	var step:=(r.size.y-49.)/count
	for i in count:
		var tile:=Rect2(r.position.x,r.position.y+49.+step*i,r.size.x,step)
		var id:="tab/"+str(i)
		var active:bool=i==b.tab and b.query.is_empty()
		var hot:bool=b.hovered==id
		b.area(tile,id)
		if hot or active:b.draw_rect(tile,D.STEEL if hot else D.LIFT)
		if active:b.draw_rect(Rect2(tile.position,Vector2(5.,tile.size.y)),D.ORANGE)
		var y:=tile.get_center().y
		var ink:=D.LIGHT if active or hot else D.SILVER
		var mark:String=b.tabs[i].to_lower()
		D.Marks.draw(b,mark,Rect2(tile.position.x+14.,y-14.,28.,28.),ink)
		D.fit(b,Vector2(tile.position.x+53.,y),b.tabs[i],22,tile.size.x-58.,ink,b.strong if active else null)

static func _entries(b,r:Rect2)->void:
	var build:bool=b.page=="build"
	var options:bool=b.page=="tools" and b.tab==0
	var cap:=maxi(4,floori(r.size.y/(110. if build else 74. if options or b.page=="tools" else 91.)))
	b.capacity=cap
	b._reveal()
	var has_bar:bool=b.rows.size()>cap
	var visible:=mini(maxi(1,b.rows.size()),cap)
	var h:=minf(169. if build else 96. if options else 127.,r.size.y/visible)
	var width:=r.size.x-(29. if has_bar else 0.)
	for i in range(b.top,mini(b.top+cap,b.rows.size())):
		var e:Dictionary=b.rows[i]
		var id:String="row/"+e.id
		var tile:=Rect2(r.position+Vector2.DOWN*(i-b.top)*h,Vector2(width,h))
		var focus:bool=i==b.selected
		var over:bool=b.hovered==id
		b.area(tile,id,i)
		if over or focus:b.draw_rect(tile,D.STEEL if over else D.LIFT)
		if focus:b.draw_rect(Rect2(tile.position,Vector2(6.,h)),D.ORANGE)
		var p:=tile.position+Vector2(13.,h*.5)
		var first:String=e.name
		var info:String=e.note
		var light:=D.SILVER
		if build and e.id in b.w.works.cards:
			var card:Dictionary=b.w.works.cards[e.id]
			var side:=minf(h-10.,minf(width*.325,143.))
			var locked:bool=card.era>b.w.era()
			var tint:=Color(1.,1.,1.,.67 if locked and not focus else 1.)
			D.Prints.draw(b,e.id,Rect2(p-Vector2.DOWN*side*.5,Vector2.ONE*side),tint)
			p.x+=side+11.
			var need:int=b.w.net.total(e.details.missing)
			first=card.name
			info="Ready" if not need else "%d short"%need
			if locked:info="Era %02d"%(card.era+1)
			if e.id in b.w.pilot.favourites:first="★  "+first
			if not need and not locked:light=D.MINT
		elif b.page in ["earth","links"]:
			var center:=p+Vector2.RIGHT*55.
			if b.page=="links":Tools.Route.index(b,center,e.id)
			elif e.id=="roadheader":D.Prints.draw(b,e.id,Rect2(center-Vector2.ONE*54.,Vector2.ONE*108.))
			else:Tools.Profile.Ground.index(b,center,e.id)
			p.x+=129.
		else:
			var icon:=Tools.picture(b,e.id)
			if icon[0]=="design":
				var side:=minf(h-8.,118.)
				D.Prints.draw(b,icon[1],Rect2(p-Vector2.DOWN*side*.5,Vector2.ONE*side))
				p.x+=side+14.
			else:
				D.Marks.draw(b,icon[1],Rect2(p-Vector2.DOWN*18.,Vector2.ONE*36.),D.PAPER)
				p.x+=50.
		if options:
			_property(b,e,p,tile.end.x,focus)
			continue
		var room:=tile.end.x-p.x-10.
		var star:bool=first.begins_with("★")
		if star:
			D.Marks.draw(b,"star",Rect2(p-Vector2.DOWN*28.,Vector2.ONE*22.),D.ORANGE)
			first=first.substr(1).strip_edges()
		var left:=p+Vector2.RIGHT*(27. if star else 0.)
		var available:=room-(left.x-p.x)
		var lines:PackedStringArray
		if h>=98. and b.measure(first,19,D.TITLE)>available:lines=b.wrap_text(first,23,available,D.TITLE)
		if lines.size()==2:
			for line in 2:D.fit(b,left+Vector2.DOWN*(line*26.-27.),lines[line],23,available,D.LIGHT,D.TITLE)
			D.fit(b,p+Vector2.DOWN*28.,info,21,room,light)
		else:
			D.fit(b,left-Vector2.DOWN*16.,first,27,available,D.LIGHT,D.TITLE)
			D.fit(b,p+Vector2.DOWN*19.,info,21,room,light)
	b.scrollbar(Rect2(r.end.x-24.,r.position.y,24.,r.size.y),b.top,cap,b.rows.size())

static func _property(b,e:Dictionary,p:Vector2,end:float,active:bool)->void:
	var width:=end-p.x-7.
	var control:bool=active and e.id not in ["reset","defaults","view"]
	var note:String=e.note
	if e.id=="count" and b.w.work.tool=="drive":note=note.get_slice("    ",0)
	var gutter:=87. if control else 13.
	var minimum:float=b.measure(note,19,D.TITLE)+gutter
	var size:=minf(width-b.measure(e.name,19,b.strong)-9.,maxf(width*.51,minimum))
	var stacked:=size<minimum
	if stacked:
		size=98. if control else 0.
		D.fit(b,p-Vector2.DOWN*15.,e.name,21,width-size,D.SILVER)
		D.fit(b,p+Vector2.DOWN*15.,note,25,width-size,D.LIGHT,D.TITLE)
	else:
		D.fit(b,p,e.name,24,width-size-7.,D.LIGHT,b.strong if active else null)
		D.fit(b,Vector2(end-size*.5-5.,p.y),note,25,size-gutter,D.LIGHT if active else D.SILVER,D.TITLE,.5)
	if control:
		for i in 2:
			var id:="prev" if i==0 else "next"
			var at:=Vector2(end-size+19. if i==0 else end-29.,p.y)
			var tile:=Rect2(at-Vector2(22.,31.),Vector2(44.,62.))
			b.area(tile,id)
			if b.hovered==id:b.draw_rect(tile,D.STEEL)
			b.chevron(at,Vector2.LEFT if i==0 else Vector2.RIGHT,7.,D.PAPER,2.5)

static func _slots(b,r:Rect2)->void:
	D.rule(b,r.position,r.size.x,D.STEEL)
	b.copy(r.position+Vector2.DOWN*25.,"Quick access",23,D.LIGHT,b.strong)
	D.fit(b,Vector2(r.end.x,r.position.y+25.),"Hold D-left in EVA" if b.inputs.pad else "Assign with 1–0",21,r.size.x-178.,D.SILVER,null,1.)
	var width:=r.size.x/10.
	for i in 10:
		var n:=(i+1)%10
		var tile:=Rect2(r.position.x+width*i,r.position.y+51.,width-3.,62.)
		var id:="slot/"+str(n)
		var name:String=b.w.pilot.hotbar.get(n,"")
		b.area(tile,id)
		var focus:bool=b.hovered==id or (name!="" and name==b.current().get("id",""))
		b.draw_rect(tile,D.STEEL if focus else D.LIFT)
		if focus:D.rule(b,tile.position,tile.size.x,D.ORANGE,3.)
		if name!="":
			D.Prints.draw(b,name,tile.grow(-1.))
			b.draw_rect(Rect2(tile.position,Vector2(21.,22.)),D.DARK)
		b.copy(tile.position+Vector2(10.,11.) if name!="" else tile.get_center(),str(n),20,D.LIGHT if name!="" else D.SILVER,b.strong,.5)

static func _pad_axis(b,p:Vector2,axis:Vector2)->void:
	# At 720p the font's double arrows collapse into two dots. Continue the
	# D-pad keycap and draw both arrowheads at the full height of the key.
	var tail:=Rect2(p.x-1.,p.y-15.,24.,30.)
	b.draw_rect(tail,D.STEEL)
	b.draw_rect(tail.grow_individual(0,0,0,-2.8),D.PAPER)
	var center:=tail.get_center()-Vector2(2.,1.5)
	b.line(center-axis*7.,center+axis*7.,D.INK,2.5)
	for dir:Vector2 in [axis,-axis]:b.chevron(center+dir*6.,dir,5.,D.INK,2.5)

static func _foot(b,r:Rect2)->void:
	var pad:bool=b.inputs.pad
	var p:=Vector2(r.position.x,r.get_center().y)
	if b.message!="" and not b.searching:
		D.fit(b,p,b.message,22,r.size.x,D.LIGHT,b.strong)
		return
	if b.searching:
		D.fit(b,p,"Enter    Finish typing       Esc    Cancel",21,r.size.x,D.LIGHT)
		return
	var vertical:="D-pad" if pad else "↑ ↓"
	var labels:=[[vertical,"Select",Vector2.UP]]
	if b.page in ["earth","links"]:
		labels=[[vertical,"Inspect",Vector2.UP]] if b.rows.size()>1 else []
		labels.append(["A" if pad else "Click",b.current().verb])
	if b.tabs.size()>1:labels.append(["LB RB" if pad else "Q E","Group" if b.page=="build" else "Tab"])
	if b.page=="tools" and b.tab==0 and b.current().id not in ["reset","defaults","view"]:
		labels.append(["D-pad" if pad else "← →","Adjust",Vector2.RIGHT])
	elif b.page not in ["links","earth"] and b.current().get("verb","")!="":labels.append(["A" if pad else "2× click","Use"])
	var compact:=r.size.x<520.
	var spacing:=13. if compact else 27.
	var px:=20 if compact else 21
	for pair in labels:
		var legend:float=b.measure(pair[1],px)
		var key:float=maxf(29.,b.measure(pair[0],18 if pair[0].length()>3 else 20,b.strong)+14.)
		var tail:=23. if pad and pair.size()>2 else 0.
		if p.x+key+tail+legend+8.>r.end.x:break
		p.x+=D.key(b,p,pair[0],true)
		if tail:_pad_axis(b,p,pair[2])
		p.x+=tail+8.
		b.copy(p,pair[1],px,D.SILVER)
		p.x+=legend+spacing

static func _empty(b,r:Rect2)->void:
	var title:="No matches" if b.query else "No designs yet"
	D.heading(b,r,b.title,title)
	var note:="Try a shorter name or clear the search."
	if not b.query:note="Star a design to add it here." if b.page=="build" and b.tabs[b.tab]=="Favourites" else "Building a piece adds it to this group."
	D.note(b,r.grow_individual(0,-156.,0,0),note,26,D.INK)
