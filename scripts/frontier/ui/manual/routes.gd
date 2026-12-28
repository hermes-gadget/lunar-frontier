extends RefCounted
## Field-of-view, track and flight drawings. The vehicles are the same
## meshes the operator boards or dispatches. See tests/frontier/freight_prints.gd.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const A:=preload("res://scripts/frontier/ui/manual/figures.gd")
const Profile:=preload("res://scripts/frontier/transit/profile.gd")
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const SHEET:=preload("res://assets/identity/manual_freight.png")
const VEHICLES:=["tern","rail","hopper"]

static func vehicle(b,name:String,p:Vector2,width:float)->void:
	var source:=Rect2(VEHICLES.find(name)*256.,0.,256.,256.)
	b.draw_texture_rect_region(SHEET,A.square(p,width),source)

static func _relay(b,r:Rect2,step:int)->void:
	var mast:=A.at(r,.76,.439)
	var size:=minf(r.size.y*.713,r.size.x*.332)
	if not step:
		var sole:=A.at(r,.177,.781)
		var beam:=Vector2(mast.x,sole.y)
		A.Ground.suit_figure(b,sole,r.size.y*.61)
		A.machine(b,"mast",Vector2(mast.x,sole.y-size*.467),size)
		for j in 3:
			b.draw_arc(A.at(r,.69,.235),r.size.y*(.156+j*.083),PI*.664,PI*1.112,24,D.GREEN,3.5,true)
		A.symbol(b,"power",A.at(r,.924,.43),58.,D.RED)
		D.rule(b,Vector2(r.position.x,sole.y),r.size.x,D.NOTE,3.)
		A.Ground.measure(b,Vector2(sole.x,A.at(r,0,.92).y),Vector2(beam.x,A.at(r,0,.92).y),"Within 36 m")
	elif step==1:
		var center:=A.at(r,.282,.479)
		var radius:=minf(r.size.y*.456,r.size.x*.247)
		var focus:=center+Vector2(.479,-.436)*radius
		b.draw_circle(center,radius,Color("c9d8c9"),true,-1.,true)
		b.draw_circle(center,radius,D.GREEN,false,2.5,true)
		b.line(center,focus,D.NOTE,2.)
		A.symbol(b,"mast",center,radius*.41,D.NOTE)
		A.target(b,focus,17.)
		var start:=center+Vector2.DOWN*radius*.35
		A.arrow(b,start-Vector2.RIGHT*radius*.519,start+Vector2.RIGHT*radius*.524,D.GREEN,3.)
		for j in 3:
			var label:String=["Move","Look","View range"][j]
			var value:String=["Pan","Orbit","4–65 m"][j]
			var p:=A.at(r,.582,.21+j*.292)
			if j:D.rule(b,p-Vector2.DOWN*r.size.y*.145,r.size.x*.391)
			D.fit(b,p,label,25,r.size.x*.204,D.NOTE,b.strong)
			D.fit(b,A.at(r,.973,.21+j*.292),value,31,r.size.x*.157,D.INK,D.TITLE,1.)
	else:
		var home:=A.at(r,.141,.42)
		var remote:=A.at(r,.549,.421)
		var depot:=A.at(r,.861,.421)
		var side:=minf(r.size.y*.612,r.size.x*.269)
		A.machine(b,"hearth",home,side)
		A.machine(b,"mast",remote,side)
		A.machine(b,"depot",depot,side)
		A.arrow(b,A.at(r,.28,.386),A.at(r,.439,.386),D.GREEN,3.,true)
		A.symbol(b,"mast",A.at(r,.36,.215),56.,D.GREEN)
		A.caption(b,A.at(r,.146,.846),"Operate from home",r.size.x*.308)
		A.Ground.measure(b,A.at(r,.549,.838),A.at(r,.861,.838),"Within %.0f m"%Supply.RADIUS)
		A.symbol(b,"power",A.at(r,.697,.453),51.,D.RED)

static func _stops(b,r:Rect2)->void:
	var side:=minf(r.size.y*.48,r.size.x*.208)
	var start:=A.at(r,.337,.42)
	var end:=A.at(r,.663,.42)
	for i in 2:
		var point:=start if not i else end
		var x:=.097 if not i else .903
		var depot:=Vector2(A.at(r,x,0).x,point.y)
		b.draw_dashed_line(point,depot,D.GREEN,3.,9.,true,true)
		A.machine(b,"depot",depot,side*.85)
		A.machine(b,"terminal",point,side)
		A.Ground.measure(b,Vector2(depot.x,A.at(r,0,.762).y),Vector2(point.x,A.at(r,0,.762).y),"≤ %.0f m"%Supply.RADIUS)
		A.caption(b,A.at(r,x,.124),"Depot",r.size.x*.18,D.NOTE,25)
		A.caption(b,A.at(r,.337+.326*i,.124),"Exchange",r.size.x*.242,D.INK,25)
	A.Ground.measure(b,Vector2(start.x,A.at(r,0,.907).y),Vector2(end.x,A.at(r,0,.907).y),"At least %.0f m"%Profile.MIN_DISTANCE,true)

