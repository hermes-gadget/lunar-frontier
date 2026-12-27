extends RefCounted
## Orthographic tool profiles, independent of the terrain under the reticle.
## Each view has its own uniform scale. Witness lines dimension the actual cut.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const OPERATOR:=preload("res://assets/identity/field_operator.svg")
const ROCK:=Color("bfc1b8")
const SHALE:=Color("8e9994")

static func measure(b,a:Vector2,z:Vector2,label:String,accent:=false)->void:
	var ink:=D.RED if accent else D.NOTE
	var dir:=a.direction_to(z)
	var cap:=dir.orthogonal()*9.
	b.line(a,z,ink,1.8)
	for p in [a,z]:b.line(p-cap,p+cap,ink,2.)
	var center:=a.lerp(z,.5)
	var size:=Vector2(b.measure(label,25,D.TITLE)+16.,31.)
	if absf(dir.x)>.9 and a.distance_to(z)<size.x+16.:
		center.x=maxf(a.x,z.x)+size.x*.5+8.
	elif absf(dir.y)>.9 and a.distance_to(z)<size.y+8.:
		center.y=minf(a.y,z.y)-size.y*.5-5.
	b.draw_rect(Rect2(center-size*.5,size),D.PAPER)
	b.copy(center,label,25,ink,D.TITLE,.5)

static func _width(b,r:Rect2,a:float,z:float,metres:float,accent:bool)->void:
	var y:=r.end.y-23.
	for x in [a,z]:b.line(Vector2(x,y-20.),Vector2(x,y+8.),D.NOTE,1.5)
	measure(b,Vector2(a,y),Vector2(z,y),"%.1f m"%metres,accent)

static func _height(b,r:Rect2,a:float,z:float,metres:float,accent:bool)->void:
	var x:=r.end.x-37.
	measure(b,Vector2(x,a),Vector2(x,z),"%.1f m"%metres,accent)

static func shale(b,r:Rect2,left:float,right:float,span:=Vector2.ZERO)->void:
	# Broken bedding and small inclusions in the face of the cut. The
	# pattern stays fixed when this sheet is redrawn or the focus moves.
	var count:=ceili(r.size.x/15.)
	var surface:=PackedVector2Array()
	var step:=r.size.x/count
	for i in count+1:
		var stone:=sin(3.9*i)*2.+sin(1.3*i)*2.4+sin(.31*i)*3.
		var x:=r.position.x+i*step
		var f:=0. if span.x==span.y else clampf(inverse_lerp(span.x,span.y,x),0.,1.)
		surface.append(Vector2(x,lerpf(left,right,f)+stone))
	var body:=surface.duplicate()
	body.append(r.end)
	body.append(Vector2(r.position.x,r.end.y))
	b.draw_colored_polygon(body,ROCK)
	for layer:int in [3,2,1]:
		var trace:=PackedVector2Array()
		for i in count+1:
			var at:=surface[i]
			var proportion:=layer*.208+sin(i*.18+layer)*.051+sin(i*.82)*.019
			trace.append(Vector2(at.x,lerpf(at.y,r.end.y,proportion)))
		var edge:=trace.duplicate()
		edge.reverse()
		b.draw_colored_polygon(surface+edge,[D.FAINT,Color("b7b9ad"),Color("c7c8bc")][layer-1])
		b.draw_polyline(trace,SHALE,1.25,true)
	b.draw_polyline(surface,D.NOTE,2.8,true)
	for i in range(1,count,2):
		var p:=surface[i]
		var f:=fposmod(sin(i*3.75)*389.53,1.)
		var size:=minf(8.+sin(i*12.)*4.,(r.end.y-p.y)*.09)
		if size<2.:continue
		p.y=lerpf(p.y,r.end.y,.08+f*.84)
		_stone(b,p,size)
		b.line(p+Vector2(4.,-size),p+Vector2(9.,-size-1.),SHALE,1.8)

static func _stone(b,p:Vector2,size:float)->void:
	var a:=p+Vector2(-1.,.19)*size
	var n:=p+Vector2(-.29,-.5)*size
	var z:=p+Vector2(1.,.15)*size
	b.draw_colored_polygon(PackedVector2Array([a,n,p+Vector2(.61,-.41)*size,z,p+Vector2(.55,.36)*size]),SHALE)
	b.line(a,n,D.PAPER,1.4)

