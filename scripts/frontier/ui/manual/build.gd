extends RefCounted
## Scale examples for the visor, the supply radius and the two ends of a
## tunnel stroke. These use the same plates as the active Earthworks tools.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const A:=preload("res://scripts/frontier/ui/manual/figures.gd")
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const F:=preload("res://scripts/frontier/ui/folio.gd")
const Hotbars:=preload("res://scripts/frontier/ui/manual/hotbars.gd")

static func _footprint(b,p:Vector2,side:float,turned:bool)->void:
	var size:=Vector2(1.,.444)*side if turned else Vector2(.444,1.)*side
	var base:=Rect2(p-size*.5,size)
	b.draw_rect(base,Color("b4d0c3") if turned else D.FAINT)
	var long:=Vector2.RIGHT if turned else Vector2.DOWN
	var across:=long.orthogonal()
	for i in range(-2,3):
		var mark:=p+long*side*i*.152
		b.line(mark-across*side*.22,mark+across*side*.22,D.STEEL,2.)
	for j:float in [-1.,1.]:
		var line:=p+across*side*.167*j
		b.line(line-long*side*.5,line+long*side*.5,D.STEEL,2.)
	var end:=p-long*side*.497
	b.line(end-across*side*.133,end+across*side*.133,D.INK,15.)
	for j in range(-2,3):
		var pivot:=end+across*side*.051*j
		b.line(pivot+Vector2(3.,6.),pivot-Vector2(3.,6.),Color("f6b14f"),6.)
	b.draw_rect(base,D.GREEN if turned else D.NOTE,false,3.)
	A.arrow(b,p,p-long*side*.25,D.GREEN if turned else D.NOTE,4.)
	A.target(b,p)

static func _project(b,r:Rect2,step:int)->void:
	if not step:
		var width:=minf(r.size.y*.761,r.size.x*.39)
		var p:=A.at(r,.193,.43)
		var z:=A.at(r,.775,.43)
		_footprint(b,p,width,false)
		_footprint(b,z,width,true)
		var bend:=A.at(r,.432,.514)
		var radius:=minf(r.size.x*.094,r.size.y*.24)
		b.draw_arc(bend,radius,PI,1.5*PI,33,D.RED,4.,true)
		b.chevron(bend-Vector2.RIGHT*radius-Vector2.DOWN*6.,Vector2.DOWN,11.,D.RED,4.)
		A.caption(b,bend+Vector2.DOWN*12.,"90°",r.size.x*.151,D.RED,36)
		A.caption(b,A.at(r,.193,.925),"Ramp north",r.size.x*.35)
		A.caption(b,A.at(r,.775,.925),"Ramp west",r.size.x*.39)
	elif step==1:
		# A magnified survey datum, not a fictitious quarter-metre building.
		var size:=minf(r.size.y*.195,r.size.x*.093)
		var origin:=A.at(r,.21,.581)
		for i in range(-2,4):
			var p:=origin+Vector2.RIGHT*size*i
			b.line(p-Vector2.DOWN*size*2.5,p+Vector2.DOWN*size*1.62,D.RULE if i else D.NOTE,1.7)
		for i in range(-2,2):
			var p:=origin+Vector2.DOWN*size*i
			b.line(p-Vector2.RIGHT*size*2.15,p+Vector2.RIGHT*size*3.25,D.RULE if i else D.NOTE,1.7)
		var target:=origin+Vector2(1.,-1.)*size
		A.arrow(b,origin,target,D.RED,4.)
		A.target(b,target,19.,D.RED)
		A.point(b,origin,D.NOTE)
		A.caption(b,origin+Vector2(-.56,-2.5)*size,"N",50.,D.NOTE,24)
		A.caption(b,origin+Vector2(3.23,.426)*size,"E",50.,D.NOTE,24)
		for i in 3:
			var p:=A.at(r,.594,.218+i*.28)
			var name:String=["Lock aim","East","North"][i]
			D.fit(b,p,name,27,r.size.x*.204,D.INK,b.strong)
			if not i:A.symbol(b,"lock",A.at(r,.923,.215),48.,D.NOTE)
			else:
				D.rule(b,p-Vector2.DOWN*r.size.y*.14,r.size.x*.374)
				D.fit(b,A.at(r,.968,.218+i*.28),"+0.25 m",32,r.size.x*.168,D.RED,D.TITLE,1.)
	else:
		var side:=minf(r.size.y*.276,r.size.x*.135)
		var start:=r.get_center()-Vector2(2.,1.5)*side
		for i in 12:
			var p:=start+Vector2(i%4,i/4)*side
			var cell:=Rect2(p,Vector2.ONE*side).grow(-3.)
			b.draw_rect(cell,Color("bfdbcc"))
			b.draw_rect(cell,D.GREEN,false,2.)
			for j in 4:
				var q:=cell.get_center()+Vector2(1 if j%2 else -1,1 if j/2 else -1)*side*.337
				b.draw_circle(q,3.,D.NOTE,true,-1.,true)
		var first:=start+Vector2.ONE*.5*side
		var last:=start+Vector2(3.5,2.5)*side
		A.elbow(b,first,A.at(r,.176,.263),r.position.x+5.)
		A.caption(b,A.at(r,.093,.263)-Vector2.DOWN*26.,"Anchor",r.size.x*.171,D.RED)
		A.elbow(b,last,A.at(r,.813,.754),r.end.x-5.,D.GREEN)
		A.caption(b,A.at(r,.908,.754)-Vector2.DOWN*26.,"Far end",r.size.x*.167,D.GREEN)
		A.target(b,first)
		A.target(b,last,17.,D.GREEN)

