extends RefCounted
## Wiring is amber, cargo green. A break in a conductor is a physical
## gap, whereas an interrupted process stays attached to its circuit.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const A:=preload("res://scripts/frontier/ui/manual/figures.gd")
const AMBER:=A.Route.AMBER

static func _wire(b,a:Vector2,z:Vector2)->void:
	b.line(a,z,D.INK,10.)
	b.line(a,z,AMBER,4.)

static func _islands(b,r:Rect2)->void:
	var locations:=[.093,.343,.657,.907]
	var names:=["solar","pylon","pylon","press"]
	var side:=minf(r.size.x*.184,r.size.y*.534)
	var y:=A.at(r,0,.493).y
	for i in 3:
		var start:=Vector2(A.at(r,locations[i],0).x+side*.422,y)
		var end:=Vector2(A.at(r,locations[i+1],0).x-side*.422,y)
		_wire(b,start-Vector2.RIGHT*side*.422,start)
		_wire(b,end,end+Vector2.RIGHT*side*.422)
		if i==1:
			b.draw_dashed_line(start,end,D.NOTE,3.8,10.,true,true)
			var gap:=start.lerp(end,.5)
			b.draw_circle(gap,32.,D.PAPER,true,-1.,true)
			A.symbol(b,"close",gap,54.,D.RED)
		else:_wire(b,start,end)
		A.terminus(b,start,AMBER)
		A.terminus(b,end,AMBER)
	for i in 4:
		var at:=Vector2(A.at(r,locations[i],0).x,y)
		A.machine(b,names[i],at,side)
		var label:String=["Array","Substation","Substation","Press"][i]
		A.caption(b,A.at(r,locations[i],.872),label,r.size.x*.216,D.NOTE)
	A.caption(b,A.at(r,.5,.121),"Missing trunk",r.size.x*.377,D.RED,30)

static func _storage(b,r:Rect2)->void:
	var generator:=A.at(r,.14,.478)
	var load:=A.at(r,.86,.478)
	var bank:=A.at(r,.5,.277)
	var branch:=Vector2(bank.x,load.y)
	_wire(b,generator,load)
	_wire(b,branch,bank)
	A.terminus(b,branch,AMBER)
	var side:=minf(r.size.x*.25,r.size.y*.556)
	A.machine(b,"battery",bank,minf(side,r.size.y*.427))
	A.machine(b,"solar",generator,side)
	A.machine(b,"press",load,side)
	var spec:Array=b.w.net.grid.STORAGE.battery
	A.caption(b,A.at(r,.5,.666),"%.1f kWh"%spec[0],r.size.x*.24,D.INK,30)
	A.caption(b,A.at(r,.5,.813),"%.0f kW discharge"%spec[2],r.size.x*.319,D.NOTE,25)
	A.caption(b,A.at(r,.141,.884),"Array",r.size.x*.26)
	A.caption(b,A.at(r,.859,.884),"Press",r.size.x*.26)
	A.symbol(b,"power",A.at(r,.32,.34),45.,D.RED)

static func _branches(b,r:Rect2,managed:bool)->void:
	var generator:=A.at(r,.144,.429)
	var via:=A.at(r,.359,.429)
	var side:=minf(r.size.y*.466,r.size.x*.212)
	_wire(b,generator,via)
	_wire(b,Vector2(via.x,A.at(r,0,.254).y),Vector2(via.x,A.at(r,0,.745).y))
	for i in 2:
		var y:=.254+.491*i
		var point:=A.at(r,.785,y)
		var joint:=Vector2(via.x,point.y)
		var exit:=point-Vector2.RIGHT*side*.461
		_wire(b,joint,point)
		A.terminus(b,exit,AMBER)
		A.terminus(b,joint,AMBER)
		A.machine(b,"hearth" if not i else "press",point,side)
		var label:String=["Priority loads","No surplus"][i] if managed else ["Priority 0","Priority 3"][i]
		A.caption(b,A.at(r,.51,y)-Vector2.DOWN*35.,label,r.size.x*.277,D.RED if i else D.GREEN)
		A.symbol(b,"pause" if i else "checkmark",A.at(r,.948,y),53.,D.RED if i else D.GREEN)
	A.terminus(b,via,AMBER)
	A.machine(b,"solar",generator,minf(side*1.21,r.size.x*.284))
	A.caption(b,A.at(r,.158,.83),"Generation" if managed else "Low supply",r.size.x*.297,D.NOTE)

static func power(b,r:Rect2,step:int)->void:
	match step:
		0:_islands(b,r)
		1:_storage(b,r)
		2:_branches(b,r,false)

