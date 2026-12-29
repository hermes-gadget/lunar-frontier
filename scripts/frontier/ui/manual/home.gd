extends RefCounted
## Longitudinal cut through the two interlocked hatches and a plan of a
## furnished room. The subjects move, the reference points stay put.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const A:=preload("res://scripts/frontier/ui/manual/figures.gd")
const Examples:=preload("res://scripts/frontier/ui/manual/examples.gd")
const Fittings:=preload("res://scripts/frontier/hab/fittings.gd")
const Galley:=preload("res://scripts/frontier/hab/galley.gd")
const Drawers:=preload("res://scripts/frontier/hab/drawers.gd")
const AIR:=Color("c0dbd5")
const VOID:=Color("c6c8c2")
const WARM:=Color("e5c6b8")

static func _stripe(b,p:Vector2,z:Vector2)->void:
	var width:=p.distance_to(z)
	var d:=p.direction_to(z)
	var side:=d.orthogonal()
	b.line(p,z,D.INK,18.)
	b.line(p,z,Color("efac42"),12.)
	for i in range(10,int(width-4.),18):
		b.line(p+d*(i-4.)+side*6.,p+d*(i+4.)-side*6.,D.INK,7.)

static func _beam(b,a:Vector2,z:Vector2)->void:
	var dir:=a.direction_to(z)
	var side:=dir.orthogonal()*5.
	b.line(a,z,D.INK,23.)
	b.line(a,z,D.SILVER,17.)
	b.line(a+side,z+side,D.LIGHT,3.)
	b.line(a-side,z-side,D.STEEL,3.)
	var spacing:=ceili(a.distance_to(z)/112.)
	for i in range(1,spacing):
		var p:=a.lerp(z,float(i)/spacing)
		b.line(p-side*1.8,p+side*1.8,D.INK,3.)
		for s in [-7.,7.]:b.draw_circle(p+dir*s,2.2,D.STEEL,true,-1.,true)

static func _slab(b,x:float,top:float,base:float,opened:bool,alarm:=false)->void:
	var head:=Vector2(x,top)
	var foot:=Vector2(x,base)
	var ink:=D.RED if alarm else D.GREEN if opened else D.INK
	if not opened:
		_beam(b,head,foot)
		var port:=Vector2(x,lerpf(top,base,.413))
		b.draw_rect(Rect2(port-Vector2(14.,22.),Vector2(28.,44.)),D.INK)
		b.draw_rect(Rect2(port-Vector2(8.,17.),Vector2(16.,34.)),A.BLUE)
		b.draw_rect(Rect2(port-Vector2(7.,13.),Vector2(3.,24.)),D.LIGHT)
	else:b.draw_dashed_line(head,foot,Color(D.GREEN,.45),2.,9.,true,true)
	b.draw_rect(Rect2(head-Vector2(28.,21.),Vector2(56.,47.)),D.INK)
	b.draw_rect(Rect2(head-Vector2(24.,17.),Vector2(48.,39.)),D.STEEL)
	b.draw_rect(Rect2(head-Vector2(17.,11.),Vector2(34.,6.)),D.MINT if opened else D.ORANGE if alarm else D.SILVER)
	A.symbol(b,"check" if opened else "lock",head+Vector2.DOWN*8.,23.,D.LIGHT)
	_stripe(b,foot-Vector2.RIGHT*37.,foot+Vector2.RIGHT*37.)
	if alarm and opened:A.target(b,foot,29.,ink)

static func _vent(b,p:Vector2,on:bool)->void:
	b.draw_rect(Rect2(p-Vector2(48.,8.),Vector2(96.,30.)),D.INK)
	for i in range(-4,5):
		var v:=p+Vector2(i*9.,7.)
		b.line(v-Vector2.DOWN*9.,v+Vector2.DOWN*9.,D.MINT if on else D.SILVER,4.)
	if on:
		for i in [-1,1]:
			var v:=p+Vector2(i*36.,32.)
			A.arrow(b,v,v+Vector2(i*30.,26.),A.BLUE,3.)

