extends RefCounted
## Connection drawings use the same terminal convention as the design library.
## Filled sockets supply cargo, open sockets accept it. Power runs either way.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Design:=preload("res://scripts/frontier/ui/design_pages.gd")
const EXAMPLES:={"power":["solar","press"],"belt":["digger","press"],"lift":["press","depot"],"pipe":["purifier","tank"]}
const FEED:={"power":"Electrical grid","belt":"Solid cargo","lift":"Solid cargo","pipe":"Liquids and gases"}
const AMBER:=Color("c8841c")
const WATER:=Color("296893")

static func draw(b,r:Rect2,e:Dictionary,kind:String)->void:
	var kit=b.w.work
	var editing:bool=b.page=="tools"
	var source:int=kit.start if editing else b.context.get("source",0)
	var quote:Dictionary=Design.line_quote(b.w,kind,source) if editing else e.details
	var tier:int=quote.tier
	var caption:String=Design.LINK[kind][0] if editing else FEED[kind]
	var limit:="Two-way" if kind=="power" else "Tier %d    /    %d per min"%[tier,b.w.net.RATES[tier-1]]
	if quote.hose:
		caption="Water hose" if editing else "Water only"
		if b.w.era()<3:limit="240 m max"
	elif kind=="power" and b.w.era()<b.w.works.cards.pylon.era:
		limit="Two-way   /   185 m max"
	D.heading(b,r,caption,e.name,limit)
	D.actions(b,Rect2(r.position.x,r.end.y-63.,r.size.x,63.),e)
	var stage:=r.grow_individual(0,-132.,0,-92.)
	var panel:=Rect2(stage.position,Vector2(stage.size.x,stage.size.y*.53))
	var filter:String=kit.filter if editing else ""
	# Show the correct direction even when Connect was opened from the inlet.
	var ready:bool=source in b.w.net.machines
	var valid:bool=not ready or b.w.net.has_port(source,kind,true)
	if ready and quote.hose:valid=b.w.net.machines[source].kind=="oxy_station"
	diagram(b,panel,kind,0 if quote.hose and not valid else source,filter)
	var lower:=stage.grow_individual(0,-panel.size.y-19.,0,0)
	var split:=floorf(lower.size.x*.49)
	var left:=Rect2(lower.position,Vector2(split-25.,lower.size.y))
	var right:=lower.grow_individual(-split-13.,0,0,0)
	if editing:_options(b,left,e,tier,filter)
	else:_instructions(b,left,e,kind,ready,valid)
	_materials(b,right,quote)

static func _instructions(b,r:Rect2,e:Dictionary,kind:String,ready:bool,valid:bool)->void:
	D.rule(b,r.position,r.size.x,D.INK,2.)
	var heading:="In the field"
	if ready:heading="Choose the other end" if kind=="power" else "Choose a destination"
	var message:String=e.description
	if not valid:
		heading="No matching output"
		message="This machine cannot supply this line. Clear the source in the field and choose another output."
		if e.details.hose:
			heading="Station outlet first"
			message="Clear the source. Start at the oxygen station outlet and finish at the Hearth inlet."
	D.fit(b,r.position+Vector2.DOWN*34.,heading,30,r.size.x,D.INK if valid else D.RED,D.TITLE)
	D.note(b,r.grow_individual(0,-62.,0,-84.),message,23,D.INK)
	var fixed:bool=kind=="power" or (kind=="pipe" and b.w.era()<3)
	var next:="Adjust support height" if fixed else "Set tier and filter"
	var shortcuts:=[["survey","Add support"],["wheel",next]]
	if not ready:shortcuts[0]=["action","Pick a terminal" if kind=="power" else "Pick a source"]
	elif not valid:shortcuts[0]=["back","Clear source"]
	for i in 2:
		var p:=Vector2(r.position.x,r.end.y-66.+i*44.)
		var x:=D.key(b,p,b.inputs.hint(shortcuts[i][0]))+13.
		D.fit(b,p+Vector2.RIGHT*x,shortcuts[i][1],22,r.size.x-x,D.NOTE,b.strong)