static func _pack(b,r:Rect2)->void:
	var pilot=b.w.pilot
	var sole:=A.at(r,.222,.939)
	var h:=r.size.y*.877
	A.Ground.suit_figure(b,sole,h)
	var cargo:float=pilot.load_kg()
	var limit:float=pilot.load_limit
	var left:=A.at(r,.446,.246)
	A.elbow(b,sole+Vector2(-.182,-.614)*h,left,r.end.x-8.,D.NOTE)
	D.fit(b,left-Vector2.DOWN*31.,"Field pack",30,r.size.x*.45,D.INK,D.TITLE)
	var line:=A.at(r,.448,.68)
	var span:=r.size.x*.544
	var value:="%.1f / %.0f kg"%[cargo,limit]
	D.fit(b,A.at(r,.446,.452),value,43,span,D.INK,D.TITLE)
	F.band(b,Rect2(line,Vector2(span,27.)),minf(1.,cargo/limit),D.GREEN if cargo<limit else D.RED,9)
	D.fit(b,A.at(r,.446,.863),"%.1f kg free"%maxf(0.,limit-cargo),24,span,D.NOTE,b.strong)

static func _nearby(b,r:Rect2)->void:
	var ring:=A.at(r,.296,.442)
	var radius:=minf(r.size.y*.407,r.size.x*.248)
	b.draw_circle(ring,radius,Color("c9d8c9"),true,-1.,true)
	b.draw_circle(ring,radius,D.GREEN,false,2.5,true)
	var car:=ring+Vector2(-.42,.364)*radius
	var store:=ring+Vector2(.374,-.417)*radius
	for p:Vector2 in [car,store]:
		b.line(p,ring,D.GREEN,4.)
	A.machine(b,"kestrel",car,radius*.853)
	A.machine(b,"depot",store,radius*.741)
	A.target(b,ring,14.)
	var base:=Vector2(ring.x,A.at(r,0,.932).y)
	A.Ground.measure(b,base,base+Vector2.RIGHT*radius,"%.0f m"%Supply.RADIUS,true)
	b.draw_dashed_line(ring+Vector2.DOWN*31.,base-Vector2.DOWN*13.,D.NOTE,1.4,8.,true,true)
	b.draw_dashed_line(ring+Vector2.RIGHT*radius,base+Vector2(radius,-13.),D.NOTE,1.4,8.,true,true)
	var beyond:=A.at(r,.786,.421)
	A.machine(b,"depot",beyond,minf(r.size.x*.28,r.size.y*.564),Color("ffffffaf"))
	A.symbol(b,"close",A.at(r,.883,.241),66.,D.RED)
	A.caption(b,A.at(r,.785,.812),"Out of range",r.size.x*.345,D.RED)

