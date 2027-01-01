extends RefCounted
## Flight hardware on a transparent 100-unit drawing. Keep the coloured
## registration bands and primary facets even at inventory-strip scale.
const KEYS:=["flight_ribs","wing_fold","lock_capsule","station_core","oriole"]
const IV:=Color("eee9d9")
const HI:=Color("fffdf3")
const ASH:=Color("b3c2c3")
const AL:=Color("829ca6")
const SHADE:=Color("485d6b")
const INK:=Color("182630")
const NIGHT:=Color("0b141d")
const FIRE:=Color("ff782b")
const GOLD:=Color("ffbb66")
const CU:=Color("ad5534")
const SKY:=Color("9fe8e4")
const CELL:=Color("345888")
const GLASS:=Color("326579")
const RAIL:=[-1.,1.]
var _b:CanvasItem
var _space:Transform2D
var _scale:float
var _fine:bool


func mount(b:CanvasItem,r:Rect2)->void:
	var side:=minf(r.size.x,r.size.y)
	_b=b
	_scale=side*.01
	_fine=side>=62.
	_space=Transform2D(Vector2.RIGHT*_scale,Vector2.DOWN*_scale,r.get_center()-Vector2.ONE*side*.5)

static func draw(b,key:String,r:Rect2)->void:
	if not r.has_area() or key not in KEYS:return
	var page:=new()
	page.mount(b,r)
	match key:
		"flight_ribs":page._ribs()
		"wing_fold":page._blanket()
		"lock_capsule":page._bell()
		"station_core":page._station()
		"oriole":page._shuttle()


func _fill(c:Color,points:PackedVector2Array)->void:
	_b.draw_colored_polygon(_space*points,c)


func _line(a:Vector2,b:Vector2,c:Color,w:float)->void:
	_b.draw_line(_space*a,_space*b,c,maxf(.7,_scale*w),true)


func _rect(x:float,y:float,w:float,h:float,c:Color)->void:
	_b.draw_rect(Rect2(_space*Vector2(x,y),Vector2(w,h)*_scale),c)


func _dot(p:Vector2,r:float,c:Color)->void:
	_b.draw_circle(_space*p,r*_scale,c,true,-1.,true)


func _oval(p:Vector2,w:float,h:float,c:Color)->void:
	var points:=PackedVector2Array()
	var n:=28 if _fine else 14
	for i in n:points.append(p+Vector2.from_angle(TAU*i/n)*Vector2(w,h))
	_fill(c,points)


func _oct(p:Vector2,w:float,h:float,cut:float)->PackedVector2Array:
	var out:=PackedVector2Array()
	for v:Vector2 in [Vector2(-w+cut,-h),Vector2(w-cut,-h),Vector2(w,-h+cut),
			Vector2(w,h-cut),Vector2(w-cut,h),Vector2(-w+cut,h),Vector2(-w,h-cut),
			Vector2(-w,-h+cut)]:out.append(p+v)
	return out


func _ribs()->void:
	# Three open octagons, slid together on the two transit rails.
	for s:float in RAIL:
		_line(Vector2(42.+s*22,78),Vector2(62.+s*22,58),SHADE,5.)
		_line(Vector2(42.+s*22,77),Vector2(62.+s*22,57),AL,2.)
	for i in 3:
		var p:=Vector2(61-10*i,39+10*i)
		var outer:=_oct(p,33,31,13)
		var inner:=_oct(p,25,23,10)
		var offset:=Vector2(-4.5,4.5)
		for j in 8:
			var k:=(j+1)%8
			var lip:=outer if j in [3,4,5,6] else inner
			# Two diagonal faces are edge-on. Their projected quads have zero area.
			if absf((lip[k]-lip[j]).cross(offset))<.0001:continue
			_fill(SHADE if j%2 else AL,[lip[j],lip[k],lip[k]+offset,lip[j]+offset])
		for j in 8:
			var k:=(j+1)%8
			_fill(IV if j%2==0 else ASH,[outer[j],outer[k],inner[k],inner[j]])
			_line(inner[j],inner[k],INK,1.4)
			if _fine:
				var stud:=(outer[j]+inner[j])*.5
				_dot(stud,1.66,SHADE)
				_dot(stud-Vector2(.31,.31),.74,HI)
	for s:float in RAIL:
		var a:=Vector2(61.+s*12.,10.)
		var b:=Vector2(41.+s*12.,30.)
		_line(a,b,CU,7.)
		_line(a-Vector2.ONE,b-Vector2.ONE,FIRE,5.)
		_rect(b.x-3.7,b.y-2.,7.4,7.,CU)
		_rect(b.x-2.7,b.y-1.,5.4,3.,GOLD)


