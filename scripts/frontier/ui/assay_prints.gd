extends "res://scripts/frontier/orbit/freight_prints.gd"
## A core travels in a split sleeve. The cutaway shows its inclusion
## pattern as well as the survey colour on the retaining collar.
const ORES:={"ice":"a5f5ff","ilmenite":"87a2c3","sulphur":"ffd748","nickel":"99c894","zircon":"ee9983"}
const ITEMS:=["tailing","core_ice","core_ilmenite","core_sulphur","core_nickel","core_zircon",
	"apex_glass","hollow_fibre","drift_meter","vacuum_spindle"]

func paint(key:String)->void:
	match key:
		"tailing":_residue()
		"apex_glass":_blank()
		"hollow_fibre":_capillary()
		"drift_meter":_gauge()
		"vacuum_spindle":_arbor()
		_:_sample(key.trim_prefix("core_"))

func _sample(ore:String)->void:
	var tint:=Color(ORES[ore])
	var n:=ORES.keys().find(ore)
	_rect(29,15,42,68,INK)
	_oval(Vector2(50,83),21,9,INK)
	_oval(Vector2(50,81),19,8,AL)
	_rect(31,16,38,65,SHADE)
	_rect(32,16,6,66,HI)
	_rect(63,16,4,65,ASH)
	_rect(39,19,22,51,tint.darkened(.44))
	_rect(40,19,6,51,tint.darkened(.18))
	for j in 6:
		var y:=27.+6.*j
		var x:=47.+float((j*7+n*5)%11)
		_line(Vector2(x-6.,y+3.),Vector2(x+2.,y-2.),tint if j%2==0 else tint.darkened(.67),3.)
		if _fine:_dot(Vector2(x+3.,y+1.),1.2,HI)
	_rect(32,69,36,10,IV)
	for i in n+1:_rect(36.+6.*i,70,3.,8.,INK)
	_rect(28,14,44,9,INK)
	_rect(30,14,40,7,tint.darkened(.33))
	_oval(Vector2(50,14),22,8,INK)
	_oval(Vector2(50,14),20,6,tint)
	_oval(Vector2(50,14),13,4,tint.darkened(.6))
	_oval(Vector2(47,13),10,2.8,tint.lightened(.34))

func _residue()->void:
	_fill(INK,PackedVector2Array([Vector2(6,38),Vector2(49,17),Vector2(94,37),Vector2(83,70),Vector2(51,85),Vector2(16,71)]))
	for j in 3:
		for i in 5-j:
			var p:=Vector2(19.+15.*i+8.*j,41.-9.*j+float((i*7+j*2)%5))
			var stone:Color=[CU,AL,ASH,FIRE,SHADE][(i+3*j)%5]
			_fill(stone,_oct(p,9,7,4))
			_line(p+Vector2(-5,-5),p+Vector2(3,-5),stone.lightened(.42),2.)
	_fill(AL,PackedVector2Array([Vector2(8,39),Vector2(51,54),Vector2(51,82),Vector2(18,69)]))
	_fill(SHADE,PackedVector2Array([Vector2(92,38),Vector2(51,54),Vector2(51,82),Vector2(81,69)]))
	_line(Vector2(9,39),Vector2(51,54),HI,4)
	_line(Vector2(51,54),Vector2(92,38),ASH,4)
	for i in 3:_line(Vector2(18+9*i,49+3*i),Vector2(24+9*i,68+3*i),INK,4)

func _blank()->void:
	for i in 3:
		var p:=Vector2(39+11*i,59-12*i)
		_oval(p+Vector2(0,5),31,22,INK)
		_oval(p+Vector2(0,3),30,20,GLASS)
		_oval(p,30,19,SKY)
		_oval(p,26,17,GLASS)
		_oval(p+Vector2(-4,-3),22,13,Color("4999ab"))
		_oval(p+Vector2(-10,-7),12,6,SKY)
		_line(p+Vector2(-14,12),p+Vector2(6,-14),HI,4)
		if _fine:_line(p+Vector2(-8,13),p+Vector2(11,-13),SKY,2.)

func _capillary()->void:
	for x in [29,72]:
		_oval(Vector2(x,47),20,34,INK)
		_oval(Vector2(x,47),17,31,ASH)
	for i in 12:
		var x:=30.+3.4*i
		_oval(Vector2(x,47),15,26,GLASS)
		_oval(Vector2(x-1,47),13,24,SKY)
		if _fine:_oval(Vector2(x-2,47),11,22,GLASS)
	_oval(Vector2(71,47),20,34,SHADE)
	_oval(Vector2(73,47),18,32,IV)
	_oval(Vector2(73,47),10,16,CU)
	_oval(Vector2(75,47),7,12,INK)
	for i in 3:
		_line(Vector2(54,70+i*3),Vector2(14-i*2,79+i*3),SKY,2.5)
		_oval(Vector2(14-i*2,79+i*3),3,3,HI)

func _gauge()->void:
	var p:=Vector2(50,50)
	for layer in [[42,INK],[39,AL],[35,IV],[31,INK],[27,GLASS]]:_dot(p,layer[0],layer[1])
	for i in 12:
		var d:=Vector2.from_angle(i*PI/6.)
		_line(p+d*23.,p+d*29.,GOLD if i%3==0 else ASH,2.5)
	_line(Vector2(23,61),Vector2(77,39),NIGHT,9.)
	_line(Vector2(23,61),Vector2(77,39),SKY,3.)
	for q in [Vector2(36,56),Vector2(64,44)]:
		_dot(q,9.,INK)
		_dot(q,7.,FIRE)
		_dot(q-Vector2(2,2),3.,GOLD)
	_rect(46,7,8,10,FIRE)

func _arbor()->void:
	_rect(8,44,84,12,SHADE)
	_rect(8,45,84,4,HI)
	for layer in [[23,13,17,ASH],[34,22,26,GLASS],[41,9,27,GOLD],[51,10,26,IV],[62,6,22,AL],[69,11,17,CU]]:
		var x:float=layer[0]
		var w:float=layer[1]
		var h:float=layer[2]
		var tint:Color=layer[3]
		_rect(x,50-h-2.,w+1,2.*h+4.,INK)
		_rect(x+1,50-h,w-1,2.*h,tint)
		_rect(x+1,50+h*.28,w-1,h*.72,tint.darkened(.39))
		_rect(x+1,50-h*.64,w-1,h*.24,tint.lightened(.46))
	for i in 3:_line(Vector2(9+4*i,45),Vector2(11+4*i,55),INK,1.7)
