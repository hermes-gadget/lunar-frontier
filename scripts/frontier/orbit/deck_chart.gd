extends RefCounted
## Station coordinates in plan. The receiving collar is always below the
## core. A quarter turn about +Y turns a module's +Z shoe toward +X.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const YARD:=["wing","radiator","workshop","rack","gantry"]
const GRID:=Color("34484f")
const HULL:=Color("aebfc1")
const AQUA:=Color("83dce3")
const AMBER:=Color("ffbd6e")
const BAD:=Color("ff8769")
const PITCH:=12.

static func _point(cell:Vector3i)->Vector2:
	return Vector2(cell.x,cell.z)

static func _size(kind:String)->Vector2:
	return Vector2(7.,1.) if kind=="wheel" else Vector2.ONE

static func _box(p:Vector2,size:Vector2)->Rect2:
	return Rect2(p-size*.5,size)

static func _compass(b,p:Vector2)->void:
	b.draw_arc(p,15.,0.,TAU,48,D.STEEL,1.6,true)
	b.draw_line(p+Vector2.LEFT*19.,p+Vector2.RIGHT*19.,D.SILVER,1.6,true)
	b.draw_colored_polygon(PackedVector2Array([p+Vector2(0,-18),p+Vector2(-6,5),p,p+Vector2(6,5)]),D.LIGHT)
	b.draw_colored_polygon(PackedVector2Array([p+Vector2(0,15),p+Vector2(-6,5),p+Vector2(6,5)]),D.STEEL)
	b.draw_polyline(PackedVector2Array([p+Vector2(-5,-26),p+Vector2(-5,-38),p+Vector2(5,-26),p+Vector2(5,-38)]),D.LIGHT,2.4,true)

static func _grid(b,r:Rect2,origin:Vector2,s:float)->void:
	var step:=s
	while step<23.:step*=2.
	var p:=r.position+Vector2(fposmod(origin.x-r.position.x-step*.5,step),fposmod(origin.y-r.position.y-step*.5,step))
	var x:=p.x
	while x<r.end.x:
		b.draw_line(Vector2(x,r.position.y),Vector2(x,r.end.y),GRID,1.)
		x+=step
	var y:=p.y
	while y<r.end.y:
		b.draw_line(Vector2(r.position.x,y),Vector2(r.end.x,y),GRID,1.)
		y+=step
	b.draw_rect(r,D.STEEL,false,1.)

# Octagonal pressure hull and recessed service passages.
static func _hull(b,p:Vector2,h:float,col:Color)->void:
	var path:=PackedVector2Array()
	for v:Vector2 in [Vector2(.63,-1),Vector2(1,-.63),Vector2(1,.63),Vector2(.63,1),Vector2(-.63,1),Vector2(-1,.63),Vector2(-1,-.63),Vector2(-.63,-1)]:
		path.append(p+v*h)
	b.draw_colored_polygon(path,col)

static func _ring(b,p:Vector2,s:float,col:Color)->void:
	# Looking perpendicular to the axle, the 84 m drum projects to a
	# band. Leave the central throat visible between the four quadrants.
	b.draw_rect(_box(p,Vector2(s*7.,maxf(2.,s*.52))),col)
	if s<6.:return
	b.draw_rect(_box(p,Vector2(s*6.86,s*.38)),D.LIFT)
	var ribs:=clampi(floori(s*.42),4,24)
	for side:float in [-1.,1.]:
		for i in ribs:
			var x:=side*s*(.42+(i+.5)*3./ribs)
			b.draw_rect(_box(p+Vector2.RIGHT*x,Vector2(s*2.4/ribs,s*.25)),col if i%4 else D.LIGHT)
		b.draw_rect(_box(p+Vector2.RIGHT*(3.41*s*side),Vector2(.18*s,.62*s)),D.SILVER)
	_hull(b,p,s*.395,col)
	_hull(b,p,s*.245,D.DARK)

static func _unit(b,p:Vector2,s:float,kind:String,yaw:int)->void:
	var face:=Vector2.DOWN.rotated(-yaw*PI*.5)
	var across:=Vector2(face.y,-face.x)
	var col:Color=D.MINT if kind in ["farm","habitat"] else AQUA if kind in ["lab","gallery","dock","core"] else HULL
	if kind=="wheel":
		_ring(b,p,s,D.MINT)
		return
	if s<10.:
		b.draw_rect(_box(p,Vector2.ONE*maxf(2.,s*.78)),col)
		return
	if kind in YARD:
		b.draw_line(p-face*s*.36,p+face*s*.5,HULL,s*.15)
		for side:float in [-1.,1.]:
			var mid:=p+across*(side*s*.23)
			var tint:Color=AQUA if kind=="wing" else AMBER if kind=="workshop" else HULL
			b.draw_line(mid-face*s*.39,mid+face*s*.36,tint,s*.29)
			if s>22.:
				for i in 3:
					var a:=mid+face*((i-1)*s*.18)
					b.draw_line(a-across*s*.145,a+across*s*.145,D.STEEL,1.65)
		return
	_hull(b,p,s*(.32 if kind=="spine" else .419),col)
	if s<20.:return
	_hull(b,p,s*.27,D.LIFT)
	if kind in ["lab","gallery","dock","core"]:
		b.draw_circle(p,s*.16,col,true,-1.,true)
		if kind=="core":b.draw_circle(p,s*.079,D.DARK,true,-1.,true)
	elif kind in ["habitat","farm"]:
		for side:float in [-1.,1.]:
			var a:=p+across*(side*s*.103)
			b.draw_line(a-face*s*.16,a+face*s*.16,col,s*.092)
	else:
		for v:Vector2 in [face,across]:
			b.draw_line(p-v*s*.22,p+v*s*.22,col,s*.12)