func _fold(p:Vector2,u:Vector2,v:Vector2,light:bool)->void:
	_fill(INK,[p+v,p+u+v,p+u+v+Vector2.DOWN*4.,p+v+Vector2.DOWN*4.])
	_fill(CELL if light else Color("253d60"),[p,p+u,p+u+v,p+v])
	for j in 9:
		var a:=p+v*(j*.125)
		_line(a,a+u,IV if j%8==0 else AL,1.8 if j%8==0 else .91)
	for j in (5 if _fine else 2):
		var a:=p+u*j/(4. if _fine else 1.)
		var rim:=j==0 or j==(4 if _fine else 1)
		_line(a,a+v,ASH if rim else Color("7096b8"),1.9 if rim else .71)
	if _fine:
		_line(p+u*.114,p+u*.114+v,GOLD,.77)
		_line(p+u*.943,p+u*.943+v,SKY,.63)


func _blanket()->void:
	var p:=Vector2(39,10)
	var v:=Vector2(-28,56)
	var left:=Vector2(30,10)
	var right:=Vector2(22,14)
	_fold(p+Vector2(0,5),left,v,false)
	_fold(p+left+Vector2(0,5),right,v,false)
	_fold(p,left,v,true)
	_fold(p+left,right,v,false)
	for a:Vector2 in [p,p+left,p+left+right]:
		for f:float in [0.,.5,1.]:
			var at:=a+v*f
			_dot(at,3.26,CU)
			_dot(at-Vector2(.8,.8),2.42,GOLD)
			if _fine:_dot(at,.97,INK)
	_line(p+left,p+left+v,FIRE,2.2)
	_line(Vector2(24,75),Vector2(54,87),SHADE,6.)
	_line(Vector2(24,74),Vector2(54,86),ASH,2.)
	_rect(35,78,12,8,FIRE)
	_rect(37,80,8,4,INK)


# A turned span with modelled curvature along the exposed lower half.
func _turn(x:float,y:float,r:float,z:float,q:float,c:Color)->void:
	var n:=12 if _fine else 6
	var points:=PackedVector2Array()
	var colours:=PackedColorArray()
	for j in 2:
		for i in n+1:
			var f:=float(i if not j else n-i)/n
			var a:=PI*f
			var w:=r if not j else q
			points.append(Vector2(x-w*cos(a),(y if not j else z)+w*.168*sin(a)))
			var shade:=.51+.49*sin(.49+a)*.94
			colours.append(c*Color(shade,shade,shade,1.))
	_b.draw_polygon(_space*points,colours)


# A steep taper can intersect its own ellipse at the shoulders.
# Separate the band and end cap so each polygon remains convex.
func _taper(x:float,y:float,r:float,z:float,q:float,c:Color)->void:
	_oval(Vector2(x,z),q,q*.18,c.darkened(.35))
	for i in 8:
		var a:=i*.25-1.
		var b:=a+.25
		_fill(c.darkened(.4*absf(a+.3)),[Vector2(x+a*r,y),Vector2(x+b*r,y),Vector2(x+b*q,z),Vector2(x+a*q,z)])

func _bell()->void:
	for s:float in RAIL:
		var p:=Vector2(50+s*26.,77)
		_line(p,p+Vector2(s*6.,7),ASH,5.)
		_oval(p+Vector2(s*6.,7),7.,2.8,AL)
	_turn(50,67,43,75,40,SHADE)
	_turn(50,62,40,68,43,ASH)
	_turn(50,54,37,63,41,FIRE)
	_turn(50,50,36,54,37,HI)
	_turn(50,32,28,51,36,INK)
	_turn(50,23,22,32,28,IV)
	_oval(Vector2(50,23),22,4,HI)
	_oval(Vector2(50,21),16,3.9,CU)
	_oval(Vector2(50,20),14,3.6,FIRE)
	_oval(Vector2(50,19),10,2.6,IV)
	for i in 3:
		var p:=Vector2(50+(i-1)*18,45-(i-1)*(i-1)*1.7)
		_fill(AL,_oct(p,8.27,6.61,2.56))
		_fill(GLASS,_oct(p,7.18,5.63,2.23))
		_line(p+Vector2(-5,-3.2),p+Vector2(5,-3.2),SKY,1.71)
	if not _fine:return
	for i in 21:
		var a:=PI*(i+.5)/21.
		var p:=Vector2(50.-41.*cos(a),69.+6.7*sin(a))
		_line(p,p+Vector2(1.31*cos(a),5.41),NIGHT,1.07)
	for s:float in RAIL:
		_line(Vector2(50+s*26.,56),Vector2(50+s*29.,67),IV,3.)