static func _collect(b,r:Rect2)->void:
	var press:=A.at(r,.183,.402)
	var carry:=A.at(r,.5,.402)
	var store:=A.at(r,.823,.402)
	A.machine(b,"press",press,minf(r.size.x*.274,r.size.y*.624))
	A.item(b,"frame",carry,minf(r.size.x*.159,r.size.y*.44))
	A.symbol(b,"pack",store,minf(r.size.x*.178,r.size.y*.44),D.NOTE)
	for x in [.313,.611]:
		A.arrow(b,A.at(r,x,.402),A.at(r,x+.087,.402),D.GREEN,4.)
	A.caption(b,A.at(r,.183,.81),"Stored output",r.size.x*.306)
	A.caption(b,A.at(r,.5,.81),"Collect",r.size.x*.253,D.GREEN)
	A.caption(b,A.at(r,.823,.81),"Field pack",r.size.x*.29)

static func _clearance(b,r:Rect2)->void:
	var standing:float=b.w.actor.HEADROOM
	var crouching:float=b.w.actor.DUCK_HEIGHT
	var scale:=minf(r.size.y*.712/standing,r.size.x*.197)
	var base:=A.at(r,0,.854).y
	var p:=Vector2(A.at(r,.218,0).x,base)
	var low:=Vector2(A.at(r,.702,0).x,base)
	var pipe:=base-scale*(crouching+.231)
	var z:=Vector2(A.at(r,.856,0).x,pipe)
	var lead:=Vector2(A.at(r,.544,0).x,pipe)
	D.rule(b,Vector2(r.position.x,base),r.size.x,D.INK,5.)
	A.Ground.suit_figure(b,p,standing*scale)
	var ratio:=scale*crouching/162.
	var pose:=Rect2(low-Vector2(78.,251.)*ratio,Vector2(192.,256.)*ratio)
	b.draw_texture_rect_region(A.Ground.OPERATOR,pose,Rect2(768.,0.,384.,512.))
	for side:Vector2 in [lead,z]:
		b.line(side-Vector2.DOWN*43.,side,D.STEEL,8.)
		b.draw_circle(side-Vector2.DOWN*43.,6.,D.INK,true,-1.,true)
	b.line(lead,z,D.INK,34.)
	b.line(lead,z,A.BLUE,27.)
	b.line(lead-Vector2.DOWN*6.,z-Vector2.DOWN*6.,D.LIGHT,4.)
	for f in [.09,.91]:
		var collar:=lead.lerp(z,f)
		b.line(collar-Vector2.DOWN*22.,collar+Vector2.DOWN*22.,D.INK,14.)
		b.line(collar-Vector2.DOWN*18.,collar+Vector2.DOWN*18.,D.SILVER,7.)
	for x:float in [.074,.925]:
		var h:=standing if x<.5 else crouching
		var at:=Vector2(A.at(r,x,0).x,base)
		var top:=at-Vector2.DOWN*h*scale
		A.Ground.measure(b,at,top,"%.2f m"%h,x>.5)
		b.draw_dashed_line(top,Vector2(p.x if x<.5 else low.x+.28*scale,top.y),D.NOTE,1.4,7.,true,true)
	A.arrow(b,A.at(r,.366,.629),A.at(r,.514,.629),D.GREEN,4.)
	A.caption(b,A.at(r,.213,.941),"Standing",r.size.x*.322)
	A.caption(b,A.at(r,.698,.941),"Crouched",r.size.x*.324,D.RED)

