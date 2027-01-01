extends RefCounted
## Luminous cutaways on the engineering plate. The number of fitted
## sections follows commissioned stages. These are schematics, not maps.
const WHITE:=Color("e4e7d9")
const METAL:=Color("879da3")
const VOID:=Color("101c23")
const DARK:=Color("263840")
const SHALE:=Color("52666c")
const ICE:=Color("86e4cf")
const AMBER:=Color("ff8747")
const SOLAR:=Color("d6ad6a")
var face
var origin:Vector2
var unit:float
var phase:float
var level:int
var light:Color

func _p(x:float,y:float)->Vector2:
	return origin+Vector2(x,y)*unit

func _box(x:float,y:float,width:float,height:float,paint:Color)->void:
	face.draw_rect(Rect2(_p(x,y),Vector2(width,height)*unit),paint)

func _line(x:float,y:float,u:float,v:float,paint:Color,width:=2.)->void:
	face.draw_line(_p(x,y),_p(u,v),paint,maxf(1.,width*unit),true)

func _disc(x:float,y:float,r:float,paint:Color)->void:
	face.draw_circle(_p(x,y),r*unit,paint,true,-1.,true)

func _ridge(y:float,colour:Color)->void:
	var shape:=PackedVector2Array([_p(0.,176.)])
	for i in 46:
		var x:=i*16.
		shape.append(_p(x,y+sin(x*.018)*8.+sin(x*.054)*4.+cos(x*.031+y)*5.))
	shape.append(_p(720.,176.))
	face.draw_colored_polygon(shape,colour)

func _vault()->void:
	_ridge(45.,SHALE)
	_ridge(59.,DARK)
	for x:float in [169.,548.]:
		_box(x,31.,20.,125.,VOID)
		for y in 10:_line(x,34.+12.*y,x+20.,40.+12.*y,METAL)
		_box(x-6.,29.,32.,9.,WHITE)
		_box(x+2.,24.,14.,5.,AMBER)
		_box(x+2.,54.+phase*77.,16.,12.,light)
	for row in 3:
		var y:=70.+row*32.
		var fitted:=row<level
		var wall:=WHITE if fitted else SHALE
		var a:=72.+row*49.
		var z:=644.-row*45.
		_line(a,y,z,y,VOID,32.)
		_line(a,y,z,y,wall,21.)
		_line(a,y,z,y,VOID,13.)
		for i in range(1,10):
			var x:=lerpf(a,z,i*.10)
			_box(x-9.,y-5.,18.,10.,light if fitted else DARK)
			_box(x+16.,y-12.,4.,24.,METAL)
	if level==3:
		_line(355.,42.,355.,21.,WHITE,3.)
		_line(342.,27.,368.,16.,AMBER,4.)

func _rail()->void:
	_ridge(89.,DARK)
	_ridge(116.,SHALE)
	for i in 4:
		var x:=66.+i*196.
		var live:=i<=level and level>0
		_box(x-23.,77.,46.,36.,WHITE if live else METAL)
		_box(x-18.,84.,36.,12.,light if live else DARK)
		_box(x-35.,73.,70.,6.,AMBER if live else SHALE)
		_line(x+18.,72.,x+18.,50.,WHITE)
		_disc(x+18.,49.,4.,light if live else SHALE)
	for x in range(40,690,54):
		_box(x-4.,116.,8.,41.,DARK)
		_line(x,151.,x-24.,115.,METAL,3.)
		_line(x,151.,x+24.,115.,METAL,3.)
	_box(12.,108.,696.,11.,VOID)
	_line(12.,108.,708.,108.,WHITE,3.)
	if level:
		var nose:=143.+(1.-cos(phase*TAU))*.5*490.
		for i in 3:
			var x:=nose-53.*i
			_box(x,80.,49.,25.,WHITE)
			_box(x,85.,49.,8.,VOID)
			for window in 3:_box(x+5.+14.*window,85.,9.,8.,light)
			_box(x,99.,49.,5.,AMBER)
			for wheel in [9.,40.]:_disc(x+wheel,106.,4.,VOID)

func _array()->void:
	_ridge(121.,DARK)
	_ridge(147.,SHALE)
	for i in 3:
		var x:float=[360.,115.,605.][i]
		var y:=69. if not i else 96.
		var scale_factor:=1. if not i else .68
		var tint:=WHITE if i<level else METAL
		for side:float in [-1.,1.]:
			_line(x+side*7.,y+23.,x+side*28.,154.,tint,4.)
			_line(x+side*7.,y+23.,x-side*27.,154.,tint)
		_line(x-39.,153.,x+39.,153.,AMBER,5.)
		_disc(x,y+22.,10.,tint)
		for segment in range(-7,8):
			var off:=segment*10.*scale_factor
			var h:=off*off/(130.*scale_factor)
			_line(x+off-4.,y-h+off*.095,x+off+4.,y-h-off*.095,SOLAR if i<level else SHALE,7.)
		for side:float in [-1.,1.]:
			_line(x+side*67.*scale_factor,y-32.*scale_factor,x,y-53.*scale_factor,tint)
			_line(x+side*67.*scale_factor,y-30.*scale_factor,x,y+21.,METAL)
		_disc(x,y-53.*scale_factor,5.,light if i<level else METAL)
	if level==3:
		for i in 41:
			_disc(116.+12.2*i,20.+sin(phase*TAU+i*.21)*4.,1.7,light)

func _exchange()->void:
	_disc(110.,217.,131.,SHALE)
	_disc(90.,223.,132.,METAL)
	_disc(87.,227.,129.,DARK)
	for i in 21:
		var f:=float(i)/20.
		_disc(183.+398.*f,124.-64.*sin(f*PI),1.9,ICE)
	var px:=183.+398.*phase
	var py:=124.-64.*sin(phase*PI)
	_box(px-12.,py-8.,24.,16.,WHITE)
	_box(px-19.,py-3.,7.,6.,AMBER)
	for x in [478.,597.]:
		_box(x,58.,100.,31.,SHALE)
		for bar in range(6):_box(x+3.+16.*bar,61.,14.,25.,DARK)
	_line(493.,73.,670.,73.,METAL,4.)
	_box(571.,23.,31.,119.,WHITE)
	_box(567.,31.,39.,9.,AMBER)
	_box(566.,94.,41.,14.,SHALE)
	_line(558.,109.,616.,109.,AMBER,6.)
	_disc(586.,19.,4.,light)

func paint(b,r:Rect2,key:String,tier:int,online:bool)->void:
	face=b
	level=tier
	light=ICE if online else AMBER
	unit=minf(r.size.x/720.,r.size.y/176.)
	origin=r.get_center()-Vector2(360.,88.)*unit
	phase=fposmod(float(b.w.elapsed),14.)/14.
	b.draw_rect(r,VOID)
	for i in 40:
		_disc(10.+float((i*193)%692),9.+float((i*71)%119),1.6 if i%8==0 else .93,METAL)
	match key:
		"vault":_vault()
		"rail":_rail()
		"array":_array()
		"exchange":_exchange()
