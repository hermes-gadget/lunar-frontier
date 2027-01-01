extends "res://scripts/frontier/orbit/freight_prints.gd"

const ITEMS:=["bogie","winch","cab","flatbed","crawler_hull","tank_liner",
	"laid_foil","flight_tank","umbilical_bus","keel","saddle","docking_port"]


func _bar(x:float,y:float,u:float,v:float,c:Color,w:float)->void:
	_line(Vector2(x,y),Vector2(u,v),c,w)


func _hub(x:float,y:float,r:float)->void:
	var p:Vector2=Vector2(x,y)
	_dot(p,r,AL)
	_dot(p,r*.87,NIGHT)
	_dot(p,r*.62,SHADE)
	_dot(p,r*.38,IV)
	_dot(p,r*.21,CU)
	if _fine:
		for i in 6:_dot(p+Vector2.from_angle(i*TAU/6)*r*.5,r*.074,ASH)


func _pane(x:float,y:float,w:float,h:float)->void:
	var p:Vector2=Vector2(x,y)
	_fill(INK,_oct(p,w,h,4))
	_fill(GLASS,_oct(p,w-2,h-2,3))
	_bar(x-w+5,y-h+4,x+w-5,y-h+4,SKY,2)
	if _fine:_bar(x+3,y-h+5,x-3,y+h-4,AL,2)


