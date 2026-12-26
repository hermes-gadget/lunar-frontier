extends RefCounted
## Close inspection of the selected part of a Tern survey. Draw only the
## ground visible in the editor. Thousands of metres may be off the page.
const Survey:=preload("res://scripts/routes/survey.gd")
const Clearance:=preload("res://scripts/routes/clearance.gd")
const SCALES:=["Close","District","Whole road"]
const HEIGHTS:=[52.,126.]
const ROAD_WIDTH:=Clearance.HALF_WIDTH*2.
var scale:=0
var focus:=Vector2.ZERO
var proof:=PackedVector2Array()
var changed:=false
var _curve:=PackedVector2Array()
var _sweep:=PackedVector2Array()
var _window:=Rect2()
var _frame:=Rect2()
var _relief:ImageTexture
var _lots:Array[Dictionary]=[]
var _lane:=PackedVector2Array()


static func nearest(points:PackedVector3Array, issue:Dictionary) -> int:
	var pin:=1
	if not issue.has("at") or issue.get("ok",false):return pin
	var near:=INF
	for i in range(1,points.size()-1):
		var d:=Survey._xz(issue.at).distance_squared_to(Survey._xz(points[i]))
		if d<near:
			near=d
			pin=i
	return pin


func has_curve() -> bool:
	return not _curve.is_empty()


func fit(result:Dictionary) -> void:
	changed=false
	_curve=PackedVector2Array()
	if result.get("ok",false):
		for p:Vector3 in result.points:_curve.append(Survey._xz(p))
		_curve=Survey.Tracks.simplify(_curve,.12)
	else:_curve=result.get("preview",PackedVector2Array())
	_window=Rect2()


func start(road:PackedVector3Array, result:Dictionary, survey:Survey) -> int:
	scale=0
	fit(result)
	proof=survey.original_track(road,result)
	var pin:=nearest(road,result)
	look(road,pin,result)
	return pin


func look(road:PackedVector3Array,pin:int,result:Dictionary) -> void:
	focus=Survey._xz(road[pin])
	if result.has("at") and not result.get("ok",false) and local():
		var problem:=Survey._xz(result.at)
		# Include the conflict even when a long straight puts it halfway
		# between two widely spaced handles.
		if nearest(road,result)==pin:
			var bounds:=Rect2(focus,Vector2.ZERO).expand(problem)
			if result.has("nearest"):bounds=bounds.expand(result.nearest)
			if bounds.size.length()>HEIGHTS[scale]*.71:scale=1
			focus=bounds.get_center()
	_window=Rect2()


func follow(at:Vector2) -> void:
	if local() and (at-focus).length()>HEIGHTS[scale]*.39:
		focus=at
		_window=Rect2()


func local() -> bool:
	return scale<HEIGHTS.size()


func zoom(r:Rect2) -> float:
	return r.size.y/HEIGHTS[scale]


func next(by:int,road:PackedVector3Array,pin:int) -> void:
	scale=posmod(scale+by,SCALES.size())
	look(road,pin,{})


static func clipped(a:Vector2,b:Vector2,r:Rect2) -> PackedVector2Array:
	# Liang–Barsky, including segments with both endpoints off screen.
	var d:=b-a
	if d.length_squared()<.0000001:return PackedVector2Array()
	var first:=0.
	var last:=1.
	for axis in 2:
		if absf(d[axis])<.000001:
			if a[axis]<r.position[axis] or a[axis]>r.end[axis]:
				return PackedVector2Array()
			continue
		var p:float=(r.position[axis]-a[axis])/d[axis]
		var q:float=(r.end[axis]-a[axis])/d[axis]
		first=maxf(first,minf(p,q))
		last=minf(last,maxf(p,q))
		if first>=last:return PackedVector2Array()
	return PackedVector2Array([a+first*d,a+last*d])


static func segments(p:PackedVector2Array,region:Rect2) -> PackedVector2Array:
	var batch:=PackedVector2Array()
	for i in range(1,p.size()):
		batch.append_array(clipped(p[i-1],p[i],region))
	return batch


# The field already contains the plateaus cut under installed buildings.
# Shade from the north-west. Use a four-metre baseline to show sustained
# slopes. The final assessment samples all eight wheels, including bank.
static func relief(window:Rect2,field:Survey.Region) -> Image:
	var scale_m:=1. if window.size.y<=64. else 2.
	var w:=ceili(window.size.x/scale_m)
	var h:=ceili(window.size.y/scale_m)
	var grid:=Vector2(window.size.x/w,window.size.y/h)
	var img:=Image.create(w,h,false,Image.FORMAT_RGB8)
	var dark:=Color("09131e")
	var face:=Color("305460")
	var ridge:=Color("833e2c")
	var d:=Vector2(.78,.62)
	for j in h:
		var z:=window.position.y+grid.y*(j+.5)
		for i in w:
			var x:=window.position.x+grid.x*(i+.5)
			var inc:=Vector2(field.height(x+2.,z)-field.height(x-2.,z),
				field.height(x,z+2.)-field.height(x,z-2.))*.25
			var slope:=inc.length()
			var light:=clampf(inc.dot(d)*1.37+.21,.0,1.)
			var c:=dark.lerp(face,light)
			var warning:=smoothstep(.295,.49,slope)
			c=c.lerp(ridge,warning*.86)
			img.set_pixel(i,j,c)
	return img