static func _reserve(b,r:Rect2)->void:
	var minimum:int=b.current().details.example.value
	var level:=1.-minimum*.01
	var bank:=r.grow_individual(-r.size.x*.085,-r.size.y*.131,-r.size.x*.677,-r.size.y*.111)
	for j in [.26,.74]:
		var point:=A.at(bank,j,0)
		b.draw_rect(Rect2(point-Vector2(23.,19.),Vector2(46.,24.)),D.INK)
		b.draw_rect(Rect2(point-Vector2(18.,15.),Vector2(36.,19.)),D.SILVER)
	b.draw_rect(bank,D.INK)
	b.draw_rect(bank.grow(-6.),D.SILVER)
	var cell:=bank.grow(-13.)
	b.draw_rect(cell,D.FAINT)
	b.draw_rect(cell.grow_individual(0,-cell.size.y*level,0,0),D.GREEN)
	b.draw_rect(cell.grow_individual(0,-cell.size.y*(level-.05),0,-cell.size.y*(1.-level)),AMBER)
	for j in range(1,10):D.rule(b,A.at(cell,0,j*.1),cell.size.x,Color(D.LIGHT,.43),2.)
	A.symbol(b,"lock",A.at(cell,.5,(1.+level)*.5),minf(61.,cell.size.y*.21),D.LIGHT)
	A.symbol(b,"power",A.at(cell,.5,(level-.05)*.5),minf(58.,cell.size.y*.188),D.NOTE)
	for i in 2:
		var point:=A.at(cell,.934,level if i else level-.05)
		var elbow:=A.at(r,.423,.55+.316*level if i else .162+.25*level)
		var ink:=D.GREEN if i else D.RED
		A.elbow(b,point,elbow,A.at(r,.71,0).x,ink)
		A.caption(b,elbow+Vector2(r.size.x*.132,-29.),"Keep %d%%"%minimum if i else "Restart above %d%%"%(minimum+5),r.size.x*.291,ink)
	A.machine(b,"battery",A.at(r,.847,.45),minf(r.size.x*.241,r.size.y*.54))
	A.caption(b,A.at(r,.847,.84),"Per bank",r.size.x*.245,D.NOTE)

static func heat(b,r:Rect2,guard:bool)->void:
	# This dial explains switch points. It is deliberately independent
	# of any real machine temperature and carries no simulated history.
	var center:=A.at(r,.242,.5)
	var radius:=minf(r.size.y*.432,r.size.x*.221)
	var pause_at:=75 if guard else 90
	var resume_at:=55 if guard else 45
	var start:=PI*.755
	var limit:=PI*1.49/100.
	b.draw_circle(center,radius,D.INK,true,-1.,true)
	b.draw_circle(center,radius-6.,D.LIGHT,true,-1.,true)
	var ring:=radius*.824
	b.draw_arc(center,ring,start,start+limit*resume_at,42,D.GREEN,9.,true)
	b.draw_arc(center,ring,start+limit*resume_at,start+limit*pause_at,32,AMBER,9.,true)
	b.draw_arc(center,ring,start+limit*pause_at,start+limit*100.,32,D.RED,9.,true)
	for tick in 21:
		var v:=Vector2.from_angle(start+limit*tick*5.)
		b.line(center+v*ring*.94,center+v*ring*(.875 if tick%2 else .79),D.INK,2. if tick%2 else 3.)
	var pointer:=Vector2.from_angle(start+limit*pause_at)
	b.line(center-pointer*radius*.128,center+pointer*ring*.965,D.RED,5.)
	A.point(b,center,D.RED,9.)
	A.caption(b,center+Vector2.DOWN*radius*.468,"%d °C"%pause_at,radius,D.INK,32)
	var body:=r.grow_individual(-r.size.x*.553,0,0,0)
	var title:="Heat guard" if guard else "Thermal trip"
	b.copy(A.at(body,0,.167),title,34,D.INK,D.TITLE)
	for i in 2:
		var p:=A.at(body,0,.407+i*.292)
		var ink:=D.GREEN if i else D.RED
		var label:="Resume" if i else "Hold" if guard else "Trip"
		var value:="%d °C"%pause_at
		if i:value=("At %d °C" if guard else "Below %d °C")%resume_at
		D.rule(b,p,body.size.x)
		p.y+=body.size.y*.14
		A.symbol(b,"play" if i else "pause",p+Vector2.RIGHT*22.,43.,ink)
		D.fit(b,p+Vector2.RIGHT*54.,label,25,body.size.x*.422,ink,b.strong)
		D.fit(b,Vector2(body.end.x,p.y),value,27,body.size.x*.431,D.INK,D.TITLE,1.)

static func automatic(b,r:Rect2,step:int)->void:
	match step:
		0:_reserve(b,r)
		1:_branches(b,r,true)
		2:heat(b,r,true)
