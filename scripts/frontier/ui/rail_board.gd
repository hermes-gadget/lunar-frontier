extends RefCounted
## Switchback has its own passenger information sign. Route reporting
## stays above the glass so the two real traction meters remain legible.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const S:=preload("res://scripts/frontier/ui/field_style.gd")
const ENAMEL:=Color("10191efa")
const PALE:=Color("e5e4d4")
const METAL:=Color("71939b")
const AMBER:=Color("ffb95c")

static func reading(w)->Dictionary:
	var d=w.freight.transit
	var v:Dictionary=d.fleet.get(w.freight.train,{})
	if v.is_empty() or not d.lines.has(v.line):return {}
	var line:Dictionary=d.lines[v.line]
	var platform:bool=d.Calls.boarding(v)
	var reverse:bool=v.mode in ["return","away"]
	# On arrival the motor has changed ends, but the passenger is still
	# looking along the completed journey until they step out.
	var arrived:bool=platform and v.get("alight",false)
	if arrived:reverse=not reverse
	var total:float=maxf(.01,line.length)
	var s:float=clampf(total-v.s if reverse else v.s,0.,total)
	var a:int=line.b if reverse else line.a
	var z:int=line.a if reverse else line.b
	var count:int=line.blocks.size()-1
	var block:int=d._block(line,v.s)
	var status:="Block %02d / %02d"%[block+1,count]
	if v.blocked or platform or v.speed<.1:status=v.status
	# A path signal can request several blocks ahead. Only the interlock
	# knows which block, junction or berth the other vehicle has reserved.
	var location:=""
	if v.blocked and not platform:
		location="In block %02d"%(block+1)
		if v.get("hold","")!="":status="%s held by #%d"%[v.hold,v.blocked]
	if arrived:status="At platform"
	var next:Dictionary=d.Calls.upcoming(line,v) if v.mode in ["out","return"] else {}
	if v.has("doors"):
		arrived=true
		status="%s    /    %ds"%[d.label(v.doors),ceili(v.dwell)]
	elif next and not v.blocked:status="Next   "+d.label(next.id)+"  ·  %.0f m"%absf(v.s-next.at)
	var item:String=v.get("return_item",line.item) if v.load else ""
	var freight:="No cargo" if item=="" else "%d × %s"%[v.load,w.item(item)]
	if v.has("manifest"):freight="%d units   /   %d materials"%[v.load,v.manifest.stock.size()]
	return {"number":line.id,"start":d.label(a),"end":d.label(z),"blocks":line.blocks,
		"reverse":reverse,"arrived":arrived,"platform":platform,"status":status,"cargo":freight,"item":item,
		"speed":absf(v.speed)*3.6,"length":total,"left":total-s,"ratio":s/total,"hold":v.blocked,"location":location}

static func _symbol(b,p:Vector2)->void:
	# Front elevation of the twin-window electric cab, over the rails.
	var dark:=D.INK
	var body:=Rect2(p-Vector2(24,33),Vector2(48,52))
	b.draw_rect(body,dark)
	b.draw_rect(Rect2(p-Vector2(16,38),Vector2(32,9)),dark)
	b.draw_rect(Rect2(p-Vector2(19,23),Vector2(38,18)),PALE)
	b.draw_rect(Rect2(p-Vector2(2,23),Vector2(4,18)),dark)
	for side in [-1.,1.]:
		b.draw_circle(p+Vector2(14*side,7),4.25,PALE)
		b.draw_line(p+Vector2(11*side,17),p+Vector2(23*side,35),dark,5.,true)
	b.draw_rect(Rect2(p-Vector2(17,-25),Vector2(34,4)),dark)