static func _cabin(b,r:Rect2,unsafe:bool,hungry:bool)->void:
	# Flush wall cabinet, services and a long window above the work surface.
	var light:=r.grow_individual(-r.size.x*.124,-r.size.y*.175,-r.size.x*.318,-r.size.y*.465)
	b.draw_rect(light,D.INK)
	b.draw_rect(light.grow(-5.),D.STEEL)
	var pane:=light.grow(-11.)
	b.draw_rect(pane,Color("324655"))
	var at:=A.at(pane,.618,.367)
	b.draw_circle(at,pane.size.y*.213,D.LIGHT,true,-1.,true)
	b.draw_circle(at-Vector2(4.,4.),pane.size.y*.207,Color("9ebcc7"),true,-1.,true)
	for star in [Vector2(.16,.62),Vector2(.25,.224),Vector2(.824,.67)]:
		b.draw_circle(pane.position+pane.size*star,1.9,D.LIGHT,true,-1.,true)
	var shelf:=r.grow_individual(-r.size.x*.485,-r.size.y*.626,-r.size.x*.27,0)
	b.draw_rect(shelf,D.STEEL)
	b.draw_rect(shelf.grow(-5.),D.FAINT)
	for i in 2:
		D.rule(b,A.at(shelf,.14,.27+i*.385),shelf.size.x*.72,D.NOTE,3.)
	var cabinet:=r.grow_individual(-r.size.x*.742,-r.size.y*.096,-12.,0)
	b.draw_rect(cabinet,D.INK)
	b.draw_rect(cabinet.grow(-4.),D.SILVER)
	var ink:=D.RED if unsafe or hungry else D.GREEN
	A.symbol(b,"warning" if unsafe else "oxygen",A.at(cabinet,.5,.245),minf(53.,cabinet.size.x*.8),ink)
	for i in 5:
		var p:=A.at(cabinet,.202,.522+i*.085)
		D.rule(b,p,cabinet.size.x*.596,ink if not hungry or i==4 else D.NOTE,7.)

static func _cycle(b,r:Rect2,step:int,fault:bool)->void:
	var unsafe:=fault and step==1
	var hungry:=fault and step==2
	var held:=fault and step==0
	var inner:=not fault and step==2
	var filling:=not fault and step==1
	var axis:=A.at(r,.276,.177)
	var base:=A.at(r,.978,.791)
	var divider:=A.at(r,.597,.177)
	var lock:=Rect2(axis,Vector2(divider.x-axis.x,base.y-axis.y))
	var room:=Rect2(divider,base-divider)
	var left:=A.at(r,.046,.842)
	var ramp:=Vector2(axis.x-39.,base.y)
	b.draw_rect(lock,AIR if inner else Color("d6dfd6") if filling else VOID)
	b.draw_rect(room,WARM if unsafe else AIR)
	_cabin(b,room,unsafe,hungry)
	var roof:=Vector2(base.x,axis.y)
	_beam(b,axis,roof)
	_beam(b,roof-Vector2.DOWN*11.,base+Vector2.DOWN*11.)
	_beam(b,ramp,base)
	_stripe(b,left,ramp)
	_vent(b,Vector2(lock.get_center().x,axis.y),filling)
	_slab(b,axis.x,axis.y,base.y,step==0,held)
	_slab(b,divider.x,axis.y,base.y,inner,unsafe or hungry)
	var x:float=[.276,.436,.436][step] if fault else [.13,.436,.746][step]
	var foot:=Vector2(A.at(r,x,0).x,base.y-11.)
	if not fault and not step:foot.y=left.lerp(ramp,inverse_lerp(left.x,ramp.x,foot.x)).y-9.
	A.Ground.suit_figure(b,foot,lock.size.y*.653)
	var flow:=A.at(r,0,.583).y
	if not step:
		var start:=foot.x+lock.size.y*.21
		A.arrow(b,Vector2(start,flow),Vector2(lock.get_center().x,flow),D.RED if held else D.GREEN,4.)
	elif inner:A.arrow(b,A.at(r,.473,.583),A.at(r,.669,.583),D.GREEN,4.)
	elif fault:
		A.symbol(b,"close",A.at(r,.545,.582),56.,D.RED)
		if hungry:A.target(b,A.at(room,.85,.72),minf(39.,room.size.y*.167))
		else:A.symbol(b,"warning",A.at(room,.274,.738),room.size.y*.331,D.RED)
	var chamber:="Filling" if filling else "Chamber"
	var right:="Unsafe" if unsafe else "Low air" if hungry else "Cabin"
	A.caption(b,A.at(r,.129,.044),"Outside",r.size.x*.245,D.NOTE)
	A.caption(b,A.at(r,.435,.044),chamber,r.size.x*.28,A.BLUE if filling else D.NOTE)
	A.caption(b,A.at(r,.782,.044),right,r.size.x*.315,D.RED if unsafe or hungry else D.NOTE)
	var caption:String
	if fault:caption=["Step clear","Check the seal","Add air"][step]
	elif inner:caption="Inner open"
	elif filling:caption="Both closed"
	else:caption="Outer open"
	var first:=A.at(r,.185,.943)
	var last:=A.at(r,.814,.943)
	A.caption(b,first,"Outer hatch",r.size.x*.31,D.NOTE,24)
	A.caption(b,last,"Inner hatch",r.size.x*.31,D.NOTE,24)
	A.caption(b,A.at(r,.5,.943),caption,r.size.x*.32,D.RED if fault else D.GREEN,29)
	var key:="interlock" if fault else "lock"
	A.inspect(b,key,0,Rect2(left.x,axis.y,lock.position.x-left.x+27.,lock.size.y))
	A.inspect(b,key,1,lock.grow_individual(-31.,0,-31.,0))
	A.inspect(b,key,2,room.grow_individual(29.,0,0,0))

