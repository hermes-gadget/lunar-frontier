extends "res://scripts/frontier/orbit/freight_prints.gd"

const ITEMS:=["offcut","channel","spool","die_set","cast_bed","gear_train",
	"drive_table","screening","filter_mat","honeycomb","adhesive","layup"]

func _stamp(c:Color,xy:Array)->void:
	var path:=PackedVector2Array()
	for i in range(0,xy.size(),2):path.append(Vector2(xy[i],xy[i+1]))
	_fill(c,path)

func _cog(p:Vector2,r:float,n:int,c:Color)->void:
	var rim:=PackedVector2Array()
	for i in n:
		for j in 4:
			var a:=TAU*(i+j*.25)/n
			rim.append(p+Vector2.from_angle(a)*r*(1. if j in [1,2] else .78))
	_fill(c,rim)
	_dot(p,r*.57,SHADE)
	_dot(p,r*.36,IV)
	_dot(p,r*.21,NIGHT)

func _core(p:Vector2,r:float,c:Color)->void:
	var face:=PackedVector2Array()
	for j in 6:face.append(p+Vector2.from_angle(j*PI/3.)*r)
	_fill(c,face)

func paint(key:String)->void:
	match key:
		"offcut":
			_stamp(CU,[9,37,64,13,79,29,63,52,20,69])
			_stamp(GOLD,[9,34,64,10,78,25,54,37,46,29,18,59])
			_stamp(INK,[17,75,67,25,90,48,51,86])
			_stamp(AL,[17,68,67,19,90,42,50,81])
			_stamp(IV,[17,68,67,19,73,25,29,72])
			_dot(Vector2(66,42),8,INK)
			_stamp(SHADE,[31,80,74,58,89,72,43,91])
			_stamp(ASH,[31,76,74,54,89,68,43,87])
		"channel":
			_stamp(AL,[9,56,57,13,65,15,65,43,17,85])
			_stamp(IV,[9,56,57,13,65,15,17,58])
			_stamp(INK,[17,76,65,33,93,37,45,82])
			_stamp(SHADE,[39,61,85,18,93,20,93,48,47,91])
			_stamp(HI,[39,61,85,18,93,20,47,63])
			_stamp(ASH,[9,56,17,58,17,76,39,79,39,61,47,63,47,91,9,86])
			_line(Vector2(55,66),Vector2(70,52),GOLD,5.)
		"spool":
			for i in range(25,-1,-1):
				_oval(Vector2(38+i,56-i*.47),28,33,
					GOLD if i in [6,7,8] else IV if i==0 else SHADE if i>18 else AL)
			for i in range(5,0,-1):
				_oval(Vector2(38,56),6+i*4,7+i*4.8,SHADE)
				_oval(Vector2(38,56),5+i*4,6+i*4.8,ASH)
			_oval(Vector2(38,56),12,15,NIGHT)
			_oval(Vector2(41,54),8,11,SHADE)
			_rect(35,68,7,21,FIRE)
		"die_set":
			for i in 2:
				var p:=Vector2(42+i*16,64-i*34)
				_fill(CU,_oct(p+Vector2.DOWN*11,32,17,6))
				_fill(GOLD if i==0 else IV,_oct(p,32,17,6))
				_oval(p,18,13,CU)
				_oval(p,13,9,NIGHT)
				for s:float in RAIL:
					_dot(p+Vector2(25*s,0),3,SHADE)
					_rect(p.x+22*s-2,p.y+17,4,10,INK)
		"cast_bed":
			_stamp(INK,[8,28,92,28,92,80,8,80])
			_rect(8,42,84,31,GLASS)
			for x in [13,44,75]:
				_rect(x,44,11,32,AL)
				_rect(x,44,4,32,ASH)
				_dot(Vector2(x+5,65),3,INK)
			for y in [19,37]:
				_rect(8,y,84,11,SHADE)
				_rect(8,y,84,6,IV)
				for x in [16,84]:_dot(Vector2(x,y+3),2,INK)
			_rect(59,52,11,7,FIRE)
		"gear_train":
			_fill(SHADE,_oct(Vector2(50,51),42,36,16))
			_fill(INK,_oct(Vector2(50,49),37,31,14))
			_cog(Vector2(36,59),28,12,IV)
			_cog(Vector2(70,33),19,8,GOLD)
		"drive_table":
			_fill(INK,_oct(Vector2(50,67),42,18,6))
			_rect(10,58,80,12,CU)
			_turn(50,42,38,62,38,AL)
			_oval(Vector2(50,42),38,26,IV)
			_oval(Vector2(50,42),32,22,AL)
			for j in 8:
				var d:=Vector2.from_angle(j*PI/4.)*Vector2(35,24)
				_line(Vector2(50,42)+d*.3,Vector2(50,42)+d,INK,4.)
			_oval(Vector2(50,42),14,10,GOLD)
			_oval(Vector2(50,42),8,6,NIGHT)
			_rect(45,69,10,9,FIRE)
		"screening":
			_stamp(SHADE,[7,41,93,41,78,83,22,83])
			_oval(Vector2(50,43),43,17,ASH)
			_oval(Vector2(50,43),37,12,INK)
			for j in 3:
				for i in range(2-j,5+j):
					var p:=Vector2(17+i*11,22+j*12+sin(i*4.)*4)
					_core(p,8,[AL,IV,CU,ASH,GOLD][(i+j)%5])
					_line(p-Vector2(5,3),p+Vector2(1,-6),HI,2.)
			for i in 6:_rect(28+i*8,65,4,12,INK)
		"filter_mat":
			_fill(GLASS,_oct(Vector2(50,50),41,34,9))
			_rect(15,20,70,56,INK)
			for i in 7:
				var x:=16+i*10
				_rect(x,22,8,51,AL)
				_rect(x,22,4,51,HI)
			_rect(9,44,82,9,SKY)
			_rect(40,44,20,9,GLASS)
		"honeycomb":
			for i in range(-2,3):
				for j in range(-1,2):
					var p:=Vector2(50+16*i,46+19*j+9*absi(i%2))
					_core(p+Vector2.DOWN*7,11,CU)
					_core(p,11,GOLD)
					_core(p,8,INK)
					_core(p+Vector2.DOWN*2,6,CU)
		"adhesive":
			_stamp(CU,[10,49,48,18,89,39,53,85,10,68])
			_stamp(GOLD,[10,47,48,16,89,37,53,80,10,63])
			_stamp(FIRE,[10,47,48,16,89,37,51,65])
			_stamp(ASH,[51,65,63,30,84,21,89,37])
			_stamp(HI,[51,65,53,32,78,13,84,21])
			_line(Vector2(18,55),Vector2(47,67),IV,3.)
		"layup":
			for i in 3:
				var p:=Vector2(50,68-18*i)
				var u:=Vector2(42,19)
				var v:=Vector2(-42,19)
				var top:=p-(u+v)*.5
				_fill(INK,[top,top+u,top+u+v,top+v])
				for j in 7:
					var a:=top+u*(j+.5)/7.
					var d:=v
					if i==1:
						a=top+v*(j+.5)/7.
						d=u
					_line(a,a+d,GOLD if i==1 else AL,4.)
					if _fine:_line(a,a+d,IV,1.)
