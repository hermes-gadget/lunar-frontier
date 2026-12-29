extends RefCounted
## Match an operation panel to the installed equipment. Only the miner has
## these four service points. The hidden breaker gets its own rear elevation.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const FRONT:=preload("res://assets/plates/digger_front.png")
const REAR:=preload("res://assets/plates/digger_service.png")
const POINTS:=[Vector2(.391,.251),Vector2(.765,.276),Vector2(.165,.738),Vector2(.48,.606)]
const LINE:=Color("143744")
const MARK:=Color("ff712b")
const RIM:=Color("f8f5e9")
var plates:={}

static func part_names(m:Dictionary,output:String)->Array:
	match m.kind:
		"digger":return ["Ore hopper","Auger drive",output,"Rear breaker"]
		"bore":return ["Deposit","Drill drive",output,"Mains feed"]
		"press":return ["Feed throat","Dies",output,"Mains feed"]
		"smelter":return ["Intake","Furnace",output,"Mains feed"]
		"purifier":return ["Intake","Purifier",output,"Mains feed"]
		"assembler":return ["Input bins","Tool head",output,"Mains feed"]
		"electrolyser":return ["Intake","Cell stack","Outlet","Mains feed"]
		"cold":return ["Gas inlet","Chiller","Outlet","Mains feed"]
		_:return ["Intake","Drive",output,"Mains feed"]

static func power_needed(w:Node,m:Dictionary)->bool:
	if m.kind not in ["digger","bore"] or m.powered or not m.commissioned or not m.enabled or m.tripped:return false
	for line:Dictionary in w.net.links.values():
		if line.kind=="power" and (line.a==m.id or line.b==m.id):return false
	return true

static func _fit(rect:Rect2,pixels:Vector2)->Rect2:
	var size:=pixels*minf(rect.size.x/pixels.x,rect.size.y/pixels.y)
	return Rect2(rect.get_center()-size*.5,size)

static func _pointer(b,points:PackedVector2Array)->void:
	var tip:=points[-1]
	b.draw_polyline(points,RIM,7.,true)
	b.draw_polyline(points,LINE,3.5,true)
	b.draw_circle(tip,15.,LINE,true,-1.,true)
	b.draw_circle(tip,11.,RIM,true,-1.,true)
	b.draw_circle(tip,7.,MARK,true,-1.,true)

func draw(b,plate:Rect2,m:Dictionary,face:int,compact:bool)->void:
	var miner:bool=m.kind=="digger"
	var rear:=miner and face==3
	var tex:Texture2D
	if miner:
		tex=REAR if rear else FRONT
	else:
		if not plates.has(m.kind):
			var path:="res://assets/plates/"+str(m.kind)+".png"
			plates[m.kind]=load(path) if ResourceLoader.exists(path) else null
		tex=plates[m.kind]
	# Other equipment uses its own model or catalogue drawing, without
	# inheriting the moving dies, gauges and anchors of a sintering press.
	var inner:=plate.grow(-16.)
	if not tex:
		var side:=minf(288.,inner.size.y)
		D.Prints.draw(b,m.kind,Rect2(inner.get_center()-Vector2.ONE*side*.5,Vector2.ONE*side))
		return
	var dst:=_fit(inner,tex.get_size())
	b.draw_texture_rect(tex,dst,false)
	if not miner:return
	var tip:Vector2=dst.position+dst.size*POINTS[face]
	var left:=face%2==0
	var top:=face<2
	var x:=plate.position.x if left else plate.end.x
	if compact:
		var start:=Vector2(x,plate.get_center().y+(-69. if top else 61.))
		_pointer(b,PackedVector2Array([start,Vector2(tip.x+(-45. if left else 45.),start.y),tip]))
	else:
		var start:=Vector2(plate.position.x+(177. if left else 543.),plate.position.y-18. if top else plate.end.y+24.)
		_pointer(b,PackedVector2Array([start,Vector2(start.x,tip.y+(-56. if top else 56.)),tip]))
	if rear:
		var px:=roundi(34.*clampf(float(b.interface_scale),1.,1.25)) if compact else 22
		D.fit(b,plate.position+Vector2(18.,38. if compact else 26.),"REAR",px,180.,LINE,b.strong)
