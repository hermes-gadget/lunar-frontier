extends RefCounted
## A common scale within each pair. "Before" always refers to the unmodified
## equipment, including when the colony has already installed the upgrade.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Art:=preload("res://scripts/frontier/ui/studies.gd")
const Relay:=preload("res://scripts/frontier/sim/relay_access.gd")
const Flight:=preload("res://scripts/frontier/play/flight_pack.gd")
const COPPER:=Color("ac5629")
const SHADE:=Color("93a19e")
const TINT:=Color("b7d2c5")

static func comparison(w:Node,key:String)->Array:
	match key:
		"construction":
			return ["24 × 24 × 16 m","48 × 48 × 32 m","Design library","Double the width, depth and height of a blueprint."]
		"geology":
			return ["Minerals only","Up to 2 finds","Survey (%s)"%w.controls.hint("survey"),"In the field, mineral scans also mark up to two scientific finds within 350 m."]
		"processing":
			var seconds:float=w.net.recipes.field_frame.seconds
			var bench:float=seconds/w.hab.Fittings.BENCH_RATE
			return ["%.0f s per frame"%seconds,"%.1f s per frame"%(seconds*.5),
				"Craft","Parallel dies halve suit time. At a Work bench or in W03, frame time drops from %.0f s to %.0f s."%[bench,bench*.5]]
		"logistics":
			return ["%.0f kg"%w.pilot.MAX_KG,"195 kg","Pack","A reinforced frame adds %.0f kg of capacity. The flight limit stays at %.0f kg."%[195.-w.pilot.MAX_KG,Flight.LIMIT_KG]]
		"energy":
			return ["40 min","80 min","Suit lamp (%s)"%w.controls.hint("light"),"A full charge lasts twice as long with the cutter idle."]
		"life":
			var seconds:=roundi(w.pilot.EVA_SECONDS/.75)
			return ["%.0f min"%(w.pilot.EVA_SECONDS/60.),"%d min %d s"%[seconds/60,seconds%60],
				"EVA on foot","A regenerative scrubber cuts oxygen use by 25%. Times start with a full reserve."]
		"robotics":
			return ["Local · %.0f m"%Relay.REACH,"Remote building",
				"Settlements","Use a visited, powered mast from a breathable room. Stock a powered depot within %.0f m of the mast and first piece."%Relay.Supply.RADIUS]
		"orbit":
			return ["On foot","%.0f s hover fuel"%w.pilot.FUEL,
				"Pack → Equipment","Refuel the Flight pack within 12 m of a hydrogen tank. Stand outside with up to %.0f kg."%Flight.LIMIT_KG]
	return []

static func draw(b,r:Rect2,key:String,data:Array)->void:
	var half:=r.size.x*.5
	var gap:=37.
	var mid:=r.get_center()+Vector2.DOWN*18.
	b.line(mid-Vector2(24,0),mid+Vector2(24,0),D.STEEL,4.)
	b.chevron(mid+Vector2(22,0),Vector2.RIGHT,12.,D.STEEL,4.)
	for i in 2:
		var x:=r.position.x+half*i+i*gap
		var w:=half-gap
		var at:=Vector2(x,r.position.y+25.)
		var ink:=D.GREEN if i else D.NOTE
		var label:="After" if i else "Before"
		var lw:float=b.measure(label,25,b.strong)
		b.copy(at,label,25,ink,b.strong)
		D.fit(b,Vector2(x+w,at.y),data[i],40,w-lw-16.,D.GREEN if i else D.INK,D.TITLE,1.,27)
		var scale:=minf(w/360.,(r.size.y-53.)/168.)
		var origin:=Vector2(x+w*.5,r.position.y+(r.size.y+53.)*.5)-Vector2(180.,84.)*scale
		b.draw_set_transform(origin*b.units,0.,Vector2.ONE*scale*b.units)
		match key:
			"construction":_blueprint(b,i==1,ink)
			"geology":_scan(b,i==1,ink)
			"processing":_dies(b,i==1,ink)
			"logistics":_pack(b,i==1,ink)
			"energy":_lamp(b,i==1,ink)
			"life":_loop(b,i==1,ink)
			"robotics":_mast(b,i==1,ink)
			"orbit":_flight(b,i==1,ink)
		b.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE*b.units)