static func _drive(b,r:Rect2)->void:
	var a:=A.at(r,.144,.517)
	var z:=A.at(r,.856,.474)
	var path:=PackedVector2Array()
	for i in 65:
		var f:=i/64.
		path.append(a.lerp(z,f)+Vector2.DOWN*r.size.y*sin(TAU*f)*.188)
	b.draw_polyline(path,D.NOTE,31.,true)
	b.draw_polyline(path,D.FAINT,24.,true)
	for i in range(4,62,2):b.line(path[i-1],path[i],D.NOTE,2.)
	for i in [15,47]:b.chevron(path[i],path[i-1].direction_to(path[i+1]),10.,D.GREEN,5.)
	for i in 2:
		var p:=a if not i else z
		A.machine(b,"terminal",p,minf(r.size.x*.225,r.size.y*.522))
		A.point(b,path[8 if not i else 56],D.RED,8.)
		A.caption(b,Vector2(p.x,A.at(r,0,.879).y),"Start within 40 m" if not i else "End within 40 m",r.size.x*.283,D.RED)
	A.machine(b,"kestrel",r.get_center(),minf(r.size.x*.294,r.size.y*.596))

static func _tern(b,r:Rect2,step:int)->void:
	if not step:_stops(b,r)
	elif step==1:_drive(b,r)
	else:
		var side:=minf(r.size.x*.263,r.size.y*.57)
		var origin:=A.at(r,.425,.467)
		A.item(b,"hauler",A.at(r,.124,.467),side*.795)
		A.arrow(b,A.at(r,.234,.467),A.at(r,.298,.467),D.GREEN)
		A.machine(b,"terminal",origin,side)
		A.arrow(b,A.at(r,.551,.467),A.at(r,.628,.467),D.GREEN)
		vehicle(b,"tern",A.at(r,.809,.467),minf(r.size.x*.359,r.size.y*.865))
		A.caption(b,A.at(r,.125,.865),"Drive kit",r.size.x*.243)
		A.caption(b,A.at(r,.425,.865),"At origin",r.size.x*.276)
		A.caption(b,A.at(r,.807,.865),"Tern H8",r.size.x*.31,D.RED)

static func _rails(b,start:Vector2,end:Vector2)->void:
	var side:=start.direction_to(end).orthogonal()
	var count:=ceili(start.distance_to(end)/20.)
	for i in count:
		var at:=start.lerp(end,(i+.5)/count)
		b.line(at-side*16.,at+side*16.,D.NOTE,7.)
	for dir in [-1.,1.]:
		var v:Vector2=side*dir*9.
		b.line(start+v,end+v,D.INK,6.)
		b.line(start+v,end+v,D.SILVER,2.)

static func _signal(b,p:Vector2,height:float,free:bool)->void:
	var head:=p-Vector2.DOWN*height
	b.line(p,head,D.INK,12.)
	b.line(p,head,D.SILVER,6.)
	b.draw_rect(Rect2(head-Vector2(30.,35.),Vector2(60.,70.)),D.INK)
	b.draw_rect(Rect2(head-Vector2(25.,30.),Vector2(50.,60.)),D.LIFT)
	b.line(head-Vector2(36.,34.),head+Vector2(36.,-34.),D.INK,8.)
	if free:b.chevron(head+Vector2.DOWN*6.,Vector2.UP,13.,D.MINT,8.)
	else:b.line(head-Vector2.RIGHT*18.,head+Vector2.RIGHT*18.,D.ORANGE,9.)
	b.draw_rect(Rect2(p-Vector2(21.,12.),Vector2(42.,16.)),D.STEEL)