static func _seal(b,r:Rect2,step:int)->void:
	var cut:=r.grow_individual(0,0,-r.size.x*.461,0)
	var shape:=cut.grow_individual(-cut.size.x*.19,-cut.size.y*.146,-cut.size.x*.044,-cut.size.y*.19)
	var rim:=shape.grow(-15.)
	b.draw_rect(shape,D.INK)
	b.draw_rect(shape.grow(-6.),D.SILVER)
	b.draw_rect(rim,D.LIGHT)
	b.draw_rect(rim.grow(-8.),AIR if step==2 else VOID)
	_beam(b,shape.position,Vector2(shape.end.x,shape.position.y))
	var outer:=A.at(shape,.023,.06)
	_slab(b,outer.x,shape.position.y,shape.end.y,false)
	_stripe(b,A.at(cut,.015,.872),A.at(shape,.016,.993))
	_vent(b,A.at(shape,.43,0),step==2)
	var liner:=rim.grow(-9.)
	b.draw_rect(liner,D.ORANGE if not step else D.GREEN,false,7.)
	var panel:=rim.grow_individual(-rim.size.x*.698,-rim.size.y*.158,-rim.size.x*.066,-rim.size.y*.057)
	b.draw_rect(panel,D.INK)
	b.draw_rect(panel.grow(-4.),D.STEEL)
	var meter:=A.at(panel,.5,.235)
	var radius:=minf(panel.size.x*.371,panel.size.y*.177)
	b.draw_circle(meter,radius,D.LIGHT,true,-1.,true)
	b.draw_arc(meter,radius*.758,.8*PI,2.2*PI,24,D.NOTE,3.,true)
	b.line(meter,meter+Vector2(-.789,.307).rotated(3.42 if step==2 else 0.)*radius,D.RED,3.)
	A.point(b,meter,D.INK,3.)
	for i in 4:D.rule(b,A.at(panel,.18,.531+i*.099),panel.size.x*.64,D.MINT if step==2 else D.SILVER,5.)
	var key:String=["liner","regulator","cartridge"][step]
	var p:=A.at(r,.784,.357)
	var height:=minf(r.size.x*.242,r.size.y*.58)
	var start:Vector2=[A.at(liner,.948,0),meter,A.at(panel,.5,.712)][step]
	var elbow:=Vector2(A.at(r,.58,0).x,p.y)
	A.elbow(b,start,elbow,p.x-height*.43)
	A.item(b,key,p,height)
	A.caption(b,A.at(r,.784,.724),b.w.item(key),r.size.x*.4,D.INK,31)
	var unit:String=["Part of the shell","%.0f kWh at landing"%(b.w.hab.CHARGE_MAX/3600.),"%.0f units of air"%b.w.hab.START_AIR][step]
	A.caption(b,A.at(r,.784,.844),unit,r.size.x*.4,D.NOTE,24)
	var title:String=["Fit pressure liner","Seat regulator","Admit air and test"][step]
	A.caption(b,A.at(cut,.555,.948),title,cut.size.x*.85,D.RED,27)
	A.symbol(b,"oxygen" if step==2 else "power" if step else "pressure",A.at(liner,.363,.54),liner.size.y*.46,D.GREEN if step==2 else D.STEEL)