func _read(r:Rect2,pixels:float,panel:Control) -> void:
	var window:=Rect2(focus-r.size*.5/pixels,r.size/pixels)
	if _window.is_equal_approx(window) and _frame==r:return
	_frame=r
	_window=window
	_relief=ImageTexture.create_from_image(relief(window,panel.yard.field))
	var survey:Survey=panel.fleet.history
	var footprint:Array=panel.fleet.planner.obstacles(panel.origin,panel.endpoint)
	var clip:=PackedVector2Array([window.position,Vector2(window.end.x,window.position.y),
		window.end,Vector2(window.position.x,window.end.y)])
	_lane=segments(proof,window.grow(-.72))
	_sweep=segments(_curve,window.grow(-ROAD_WIDTH*.5))
	_lots.clear()
	for box:Clearance.Box in survey.inspect(window,footprint):
		var a:=box.right*box.half.x
		var b:=box.back*box.half.y
		if a.length_squared()<.001 or b.length_squared()<.001:continue
		var pos:=box.center
		var points:=PackedVector2Array([pos-a-b,pos+a-b,pos+a+b,pos-a+b])
		for shape:PackedVector2Array in Geometry2D.intersect_polygons(clip,points):
			if shape.size()<3:continue
			# Both inputs are convex. A vertex on the window edge can
			# appear twice after clipping. Form the hull in display
			# coordinates so sub-pixel slivers stay valid at every scale.
			for i in shape.size():shape[i]=(shape[i]-focus)*pixels+r.get_center()
			shape=Geometry2D.convex_hull(shape)
			if shape.size()<4:continue
			shape.resize(shape.size()-1)
			var fill:=Geometry2D.triangulate_polygon(shape).size()>0
			_lots.append({"shape":shape,"fill":fill,"rock":box.rock,"belt":box.id<=-10000,
				"id":box.id,"center":box.center})


func ground(panel:Control,r:Rect2,pixels:float,issue:Dictionary) -> void:
	_read(r,pixels,panel)
	panel.draw_texture_rect(_relief,r,false,Color(1.,1.,1.,.79))
	# Only the actual Kestrel trace is drawn in teal. The edit envelope
	# widens at the berths and the ordered distance check runs on Apply.
	var m:=Transform2D(0.,Vector2.ONE*pixels,0.,r.get_center()-focus*pixels)
	if not _lane.is_empty():
		panel.draw_multiline(m*_lane,Color(panel.OKAY,.68),2.5,true)
	for part:Dictionary in _lots:
		var shape:PackedVector2Array=part.shape.duplicate()
		var near:bool=issue.get("code","")=="rock" and part.rock and part.center.distance_to(Survey._xz(issue.at))<.22
		var blocked:bool=near or (part.id!=0 and issue.get("id",0)==part.id)
		var colour:Color=panel.ERROR if blocked else (panel.WARN if part.belt else panel.SUB)
		if part.fill:
			panel.draw_colored_polygon(shape,Color(colour,.59 if blocked else (.28 if part.rock else .43)))
		shape.append(shape[0])
		panel.draw_polyline(shape,Color(colour,1. if blocked else .79),1.75 if blocked else 1.,true)


func handles(panel:Control,r:Rect2,points:PackedVector2Array,pin:int,issue:Dictionary,pixels:float) -> void:
	var line:=segments(points,r.grow(-4.))
	if not _sweep.is_empty():
		var m:=Transform2D(0.,Vector2.ONE*pixels,0.,r.get_center()-focus*pixels)
		var trial:=m*_sweep
		var hue:Color=panel.SUB if changed else panel.COPPER
		panel.draw_multiline(trial,Color(hue,.17),ROAD_WIDTH*pixels,true)
		panel.draw_multiline(trial,hue,2.6,true)
	if not line.is_empty():
		for i in range(0,line.size(),2):
			panel.draw_dashed_line(line[i],line[i+1],panel.PAPER if not changed else panel.COPPER,1.5,6.)
	if issue.has("at") and not issue.get("ok",false):
		var target:Vector2=panel._plot(Survey._xz(issue.at))
		if not changed and issue.has("nearest"):
			var to:Vector2=panel._plot(issue.nearest)
			var projection:=clipped(target,to,r.grow(-5.))
			if projection.size()==2:
				panel.draw_dashed_line(projection[0],projection[1],panel.WARN,2.4,5.)
			if r.grow(-10.).has_point(to):panel.pip(to,7.,panel.WARN)
		if r.grow(-14.).has_point(target):
			panel.pip(target,13.,panel.ERROR)
			for d in [Vector2(6.,6.),Vector2(-6.,6.)]:
				panel.line(target-d,target+d,panel.ERROR,2.6)
	for i in points.size():
		var p:=points[i]
		if not r.grow(-17.).has_point(p):continue
		if i==0 or i==points.size()-1:
			panel._label_stop(p,"A" if i==0 else "B",panel.COPPER if i==0 else panel.OKAY)
		elif i!=pin:
			panel.pip(p,5.,panel.PAPER,true)
	if r.grow(-13.).has_point(points[pin]):
		panel.pip(points[pin],12.,panel.INK,true)
		panel.pip(points[pin],11.,panel.COPPER)
		panel.pip(points[pin],6.,panel.COPPER,true)