static func _rail(b,r:Rect2,step:int)->void:
	var a:=A.at(r,.132,.634)
	var z:=A.at(r,.868,.634)
	var span:=z.x-a.x
	if not step:
		_rails(b,a,z)
		for i in 4:
			var point:=a.lerp(z,i/3.)
			var post:=i==1 or i==2
			var side:=minf(r.size.x*(.176 if post else .253),r.size.y*.571)
			A.machine(b,"signal" if post else "station",point-Vector2.DOWN*side*(.374 if post else .241),side)
			var label:String=["Origin","Signal 1","Signal 2","Destination"][i]
			A.caption(b,Vector2(point.x,A.at(r,0,.091).y),label,r.size.x*.218,D.NOTE)
			if i<3:
				var p:=Vector2(point.x,A.at(r,0,.87).y)
				A.Ground.measure(b,p,p+Vector2.RIGHT*span/3.,"14 m min" if i==1 else "31 m min",i==1)
	elif step==1:
		var left:=A.at(r,.185,.657)
		var right:=A.at(r,.815,.657)
		_rails(b,A.at(r,.036,.698),A.at(r,.964,.698))
		var height:=r.size.y*.312
		_signal(b,left,height,false)
		_signal(b,right,height,true)
		var size:=minf(r.size.x*.481,r.size.y*.924)
		vehicle(b,"rail",A.at(r,.5,.696)-Vector2.DOWN*size*.206,size)
		A.caption(b,A.at(r,.185,.108),"Path signal",r.size.x*.27)
		A.caption(b,A.at(r,.815,.108),"Block signal",r.size.x*.27)
		A.Ground.measure(b,A.at(r,.185,.877),A.at(r,.815,.877),"Occupied route",true)
	else:
		var rise:=span*Profile.MAX_GRADE
		var low:=A.at(r,.132,.722)
		var high:=Vector2(z.x,low.y-rise)
		var ground:=r.grow_individual(0,0,0,-r.size.y*.164)
		A.Ground.shale(b,ground,low.y+19.,high.y+19.,Vector2(low.x,high.x))
		_rails(b,low,high)
		A.Ground.measure(b,A.at(r,.132,.925),A.at(r,.868,.925),"100 m")
		A.Ground.measure(b,Vector2(r.end.x-42.,low.y),Vector2(r.end.x-42.,high.y),"%.0f m"%(Profile.MAX_GRADE*100.),true)
		A.caption(b,A.at(r,.243,.213),"%.0f%% maximum"%(Profile.MAX_GRADE*100.),r.size.x*.363,D.RED,31)
		var base:=low.lerp(high,.641)
		A.arrow(b,base-Vector2.DOWN*48.,base-Vector2.DOWN*48.+low.direction_to(high)*r.size.x*.138,D.RED,4.)

static func _pads(b,r:Rect2)->void:
	var path:=PackedVector2Array()
	for i in 65:
		var t:=i/64.
		var angle:=PI*t
		path.append(A.at(r,.5-.347*cos(angle),.661-.484*sin(angle)))
	b.draw_polyline(path,D.GREEN,3.6,true)
	for i in [11,53]:b.chevron(path[i],path[i-1].direction_to(path[i+1]),9.,D.GREEN,4.)
	for i in 2:
		var point:=path[0 if not i else 64]
		A.machine(b,"hopper",point,minf(r.size.x*.272,r.size.y*.504))
		A.caption(b,Vector2(point.x,A.at(r,0,.923).y),"Origin" if not i else "Destination",r.size.x*.29)
	var side:=minf(r.size.x*.219,r.size.y*.377)
	vehicle(b,"hopper",A.at(r,.5,.204),side)
	A.caption(b,A.at(r,.5,.62),"Clear above",r.size.x*.353,D.GREEN)
	A.caption(b,A.at(r,.5,.763),"both pads",r.size.x*.353,D.GREEN)

static func _fuel(b,r:Rect2)->void:
	var pad:=A.at(r,.5,.443)
	var side:=minf(r.size.x*.245,r.size.y*.576)
	for i in 2:
		var x:=.136+i*.728
		var tank:=A.at(r,x,.455)
		var key:String="hydrogen_liquid" if not i else "oxygen_liquid"
		A.machine(b,"tank",tank,side)
		A.item(b,key,A.at(r,x,.143),minf(r.size.x*.119,r.size.y*.26))
		var direction:=tank.direction_to(pad)
		A.arrow(b,tank+direction*side*.51,pad-direction*side*.536,A.BLUE,4.,true)
		A.caption(b,A.at(r,x,.879),b.w.item(key),r.size.x*.283)
	A.machine(b,"hopper",pad,side)
	A.caption(b,A.at(r,.5,.879),"Within 22 m",r.size.x*.273,D.RED)

