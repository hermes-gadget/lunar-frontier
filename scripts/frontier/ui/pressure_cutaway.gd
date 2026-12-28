extends RefCounted
## Axonometric section. Slice the two near walls down to their sills,
## leaving the pressure rails, collars and the canopy outline in place.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const FIELD:=Color("182b33")
const EDGE:=Color("0e1d22")
const RIB:=Color("afc1c4")
const COPPER:=Color("ffb064")
const BLUE:=Color("96daff")
const GLASS:=Color("779faf")
const X:=Vector2(.84,.27)
const Z:=Vector2(-.54,.42)
const Y:=Vector2(0.,-.87)

var b
var origin:Vector3
var centre:Vector2
var scale:float
var rail:Color
var deck:Color

static func project(v:Vector3)->Vector2:
	return v.x*X+v.z*Z+v.y*Y

func point(v:Vector3)->Vector2:
	return centre+project(v-origin)*scale

func fit(r:Rect2,g)->void:
	origin=g.bounds.get_center()
	var extent:=Rect2()
	for i in 8:extent=extent.expand(project(g.bounds.get_endpoint(i)-origin))
	for marker in g.gaps+g.crossings:extent=extent.expand(project(marker-origin))
	scale=minf(r.size.x/maxf(.1,extent.size.x),r.size.y/maxf(.1,extent.size.y))
	centre=r.get_center()-extent.get_center()*scale

func _face(a:Vector2,x:Vector2,y:Vector2,tint:Color)->void:
	b.draw_colored_polygon(PackedVector2Array([a,a+x,a+x+y,a+y]),tint)

func _edge(a:Vector2,x:Vector2,y:Vector2,tint:Color,width:float)->void:
	b.draw_polyline(PackedVector2Array([a,a+x,a+x+y,a+y,a]),tint,width,true)

func _deck(box:AABB)->void:
	var a:=point(box.position)
	var x:=X*box.size.x*scale
	var z:=Z*box.size.z*scale
	var thickness:=Vector2.DOWN*clampf(.23*scale,3.,10.)
	_face(a+x,z,thickness,EDGE)
	_face(a+z,x,thickness,D.STEEL)
	_face(a,x,z,deck)
	_edge(a,x,z,EDGE,2.2)
	if minf(x.length(),z.length())>55.:
		_edge(a+.042*(x+z),x*.916,z*.916,Color("132c343f"),1.8)
		for corner in [a+x*.08+z*.08,a+x*.92+z*.08,a+x*.08+z*.92,a+x*.92+z*.92]:
			b.draw_circle(corner,1.85,D.STEEL,true,-1.,true)

func _panel(wall:Dictionary)->void:
	var a:=point(wall.a)
	var x:=point(wall.z)-a
	var y:Vector2=Y*scale*wall.height
	var height:=y.length()
	var detailed:=x.length()>55. and height>42.
	var gauge:=clampf(height*.048,2.,6.)
	if wall.front:
		# The cut is transparent, not a missing wall. Posts and continuous
		# double rails terminate at the actual ends of each panel.
		_face(a,x,y,Color("a1dfec0f"))
		_face(a,x,y*.105,Color("465a64ce"))
		b.line(a+y*.105,a+x+y*.105,RIB,gauge*.62)
	else:
		_face(a,x,y,Color("465f6a") if x.y>0 else Color("35515d"))
		if detailed:
			var inset:=a+x*.057+y*.15
			_face(inset,x*.886,y*.705,GLASS if wall.glass else Color("243c46"))
			_edge(inset,x*.886,y*.705,Color("8198a1"),1.8)
			var count:=clampi(roundi(x.length()/78.),1,5)
			for i in count:
				var cell:=inset+x*.886*i/count
				var length:=x*.886/count
				_face(cell+length*.045+y*.043,length*.91,y*.608,Color("8fc6d8") if wall.glass else Color("45616d"))
				if wall.glass:
					b.line(cell+length*.15+y*.09,cell+length*.58+y*.59,D.LIGHT,2.)
				else:
					b.line(cell+length*.18+y*.575,cell+length*.8+y*.575,Color("203c46"),2.)
					b.line(cell+length*.18+y*.527,cell+length*.8+y*.527,Color("28424c"),2.)
			b.line(a+x*.23+y*.9,a+x*.77+y*.9,D.LIGHT,gauge*.64)
	for p:Vector2 in [a,a+x]:
		b.line(p,p+y,EDGE,gauge*1.37)
		b.line(p,p+y,RIB,gauge*.64)
		if detailed:
			b.line(p+y*.71,p+y*.82,COPPER,gauge)
	for p:Vector2 in [a,a+y]:
		b.line(p,p+x,EDGE,gauge*1.65)
		b.line(p,p+x,rail,gauge*.66)

func _plant(box:AABB)->void:
	var a:=point(box.position)
	var x:=X*box.size.x*scale
	var z:=Z*box.size.z*scale
	var y:=Y*box.size.y*scale
	if y.length()<18.:
		b.draw_circle(point(box.get_center()),8.,EDGE)
		b.draw_circle(point(box.get_center()),5.,D.MINT)
		return
	_face(a+x,z,y,D.STEEL)
	_face(a+z,x,y,D.LIFT)
	_face(a+y,x,z,D.PAPER)
	_edge(a+x,z,y,EDGE,2.)
	_edge(a+z,x,y,EDGE,2.)
	_edge(a+y,x,z,EDGE,2.)
	var front:=a+z if box.size.x>=box.size.z else a+x
	var across:=x if box.size.x>=box.size.z else z
	var fan:=front+across*.5+y*.53
	var radius:=across.length()*.27
	b.draw_circle(fan,radius,EDGE,true,-1.,true)
	b.draw_circle(fan,radius*.8,RIB,false,1.8,true)
	for i in 4:
		var vane:=Vector2.RIGHT.rotated(i*PI*.5+.37)
		b.line(fan+vane*radius*.2,fan+vane*radius*.68,D.LIGHT,2.)
	b.line(front+y*.13+across*.16,front+y*.13+across*.84,D.MINT,3.)