static func _selection(b,p:Vector2,s:float,kind:String)->void:
	var half:=_size(kind)*s*.5
	half=Vector2(maxf(10.,half.x),maxf(10.,half.y))
	var arm:=clampf(s*.16,5.,14.)
	for v:Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
		var a:=p+half*v
		var path:=PackedVector2Array([a-Vector2(v.x*arm,0),a,a-Vector2(0,v.y*arm)])
		b.draw_polyline(path,D.DARK,6.,true)
		b.draw_polyline(path,D.FOCUS,3.,true)

static func _proposal(b,p:Vector2,s:float,kind:String,blocked:bool)->void:
	var col:Color=BAD if blocked else D.MINT
	var size:=_size(kind)*s*.94
	size=Vector2(maxf(18.,size.x),maxf(18.,size.y))
	var box:=_box(p,size)
	b.draw_rect(box,Color(col,.17))
	b.draw_rect(box,D.DARK,false,5.)
	b.draw_rect(box,col,false,2.6)
	# The badge sits clear of the player even on an occupied cell.
	var badge:=Vector2(box.end.x,box.position.y)
	b.draw_circle(badge,13.,D.DARK,true,-1.,true)
	b.draw_circle(badge,10.8,col,true,-1.,true)
	if blocked:
		for side:float in [-1.,1.]:
			var slash:=Vector2(5,side*5.)
			b.draw_line(badge-slash,badge+slash,D.DARK,3.1,true)
	else:
		b.draw_polyline(PackedVector2Array([badge+Vector2(-6,0),badge+Vector2(-2,4),badge+Vector2(6,-5)]),D.DARK,3.1,true)

static func draw(b,r:Rect2,modules:Dictionary,selected:int,position:Vector3,target:Vector3i,kind:String,issue:String)->void:
	if r.size.x<140. or r.size.y<96.:return
	b.draw_rect(r,D.DARK)
	_compass(b,r.position+Vector2(31,55))
	var area:=r.grow_individual(-60.,-5.,-6.,-5.)
	# Frame in cell units, allowing a half cell below the fixed dock.
	# All strokes and markers stay inside the inset without changing the
	# parent CanvasItem's transform, scissor or clip_children setting.
	var bounds:=Rect2(-.5,-.5,1.,1.54)
	var occupied:={}
	for part:Dictionary in modules.values():
		var cell:=_point(part.cell)
		occupied[cell]=part
		bounds=bounds.merge(_box(cell,_size(part.kind)))
	var person:=Vector2(position.x,position.z)/PITCH if position.is_finite() else Vector2.ZERO
	bounds=bounds.expand(person)
	var goal:=_point(target)
	if kind:bounds=bounds.merge(_box(goal,_size(kind)))
	var spare:=area.size-Vector2.ONE*52.
	var s:=minf(104.,minf(spare.x/bounds.size.x,spare.y/bounds.size.y))
	var origin:=area.get_center()-bounds.get_center()*s
	_grid(b,area.grow(-1.),origin,s)
	for c:Vector2 in occupied:
		var part:Dictionary=occupied[c]
		if part.kind in YARD:continue
		for v:Vector2 in [Vector2.RIGHT,Vector2.DOWN]:
			if occupied.has(c+v) and occupied[c+v].kind not in YARD:
				b.draw_line(origin+c*s,origin+(c+v)*s,D.STEEL,maxf(2.,s*.32))
				b.draw_line(origin+c*s,origin+(c+v)*s,HULL,maxf(1.,s*.16))
	# Fixed receiving throat and paired amber landing lights toward +Z.
	var throat:=origin+Vector2.DOWN*s*.52
	b.draw_line(origin,throat,HULL,maxf(3.,s*.24))
	var breadth:=maxf(5.,s*.2)
	b.draw_line(throat-Vector2.RIGHT*breadth,throat+Vector2.RIGHT*breadth,AMBER,maxf(2.,s*.073))
	for side:float in [-1.,1.]:
		b.draw_circle(throat+Vector2(side*breadth,maxf(5.,s*.137)),2.5,AMBER,true,-1.,true)
	for c:Vector2 in occupied:
		var part:Dictionary=occupied[c]
		_unit(b,origin+c*s,s,part.kind,part.yaw)
	if modules.has(selected):
		var choice:Dictionary=modules[selected]
		_selection(b,origin+_point(choice.cell)*s,s,choice.kind)
	if kind:_proposal(b,origin+goal*s,s,kind,not issue.is_empty())
	var here:=origin+person*s
	b.draw_circle(here,8.7,D.DARK,true,-1.,true)
	b.draw_circle(here,6.1,AMBER,true,-1.,true)
	b.draw_circle(here,2.5,D.LIGHT,true,-1.,true)