static func _dimension(b,a:Vector2,z:Vector2,ink:Color)->void:
	var n:=(z-a).normalized().orthogonal()*6.
	b.line(a,z,ink,2.)
	b.line(a-n,a+n,ink,2.5)
	b.line(z-n,z+n,ink,2.5)

static func _blueprint(b,after:bool,ink:Color)->void:
	# Same bay pitch, twice as many bays along each axis.
	var n:=4 if after else 2
	var u:=Vector2(31.,9.)
	var v:=Vector2(-26.,10.)
	var h:=Vector2(0.,-17.)*n
	var p:=Vector2(177.,84.)-(u+v)*n*.5-h*.5
	var x:=u*n
	var z:=v*n
	var face:=TINT if after else D.FAINT
	for side:Vector2 in [x,z]:
		var start:=p+x+z-side
		b.draw_colored_polygon(PackedVector2Array([start,start+side,start+side+h,start+h]),face if side==x else face.darkened(.12))
		for i in range(1,n):
			var at:=start+side*(float(i)/n)
			b.line(at,at+h,ink,2.)
			b.line(at,start+side*(float(i-1)/n)+h,Color(ink,.52),1.75)
		b.line(start,start+h,ink,3.)
		b.line(start,start+side,ink,3.)
	var top:=p+h
	b.draw_polyline(PackedVector2Array([top,top+x,top+x+z,top+z,top,top+z+x,top+z+x-h]),ink,3.,true)
	for i in range(1,n):
		b.line(top+u*i,top+u*i+z,SHADE,1.6)
		b.line(top+v*i,top+v*i+x,SHADE,1.6)
	for d in [Vector2.ZERO,x,z,x+z]:b.draw_circle(top+d,4.,COPPER,true,-1.,true)
	_dimension(b,p+z+Vector2(-7.,12.),p+z+x+Vector2(-7.,12.),ink)
	_dimension(b,p+x+Vector2(17.,0.),p+x+h+Vector2(17.,0.),ink)

static func _scan(b,after:bool,ink:Color)->void:
	var c:=Vector2(180,84)
	for radius in [36.,72.]:
		b.draw_circle(c,radius,Color(ink,.085),true,-1.,true)
		b.draw_circle(c,radius,ink,false,2.,true)
	for i in 4:
		var v:=Vector2.from_angle(i*PI*.5)
		b.line(c+v*60.,c+v*82.,ink,2.)
	b.line(c,c+Vector2(52.,-50.),ink,2.5)
	D.Marks.draw(b,"scanner",Rect2(163,67,34,34),D.INK)
	for p in [Vector2(129,63),Vector2(202,129),Vector2(195,40)]:
		b.draw_circle(p,7.,D.INK,true,-1.,true)
		b.draw_circle(p,3.,D.LIGHT,true,-1.,true)
	if not after:return
	for sign_x in [-1,1]:
		var at:=c+Vector2(43*sign_x,21)
		b.draw_rect(Rect2(at-Vector2(6,6),Vector2(12,12)),COPPER)
		b.line(at,at+Vector2(70*sign_x,0),COPPER,2.4)
		Art.specimen(b,"instrument" if sign_x>0 else "crystal",c+Vector2(144*sign_x,21),64.)

