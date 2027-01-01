extends RefCounted
## Halcyon commissioning plate, dorsal view. The ventral transfer
## coupling and the two propellant circuits are shown in cutaway.
const FACE:=preload("res://assets/identity/transit.ttf")
const TITLE:=preload("res://assets/identity/apogee.ttf")
const FIELD:=Color("19262c")
const GRID:=Color("24353d")
const STEEL:=Color("526873")
const RULE:=Color("74929f")
const SILVER:=Color("b5c5c8")
const IV:=Color("eee8d9")
const INK:=Color("102029")
const GOLD:=Color("ffac65")
const FIRE:=Color("f47738")
const MINT:=Color("90dfc2")
const OX:=Color("71e2e8")
const CELL:=Color("335b82")
const ALLOY:=Color("879aa2")
const SHADE:=Color("354853")
const ASH:=Color("c6ceca")
const LABELS:=["Spine","Propulsion","Shielding","Cabins","Life support"]
const SIDES:=[-1.,1.]
var board:CanvasItem
var origin:Vector2
var k:float
var level:int
var loads:int
var flow:float
var beat:float


static func draw(b,rect:Rect2,sections:int,fills:int,phase:float,live:bool)->void:
	var page:=new()
	page.k=minf(rect.size.x/580.,rect.size.y/210.)
	if page.k<=0.:return
	page.board=b
	page.origin=rect.get_center()-Vector2(290,105)*page.k
	page.level=clampi(sections,0,5)
	page.loads=clampi(fills,0,3)
	page.flow=fposmod(phase*.413,1.) if live and is_finite(phase) else 0.
	page.beat=.5-.5*cos(TAU*page.flow)
	b.draw_rect(rect,FIELD)
	page._drawing()


func _box(x:float,y:float,w:float,h:float,c:Color)->void:
	board.draw_rect(Rect2(origin+Vector2(x,y)*k,Vector2(w,h)*k),c)


func _line(a:Vector2,z:Vector2,c:Color,w:=1.)->void:
	board.draw_line(origin+a*k,origin+z*k,c,k*w,true)


func _text(x:float,y:float,w:float,s:String,c:Color,n:=16,font:Font=FACE)->void:
	var size:=maxi(1,roundi(k*n))
	while size>1 and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>w*k:size-=1
	board.draw_string(font,origin+Vector2(x,y)*k,s,HORIZONTAL_ALIGNMENT_LEFT,w*k,size,c)


func _dot(p:Vector2,r:float,c:Color)->void:
	board.draw_circle(origin+p*k,r*k,c,true,-1.,true)


func _rim(n:int)->Color:
	if n>level:return STEEL
	return IV.lerp(GOLD,.38+beat*.26) if n==level else SILVER


func _can(n:int,x:float,y:float,w:float,h:float,d:float,c:Color)->void:
	var points:=PackedVector2Array()
	for p:Vector2 in [Vector2(d,0),Vector2(w-d,0),Vector2(w,d),Vector2(w,h-d),
			Vector2(w-d,h),Vector2(d,h),Vector2(0,h-d),Vector2(0,d)]:
		points.append(origin+(Vector2(x,y)+p)*k)
	board.draw_colored_polygon(points,c if level>=n else FIELD)
	points.append(points[0])
	board.draw_polyline(points,_rim(n),1.15*k,true)


func _drawing()->void:
	for i in 19:
		_box(15+i*20,29,.86,150,GRID)
	for i in 8:
		_box(15,29+i*20,361,.86,GRID)
	for i in 31:_box(13+i*12,104,6,1,STEEL)
	_text(13,22,166,"HALCYON",IV,19,TITLE)
	_can(1,70,94,277,22,3,INK)
	for j in 16:
		var x:=74.+j*16.66
		var y:=95. if j%2 else 115.
		_line(Vector2(x,y),Vector2(x+16.66,210.-y),_rim(1),1.8)
	if level:
		_box(71,102,271,6,ALLOY)
		_box(71,102,271,1.6,IV)
	for s:float in SIDES:
		_drive(s)
		_cabin(s)
		_wing(s)
	_shield()
	_feed()
	_pin(1,Vector2(115,160),Vector2(136,115))
	_pin(2,Vector2(308,17),Vector2(298,36))
	_pin(3,Vector2(154,42),Vector2(168,73))
	_pin(4,Vector2(63,43),Vector2(73,64))
	_pin(5,Vector2(216,17),Vector2(207,35))
	_text(13,198,150,"Fitted   %d / 5"%level,MINT if level==5 else SILVER)
	for i in 11:_box(173+10*i,189,1.4,10. if i%5==0 else 5.,RULE)
	_box(173,188,102,1.2,RULE)
	_text(298,198,86,"79.8 m",SILVER)
	_key()



