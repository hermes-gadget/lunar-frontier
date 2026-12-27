extends RefCounted
## Draw in metres about the unshifted aim point. The red target moves on
## the grid while the old outline stays put, even for an off-centre anchor.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Ground:=preload("res://scripts/frontier/ui/ground_section.gd")

static func _box(r:Rect2)->PackedVector2Array:
	return PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)])

static func _earth(kit,section:bool)->Dictionary:
	var dims:Vector3=kit.size_m
	if kit.kind in ["dig","fill"]:
		var disc:=PackedVector2Array()
		for i in 64:disc.append(Vector2.from_angle(TAU*i/64.)*dims.x*.5)
		return {"outlines":[disc]}
	# Projector._earth_preview aims .75 m inside the tunnel entrance.
	var shift:=dims.z*.5-.75 if kit.kind=="tunnel" else 0.
	if not section:
		var forward:=Vector2.UP.rotated(-kit.yaw*PI*.5).round()
		var side:=forward.orthogonal().abs()
		var span:=forward.abs()*dims.z+side*dims.x
		var center:=forward*shift
		var axis:=forward*dims.z*.4
		return {"outlines":[_box(Rect2(center-span*.5,span))],"bed":PackedVector2Array([center-axis,center+axis])}
	var run:=Vector2(dims.z*.5,-dims.z*.5*kit.slope)
	var a:=Vector2.RIGHT*shift-run
	var z:=Vector2.RIGHT*shift+run
	var high:=Vector2.UP*dims.y
	var low:=-high if kit.kind=="grade" else Vector2.ZERO
	return {"outlines":[PackedVector2Array([a+high,z+high,z+low,a+low])],"bed":PackedVector2Array([a,z])}

static func _pieces(w,section:bool)->Dictionary:
	var kit=w.work
	var parts:=[{"kind":kit.kind,"pos":Vector3.ZERO,"yaw":kit.yaw}]
	if kit.tool=="stamp":parts=w.works.stamp(kit.plan_index,Vector3.ZERO,kit.yaw).parts
	var outlines:=[]
	for piece in parts:
		var body:AABB=w.works.box(piece)
		var p:=Vector2(body.position.x,-body.end.y if section else body.position.z)
		var size:=Vector2(body.size.x,body.size.y if section else body.size.z)
		outlines.append(_box(Rect2(p,size)))
	return {"outlines":outlines}

static func _paper(b,r:Rect2,aim:Vector2,section:bool,quantum:float)->void:
	var first:=aim-((aim-r.position)/26.).floor()*26.
	for i in ceili(r.size.x/26.):
		var x:=first.x+i*26.
		if x<=r.end.x:b.line(Vector2(x,r.position.y),Vector2(x,r.end.y),D.FAINT,1.4)
	for i in ceili(r.size.y/26.):
		var y:=first.y+i*26.
		if y<=r.end.y:D.rule(b,Vector2(r.position.x,y),r.size.x,D.FAINT)
	b.line(Vector2(aim.x,r.position.y),Vector2(aim.x,r.end.y),D.RULE,1.6)
	D.rule(b,Vector2(r.position.x,aim.y),r.size.x,D.RULE,1.6)
	if section:b.copy(Vector2(r.end.x-18.,aim.y-19.),"0 m",21,D.NOTE,b.strong,1.)
	else:
		b.copy(Vector2(aim.x,r.position.y+18.),"N",21,D.NOTE,b.strong,.5)
		b.copy(Vector2(r.end.x-18.,aim.y),"E",21,D.NOTE,b.strong,.5)
	var east:bool=not section and aim.x<r.position.x+r.size.x*.3
	var legend:=Vector2(r.end.x-14. if east else r.position.x+14.,r.position.y+20.)
	b.copy(legend,"%.2f m / div"%quantum,20,D.NOTE,null,1. if east else 0.)

static func draw(b,panel:Rect2,section:bool,delta:Vector2)->void:
	var kit=b.w.work
	# A saved assembly can have many pieces. Build its outline once for
	# the current row and invalidate it on the ordinary settings rebuild.
	var e:Dictionary=b.current()
	if not e.has("_plot"):
		e._plot=_earth(kit,section) if kit.tool=="earth" else _pieces(b.w,section)
		e._plot.bounds=Rect2(e._plot.outlines[0][0],Vector2.ZERO)
		for path in e._plot.outlines:
			for point in path:e._plot.bounds=e._plot.bounds.expand(point)
	var plot:Dictionary=e._plot
	var area:Rect2=plot.bounds
	var bounds:=area.expand(Vector2.ZERO)
	var extent:=bounds.size*.5+delta.abs()
	var quantum:=.25
	while extent.x*26./quantum>panel.size.x*.34 or extent.y*26./quantum>panel.size.y*.31:
		quantum*=2.
	var scale:=26./quantum
	var aim:=panel.get_center()-bounds.get_center()*scale
	var target:=aim+delta*scale
	var transform:=Transform2D(0.,Vector2.ONE*scale,0.,target)
	_paper(b,panel,aim,section,quantum)
	for path:PackedVector2Array in plot.outlines:
		var polygon:PackedVector2Array=transform*path
		var line:=polygon+PackedVector2Array([polygon[0]])
		if delta!=Vector2.ZERO:b.draw_polyline(Transform2D(0.,aim-target)*line,D.NOTE,1.8,true)
		b.draw_colored_polygon(polygon,Color(D.STEEL,.12))
		b.draw_polyline(line,D.ORANGE,3.,true)
	if plot.has("bed"):
		var bed:PackedVector2Array=transform*plot.bed
		b.line(bed[0],bed[1],D.INK,3.)
		if bed[0].distance_to(bed[1])>42.:
			var dir:=bed[0].direction_to(bed[1])
			b.chevron(bed[1]-dir*7.,dir,10.,D.INK,3.)
	var footprint:=transform*area
	if footprint.size.x>=116.:
		var origin:=Vector2(footprint.position.x,footprint.end.y+32.)
		Ground.measure(b,origin,origin+Vector2.RIGHT*footprint.size.x,"%.1f m"%area.size.x)
	if footprint.size.y>=90.:
		var origin:=Vector2(footprint.end.x+58.,footprint.position.y)
		Ground.measure(b,origin,origin+Vector2.DOWN*footprint.size.y,"%.1f m"%area.size.y)
	b.line(aim,target,D.RED,3.)
	b.draw_circle(aim,5.,D.NOTE,true,-1.,true)
	b.draw_circle(target,11.,D.RED,false,2.,true)
	for axis in [Vector2.RIGHT,Vector2.DOWN]:
		b.line(target-axis*20.,target-axis*6.,D.INK,2.)
		b.line(target+axis*6.,target+axis*20.,D.INK,2.)