static func _plans(b,r:Rect2,step:int)->void:
	var side:=minf(r.size.x*.235,r.size.y*.566)
	var a:=A.at(r,.144,.439)
	var m:=A.at(r,.498,.439)
	var z:=A.at(r,.853,.439)
	var guide:=r.grow_individual(-10.,-r.size.y*.083,-r.size.x*.341,-r.size.y*.193)
	b.draw_rect(guide,Color("dae0d3"))
	A.corners(b,guide,D.GREEN,27.)
	b.draw_rect(guide,D.GREEN,false,1.8)
	var lead:=a+Vector2.RIGHT*side*.457
	var load:=m-Vector2.RIGHT*side*.447
	var from:=m+Vector2.RIGHT*side*.501
	var to:=z-Vector2.RIGHT*side*.487
	b.line(a,m,D.INK,9.)
	b.line(a,m,A.Route.AMBER,4.)
	if step==2:b.draw_dashed_line(from,to,D.NOTE,3.5,12.,true,true)
	else:
		b.line(m,to,D.INK,13.)
		b.line(m,to,D.GREEN,7.)
	for key in ["solar","press","depot"]:
		var p:Vector2={"solar":a,"press":m,"depot":z}[key]
		A.machine(b,key,p,side,Color("ffffff90") if key=="depot" and step else Color.WHITE)
	for p:Vector2 in [lead,load]:A.terminus(b,p,A.Route.AMBER)
	A.terminus(b,from,D.GREEN)
	A.terminus(b,to,D.GREEN,false)
	if step==0:
		A.target(b,a+Vector2.DOWN*side*.42)
		A.caption(b,A.at(r,.144,.922),"Anchor",r.size.x*.271,D.RED)
		A.caption(b,A.at(r,.498,.922),"Selected",r.size.x*.302,D.GREEN)
		A.caption(b,A.at(r,.853,.922),"Outside",r.size.x*.273,D.NOTE)
	else:
		A.symbol(b,"power",lead.lerp(load,.5)-Vector2.DOWN*47.,42.,D.RED)
		if step==2:A.symbol(b,"links",from.lerp(to,.5)-Vector2.DOWN*52.,48.,D.RED)
		else:A.symbol(b,"belt",from.lerp(to,.5)-Vector2.DOWN*52.,48.,D.NOTE)
		A.caption(b,A.at(r,.32,.922),"Internal lead retained",r.size.x*.526,D.GREEN)
		A.caption(b,A.at(r,.821,.922),"Reconnect" if step==2 else "External line",r.size.x*.316,D.RED)

static func draw(b,r:Rect2,id:String,step:int)->void:
	match id:
		"project":_project(b,r,step)
		"supply":
			match step:
				0:_pack(b,r)
				1:_nearby(b,r)
				2:_collect(b,r)
		"earth":
			if step==2:A.Ground.draw(b,r,"grade",Vector3(8,2,12),0.,"height")
			else:A.Ground.draw(b,r,"dig" if not step else "fill",Vector3.ONE*2.,0.,"width")
		"passage":
			if step==2:_clearance(b,r)
			else:
				var slope:float=b.current().details.example.value*.01 if step else 0.
				A.Ground.draw(b,r,"tunnel",Vector3(6,5,10),slope,"grade" if step else "height")
		"plans":_plans(b,r,step)
		"hotbars":Hotbars.draw(b,r,step)
		"relocate":
			var entries:Array=[
				[["mark","utilities","Build utilities"],["piece","press","Select machine"],["mark","rotate","Turn or move"]],
				[["piece","press","Move preview"],["mark","links","Review reroutes"],["mark","checkmark","Confirm move"]],
				[["mark","dismantle","Select equipment"],["mark","links","Review connections"],["mark","pack","Recover parts"]],
			][step]
			A.sequence(b,r,entries)
