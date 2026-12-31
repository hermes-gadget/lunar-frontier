extends RefCounted
## Station parts, on a common 48-unit plate. The field and selection
## colour belong to the surrounding folio.
const KEYS:=["core","spine","wing","radiator","rack","dock","lab","workshop",
	"gallery","farm","habitat","wheel","gantry"]
const ICE:=Color("edf2e9")
const AL:=Color("a4bbc1")
const TI:=Color("617d8c")
const INK:=Color("11202b")
const CO:=Color("345ea1")
const SKY:=Color("9ed9ec")
const MINT:=Color("8ee2bc")
const FIRE:=Color("ff7b32")
const GOLD:=Color("ffc483")
const SIDES:=[-1.,1.]
var _canvas:CanvasItem
var _centre:Vector2
var _k:float


static func draw(b,key:String,r:Rect2)->void:
	if key not in KEYS or not r.has_area():return
	var pen:=new()
	pen._canvas=b
	pen._centre=r.get_center()
	pen._k=minf(r.size.x,r.size.y)/48.
	pen._draw(key)


func _p(x:float,y:float)->Vector2:
	return _centre+Vector2(x-24.,y-24.)*_k


func _box(x:float,y:float,w:float,h:float,c:Color)->void:
	_canvas.draw_rect(Rect2(_p(x,y),Vector2(w,h)*_k),c)


func _dot(x:float,y:float,r:float,c:Color)->void:
	_canvas.draw_circle(_p(x,y),r*_k,c,true,-1.,true)


func _bar(a:float,b:float,x:float,y:float,w:float,c:Color)->void:
	_canvas.draw_line(_p(a,b),_p(x,y),c,maxf(.83,w*_k),true)


func _plate(x:float,y:float,w:float,h:float,d:float,c:Color)->void:
	_canvas.draw_colored_polygon(PackedVector2Array([
		_p(x+d,y),_p(x+w-d,y),_p(x+w,y+d),_p(x+w,y+h-d),
		_p(x+w-d,y+h),_p(x+d,y+h),_p(x,y+h-d),_p(x,y+d)]),c)


func _draw(key:String)->void:
	match key:
		"core":_core()
		"spine":_spine()
		"wing":_solar()
		"radiator":_radiator()
		"rack":_cargo()
		"dock":_dock()
		"lab":_optics()
		"workshop":_lathe()
		"gallery":_gallery()
		"farm":_garden()
		"habitat":_quarters()
		"wheel":_wheel()
		"gantry":_crane()


func _core()->void:
	_box(3,17,42,12,AL)
	_box(8,14,32,6,FIRE)
	for x:float in [3,34]:
		_box(x,8,11,10,SKY)
		_box(x+1,9,9,8,CO)
		_box(x+5,9,1.4,8,AL)
	_plate(11,11,26,30,5,ICE)
	_plate(17,4,14,10,3,AL)
	_box(17,10,14,4,FIRE)
	_dot(24,26,11,TI)
	_dot(24,26,8,INK)
	_dot(24,26,5,MINT)
	_dot(24,26,2.7,INK)


func _spine()->void:
	_box(5,17,38,14,AL)
	_box(17,5,14,38,ICE)
	for i in [3,40]:
		_box(i,15,5,18,TI)
		_box(15,i,18,5,TI)
		_box(i+1,15,2,18,FIRE)
		_box(15,i+1,18,2,FIRE)
	_plate(12,12,24,24,6,ICE)
	_plate(15,15,18,18,4,TI)
	_plate(18,18,12,12,3,INK)
	_box(23,18,2,12,AL)


func _solar()->void:
	_bar(4,30,44,18,5,AL)
	for i in 2:
		var x:=3.+23*i
		var y:=11.-6*i
		_box(x,y,19,31,ICE)
		_box(x+1.5,y+1.5,16,28,CO)
		for j in 3:_box(x+1,y+7.5+j*7,17,1.3,SKY)
		_box(x+9,y,1.4,31,AL)
	_dot(24,24,4,FIRE)
	_dot(24,24,1.7,GOLD)


