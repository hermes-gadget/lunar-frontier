extends RefCounted
## A moving range plot is a readout, never a second launch control.
const M:=preload("res://scripts/frontier/orbit/manifest.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const BRASS:=Color("f5b37c")
const STEEL:=Color("506670")
const CUE:=Color("ed7441")

static func _route(b,screen:Rect2,r:Dictionary)->void:
	b.draw_rect(screen,D.DARK)
	var a:=screen.position+Vector2(29.,screen.size.y-23.)
	var z:=Vector2(screen.end.x-29.,a.y)
	var width:=z.x-a.x
	var depth:=screen.size.y-63.
	var s=b.w.orbit.routes
	var pad:="PAD    %03d"%r.get("pad",0)
	var berthing:="CAIRN    %02d"%(r.get("dock",0)+1)
	var window:float=s.window()
	var occupied:bool=s._last_window==s.orbital_shift()
	if occupied and window==0.:window=s.clock_period()-fposmod(b.w.elapsed,s.clock_period())
	var label:="OPEN" if window==0. else "T − %02d:%02d"%[int(window/60),ceili(window)%60]
	var pen:=a
	var t:=0.
	var level:=0.
	var destination:=Vector2.ZERO
	match r.get("phase",""):
		"climb":level=clampf(r.elapsed/26.,0.,1.)
		"approach","berth":level=1.
		"fall":level=1.-clampf(r.elapsed/22.,0.,1.)
	for i in range(1,49):
		t=float(i)/48.
		destination=a+Vector2(t*width,-sin(PI*t)*depth)
		b.draw_line(pen,destination,D.MINT if t<=level else STEEL,3.,true)
		pen=destination
		if i%4==0:
			b.draw_line(pen+Vector2.DOWN*8.,pen+Vector2.DOWN*14.,STEEL,1.4,true)
			if i<48:b.draw_circle(pen,2.,D.SILVER,true,-1.,true)
	D.fit(b,a-Vector2(3.,depth+5.),pad,20,width*.32,D.SILVER,b.strong)
	D.fit(b,Vector2(z.x,a.y-depth-5.),berthing,20,width*.32,D.SILVER,b.strong,1.)
	D.fit(b,a+Vector2(width*.5,-8.),label,24,width*.4,D.MINT if not window else BRASS,b.strong,.5)
	for location:Vector2 in [a,z]:
		b.draw_circle(location,9.,D.DARK,true,-1.,true)
		b.draw_circle(location,8.,D.LIGHT,false,2.,true)
	var at:=a+Vector2(level*width,-sin(level*PI)*depth)
	b.draw_circle(at,6.,CUE,true,-1.,true)
	b.draw_circle(at,12.,Color(CUE,.55),false,2.,true)

static func _slots(b,rect:Rect2,load:Dictionary,passenger:bool)->void:
	b.draw_rect(rect,D.DARK)
	var items:Dictionary=b.w.net.items
	var sx:=rect.size.x-45.
	var width:=sx/16.
	var pos:=rect.position+Vector2(23.,26.)
	var mass:=M.kg(items,load)+(M.MAN+45. if passenger else 0.)
	var count:=M.slots(items,load)
	D.fit(b,pos,"LAUNCH MASS     %.0f / 2400 kg"%mass,19,sx*.65,D.SILVER,b.strong)
	D.fit(b,pos+Vector2.RIGHT*sx,"%d / 32"%count,22,sx*.34,D.MINT,b.strong,1.)
	var h:=(rect.size.y-69.)*.5
	for i in 32:
		var a:=pos+Vector2(width*(i%16),19.+floori(i/16.)*(h+5.))
		var shade:=STEEL
		if i<count:shade=BRASS if i<16 and load.box else D.MINT
		if i<count and load.bulk and i>=count-4:shade=Color("86c2ef")
		b.draw_rect(Rect2(a,Vector2(width-4.,h)),shade)

static func draw(b,r:Rect2,e:Dictionary)->void:
	if e.is_empty():return
	var tint:=D.GREEN if e.tint==b.OKAY else D.NOTE
	D.heading(b,r,e.note if e.note else b.section,e.name,e.readout,tint)
	var body:=r.grow_individual(0.,-132.,0.,0.)
	var height:=minf(178.,body.size.y*.439)
	if height<106.:
		D.note(b,body,e.description,23,D.INK)
		return
	var screen:=Rect2(body.position,Vector2(body.size.x,height))
	var o=b.w.orbit
	var route:Dictionary=o.routes.fleet.get(b.subject(),{})
	if e.details.has("part"):
		var key:String=e.details.part
		b.draw_rect(screen,D.DARK)
		var area:=screen.grow(-14.)
		var pos:=area.position+Vector2(area.size.y+26.,area.size.y*.5)
		D.Parts.draw(b,key,Rect2(area.position,Vector2.ONE*area.size.y))
		var w:=area.end.x-pos.x
		D.fit(b,pos-Vector2(0,17.),b.w.item(key),28,w,D.LIGHT,b.strong)
		D.fit(b,pos+Vector2(0,21.),"%.2f kg    /    %d per stack"%[b.w.net.items[key].kg,M.Holds.size_for(b.w.net.items[key])],22,w,BRASS)
	elif e.details.has("forecast"):
		_slots(b,screen,e.details.forecast.load,e.details.intent=="seat")
	elif e.details.has("ticket"):
		var q:Dictionary=e.details.ticket
		b.draw_rect(screen,D.DARK)
		var step:=(screen.size.x-48.)/3.
		for i in 3:
			var label:String=["OUTWARD","RETURN","DURATION"][i]
			var value:String=[str(M.sum(q.up)+M.sum(q.bulk)),str(M.sum(q.returned)+M.sum(q.pumped)),"%d s"%ceili(q.finish-q.start)][i]
			var at:=screen.position+Vector2(26.+step*i,height*.5-19.)
			D.fit(b,at,label,20,step-9.,D.SILVER,b.strong)
			D.fit(b,at+Vector2.DOWN*39.,value,32,step-9.,D.MINT,b.strong)
	else:_route(b,screen,route)
	D.note(b,body.grow_individual(0.,-height-19.,0.,0.),e.description,24,D.INK)