func _station()->void:
	# Oblique view from +Z, across the two wing pivots and side lock.
	_fold(Vector2(44,16),Vector2(16,6),Vector2(-34,41),false)
	_fill(SHADE,[Vector2(11,43),Vector2(45,19),Vector2(83,39),
		Vector2(70,74),Vector2(39,92),Vector2(11,78)])
	_fill(ASH,[Vector2(11,43),Vector2(45,19),Vector2(62,23),Vector2(32,57)])
	_fill(IV,[Vector2(30,46),Vector2(53,23),Vector2(87,44),Vector2(63,69)])
	_line(Vector2(22,50),Vector2(42,28),FIRE,4.)
	_turn(49,16,8,25,13,IV)
	_turn(49,20,10,26,13,INK)
	_turn(49,26,13,30,14,FIRE)
	_oval(Vector2(49,16),8.,2.14,HI)
	_oval(Vector2(49,15),5.,1.58,CU)
	_line(Vector2(61,49),Vector2(78,58),SHADE,17.)
	_fill(ASH,_oct(Vector2(79,61),14,16,4))
	_fill(INK,_oct(Vector2(80,61),11,13,3))
	_fill(AL,_oct(Vector2(80,61),8,10,2))
	_line(Vector2(80,51),Vector2(80,71),INK,1.5)
	_fold(Vector2(77,28),Vector2(17,6),Vector2(-31,31),true)
	_line(Vector2(78,29),Vector2(48,60),GOLD,1.65)
	var p:=Vector2(34,66)
	_fill(IV,_oct(p,26,24,10))
	for s:float in RAIL:
		_rect(32+s*19.,59,4,14,SHADE)
		_rect(32+s*19.,60,4,4,FIRE)
	for band:Vector2 in [Vector2(18,19),Vector2(16,17),Vector2(14,15)]:
		var c:=INK if band.x==18 else (FIRE if band.x==16 else SHADE)
		_oval(p,band.x,band.y,c)
	_fill(ASH,_oct(p,10,11,3))
	_line(p-Vector2.UP*11,p+Vector2.UP*11,INK,1.62)
	if _fine:
		for s:float in RAIL:
			_dot(p+Vector2(14.7*s,0),1.5,SKY)
			_rect(30,65+s*19.,8,2,CU)


func _shuttle()->void:
	# Two-deck freight body, amber outriggers, paired bells and skids.
	for s:float in RAIL:
		var a:=Vector2(50+s*11.,74)
		var b:=Vector2(50+s*32.,91)
		_line(a,b,ASH,4.)
		_line(a+Vector2(0,8),b,AL,2.)
		_oval(b,7.,2.75,AL)
		_turn(a.x,76,4,87,7,AL)
		_oval(Vector2(a.x,87),7,1.92,NIGHT)
		var x:=50.+s*21.
		_turn(x,40,3,46,7.3,IV)
		_turn(x,46,7.3,69,7.3,FIRE)
		_turn(x,69,7.3,76,3.8,ASH)
		for h:float in [47.,65.]:_turn(x,h,7.4,h+3.,7.4,SHADE)
	_turn(50,36,15,76,17,AL)
	for j in 2:
		var y:=41.+j*16.
		_rect(34,y,32,15,INK)
		_rect(35,y+1.,30,13,IV)
		_rect(36,y+2.,27,10.5,ASH)
		_rect(36,y+2.,23,9.,IV)
		_rect(38,y+3.,4.,7.,FIRE)
		if _fine:
			_rect(46,y+6,8,1.4,SHADE)
			_line(Vector2(59,y+1),Vector2(59,y+13),AL,1.)
			_dot(Vector2(62,y+4),1.14,SKY)
	_turn(50,17,10,24,16,IV)
	_turn(50,24,16,34,17.5,INK)
	for i in 3:
		var p:=Vector2(50+(i-1)*9,31)
		_fill(GLASS,_oct(p,4,4,1.4))
		_line(p+Vector2(-2,-2),p+Vector2(2,-2),SKY,1.2)
	_turn(50,34,17.5,40,15,IV)
	_turn(50,12,10,18,11,SHADE)
	_turn(50,8,14,13,14,FIRE)
	_oval(Vector2(50,8),14,3.38,HI)
	_oval(Vector2(50,8),10,2.14,SHADE)
