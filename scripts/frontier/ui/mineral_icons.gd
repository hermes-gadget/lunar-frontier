extends RefCounted
## Hand samples seen through the visor and field desk. Same order as the
## two rows of original Blender studies in art/lithology/hand_samples.py.
const SHEET:=preload("res://assets/identity/hand_samples.png")
const INDEX:={"ore":0,"basalt":1,"silica":2,"ice":3,"ilmenite":4,"sulphur":5,"nickel":6,"zircon":7}
const TILE:=Vector2(256.,256.)

static func draw(canvas:Control,key:String,box:Rect2)->void:
	if key not in INDEX:return
	var index:int=INDEX[key]
	var uv:=Rect2(Vector2(index%4,index>>2)*TILE,TILE)
	var side:=Vector2.ONE*minf(box.size.x,box.size.y)
	canvas.draw_texture_rect_region(SHEET,Rect2(box.get_center()-side*.5,side),uv)