static func _options(b,r:Rect2,e:Dictionary,tier:int,filter:String)->void:
	var allowed:=Design.line_tiers(b.w)
	var rates:Array=b.w.net.RATES
	var x:=r.position.x
	var y:=r.position.y
	var gap:=6.
	var width:=(r.size.x+gap)/rates.size()
	D.rule(b,r.position,r.size.x,D.INK,2.)
	b.copy(Vector2(x,y+31.),"Line tier",29,D.INK,D.TITLE)
	b.copy(Vector2(r.end.x,y+31.),"Units per minute",21,D.NOTE,null,1.)
	var height:=minf(103.,r.size.y-151.)
	for i in rates.size():
		var tile:=Rect2(x+i*width,y+59.,width-gap,height)
		var active:=i+1==tier
		var id:="tool/tier/"+str(i+1)
		var center:=tile.get_center()
		if i<allowed:
			b.area(tile,id)
			if active or b.hovered==id:b.draw_rect(tile,D.LIGHT if b.hovered==id else D.FAINT)
			b.copy(center-Vector2.DOWN*height*.21,str(i+1),22,D.NOTE,b.strong,.5)
		else:D.Marks.draw(b,"lock",Rect2(center-Vector2(12.,12.+height*.21),Vector2.ONE*24.),D.NOTE)
		D.fit(b,center+Vector2.DOWN*height*.18,str(rates[i]),31,width-gap-5.,D.RED if active else D.INK if i<allowed else D.NOTE,D.TITLE,.5)
		D.rule(b,Vector2(tile.position.x,tile.end.y-4.),tile.size.x,D.ORANGE if active else D.RULE,4. if active else 1.5)
	var slot:=Rect2(x,y+height+73.,r.size.x,r.size.y-height-73.)
	b.area(slot,"tool/filter")
	if b.hovered=="tool/filter":b.draw_rect(slot,D.LIGHT)
	if e.id=="filter":b.draw_rect(Rect2(slot.position,Vector2(5.,slot.size.y)),D.ORANGE)
	var icon:=minf(85.,slot.size.y-6.)
	var at:=Vector2(x+13.,slot.get_center().y)
	var art:=Rect2(at-Vector2.DOWN*icon*.5,Vector2.ONE*icon)
	if filter!="":D.Parts.draw(b,filter,art)
	else:D.Marks.draw(b,"filter",art.grow(-icon*.21),D.NOTE)
	at.x+=icon+14.
	D.fit(b,at-Vector2.DOWN*16.,"Product filter",20,r.end.x-at.x-30.,D.NOTE)
	D.fit(b,at+Vector2.DOWN*15.,b.w.item(filter) if filter else "Any product",27,r.end.x-at.x-30.,D.INK,D.TITLE)
	b.chevron(Vector2(r.end.x-15.,at.y),Vector2.RIGHT,7.,D.INK,2.5)

static func _materials(b,r:Rect2,quote:Dictionary)->void:
	var bill:Dictionary=quote.rate
	D.rule(b,r.position,r.size.x,D.INK,2.)
	var at:=r.position+Vector2.DOWN*34.
	b.copy(at,"Materials",30,D.INK,D.TITLE)
	b.copy(Vector2(r.end.x,at.y),"Per route",21,D.NOTE,null,1.)
	var step:=minf(84.,(r.size.y-61.)/bill.size())
	at.y+=26.
	for key in bill:
		D.rule(b,at,r.size.x)
		var interval:String=quote.intervals[key]
		var size:=minf(74.,step-6.)
		var y:=at.y+step*.5
		D.Parts.draw(b,key,Rect2(at.x,y-size*.5,size,size))
		var need:String=b.w.item(key)
		var offset:=size+10.
		D.fit(b,Vector2(at.x+offset,y),need,23,r.size.x-offset-107.,D.INK,b.strong)
		D.fit(b,Vector2(r.end.x,y),interval,23,97.,D.NOTE,D.TITLE,1.)
		at.y+=step