func _drive(s:float)->void:
	var y:=105.-s*27.
	_can(2,247,y-13,91,26,9,SHADE)
	var edge:=36. if s>0. else 146.
	_can(2,269,edge,49,28,2,INK)
	if level>=2:
		for i in 10:_box(272+i*4.5,edge+2,3,24,ASH)
		for i in 4:_box(260+i*21,y-13,3,26,FIRE if i%3==0 else ALLOY)
		_box(253,y-9,78,2,IV)
		_box(253,y+7,78,2,ALLOY)
	var nozzle:=105.-s*22.8
	_can(2,338,nozzle-10,12,20,3,ALLOY)
	_bell(348,nozzle,29.,13.)
	if s>0.:_bell(346,105.,21.,7.)


func _bell(x:float,y:float,w:float,h:float)->void:
	for s:float in SIDES:
		_line(Vector2(x,y+s*h*.36),Vector2(x+w,y+s*h),_rim(2),2.)
	_line(Vector2(x+w,y-h),Vector2(x+w,y+h),_rim(2),2.4)
	if level<2:return
	for i in 5:
		var a:=(i+1.)/6.
		var r:=h*(.36+.64*a)
		_box(x+w*a-1.,y-r,2.,r*2.,GOLD if i<2 else RULE)


func _cabin(s:float)->void:
	var x:=43. if s>0. else 23.
	var y:=105.-s*25.
	_can(4,x,y-15,111,30,10,ASH)
	if level>=4:
		_box(x+12,y-12,86,20,IV)
		_box(x+12,y-7,86,10,SHADE)
		for j in 7:_box(x+17+11*j,y-5,6,6,INK)
		for j in 2:_box(x+11+84*j,y-15,5,30,FIRE)
		_box(x+21,y+7,60,1.4,ALLOY)
	_can(5,93,y+6*s-4,37,8,3,ALLOY)
	if level>=5:
		_box(97,y+6*s-2,29,2,MINT)
		for i in 3:_box(100+11*i,y+6*s-4,2,8,INK)


func _shield()->void:
	_can(3,161,73,17,64,3,SHADE)
	if level<3:return
	for i in 6:
		_box(163,75+i*10,13,8,IV)
		_box(167,75+i*10,4,8,FIRE)


func _wing(s:float)->void:
	var y:=35. if s>0. else 126.
	_can(5,182,y,61,49,1,CELL)
	for j in 2:_box(182,y+16*(j+1),61,1.3,_rim(5))
	if level<5:return
	for i in 9:_box(186+6.5*i,y+1,.95,47,Color("92b5ce"))
	_box(212,y,2,49,GOLD)
	for i in 2:_box(187+49*i,84 if s>0. else 116,2,10,ALLOY)


func _feed()->void:
	var p:=Vector2(213,105)
	_dot(p,12,_rim(1))
	_dot(p,9,INK)
	_dot(p,6,ALLOY if level else STEEL)
	_dot(p,3,MINT if loads else FIELD)
	for s:float in SIDES:
		var tone:=OX if s>0. else GOLD
		var y:=105.-27.*s
		var a:=p+Vector2(10,-6*s)
		var z:=Vector2(248,y)
		var colour:=tone if loads else (RULE if level>=2 else STEEL)
		_line(a,z,colour,2.1)
		_line(z,z+Vector2.RIGHT*11.,colour,2.1)
		for i in 3:
			_box(264+i*21,y-4,16,8,INK if level>=2 else GRID)
			if i<loads:_box(265+i*21,y-3,14,6,tone)
		if loads:_dot(a.lerp(z,flow),2.7,IV)


func _pin(n:int,p:Vector2,target:Vector2)->void:
	var c:=GOLD if n==level else MINT if level>=n else RULE
	_line(p,target,c)
	_dot(target,2.15,c)
	_dot(p,10.3,c)
	_text(p.x-4.4,p.y+5.,9.,str(n),INK,14)


func _key()->void:
	_box(390,11,1.5,188,STEEL)
	for i in 5:
		var y:=i*23.+20.
		var c:=GOLD if level==i+1 else MINT if level>i else RULE
		_dot(Vector2(412,y),8.8,c)
		_text(408,y+4.7,9.,str(i+1),INK,13)
		_text(431,y+5.4,138,LABELS[i],IV if level>i else SILVER,16)
	_box(404,130,163,1.2,STEEL)
	_text(404,151,163,"Tankers   %d / 3"%loads,MINT if loads==3 else IV)
	for i in 2:
		var y:=163.+i*22.
		var tone:=OX if not i else GOLD
		_text(404,y+10,42,"LOX" if not i else "LH2",tone,14)
		for j in 3:
			_box(449+j*40,y,37,10,tone if j<loads else SHADE)
			if j<loads:
				for a in 3:_box(458+j*40+a*9,y,1,10,FIELD)