static func aperture(h,door:Dictionary)->float:
	if door.kind in ["inner","outer"]:return h.state.get(door.id,{}).get(door.kind,0.)
	if door.kind=="collar":return 1. if h.accessible(door.id,door.slot) else 0.
	for slot in h.links.get(door.id,{}):
		if h.accessible(door.id,slot):return 1.
	return 0.

func _hatch(door:Dictionary,live:bool)->void:
	var foot:=point(door.pos)
	var x:=project(door.axis)*scale*1.94
	var y:=Y*scale*2.66
	var a:=foot-x*.5
	var fraction:=aperture(b.w.hab,door) if live else 0.
	var tint:=D.MINT if fraction>.95 else COPPER
	if x.length()<13.:
		b.draw_rect(Rect2(foot+y*.5-Vector2.ONE*7.,Vector2.ONE*14.),EDGE)
		b.draw_rect(Rect2(foot+y*.5-Vector2.ONE*5.,Vector2.ONE*10.),tint,false,3.)
		return
	_face(a,x,y,EDGE)
	_edge(a,x,y,EDGE,6.)
	_edge(a,x,y,tint,3.)
	if fraction<.999:
		var width:=.448*(1.-fraction)
		for u in [.05,.95-width]:_face(a+x*u+y*.045,x*width,y*.904,D.STEEL)
		if fraction<.1:b.line(foot+y*.19,foot+y*.83,RIB,2.)
	if x.length()>23.:
		b.line(a+x*.3+y*.88,a+x*.7+y*.88,tint,3.)
		for p:Vector2 in [a,a+x]:b.line(p+y*.38,p+y*.56,D.LIGHT,3.6)

func _opening(span:AABB)->void:
	var a:=point(span.position)
	var x:=project(span.size*Vector3(1.,0.,1.))*scale
	var y:=Y*scale*span.size.y
	_face(a,x,y,Color("ff7e384d"))
	if minf(x.length(),y.length())<22.:return
	for p:Vector2 in [a,a+y]:b.draw_dashed_line(p,p+x,COPPER,2.8,8.)
	for p:Vector2 in [a,a+x]:b.draw_dashed_line(p,p+y,COPPER,2.8,8.)

func _mark(p:Vector2,radius:float,marked:bool)->void:
	if marked:b.draw_circle(p,radius+6.,D.LIGHT,false,3.5,true)
	b.draw_circle(p,radius+2.6,EDGE,true,-1.,true)
	b.draw_circle(p,radius,COPPER,true,-1.,true)
	for signum:float in [-1.,1.]:
		var d:=Vector2(1.,signum)*radius*.46
		b.line(p-d,p+d,EDGE,radius*.25)

func draw(canvas,r:Rect2,g,live:bool,ready:bool,caption:String)->void:
	b=canvas
	rail=D.MINT if ready else D.LIGHT
	deck=Color("d9c5a7") if ready and g.module else Color("93bdb4") if ready else Color("79919a")
	var picture:=r.grow_individual(-26.,-23.,-26.,-65.)
	fit(picture,g)
	for box in g.floors:_deck(box)
	for wall in g.walls:
		if not wall.front:_panel(wall)
	for box in g.plants:_plant(box)
	for wall in g.walls:
		if wall.front:_panel(wall)
	# Canopy seams are dashed to distinguish them from a wall in section.
	for roof:AABB in g.roofs:
		var a:=point(roof.position)
		var x:=X*roof.size.x*scale
		var z:=Z*roof.size.z*scale
		for p in [a,a+z]:b.draw_dashed_line(p,p+x,Color("cee1e58b"),1.5,6.)
		for p in [a,a+x]:b.draw_dashed_line(p,p+z,Color("cee1e58b"),1.5,6.)
	for door in g.hatches:_hatch(door,live)
	for port in g.ports:
		var p:=point(port)
		b.draw_circle(p,12.,EDGE,true,-1.,true)
		b.draw_circle(p,8.,BLUE,false,3.8,true)
		b.draw_circle(p,2.7,D.LIGHT,true,-1.,true)
	for span in g.spans:_opening(span)
	var radius:=clampf(scale*.82,8.,17.)
	for at in g.gaps+g.crossings:_mark(point(at),radius,g.gaps.size()>1 and g.focus==at)
	var base:=Vector2(r.position.x+27.,r.end.y-21.)
	var north:=-Z.normalized()
	var tip:=base+north*29.
	b.line(base,tip,D.LIGHT,2.5)
	b.draw_colored_polygon(PackedVector2Array([tip+north*6.,tip-north*8.+north.orthogonal()*6.,tip-north*8.-north.orthogonal()*6.]),D.LIGHT)
	b.copy(base+Vector2(37.,-3.),"N",22,D.LIGHT,b.strong)
	D.fit(b,base+Vector2(75.,-5.),caption,24,r.size.x-114.,D.LIGHT,b.strong)