static func _dies(b,after:bool,ink:Color)->void:
	var p:=Vector2(95.,82.)
	Art.specimen(b,"frame",p+Vector2.DOWN*24.,114.)
	var count:=2 if after else 1
	for i in count:
		var at:=p+Vector2((i-(count-1)*.5)*51.,-67.)
		b.draw_rect(Rect2(at-Vector2(22.,0.),Vector2(44.,19.)),ink)
		b.draw_rect(Rect2(at-Vector2(11.,-19.),Vector2(22.,13.)),COPPER)
		b.chevron(at+Vector2.DOWN*44.,Vector2.DOWN,8.,ink,3.)
	var c:=Vector2(251.,85.)
	b.draw_circle(c,60.,ink,false,3.,true)
	for i in 12:
		var d:=Vector2.from_angle(i*TAU/12.)
		b.line(c+d*54.,c+d*(45. if not i%3 else 49.),ink,2.)
	b.draw_arc(c,37.,-PI*.5,PI*.5 if after else PI*1.5,72,ink,9.,true)
	b.line(c,c+Vector2.DOWN*(43. if after else -43.),COPPER,4.)
	b.draw_circle(c,7.,COPPER,true,-1.,true)

# Endurance and load use fixed graduations within each pair.
static func _scale(b,ink:Color,used:int,total:int)->void:
	var span:=282./total
	for i in total:
		var r:=Rect2(39.+i*span,133.,span-4.,17.)
		if i<used:b.draw_rect(r,ink)
		else:b.draw_rect(r,SHADE,false,2.)
	var x:=39.+used*span-2.
	b.draw_colored_polygon(PackedVector2Array([Vector2(x-7,158),Vector2(x,150),Vector2(x+7,158)]),COPPER)

static func _pack(b,after:bool,ink:Color)->void:
	var outer:=Rect2(125,15,110,95)
	b.draw_rect(outer,Color(ink,.12))
	b.draw_rect(outer,ink,false,3.)
	for dir:float in [-1.,1.]:
		var x:=180.+dir*64.
		b.draw_rect(Rect2(x-5.,29.,10.,67.),ink)
		var rail:=Rect2(180.+dir*40.-4.,10.,8.,107.)
		b.draw_rect(rail,ink)
		for y in [28.,83.]:
			b.draw_rect(Rect2(rail.position.x-4.,y,16.,12.),COPPER)
		if after:
			b.line(Vector2(x,16),Vector2(x+dir*20.,31),ink,6.)
			b.line(Vector2(x+dir*20.,31),Vector2(x+dir*20.,108),ink,6.)
			b.line(Vector2(x+dir*20.,108),Vector2(x,108),ink,6.)
	for y in [36,77]:b.draw_rect(Rect2(155,y,50,14),ink)
	if after:b.line(Vector2(123,58),Vector2(237,58),ink,7.)
	_scale(b,ink,13 if after else 9,13)

static func _lamp(b,after:bool,ink:Color)->void:
	var cone:=PackedVector2Array([Vector2(133,46),Vector2(303,14),Vector2(303,116),Vector2(133,84)])
	b.draw_colored_polygon(cone,Color("f5d59b"))
	b.line(cone[0],cone[1],COPPER,2.)
	b.line(cone[2],cone[3],COPPER,2.)
	b.draw_rect(Rect2(45,38,65,54),ink)
	b.draw_rect(Rect2(100,27,23,76),ink)
	b.draw_rect(Rect2(125,34,8,62),COPPER)
	for i in 4:b.line(Vector2(53+12*i,46),Vector2(53+12*i,83),D.PAPER,3.)
	D.Marks.draw(b,"battery",Rect2(182,36,58,58),D.INK)
	if after:b.draw_arc(Vector2(211,65),38.,-.3,5.2,48,ink,4.,true)
	_scale(b,ink,8 if after else 4,8)

static func _loop(b,after:bool,ink:Color)->void:
	D.Marks.draw(b,"helmet",Rect2(56,19,87,87),ink)
	Art.specimen(b,"scrubber",Vector2(249,64),123.)
	b.line(Vector2(140,55),Vector2(210,55),ink,4.)
	b.chevron(Vector2(159,55),Vector2.LEFT,8.,ink,3.)
	var end:=Vector2(246,108) if after else Vector2(174,108)
	b.draw_polyline(PackedVector2Array([Vector2(135,88),Vector2(153,108),end]),ink,3.,true)
	b.chevron(end,Vector2.RIGHT,8.,ink,3.)
	if after:b.line(end,Vector2(246,99),ink,3.)
	_scale(b,ink,4 if after else 3,4)