func _radiator()->void:
	_bar(8,13,40,21,5,FIRE)
	_bar(7,28,39,36,5,TI)
	for i in 6:
		var x:=11.+5.8*i
		var y:=7.+1.42*i
		_bar(x,y,x-7,y+25,4.33,AL)
		_bar(x,y,x-6,y+21,2.64,ICE)
		_bar(x,y,x-1,y+4,3.76,GOLD)


func _cargo()->void:
	_box(4,7,40,34,TI)
	for i in 3:
		for j in 2:
			var x:=6.+12.3*i
			var y:=9.+15.6*j
			_box(x,y,11,14,INK)
			_box(x,y,10,12,FIRE if (i+j)%3==0 else ICE)
			_box(x+1,y+2,8,3,TI)
			_box(x+3,y+9,5,2,AL)
	for x in [3,41]:_box(x,5,4,38,AL)


func _dock()->void:
	_box(3,17,22,15,AL)
	for x in [4,11,18]:_box(x,14,4,21,ICE)
	_dot(30,24,16,TI)
	_dot(30,24,14,ICE)
	_dot(30,24,11,INK)
	_dot(30,24,8,AL)
	_box(29,16,2,16,INK)
	for s:float in SIDES:
		_box(27,22+14*s,6,4,FIRE)
		_dot(30+12*s,24,2,MINT)


func _optics()->void:
	_bar(13,37,35,11,16,AL)
	_bar(14,35,29,17,11,ICE)
	_bar(10,27,22,38,5,FIRE)
	_dot(33,14,11,TI)
	_dot(33,14,8,CO)
	_dot(31,12,5,SKY)
	_dot(29,10,2,ICE)
	_bar(3,44,13,34,3,MINT)


func _lathe()->void:
	_box(4,34,40,6,AL)
	_plate(4,9,15,25,3,ICE)
	_box(8,12,8,5,FIRE)
	_box(16,16,6,15,TI)
	_box(21,21,16,5,AL)
	_box(34,14,9,21,ICE)
	_box(29,18,6,12,FIRE)
	_box(23,29,6,6,TI)
	_dot(11,25,4,INK)
	_dot(11,25,2,MINT)


func _gallery()->void:
	_dot(24,25,19,ICE)
	_dot(24,25,16,CO)
	for s:float in SIDES:
		_bar(24,9,24+s*14,29,3,AL)
		_bar(24+s*14,29,24,38,3,SKY)
	_box(4,30,40,8,TI)
	_box(5,30,38,3,FIRE)
	_box(13,38,22,4,AL)
	_dot(24,23,4,SKY)


func _garden()->void:
	_box(6,32,36,7,AL)
	_box(10,38,28,5,TI)
	_box(15,34,18,3,SKY)
	for s:float in SIDES:
		var y:=12. if s>0. else 18.
		_bar(24,32,24+s*11,y,3,ICE)
		_dot(24+s*10,y,8,MINT)
		_bar(24+s*6,y+4,24+s*13,y-2,2,CO)
		_dot(24+s*16,30,2,FIRE)


func _quarters()->void:
	_plate(7,4,34,40,7,AL)
	_plate(10,6,28,36,5,INK)
	for y in [10,25]:
		_box(12,y,24,11,TI)
		_box(13,y+2,6,6,ICE)
		_box(21,y+1,14,7,SKY)
		_box(11,y+9,26,3,ICE)
		_box(27,y+9,7,3,FIRE)


func _wheel()->void:
	_dot(24,24,21,AL)
	_dot(24,24,17,ICE)
	_dot(24,24,14,INK)
	for j in 8:
		var radial:=Vector2.from_angle(j*PI*.25)
		var p:=Vector2(24,24)+radial*18.
		_bar(24,24,p.x,p.y,2,TI)
		_dot(p.x,p.y,2.3,FIRE if j%2 else SKY)
	_dot(24,24,6,ICE)
	_dot(24,24,3,INK)


func _crane()->void:
	for x in [6,35]:
		_box(x,9,7,32,TI)
		_box(x,10,3,31,ICE)
		_box(x-3,39,13,5,AL)
	_box(3,6,42,6,ICE)
	_box(15,5,16,10,FIRE)
	_bar(23,15,23,25,3,AL)
	_dot(23,28,6,GOLD)
	_dot(23,27,3,INK)