static func examples(w,kind:String,source:int,filter:String,destination:=0)->Array:
	var objects:Array=EXAMPLES[kind].duplicate()
	var start:String=w.works.sites.get(source,{}).get("kind","")
	if kind=="pipe" and Design.water_hose(w,source):
		objects=["oxy_station","hearth"]
	elif kind=="power" and (w.era()<1 or start in ["hearth","oxy_station"]):
		objects=["hearth","oxy_station"] if start in ["","hearth"] else [start,"hearth"]
	elif filter!="":objects=["pump","tank"] if kind=="pipe" else ["junction","depot"]
	if start!="":objects[0]=start
	if destination in w.works.sites:objects[1]=w.works.sites[destination].kind
	return objects

static func diagram(b,r:Rect2,kind:String,source:int,filter:String,destination:=0)->void:
	var objects:=examples(b.w,kind,source,filter,destination)
	var power:=kind=="power"
	var rise:=r.size.y*.135 if kind=="lift" else 0.
	var height:=r.size.y-62.-2.*rise
	var side:=minf(r.size.x*.264,height)
	var center:=r.get_center()-Vector2.DOWN*25.
	var span:=r.size.x*.35
	var left:=center+Vector2(-span,rise)
	var right:=center+Vector2(span,-rise)
	var a:=left+Vector2.RIGHT*(side*.48+14.)
	var z:=right-Vector2.RIGHT*(side*.48+14.)
	var ink:=AMBER if power else WATER if kind=="pipe" else D.GREEN
	var blocked:bool=source in b.w.net.machines and not b.w.net.has_port(source,kind,true)
	if blocked:
		b.draw_dashed_line(a,z,D.NOTE,3.,12.,true,true)
		var gap:=Rect2(a.lerp(z,.5)-Vector2.ONE*25.,Vector2.ONE*50.)
		b.draw_rect(gap,D.PAPER)
		D.Marks.draw(b,"close",gap,D.RED)
	elif power:_lead(b,a,z)
	elif kind=="pipe":_pipe(b,a,z)
	else:_conveyor(b,a,z)
	for i in 2:
		var point:=left if not i else right
		var pin:=a if not i else z
		var name:String=objects[i]
		var foot:=Vector2(point.x,r.end.y-24.)
		var label:String=b.w.works.cards[name].name
		var site:=source if not i else destination
		if site in b.w.works.sites:label=b.w.works.sites[site].get("label",label)
		b.line(point,pin,D.INK,8.)
		b.line(point,pin,D.RED if blocked and not i else ink,4.)
		D.Prints.draw(b,name,Rect2(point-Vector2.ONE*side*.5,Vector2.ONE*side))
		D.fit(b,foot,label,27,r.size.x*.30,D.INK,D.TITLE,.5)
		b.draw_circle(pin,17.,D.INK,true,-1.,true)
		b.draw_circle(pin,12.,D.LIGHT,true,-1.,true)
		b.draw_circle(pin,9.,D.RED if blocked and not i else ink,true,-1.,true)
		if not power and i:b.draw_circle(pin,5.,D.LIGHT,true,-1.,true)
		var title:String=(["Generator","Load"] if power else ["Output","Input"])[i]
		if power and (source or objects[0]=="hearth"):title="Terminal"
		if blocked and not i:title="No output"
		b.copy(pin+Vector2(59. if not i else -55.,-46.),title,22,D.RED if blocked and not i else D.NOTE,b.strong,.5)

static func _lead(b,a:Vector2,z:Vector2)->void:
	var wire:=PackedVector2Array()
	for i in 41:
		var f:=i/40.
		wire.append(a.lerp(z,f)+Vector2.DOWN*sin(f*PI)*a.distance_to(z)*.102)
	b.draw_polyline(wire,D.INK,10.,true)
	b.draw_polyline(wire,AMBER,4.5,true)
	for edge in [0,40]:
		for i in 2:
			var idx:int=absi(edge-3-i)
			var p:=wire[idx]
			var n:=wire[idx-1].direction_to(wire[idx+1]).orthogonal()*11.
			b.line(p-n,p+n,D.INK,8.)
			b.line(p-n*.83,p+n*.83,D.SILVER,3.)
	D.Marks.draw(b,"power",Rect2(a.lerp(z,.5)-Vector2(20.,34.),Vector2.ONE*40.),D.RED)