static func _load(b,r:Rect2)->void:
	var cargo:=r.grow_individual(-r.size.x*.49,-r.size.y*.133,-r.size.x*.032,-r.size.y*.294)
	var item:String=b.current().details.example.value
	var carried:int=b.w.freight.transit.capacity("hopper",item)
	var mass:float=carried*b.w.net.items[item].kg
	var count:int=Profile.CAPACITY.hopper
	var size:=Vector2(cargo.size.x*2./count,cargo.size.y*.5)
	for i in count:
		var p:=cargo.position+size*Vector2(i%(count/2),i/(count/2))
		var box:=Rect2(p,size).grow(-4.)
		b.draw_rect(box,D.STEEL)
		b.draw_rect(box.grow(-6.),D.SILVER)
		b.draw_rect(box.grow(-11.),D.LIGHT)
		if i<carried:
			A.corners(b,box.grow(-4.),D.ORANGE,11.)
			A.item(b,item,box.get_center(),minf(box.size.x,box.size.y)-17.)
		else:A.symbol(b,"close",box.get_center(),minf(box.size.x,box.size.y)*.5,D.NOTE)
	D.rule(b,Vector2(cargo.position.x,cargo.end.y),cargo.size.x,D.INK,6.)
	vehicle(b,"hopper",A.at(r,.226,.441),minf(r.size.x*.372,r.size.y*.783))
	A.caption(b,A.at(r,.226,.891),"Skipjack",r.size.x*.341)
	A.caption(b,A.at(r,.735,.865),"%d / %d parcels    %.1f / %.0f kg"%[carried,count,mass,Profile.LIMIT_KG.hopper],r.size.x*.467,D.RED,31)

static func _flight(b,r:Rect2,step:int)->void:
	var floor_y:=A.at(r,0,.839).y
	var feet:=A.at(r,.719,.839)
	var height:=r.size.y*.64
	if not step:
		var side:=minf(r.size.x*.298,r.size.y*.632)
		var tank:=A.at(r,.193,.51)
		A.machine(b,"tank",tank,side)
		A.Ground.suit_figure(b,feet,height)
		A.item(b,"hydrogen",A.at(r,.454,.31),r.size.y*.346)
		A.arrow(b,A.at(r,.335,.53),A.at(r,.593,.53),A.BLUE,3.6,true)
		A.caption(b,A.at(r,.459,.683),"30 s per unit",r.size.x*.267,A.BLUE)
		A.Ground.measure(b,Vector2(tank.x,A.at(r,0,.921).y),Vector2(feet.x,A.at(r,0,.921).y),"Within 12 m")
		return
	A.Ground.shale(b,r,floor_y,floor_y)
	if step==1:
		feet=A.at(r,.512,.582)
		height=r.size.y*.552
		var nozzle:=feet+Vector2(-.218,-.462)*height
		for i in 3:
			var out:=nozzle+Vector2(-.086+i*.048,0.)*height
			var tail:=out+Vector2(-.163+i*.09,.625-i*.042)*height
			b.line(out,tail,D.ORANGE if i!=1 else A.Route.AMBER,3.4)
		A.Ground.suit_figure(b,feet,height)
		A.arrow(b,A.at(r,.329,.668),A.at(r,.329,.161),D.GREEN,4.8)
		A.arrow(b,A.at(r,.697,.161),A.at(r,.697,.668),D.RED,4.8)
		A.caption(b,A.at(r,.169,.413),"Climb",r.size.x*.248,D.GREEN,30)
		A.caption(b,A.at(r,.842,.413),"Descend",r.size.x*.274,D.RED,30)
		A.caption(b,A.at(r,.512,.748),"90 kg limit",r.size.x*.238)
	else:
		A.Ground.suit_figure(b,feet,height)
		A.arrow(b,A.at(r,.546,.172),A.at(r,.546,.701),D.RED,4.8,true)
		for i in 2:
			var p:=A.at(r,.038,.187+i*.348)
			var ink:=D.RED if i else D.NOTE
			var label:String="At the mark" if i else "Before the mark"
			var value:String="Automatic descent" if i else "Choose a landing site"
			if b.w.unlimited:
				label="Hold Precision" if i else "Unlimited fuel"
				value="Descend to land" if i else "Manual landing"
			D.fit(b,p,label,31,r.size.x*.453,ink,D.TITLE)
			D.fit(b,p+Vector2.DOWN*39.,value,24,r.size.x*.453,ink,b.strong)

static func draw(b,r:Rect2,id:String,step:int)->void:
	match id:
		"relay":_relay(b,r,step)
		"tern":_tern(b,r,step)
		"rail":_rail(b,r,step)
		"hopper":
			match step:
				0:_pads(b,r)
				1:_fuel(b,r)
				2:_load(b,r)
		"flight":_flight(b,r,step)
		"launch":
			if step==1:
				var cargo:=[]
				for item in b.w.port.PARTS:
					cargo.append(["item",item,"%d × %s"%[b.w.port.PARTS[item],b.w.item(item)]])
				A.sequence(b,r,cargo,false)
			else:
				var entries:Array=[
					[["piece","pad","Open sky"],["piece","assembly_hall","Integration hall"],["piece","telemetry","Mission control"]],
					[["mark","repeat","Auto turnaround"],["mark","crew","Three specialists"],["mark","shift","Crew service watch"]],
				][int(step==2)]
				A.sequence(b,r,entries,false)