static func _route(b,c:Dictionary,p:Vector2,width:float)->void:
	var edge:=p+Vector2(width,0)
	var shade:Color=AMBER if c.hold else b.ok
	var distance:="%.2f km"%(c.left*.001) if c.left>=1000. else "%d m"%roundi(c.left)
	if c.arrived:distance="Arrived"
	var label:="To " if not c.arrived else ""
	D.fit(b,p+Vector2(0,27),label+c.end,33,width-170.,PALE,D.TITLE)
	b.copy(edge+Vector2(0,28),distance,29,shade,D.TITLE,1.)
	var rail:=p+Vector2(5,64)
	var length:=width-10.
	var front:=rail+Vector2(length*c.ratio,0)
	b.draw_rect(Rect2(rail-Vector2(0,3),Vector2(length,6)),D.STEEL)
	b.draw_rect(Rect2(rail-Vector2(0,3),Vector2(length*c.ratio,6)),shade)
	for i in c.blocks.size():
		var shift:float=c.blocks[i]/c.length
		if c.reverse:shift=1.-shift
		var circle:=rail+Vector2(length*shift,0)
		var col:Color=shade if shift<=c.ratio else METAL
		if i==0 or i==c.blocks.size()-1:b.draw_circle(circle,8.,col)
		else:b.draw_rect(Rect2(circle-Vector2(2,8),Vector2(4,16)),col)
	b.draw_circle(front,13.,ENAMEL)
	b.draw_circle(front,9.,D.LIGHT)
	b.draw_circle(front,5.,D.ORANGE)
	var text:=p+Vector2(0,96)
	if c.hold and b.measure(c.status,19,b.strong)>width*.44:
		D.fit(b,text,c.status,21,width,AMBER,b.strong,0.,16)
		return
	D.fit(b,text,"From "+c.start,21,width*.54,D.SILVER,b.strong)
	D.fit(b,text+Vector2(width,0),c.status,21,width*.44,shade if c.hold or c.arrived else D.SILVER,b.strong,1.)

static func draw(b)->Rect2:
	var w:Node=b.w
	var c:=reading(w)
	if c.is_empty():return Rect2()
	var width:=minf(1520.,b.span.x-72.)
	var r:=Rect2((b.span.x-width)*.5,29.,width,121.)
	b.draw_rect(r,ENAMEL)
	var at:=r.position
	b.draw_rect(Rect2(at,Vector2(181.,121.)),PALE)
	b.draw_rect(Rect2(at,Vector2(181.,8.)),D.ORANGE)
	_symbol(b,at+Vector2(44,65))
	var lift:=16. if c.location else 0.
	b.copy(at+Vector2(121,41-lift),"LINE",20,D.INK,b.strong,.5)
	D.fit(b,at+Vector2(121,79-lift),"%03d"%c.number,43,92.,D.INK,D.TITLE,.5,24)
	if c.location:D.fit(b,at+Vector2(121,100),c.location,18,102.,D.INK,b.strong,.5,15)
	var actions:=244.
	var info:=291.
	var divider:=r.end.x-actions-info
	_route(b,c,at+Vector2(208.,0),divider-at.x-235.)
	var status:=Vector2(divider,r.position.y)
	var active:=status+Vector2(info,0)
	for col in [status,active]:
		b.draw_rect(Rect2(col+Vector2(0,16),Vector2(2.,90.)),D.STEEL)
	var kmh:=status+Vector2(86,38)
	b.copy(kmh,str(roundi(c.speed)),41,PALE,D.TITLE,1.)
	b.copy(kmh+Vector2(7,5),"km/h",19,D.SILVER)
	# The useful estimate on arrival is the time outside. A seated
	# scrubber rate would multiply the figure by more than five.
	var oxygen:String=w.return_walk.duration(w.return_walk.walking_seconds(w))
	b.copy(active+Vector2(-18,24),"ON FOOT",17,D.SILVER,b.strong,1.)
	b.copy(active+Vector2(-18,49),oxygen,25,b.warn if w.pilot.oxygen_fraction()<.30 else PALE,b.strong,1.)
	b._mark("oxygen",active+Vector2(-111.,47.),25.,D.SILVER)
	if c.item:D.Parts.draw(b,c.item,Rect2(status+Vector2(22.,58.),Vector2.ONE*51.))
	else:b._mark("weight",status+Vector2(46.,82.),32.,D.SILVER)
	D.fit(b,status+Vector2(77,84),c.cargo,22,info-89.,PALE,b.strong)
	var list:=[["map","Map"],["log","Orders"]]
	if c.platform:list.push_front(["use","Dismount"])
	var pos:=active+Vector2(22,61-(list.size()-1)*18)
	for entry in list:
		var key:=S.keycap(b,pos,w.controls.hint(entry[0]),false,18)
		D.fit(b,pos+Vector2(key+12,0),entry[1],21,actions-52.-key,b.ok if entry[0]=="use" else PALE,b.strong)
		pos.y+=36.
	return r