static func _hatch(b,shape:PackedVector2Array,fill:=false)->void:
	var ink:=D.GREEN if fill else D.RED
	var tint:=Color("b1cfbb") if fill else Color("e8b69c")
	b.draw_colored_polygon(shape,tint)
	var bounds:=Rect2(shape[0],Vector2.ZERO)
	for p in shape:bounds=bounds.expand(p)
	var start:=bounds.position.x-bounds.size.y+1.
	while start<bounds.end.x:
		var a:=Vector2(start,bounds.end.y if fill else bounds.position.y)
		var delta:=Vector2(1.,-1. if fill else 1.)*bounds.size.y
		var path:=PackedVector2Array([a,a+delta])
		for piece in Geometry2D.intersect_polyline_with_polygon(path,shape):
			if piece.size()>1:b.draw_polyline(piece,Color(ink,.59),1.7,true)
		start+=14.
	b.draw_polyline(shape+PackedVector2Array([shape[0]]),ink,2.45,true)

static func suit_figure(b,p:Vector2,h:float,aim:=false)->void:
	if h<12.:return
	var scale:=h/246.
	var source:=Rect2(384. if aim else 0.,0.,384.,512.)
	var target:=Rect2(p-Vector2(78.,251.)*scale,Vector2(192.,256.)*scale)
	b.draw_texture_rect_region(OPERATOR,target,source)

static func _round(b,r:Rect2,diameter:float,fill:bool)->void:
	var body:=r.grow_individual(0,-8.,0,-56.)
	var suit:float=b.w.actor.HEADROOM
	var side:=maxf(suit,diameter*.5)
	var scale:=minf(body.size.x*.378/diameter,(body.size.y-53.)/(side+diameter*.5))
	var p:=Vector2(body.get_center().x,body.get_center().y+(side-diameter*.5)*scale*.5)
	var radius:=diameter*.5*scale
	var operator:=Vector2(body.position.x+body.size.x*.176,p.y)
	var aim:=operator+Vector2(103.,-120.)*(suit*scale/246.)
	var tone:=D.GREEN if fill else D.RED
	shale(b,body,p.y,p.y)
	for i in [4,6,24,26]:
		_stone(b,Vector2(lerpf(body.position.x,body.end.x,i/30.),p.y-5.),8.+fposmod(i*9.,11.))
	var arc:=PackedVector2Array()
	for i in 55:
		var unit:=Vector2.from_angle(PI*i/54.)
		arc.append(p+Vector2(unit.x,-unit.y if fill else unit.y)*radius)
	_hatch(b,arc,fill)
	for i in 27:
		var a:=PI*i/27.+(0. if fill else PI)
		b.draw_arc(p,radius,a,a+.072,5,D.NOTE,1.85,true)
	b.draw_dashed_line(aim,p,D.RED,2.,10.,true,true)
	suit_figure(b,operator,suit*scale,true)
	b.draw_circle(p,10.,D.LIGHT,true,-1.,true)
	b.draw_circle(p,6.,D.ORANGE,true,-1.,true)
	var target:=p+Vector2(.48,-.4 if fill else .4)*radius
	var label:=Vector2(body.end.x-12.,p.y-radius*.59)
	var bend:=Vector2(p.x+radius+32.,label.y)
	b.line(target,bend,tone,2.)
	b.line(bend,label,tone,2.)
	b.draw_circle(target,5.,tone,true,-1.,true)
	D.fit(b,label-Vector2.DOWN*24.,"New ground" if fill else "Loose spoil",27,label.x-bend.x,tone,D.TITLE,1.)
	_width(b,r,p.x-radius,p.x+radius,diameter,true)

static func _opening(b,r:Rect2,size:Vector3,key:String)->void:
	var plate:=r.grow_individual(0,-54.,-82.,-54.)
	var ratio:=minf((plate.size.x-54.)/size.x,(plate.size.y-79.)/size.y)
	var dims:=Vector2(size.x,size.y)*ratio
	var rect:=Rect2(plate.get_center()-dims*.5+Vector2.DOWN*10.,dims)
	shale(b,plate,plate.position.y+12.,plate.position.y+12.)
	b.draw_rect(rect,D.DARK)
	b.draw_rect(rect,D.INK,false,3.)
	var suit:float=b.w.actor.HEADROOM*ratio
	if suit<rect.size.y and suit*.56<rect.size.x:
		suit_figure(b,Vector2(rect.get_center().x,rect.end.y-1.),suit)
	b.line(Vector2(rect.position.x,rect.end.y),rect.end,D.ORANGE,4.)
	_width(b,r,rect.position.x,rect.end.x,size.x,key=="width")
	_height(b,r,rect.position.y,rect.end.y,size.y,key=="height")

