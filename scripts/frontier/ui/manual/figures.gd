extends RefCounted
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Ground:=preload("res://scripts/frontier/ui/ground_section.gd")
const Route:=preload("res://scripts/frontier/ui/route_sheet.gd")
const BLUE:=Color("296893")

static func binding(b,key:String)->String:
	var pad:bool=b.inputs.pad
	# Menu navigation is fixed. Field and scanner shortcuts follow the
	# active input profile on every redraw.
	match key:
		"tabs":return "LB RB" if pad else "Q E"
		"seams","stock":return b.inputs.scan_hint(key)
		"bar_edit":return "LS click" if pad else "H"
		"bar_name":return "Y" if pad else "R"
		"bar_clear":return "RS click" if pad else "Del"
		"search":return "Y" if pad else "/"
		"choose":return "A" if pad else "Enter"
		"secondary":return "X"
		"exit":return "B" if pad else "Esc"
		"rows":return "D-pad ↑↓" if pad else "↑ ↓"
		"adjust":return "D-pad ←→" if pad else "← →"
		"inventory":
			if pad and b.inputs.buttons.inventory<0:return b.inputs.hint("right")
	return b.inputs.hint(key)

static func choice(id:String,i:int)->String:
	return "figure/"+id+"/"+str(i)

## Figure coordinates are fractions of the usable page, with type sizes,
## line weights and fitting sizes in the same units as the rest of the desk.
static func at(r:Rect2,x:float,y:float)->Vector2:
	return r.position+r.size*Vector2(x,y)

static func square(center:Vector2,side:float)->Rect2:
	return Rect2(center-Vector2.ONE*side*.5,Vector2.ONE*side)

static func symbol(b,key:String,p:Vector2,side:float,ink:=D.INK)->void:
	D.Marks.draw(b,key,square(p,side),ink)

static func item(b,key:String,p:Vector2,side:float)->void:
	D.Parts.draw(b,key,square(p,side))

static func machine(b,key:String,p:Vector2,side:float,tint:=Color.WHITE)->void:
	D.Prints.draw(b,key,square(p,side),tint)

static func caption(b,p:Vector2,label:String,width:float,ink:=D.INK,px:=27)->void:
	D.fit(b,p,label,px,width,ink,D.TITLE,.5)

static func sequence(b,r:Rect2,entries:Array,connected:=true)->void:
	var width:=r.size.x/entries.size()
	var side:=minf(width*.69,r.size.y*.57)
	var previous:=Vector2.ZERO
	for i in entries.size():
		var entry:Array=entries[i]
		var at:=Vector2(r.position.x+width*(i+.5),r.position.y+r.size.y*.43)
		if i and connected:arrow(b,previous+Vector2.RIGHT*side*.45,at-Vector2.RIGHT*side*.45,D.GREEN)
		match entry[0]:
			"piece":machine(b,entry[1],at,side)
			"item":item(b,entry[1],at,side)
			_:symbol(b,entry[1],at,side*.6,D.NOTE)
		caption(b,Vector2(at.x,r.position.y+r.size.y*.84),entry[2],width-12.)
		previous=at

static func point(b,p:Vector2,ink:=D.ORANGE,radius:=8.)->void:
	b.draw_circle(p,radius+3.,D.LIGHT,true,-1.,true)
	b.draw_circle(p,radius,ink,true,-1.,true)

static func arrow(b,a:Vector2,z:Vector2,ink:=D.RED,weight:=3.3,dashed:=false)->void:
	var v:=a.direction_to(z)
	if dashed:b.draw_dashed_line(a,z,ink,weight,10.,true,true)
	else:b.line(a,z,ink,weight)
	b.chevron(z-v*8.,v,10.,ink,weight+1.)

static func elbow(b,p:Vector2,corner:Vector2,x:float,ink:=D.RED)->void:
	b.draw_polyline(PackedVector2Array([p,corner,Vector2(x,corner.y)]),ink,2.,true)
	point(b,p,ink,5.)

static func target(b,p:Vector2,radius:=16.,ink:=D.RED)->void:
	b.draw_circle(p,radius,ink,false,2.3,true)
	for i in 4:
		var dir:=Vector2.UP.rotated(i*PI*.5)
		b.line(p+dir*(radius-6.),p+dir*(radius+7.),ink,2.8)
	point(b,p,ink,4.5)

static func corners(b,r:Rect2,ink:=D.RED,len:=19.)->void:
	for x in [-1.,1.]:
		for y in [-1.,1.]:
			var p:=r.get_center()+r.size*Vector2(x,y)*.5
			b.draw_polyline(PackedVector2Array([p-Vector2.RIGHT*len*x,p,p-Vector2.DOWN*len*y]),ink,3.,true)

static func inspect(b,id:String,i:int,r:Rect2)->void:
	var key:=choice(id,i)+"/detail"
	b.area(r,key)
	if b.hovered==key:corners(b,r,D.ORANGE)

static func terminus(b,p:Vector2,ink:Color,output:=true)->void:
	b.draw_circle(p,15.,D.INK,true,-1.,true)
	b.draw_circle(p,11.,D.LIGHT,true,-1.,true)
	b.draw_circle(p,8.5,ink,true,-1.,true)
	if not output:b.draw_circle(p,4.6,D.LIGHT,true,-1.,true)

static func part_line(b,r:Rect2,key:String,count:int)->void:
	var h:=minf(125.,r.size.y-6.)
	var y:=r.get_center().y
	item(b,key,Vector2(r.position.x+h*.5,y),h)
	D.fit(b,Vector2(r.position.x+h+9.,y),b.w.item(key),24,r.size.x-h-88.,D.INK,b.strong)
	D.fit(b,Vector2(r.end.x-4.,y),"× %d"%count,29,71.,D.RED,D.TITLE,1.)