static func _mast(b,after:bool,ink:Color)->void:
	var mast:=Vector2(217.,84.)
	D.Prints.draw(b,"mast",Rect2(mast-Vector2.ONE*72.,Vector2.ONE*144.))
	if after:
		D.Prints.draw(b,"hearth",Rect2(0,46,120,120))
		D.Prints.draw(b,"depot",Rect2(273,65,86,86))
		b.draw_dashed_line(Vector2(58,69),Vector2(209,28),ink,3.,9.,true,true)
		b.line(Vector2(218,115),Vector2(310,115),ink,4.)
		_dimension(b,Vector2(218,153),Vector2(310,153),ink)
	else:
		D.Marks.draw(b,"walk",Rect2(54,59,76,76),ink)
		_dimension(b,Vector2(92,145),Vector2(217,145),ink)
	for radius in [12.,22.]:
		b.draw_arc(Vector2(216,31),radius,PI*.61,PI*1.37,24,COPPER,3.,true)

static func _flight(b,after:bool,ink:Color)->void:
	var ridge:=PackedVector2Array([Vector2(14,132),Vector2(54,120),Vector2(93,144),
		Vector2(165,142),Vector2(201,146),Vector2(247,123),Vector2(276,129),Vector2(347,99)])
	b.draw_polyline(ridge,ink,3.,true)
	# Side elevation of the field suit. Keep the feet on the ridge until
	# the pack is fitted. The paired jets fire clear of the boot line.
	var p:=Vector2(177.,25. if after else 58.)
	var tank:=Rect2(p+Vector2(-29,12),Vector2(19,38))
	b.draw_rect(tank,ink)
	for h in [18.,38.]:b.draw_rect(Rect2(p+Vector2(-27,h),Vector2(15,7)),D.PAPER)
	for side in [-1,1]:
		var hip:=p+Vector2(side*7.,48.)
		var knee:=hip+Vector2(side*6.,14.)
		var ankle:=knee+Vector2(side*(1. if after else 6.),16.)
		b.draw_polyline(PackedVector2Array([hip,knee,ankle,ankle+Vector2(10,0)]),ink,11.,true)
		b.draw_circle(knee,5.,D.PAPER,true,-1.,true)
		if after:
			var nozzle:=p+Vector2(side*28.,54.)
			b.draw_rect(Rect2(nozzle-Vector2(6.,7.),Vector2(12.,9.)),ink)
			b.draw_colored_polygon(PackedVector2Array([nozzle-Vector2(5,0),nozzle+Vector2(5,0),nozzle+Vector2(0,40)]),COPPER)
			b.line(nozzle,nozzle+Vector2.DOWN*19.,Color("ffcf93"),3.)
	b.draw_rect(Rect2(p+Vector2(-14,14),Vector2(29,38)),ink)
	b.draw_rect(Rect2(p+Vector2(-14,42),Vector2(29,4)),D.PAPER)
	b.draw_circle(p,19.,ink,true,-1.,true)
	b.draw_circle(p+Vector2(1,0),15.,D.PAPER,true,-1.,true)
	b.draw_circle(p+Vector2(6,0),11.,COPPER,true,-1.,true)
	b.line(p+Vector2(4,-6),p+Vector2(11,-5),D.LIGHT,2.7)
	var glove:=p+Vector2(30.,18. if after else 39.)
	var elbow:=p+Vector2(8,34)
	b.draw_polyline(PackedVector2Array([p+Vector2(-7,21),elbow,glove]),ink,13.,true)
	b.line(p+Vector2(-6,20),elbow,D.PAPER,6.)
	b.draw_circle(glove,7.,ink,true,-1.,true)
	b.draw_circle(elbow,5.,COPPER,true,-1.,true)
	if after:
		D.Prints.draw(b,"tank",Rect2(40.,47.,82.,82.))
		_dimension(b,Vector2(235,34),Vector2(235,120),ink)