static func _plan(b,r:Rect2,size:Vector3,key:String)->void:
	var plate:=r.grow_individual(-5.,-56.,-80.,-51.)
	var ratio:=minf(plate.size.x/size.x,plate.size.y/size.z)
	var dims:=Vector2(size.x,size.z)*ratio
	var rect:=Rect2(plate.get_center()-dims*.5,dims)
	b.draw_rect(rect,Color("bdd1c3"))
	b.draw_rect(Rect2(rect.position,Vector2(dims.x,dims.y*.5)),Color("e6c3b1"))
	D.rule(b,Vector2(rect.position.x,rect.get_center().y),dims.x,D.NOTE,1.5)
	b.draw_rect(rect,D.INK,false,2.)
	if rect.size.x>60. and rect.size.y>60.:
		for i in 4:
			var at:=rect.position+Vector2(dims.x if i%2 else 0.,dims.y if i>=2 else 0.)
			var dx:=Vector2.RIGHT*(1. if i%2==0 else -1.)
			var dy:=Vector2.DOWN*(1. if i<2 else -1.)
			b.draw_polyline(PackedVector2Array([at+dx*21.,at,at+dy*21.]),D.INK,5.,true)
		var middle:=rect.get_center()
		b.draw_dashed_line(middle-Vector2.DOWN*dims.y*.5,middle+Vector2.DOWN*dims.y*.5,D.NOTE,1.6,8.)
		b.draw_circle(middle,7.,D.ORANGE,true,-1.,true)
		if dims.x>99. and dims.y>108.:
			for side:float in [-1.,1.]:
				var at:=middle+Vector2.DOWN*dims.y*.25*side
				var ink:=D.RED if side<0. else D.GREEN
				var offset:=Vector2.RIGHT*minf(dims.x*.28,54.)
				b.copy(at+offset,"Cut" if side<0. else "Fill",24,ink,D.TITLE,.5)
				b.chevron(at-offset,Vector2.UP,7.,ink,2.5)
	_width(b,r,rect.position.x,rect.end.x,size.x,key=="width")
	_height(b,r,rect.position.y,rect.end.y,size.z,key=="length")

static func _profile(b,r:Rect2,size:Vector3,slope:float,grade:bool,key:String,course:Dictionary)->void:
	var body:=r.grow_individual(0,-51.,0,-55.)
	var drive:=not course.is_empty()
	var strokes:int=course.get("count",1)
	var level:float=course.get("lift",0)*.25
	# Keep a fixed datum for the skid. Floor adjustments move the profile
	# against it instead of recentring the cut at every quarter-metre step.
	if drive:body=body.grow_individual(-74.,0,0,0)
	var envelope:=size.y*(2. if grade else 1.)+absf(slope)*size.z
	if drive:envelope+=3.
	var scale:=minf((body.size.x-83.)/size.z,(body.size.y-68.)/envelope)
	var half:=size.z*scale*.5
	var rise:=size.y*scale
	var mid:=body.get_center()+Vector2.DOWN*(12.-level*scale+(0. if grade else rise*.5))
	var a:=mid+Vector2(-half,half*slope)
	var z:=mid+Vector2(half,-half*slope)
	if grade:
		var lift:=minf(rise*.68,half*.57)
		shale(b,body,a.y+lift,z.y-lift,Vector2(a.x,z.x))
		var ink:=D.RED if key=="height" else D.NOTE
		for dir:float in [-1.,1.]:
			var edge:=a if dir<0. else z
			var crown:=edge-Vector2.DOWN*dir*lift
			if absf(edge.y-crown.y)>1.:
				_hatch(b,PackedVector2Array([edge,crown,mid]),crown.y>edge.y)
			var reach:=Vector2.UP*dir*rise
			b.draw_dashed_line(edge,edge+reach,ink,1.6,6.)
			b.line(edge+reach-Vector2.RIGHT*10.,edge+reach+Vector2.RIGHT*10.,ink,2.)
	else:
		var roof:=Vector2.UP*rise
		var y:=minf(a.y,z.y)-rise-24.
		shale(b,body,y,y)
		_hatch(b,PackedVector2Array([a,z,z+roof,a+roof]))
		if half>55. and rise>53.:
			var start:=a.lerp(z,.15)+roof*.5
			var end:=a.lerp(z,.85)+roof*.5
			var axis:=start.direction_to(end)
			b.line(start,end,D.PAPER,8.)
			b.line(start,end,D.RED,3.)
			b.draw_circle(start,6.,D.RED,true,-1.,true)
			b.chevron(end-axis*6.,axis,11.,D.PAPER,8.)
			b.chevron(end-axis*6.,axis,11.,D.RED,3.5)
	for i in range(1,strokes):
		var p:=a.lerp(z,float(i)/strokes)
		if grade:b.line(p-Vector2.DOWN*7.,p+Vector2.DOWN*7.,D.NOTE,2.)
		else:b.line(p,p+Vector2.UP*rise,D.RED,1.6)
	if drive:
		var datum:=Vector2(r.position.x+4.,a.y+level*scale)
		var ink:=D.RED if key=="lift" else D.NOTE
		b.copy(datum-Vector2.DOWN*22.,"Skid",22,ink,b.strong)
		D.rule(b,datum,58.,ink,3.)
		b.draw_dashed_line(datum+Vector2.RIGHT*58.,Vector2(a.x,datum.y),ink,1.7,6.)
		if not is_zero_approx(level):b.line(Vector2(a.x,datum.y),a,ink,2.)
	b.line(a,z,D.INK,4.)
	for point in [a,z]:
		b.draw_circle(point,6.,D.LIGHT,true,-1.,true)
		b.draw_circle(point,4.,D.ORANGE,true,-1.,true)
	_width(b,r,a.x,z.x,size.z,key in ["length","count"])