static func _rooms(b,r:Rect2,step:int)->void:
	var section:=r.grow_individual(-r.size.x*.364,-r.size.y*.218,-r.size.x*.086,-r.size.y*.434)
	var top:=section.position
	var foot:=Vector2(top.x,section.end.y)
	var roof:=Vector2(section.end.x,top.y)
	var base:=section.end
	var part:String=["pressure_wall","bulkhead","air_plant"][step]
	var insert:=A.at(r,.156,.442)
	var side:=minf(r.size.y*.575,r.size.x*.293)
	A.machine(b,part,insert,side)
	if step!=2:A.caption(b,A.at(r,.156,.836),b.w.works.cards[part].name,r.size.x*.309)
	if not step:
		# Explode the roof and floor while retaining the two edge alignments.
		_beam(b,top,foot)
		_beam(b,roof,base)
		_beam(b,top-Vector2(12.,44.),roof+Vector2(12.,-44.))
		_beam(b,foot+Vector2(-12.,44.),base+Vector2(12.,44.))
		for x in [.26,.74]:
			A.arrow(b,A.at(section,x,0)-Vector2.DOWN*26.,A.at(section,x,0)+Vector2.DOWN*22.,D.GREEN)
			A.arrow(b,A.at(section,x,1)+Vector2.DOWN*26.,A.at(section,x,1)-Vector2.DOWN*22.,D.GREEN)
		A.caption(b,section.get_center(),"Seal all six faces",section.size.x*.79,D.NOTE,28)
		A.caption(b,A.at(r,.64,.84),"Deck and canopy",section.size.x)
		return
	var room:=section.grow_individual(-r.size.x*.153,0,0,r.size.y*.177)
	foot=Vector2(top.x,room.end.y)
	base=room.end
	var divider:=room.position
	b.draw_rect(room,AIR if step==2 else VOID)
	b.draw_rect(Rect2(top,room.size*Vector2(.38,1)),VOID)
	_beam(b,foot,base)
	_beam(b,top,roof)
	_beam(b,roof-Vector2.DOWN*11.,base+Vector2.DOWN*11.)
	_slab(b,top.x,top.y,base.y,false)
	_slab(b,divider.x,top.y,base.y,false)
	A.caption(b,A.at(r,.448,.071),"Lock",r.size.x*.175,D.NOTE)
	A.caption(b,A.at(r,.728,.071),"Factory",r.size.x*.349,D.NOTE)
	if step==1:
		A.elbow(b,A.at(room,.016,.423),A.at(room,.249,.245),room.end.x-21.)
		A.caption(b,A.at(room,.619,.517),"Rear collar",room.size.x*.639,D.RED)
		A.caption(b,A.at(r,.643,.904),"Dock the auxiliary lock",r.size.x*.54)
	else:
		var decks:int=b.current().details.example.value
		var quote:=Examples.pressure_bill(b.w,decks)
		var plant:=A.at(room,.72,.61)
		A.machine(b,"air_plant",plant,minf(room.size.y*.742,room.size.x*.504))
		A.symbol(b,"oxygen",A.at(room,.276,.361),room.size.y*.3,D.GREEN)
		A.arrow(b,A.at(room,.469,.578),A.at(room,.278,.578),D.GREEN)
		A.caption(b,A.at(r,.156,.865),"%.0f m³ to fill"%quote.volume,r.size.x*.31)
		A.caption(b,A.at(r,.643,.904),"%d cartridges with reserve"%quote.cartridges,r.size.x*.54,D.GREEN)