func paint(key:String)->void:
	match key:
		"bogie":
			_oval(Vector2(50,25),23,7,IV)
			_rect(30,25,40,12,SHADE)
			for x:float in [27,73]:
				_hub(x,59,20)
				_rect(x-9,32,18,16,INK)
				for i in 3:_rect(x-8,33+5*i,16,3,FIRE)
			_rect(13,28,74,6,ASH)
			_fill(IV,_oct(Vector2(50,55),35,8,5))
			for x:float in [27,73]:_hub(x,57,10)
			_rect(42,50,16,9,CU)
			_rect(43,50,14,5,FIRE)
		"winch":
			_bar(49,45,49,78,GOLD,4)
			_dot(Vector2(49,82),9,ASH)
			_dot(Vector2(49,82),4,NIGHT)
			_rect(8,30,84,23,SHADE)
			_rect(9,32,82,6,AL)
			_rect(24,22,52,39,CU)
			for i in (12 if _fine else 6):
				var x:float=26+i*(4 if _fine else 8)
				_bar(x+3,23,x,59,FIRE,3 if _fine else 6)
				_bar(x,30,x,37,GOLD,3)
			for x:float in [23,77]:
				_oval(Vector2(x,41),9,28,IV)
				_oval(Vector2(x-2,41),6,24,SHADE)
				_dot(Vector2(x-2,41),5,AL)
		"cab":
			_fill(AL,_oct(Vector2(49,50),38,35,13))
			_fill(IV,_oct(Vector2(39,49),29,34,12))
			_rect(19,12,42,6,FIRE)
			_pane(39,39,25,16)
			_pane(77,39,8,14)
			_rect(11,60,56,8,FIRE)
			_rect(67,60,19,8,CU)
			for x:float in [21,56]:_dot(Vector2(x,64),4,HI)
			_rect(25,75,28,5,SHADE)
			_bar(37,25,37,53,INK,3)
		"flatbed":
			for x:float in [17,33,64,80]:_hub(x,64,9)
			_rect(8,46,83,13,SHADE)
			_rect(8,46,83,6,IV)
			for i in 5:
				var x:float=9+i*16
				_fill(AL if i%2 else ASH,[Vector2(x,46),Vector2(x+4,29),
					Vector2(x+20,29),Vector2(x+16,46)])
				_rect(x+3,54,9,3,INK)
			for x:float in [9,80]:
				_rect(x,39,9,14,FIRE)
				_rect(x+4,26,9,6,GOLD)
		"crawler_hull":
			_fill(ASH,_oct(Vector2(49,42),38,16,9))
			_fill(IV,_oct(Vector2(65,34),19,19,7))
			_pane(65,30,16,10)
			for i in 4:_rect(20+i*6,33,3,14,SHADE)
			_rect(9,49,82,8,FIRE)
			_fill(AL,_oct(Vector2(50,69),43,15,12))
			_fill(INK,_oct(Vector2(50,69),40,12,10))
			for i in 4:_hub(22+i*19,69,9)
		"tank_liner":
			_turn(50,62,34,81,20,CU)
			_turn(50,27,38,65,34,GOLD)
			for i in 5:_turn(50,29+i*7,39-i,33+i*7,38-i,FIRE)
			for c:Color in [HI,CU,INK,GLASS]:
				var d:int=[HI,CU,INK,GLASS].find(c)
				_oval(Vector2(50,27+d),39-d*3,14-d*2,c)
		"laid_foil":
			for i in 4:
				var p:Vector2=Vector2(8,38+i*9)
				var u:Vector2=Vector2(51,16)
				var v:Vector2=Vector2(33,-21)
				_fill([SHADE,AL,FIRE,HI][i],[p,p+v,p+u+v,p+u])
				_line(p,p+u,GOLD,2)
				_line(p+u,p+u+v,ASH,3)
				if i==3:
					for f:float in [.22,.31,.78]:_line(p+u*f,p+u*f+v,AL,3)
		"flight_tank":
			_rect(44,8,12,83,FIRE)
			_turn(50,14,10,27,24,ASH)
			_turn(50,26,24,73,24,HI)
			_taper(50,73,24,84,10,AL)
			for y:float in [25,65]:
				_turn(50,y,25,y+8,25,SHADE)
				_turn(50,y,26,y+5,26,FIRE)
			_rect(34,40,8,15,CELL)
			_rect(61,16,4,65,CU)
		"umbilical_bus":
			for i in 3:
				for j in 14:
					var p:Vector2=Vector2(49,51)
					var r:float=33-i*8
					_line(p+Vector2.from_angle(j*PI/14)*r,
						p+Vector2.from_angle((j+1)*PI/14)*r,[ASH,FIRE,SKY][i],6)
			for x:float in [24,74]:
				_rect(x-12,21,24,32,SHADE)
				for i in 3:_rect(x-8+i*6,13,4,11,GOLD)
				_rect(x-14,22,28,7,IV)
				for i in 3:_rect(x-10,34+i*6,20,3,AL)
			_rect(44,64,10,24,IV)
		"keel":
			for i in 4:
				var x:float=13+i*14
				_bar(x,53-i*9,x+16,80-i*9,ASH,5)
				if i<3:_bar(x+16,80-i*9,x+14,44-i*9,AL,4)
			_bar(11,54,72,15,IV,9)
			_bar(27,82,88,43,FIRE,9)
			for p:Vector2 in [Vector2(14,52),Vector2(85,45)]:_hub(p.x,p.y,8)
		"saddle":
			_rect(12,71,76,11,SHADE)
			for s:float in RAIL:
				var x:float=50+s*31
				_bar(x,28,x,74,AL,12)
				_bar(x,40,50,71,IV,12)
				_rect(x-9,19,18,19,FIRE)
				_hub(x,29,7)
			_oval(Vector2(50,69),17,8,CU)
			_oval(Vector2(50,66),17,6,GOLD)
		"docking_port":
			var p:Vector2=Vector2(50,50)
			_fill(SHADE,_oct(p,42,42,20))
			_dot(p,40,IV)
			_dot(p,33,FIRE)
			_dot(p,28,NIGHT)
			_dot(p,24,AL)
			_dot(p,21,INK)
			_rect(49,30,2,40,AL)
			for i in 12:
				var q:Vector2=p+Vector2.from_angle(i*TAU/12)*36
				_dot(q,4 if i%3==0 else 2,SHADE)
				if i%3==0:_dot(q,2.5,SKY)
