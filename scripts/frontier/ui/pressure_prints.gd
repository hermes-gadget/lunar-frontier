extends "res://scripts/frontier/orbit/freight_prints.gd"

const ITEMS:=["skin","weld_ring","vessel","service_hatch","recirc","ward","filter_bank",
	"busbar","link_chip","spectrometer","cold_package","service_spine"]

func _cast_face(x:float,y:float,w:float,h:float,c:Color)->void:
	var p:=Vector2(x,y)
	var d:=minf(7.,minf(w,h)*.5)
	_fill(INK,_oct(p+Vector2(1,4),w,h,d))
	_fill(AL,_oct(p,w,h,d))
	_fill(c,_oct(p,w-2,h-2,d-1))
	_rect(x-w+d,y-h+1,2*(w-d),2,HI)

func _terminal(p:Vector2,r:float)->void:
	_dot(p,r,CU)
	_dot(p-Vector2.ONE,r*.86,GOLD)
	_dot(p,r*.45,INK)

func paint(key:String)->void:
	var mid:=Vector2(50,49)
	match key:
		"skin":
			# Exploded sandwich with the corrugated core exposed.
			for dy:int in [25,0]:
				var a:=Vector2(10,39+dy)
				var u:=Vector2(34,-25)
				var v:=Vector2(46,13)
				_fill(SHADE,[a,a+v,a+v+Vector2.DOWN*5,a+Vector2.DOWN*5])
				_fill(ASH if dy else IV,[a,a+u,a+u+v,a+v])
				_line(a,a+v,HI,2)
				if dy:
					for i in 7:
						var p:=a+v*i/7.
						_line(p,p+Vector2(4,-18),CU,4)
						_line(p+Vector2(4,-18),p+v/7.,GOLD,3)
					for i in 5:
						var p:=a+v+u*i/5.
						_line(p,p+Vector2(4,-19),FIRE,4)
				else:
					_line(a+v*.7,a+u+v*.7,FIRE,6)
					if _fine:
						for i in 8:_dot(a+v*.12+u*(i+.5)/8.,1.2,SHADE)
		"weld_ring":
			for i in 32:
				var a:=Vector2.from_angle(i*TAU/32.)*Vector2(1,.72)
				var b:=Vector2.from_angle((i+1)*TAU/32.)*Vector2(1,.72)
				var w:=41 if i<16 else 25
				var p:=mid+a*w
				var q:=mid+b*w
				_fill(SHADE,[p,q,q+Vector2.DOWN*9,p+Vector2.DOWN*9])
				_fill(IV if i%8 else FIRE,[mid+a*25,mid+b*25,mid+b*41,mid+a*41])
				_line(mid+a*29,mid+b*29,CU,2)
				if i%4==2:_dot(mid+a*35,3,INK)
		"vessel":
			_taper(50,68,26,84,12,AL)
			_turn(50,31,26,69,26,IV)
			_turn(50,16,11,31,26,ASH)
			for y:int in [31,65]:_turn(50,y,27,y+6,27,FIRE)
			_turn(50,10,13,17,13,SHADE)
			_oval(Vector2(50,10),13,3,GOLD)
			_rect(37,42,25,16,INK)
			_rect(40,45,9,10,SKY)
			if _fine:
				for i in 3:_rect(52,46+i*3,7,1,HI)
		"service_hatch":
			_cast_face(50,48,34,39,IV)
			_fill(SHADE,_oct(mid,26,29,9))
			for y:int in [25,63]:
				_rect(10,y,14,12,INK)
				_rect(11,y,11,7,GOLD)
			_dot(mid,22,FIRE)
			_dot(mid,16,NIGHT)
			for i in 3:_line(mid,mid+Vector2.UP.rotated(i*TAU/3.)*18,FIRE,5)
			_dot(mid,6,HI)
			_rect(77,39,12,21,CU)
			_rect(78,39,9,16,FIRE)
		"recirc":
			_cast_face(67,30,22,17,AL)
			_rect(74,22,16,14,NIGHT)
			_dot(Vector2(43,56),35,SHADE)
			_dot(Vector2(43,54),34,IV)
			var hub:=Vector2(43,54)
			_dot(hub,28,NIGHT)
			for i in 6:
				var a:=Vector2.from_angle(i*TAU/6.)
				_fill(SKY,[hub+a*4,hub+a*23,hub+a.rotated(.52)*26,hub+a.rotated(.7)*14])
			_dot(hub,9,FIRE)
			_dot(hub,4,IV)
		"ward":
			_cast_face(50,48,33,39,IV)
			_rect(25,16,50,41,GLASS)
			_rect(26,17,48,4,SKY)
			_rect(44,23,12,30,HI)
			_rect(35,32,30,12,HI)
			for y:int in [60,72]:
				_rect(25,y,50,10,ASH)
				_rect(39,y,22,4,INK)
				_rect(68,y,6,9,FIRE)
		"filter_bank":
			_cast_face(50,24,39,13,IV)
			for i in 8:_rect(17+i*6,17,4,11,SHADE)
			_rect(68,18,14,9,GLASS)
			_rect(15,36,70,44,GLASS)
			for x:int in [25,50,75]:
				_line(Vector2(x,40),Vector2(x,66),SKY,3)
				_fill(SKY,[Vector2(x-6,60),Vector2(x+6,60),Vector2(x,70)])
			for x:int in [12,80]:_rect(x,34,8,43,AL)
			_cast_face(50,79,41,7,IV)
		"busbar":
			_cast_face(50,48,32,26,GLASS)
			for i in 3:
				var y:=25+i*21
				_rect(12,y,76,15,CU)
				_rect(12,y,76,5,GOLD)
				for x:int in [17,83]:_terminal(Vector2(x,y+7),8)
				if _fine:
					for j in 5:_dot(Vector2(32+j*9,y+9),2,INK)
		"link_chip":
			for i in 6:
				var x:=20+i*11
				_rect(x,9,5,82,GOLD)
				_rect(9,x,82,5,GOLD)
			_cast_face(50,48,32,31,INK)
			_cast_face(50,47,21,20,CELL)
			for i in 3:_rect(36+i*10,50-i*7,6,10+i*7,SKY)
			_dot(Vector2(25,25),3,FIRE)
		"spectrometer":
			_cast_face(63,40,26,22,IV)
			_rect(56,24,26,23,NIGHT)
			for i in 5:_rect(58+i*5,29+i%3*4,4,16-i%3*4,[SKY,GLASS,IV,GOLD,FIRE][i])
			var lens:=Vector2(33,43)
			_dot(lens,24,AL)
			_dot(lens,20,INK)
			_dot(lens,14,GLASS)
			_dot(lens-Vector2(5,6),6,SKY)
			_rect(56,58,24,14,FIRE)
			_cast_face(60,77,21,9,SHADE)
			_rect(46,74,28,6,SKY)
		"cold_package":
			for x:int in [31,69]:
				_turn(x,65,16,80,9,AL)
				_turn(x,21,16,66,16,CELL)
				_oval(Vector2(x,21),16,6,IV)
				_turn(x,12,8,19,8,SHADE)
				for y:int in [27,55]:_turn(x,y,17,y+6,17,SKY)
			for y:int in [36,70]:_cast_face(50,y,39,6,IV)
			_rect(44,29,12,53,CU)
			_rect(46,29,5,50,GOLD)
		"service_spine":
			for y:int in [33,59]:
				_rect(15,y,70,9,AL)
				_rect(15,y,70,4,HI)
			for i in 5:
				var a:=Vector2(17+i*13,37+25*(i%2))
				_line(a,a+Vector2(13,25-50*(i%2)),ASH,5)
			for x:int in [16,84]:_cast_face(x,49,7,28,IV)
			for y:int in [24,71]:_rect(20,y,60,5,FIRE)
			_dot(mid,19,INK)
			_dot(mid,16,IV)
			_fill(GLASS,_oct(mid,11,11,5))
			_rect(43,45,14,4,SKY)