static func _crew(b,r:Rect2,step:int)->void:
	if not step:
		var y:=A.at(r,0,.432).y
		for side in [.27,.614]:
			var p:=Vector2(A.at(r,side,0).x,y)
			_beam(b,p,p+Vector2.RIGHT*r.size.x*.125)
		for i in 3:
			var key:String=["hearth","corridor","crew_wing"][i]
			var x:=.166+.334*i
			A.machine(b,key,Vector2(A.at(r,x,0).x,y),minf(r.size.x*.321,r.size.y*.742))
			A.caption(b,A.at(r,x,.894),b.w.works.cards[key].name,r.size.x*.314)
		return
	var plan:=r.grow_individual(-r.size.x*.334,-r.size.y*.076,-r.size.x*.058,-r.size.y*.075)
	b.draw_rect(plan,VOID)
	var top:=plan.position
	var base:=plan.end
	var collar:=A.at(plan,0,.5)
	var half:=plan.size.y*.146
	for j:float in [-1.,1.]:
		var p:=collar+Vector2.DOWN*half*j
		var wall:=collar+Vector2.DOWN*plan.size.y*.5*j
		_beam(b,p,wall)
		_beam(b,p-Vector2.RIGHT*55.,p)
		_beam(b,wall-Vector2.RIGHT*11.,Vector2(base.x+11.,wall.y))
	_beam(b,Vector2(base.x,top.y),base)
	for i in 3:
		var p:=A.at(plan,.201+i*.269,.21)
		var bed:=Rect2(p-plan.size*Vector2(.109,.077),plan.size*Vector2(.218,.154))
		b.draw_rect(bed,D.INK)
		b.draw_rect(bed.grow(-4.),D.LIGHT)
		b.draw_rect(bed.grow(-7.).grow_individual(-bed.size.x*.24,0,0,0),D.SILVER)
	var pivot:=A.at(plan,.171,.525) if step==1 else A.at(plan,.711,.79)
	var table:=Rect2(pivot-plan.size*Vector2(.134,.067),plan.size*Vector2(.268,.134))
	for i in [-1.,1.]:
		b.draw_rect(Rect2(table.position+Vector2.DOWN*table.size.y*i*.919,table.size*Vector2(1.,.489)),D.STEEL)
	b.draw_rect(table,D.STEEL)
	b.draw_rect(table.grow(-4.),D.LIGHT)
	var ink:=D.RED if step==1 else D.GREEN
	A.symbol(b,"crew",A.at(r,.099,.318),r.size.y*.274,ink)
	A.caption(b,A.at(r,.123,.673),"Blocked" if step==1 else "Clear aisle",r.size.x*.231,ink)
	var outside:=collar-Vector2.RIGHT*r.size.x*.15
	if step==1:
		A.arrow(b,outside,collar,D.RED,4.)
		A.symbol(b,"close",pivot,61.,D.RED)
	else:
		A.arrow(b,outside,A.at(plan,.85,.5),D.GREEN,4.,true)
		for i in 3:
			var p:=A.at(plan,.201+i*.269,.5)
			A.arrow(b,p,A.at(plan,.201+i*.269,.337),D.GREEN,3.)
		A.arrow(b,A.at(plan,.46,.5),A.at(plan,.569,.79),D.GREEN,3.)