static func _pipe(b,a:Vector2,z:Vector2)->void:
	b.line(a,z,D.INK,26.)
	b.line(a,z,WATER,20.)
	b.line(a-Vector2.DOWN*5.,z-Vector2.DOWN*5.,Color("aed8e2"),4.)
	for f in [.15,.85]:
		var center:=a.lerp(z,f)
		for d in [-1.,1.]:
			var p:Vector2=center+Vector2.RIGHT*d*5.
			b.line(p-Vector2.DOWN*19.,p+Vector2.DOWN*19.,D.INK,10.)
			b.line(p-Vector2.DOWN*16.,p+Vector2.DOWN*16.,D.SILVER,5.)
	for f in [.36,.50,.64]:b.chevron(a.lerp(z,f),Vector2.RIGHT,6.,D.LIGHT,3.5)

static func _conveyor(b,a:Vector2,z:Vector2)->void:
	var way:=PackedVector2Array([a])
	if a.y!=z.y:
		way.append(Vector2((a.x+z.x)*.5,a.y))
		way.append(Vector2((a.x+z.x)*.5,z.y))
	way.append(z)
	b.draw_polyline(way,D.INK,31.,true)
	b.draw_polyline(way,D.GREEN,24.,true)
	for i in range(1,way.size()):
		var start:=way[i-1]
		var end:=way[i]
		var n:=start.direction_to(end)
		var teeth:=maxi(2,roundi(start.distance_to(end)/23.))
		for j in range(1,teeth):
			var p:=start.lerp(end,j/float(teeth))
			b.line(p-n.orthogonal()*12.,p+n.orthogonal()*12.,D.INK,2.)
		if teeth>=3:
			b.chevron(start.lerp(end,.5)-n*6.,n,7.,D.LIGHT,3.5)
			b.chevron(start.lerp(end,.5)+n*7.,n,7.,D.LIGHT,3.5)
		if i<way.size()-1:
			b.draw_circle(end,19.,D.INK,true,-1.,true)
			b.draw_circle(end,13.,D.SILVER,true,-1.,true)
			b.draw_circle(end,6.,D.INK,true,-1.,true)

static func index(b,p:Vector2,kind:String)->void:
	var left:=p-Vector2.RIGHT*40.
	var right:=p+Vector2.RIGHT*40.
	var ink:=D.MINT
	if kind=="power":
		left.y-=12.
		right.y-=12.
		var wire:=PackedVector2Array()
		for i in 13:wire.append(left.lerp(right,i/12.)+Vector2.DOWN*sin(i*PI/12.)*18.)
		b.draw_polyline(wire,Color("efab4f"),4.,true)
		for point in [left,right]:b.line(point,point+Vector2.DOWN*37.,D.SILVER,3.)
		D.Marks.draw(b,"power",Rect2(p-Vector2(13.,29.),Vector2.ONE*26.),D.LIGHT)
		ink=Color("efab4f")
	elif kind=="pipe":
		ink=Color("88c5e6")
		b.line(left,right,ink,15.)
		b.line(left,right,WATER,8.)
		for side:float in [1.,-1.]:
			var joint:=p+Vector2.RIGHT*side*22.
			b.line(joint-Vector2.DOWN*13.,joint+Vector2.DOWN*13.,D.SILVER,7.)
		b.chevron(p,Vector2.RIGHT,5.,D.LIGHT,2.5)
	else:
		if kind=="lift":
			left.y+=19.
			right.y-=19.
		var path:=PackedVector2Array([left,right])
		if kind=="lift":path=PackedVector2Array([left,Vector2(p.x,left.y),Vector2(p.x,right.y),right])
		b.draw_polyline(path,ink,16.,true)
		b.draw_polyline(path,D.GREEN,10.,true)
		if kind=="lift":b.chevron(p,Vector2.UP,5.,D.LIGHT,2.4)
		else:
			for j in [-1,0,1]:b.chevron(p+Vector2.RIGHT*15.*j,Vector2.RIGHT,5.,D.LIGHT,2.4)
	for point in [left,right]:
		b.draw_circle(point,10.,D.SILVER,true,-1.,true)
		b.draw_circle(point,7.,D.DARK,true,-1.,true)
		if point==left or kind=="power":b.draw_circle(point,4.,ink,true,-1.,true)