static func draw(b,r:Rect2,mode:String,size:Vector3,slope:float,key:String,course:Dictionary={})->void:
	if mode in ["dig","fill"]:
		_round(b,r,size.x,mode=="fill")
		return
	var grade:=mode=="grade"
	var width:=floorf(r.size.x*.57)
	var left:=Rect2(r.position,Vector2(width,r.size.y))
	var right:=r.grow_individual(-width-35.,0,0,0)
	var name:="Pad section" if grade else "Tunnel section"
	var delta:=size.z*slope
	var caption:="Level" if is_zero_approx(delta) else ("Rises %.2f m" if delta>0. else "Drops %.2f m")%absf(delta)
	var labels:=r.position+Vector2.DOWN*21.
	b.copy(labels,name,26,D.INK,D.TITLE)
	var status:=Vector2(left.end.x-33.,labels.y)
	D.fit(b,status,caption,23,width*.56,D.RED if key=="grade" else D.NOTE,b.strong,1.)
	b.chevron(status+Vector2.RIGHT*21.,Vector2.RIGHT,7.,D.ORANGE,3.)
	b.copy(Vector2(right.position.x,labels.y),"Footprint" if grade else "End view",26,D.INK,D.TITLE)
	_profile(b,left,size,slope,grade,key,course)
	if grade:_plan(b,right,size,key)
	else:_opening(b,right,size,key)

static func index(b,p:Vector2,mode:String)->void:
	# Match the profile, orientation and ink on the facing page, even at
	# the smallest index size. Cut and fill also have opposite silhouettes.
	var left:=p-Vector2.RIGHT*45.
	var right:=p+Vector2.RIGHT*45.
	var base:=Vector2.DOWN*29.
	var incline:=Vector2.DOWN*20. if mode=="grade" else Vector2.ZERO
	var top:=Vector2.UP*22. if mode=="tunnel" else Vector2.ZERO
	b.draw_colored_polygon(PackedVector2Array([left+incline+top,right-incline+top,right+base,left+base]),D.STEEL)
	b.line(left+incline+top,right-incline+top,D.SILVER,2.)
	if mode=="grade":
		b.draw_colored_polygon(PackedVector2Array([left,left+incline,p]),D.MINT)
		b.draw_colored_polygon(PackedVector2Array([p,right-incline,right]),D.ORANGE)
		b.line(left,right,D.LIGHT,3.)
	elif mode=="tunnel":
		var cut:=Rect2(p-Vector2(29.,11.),Vector2(58.,33.))
		b.draw_rect(cut,D.DARK)
		b.draw_rect(cut,D.SILVER,false,2.)
		D.rule(b,Vector2(cut.position.x,cut.end.y-3.),cut.size.x,D.ORANGE,4.)
		b.chevron(cut.get_center(),Vector2.RIGHT,7.,D.LIGHT,2.7)
	else:
		var fill:=mode=="fill"
		var arc:=PackedVector2Array()
		for i in 21:
			var t:=i*PI/20.
			arc.append(p+Vector2(cos(t),sin(t)*(-1. if fill else 1.))*25.)
		b.draw_colored_polygon(arc,D.MINT if fill else D.ORANGE)
		b.draw_polyline(arc,D.LIGHT,2.,true)
		if not fill:b.draw_arc(p,25.,PI,TAU,24,D.SILVER,1.4,true)