static func _refit(b,r:Rect2,step:int)->void:
	var width:=r.size.x
	var height:=r.size.y
	if step==1:
		var side:int=b.current().details.example.value
		var bill:=Examples.hall(b.w,side)
		var center:=A.at(r,.23,.54)
		var span:=minf(width*.196,height*.39)*(.68+.32*side/64.)
		var depth:=Vector2(span*.68,span*.24)
		var rise:Vector2=Vector2.UP*span*bill.height/side*1.42
		var bottom:=center-rise*.5
		for i in 2:
			var base:=bottom+i*rise
			var points:=PackedVector2Array([base-Vector2(depth.x,0),base-Vector2(0,depth.y),base+Vector2(depth.x,0),base+Vector2(0,depth.y)])
			b.draw_colored_polygon(points,AIR if i else D.FAINT)
			for j in 4:
				b.line(points[j],points[(j+1)%4],D.GREEN,2.4)
				if i:b.line(points[j],points[j]-rise,D.GREEN,2.4)
		A.caption(b,A.at(r,.23,.12),"%.0f m high"%bill.height,width*.39,D.NOTE,23)
		A.caption(b,A.at(r,.23,.91),"%.0f m³"%bill.volume,width*.39,D.INK,26)
		var values:=["%.0f u"%bill.volume,"%.0f u"%bill.reserve,"%.2f kW"%bill.peak,"%.2f kW"%bill.kw]
		for i in 4:
			var at:=A.at(r,.47,.152+i*.23)
			D.fit(b,at,["To fill","Reserve","Pumping","Circulation"][i],24,width*.268,D.NOTE,b.strong)
			D.fit(b,at+Vector2.RIGHT*width*.52,values[i],24,width*.249,D.INK,D.TITLE,1.)
			if i<3:D.rule(b,at+Vector2.DOWN*height*.111,width*.52)
		return
	var parts:=["wall","bulkhead","pressure_port"] if not step else ["air_plant","air_reservoir","air_plant"]
	var labels:=["Inspect wall","Dock here","Sleeve lines"] if not step else ["Recover air","Hold in tank","Resume filling"]
	for i in 3:
		var x:=.153+i*.347
		A.machine(b,parts[i],A.at(r,x,.421),minf(width*.247,height*.67))
		A.caption(b,A.at(r,x,.877),labels[i],width*.3,D.INK,25)
		if i<2:A.arrow(b,A.at(r,x+.129,.421),A.at(r,x+.215,.421),D.GREEN if step else D.NOTE)
	if not step:
		A.point(b,A.at(r,.5,.421),D.ORANGE,9.)
		A.point(b,A.at(r,.856,.474),A.BLUE,9.)
	else:
		A.symbol(b,"oxygen",A.at(r,.5,.121),minf(42.,height*.21),D.GREEN)

static func _furnish(b,r:Rect2,step:int)->void:
	var side:=minf(r.size.x*.344,r.size.y*.681)
	var one:=A.at(r,.219,.366)
	var two:=A.at(r,.781,.366)
	A.machine(b,["room","workbench","greenhouse"][step],one,side)
	A.machine(b,["bunk","clinic","mess"][step],two,side)
	if step==1:
		var pos:=A.at(r,.5,.112)
		b.line(pos,A.at(r,.5,.689),D.RULE,2.)
	else:A.arrow(b,A.at(r,.412,.366),A.at(r,.588,.366),D.GREEN)
	var captions:=[["Living module","%d private slots"%Drawers.CAPACITY],
		["×%.1f craft speed"%Fittings.BENCH_RATE,"×%.0f suit recovery"%Fittings.CLINIC_RATE],
		["%.0f s to harvest"%Galley.GROW,"Meal for the watch"]][step] as Array
	A.caption(b,A.at(r,.219,.868),captions[0],r.size.x*.425,D.INK,25)
	A.caption(b,A.at(r,.781,.868),captions[1],r.size.x*.425,D.INK,25)

static func draw(b,r:Rect2,id:String,step:int)->void:
	match id:
		"seal":_seal(b,r,step)
		"proof":
			var entries:Array=[
				[["piece","oxy_station","Outlet"],["item","cable","24 m per harness"],["piece","hearth","Water inlet"]],
				[["piece","solar","Sunlit array"],["mark","power","Shared grid"],["piece","battery","Charge bank"]],
				[["piece","solar","60 s generation"],["piece","battery","60 s reserve"],["piece","hearth","Respawn ready"]],
			][step]
			A.sequence(b,r,entries)
		"shade":
			var sequence:Array=[
				[["piece","oxy_station","At the valve"],["mark","switch","Hand crank"],["mark","oxygen","Refill suit"]],
				[["mark","shift","Shift clock"],["mark","shift","1 minute"],["mark","oxygen","Check air"]],
				[["mark","pressure","Seal cabin"],["mark","power","Both tests"],["piece","hearth","Respawn"]],
			][step]
			A.sequence(b,r,sequence)
		"lock","interlock":_cycle(b,r,step,id=="interlock")
		"rooms":_rooms(b,r,step)
		"refit":_refit(b,r,step)
		"crew":_crew(b,r,step)
		"furnish":_furnish(b,r,step)
