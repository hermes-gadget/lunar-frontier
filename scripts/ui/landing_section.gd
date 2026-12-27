extends RefCounted
## A west-to-east cut through the initial district centre. Offline samples
## use the unedited surface. Never run a terrain generator on the title page.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const S:=preload("res://scripts/frontier/ui/field_style.gd")
const SOURCE:="res://assets/frontier_geo/landing_sections.json"
const WIDTH_M:=4000
const HEIGHT_M:=320.
const AXIS:=88.

static func read(landings:Array)->Array:
	if not FileAccess.file_exists(SOURCE):return []
	var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
	if not parsed is Dictionary or not parsed.get("sections") is Array:return []
	if parsed.sections.size()!=landings.size() or not parsed.get("step_m") is float:return []
	var result:=[]
	for i in landings.size():
		var origin:Array=landings[i]
		var row:Variant=parsed.sections[i]
		if not row is Dictionary or not row.get("height_m") is Array:return []
		if row.get("east_m")!=origin[0] or row.get("north_m")!=-origin[1]:return []
		var heights:Array=row.height_m
		var steps:=heights.size()-1
		if steps<2 or steps%2 or steps*parsed.step_m!=WIDTH_M:return []
		if heights[steps/2]!=origin[2]:return []
		for h in heights:
			if not h is float or not is_finite(h):return []
		# All profiles use the same 320 m vertical span. Centre each
		# one independently so steep and nearly flat sites can be compared.
		var low:float=heights.min()
		var high:float=heights.max()
		if high-low>HEIGHT_M:return []
		var midpoint:float=(low+high)*.5
		var trace:=PackedVector2Array()
		for j in heights.size():
			trace.append(Vector2(float(j)/steps,.5+(midpoint-heights[j])/HEIGHT_M))
		result.append({"trace":trace,"mid":midpoint})
	return result

static func coordinates(b,index:int)->String:
	var data:Array=b.landings[index]
	return "E  %+d m      N  %+d m"%[roundi(data[0]),roundi(-data[1])]

static func altitude(b,index:int)->String:
	return "Elev. %d m"%roundi(b.landings[index][2])

static func profile(b,r:Rect2,index:int,ink:Color)->void:
	if index>=b.sections.size():return
	var section:Dictionary=b.sections[index]
	var rect:=r.grow_individual(0.,-8.,0.,-8.)
	var t:=Transform2D(Vector2.RIGHT*rect.size.x,Vector2.DOWN*rect.size.y,rect.position)
	var points:PackedVector2Array=t*section.trace
	var ground:=points.duplicate()
	ground.append(r.end)
	ground.append(Vector2(r.position.x,r.end.y))
	b.draw_colored_polygon(ground,Color("40545a"))
	var center:=points[points.size()/2]
	# Show survey heights, even when a steep section needs a higher datum.
	var step:=roundi(section.mid/100.)
	for i in range(step-1,step+2):
		var y:float=rect.get_center().y+(section.mid-i*100.)*rect.size.y/HEIGHT_M
		D.rule(b,Vector2(r.position.x,y),r.size.x+7.,Color("9fb6b655"))
		b.copy(Vector2(r.end.x+AXIS,y),"%d m"%(i*100),20,D.SILVER,b.strong,1.)
	for j in 5:
		var top:=r.position+Vector2.RIGHT*j*r.size.x*.25
		b.line(top,top+Vector2.DOWN*r.size.y,ink if j==2 else Color("8da5a46b"),2.3 if j==2 else 1.4)
	b.draw_polyline(points,D.PAPER,2.3,true)
	b.draw_circle(center,11.,S.DEEP,true,-1.,true)
	b.draw_circle(center,7.6,ink,true,-1.,true)
	D.rule(b,Vector2(r.position.x,r.end.y),r.size.x,D.SILVER)

static func section_line(b,center:Vector2,half:float,tint:Color)->void:
	for side in [-1.,1.]:
		var end:Vector2=center+Vector2.RIGHT*half*side
		b.line(center,end,S.DEEP,6.)
		b.line(center,end,tint,2.6)
		b.line(end-Vector2.DOWN*11.,end+Vector2.DOWN*11.,S.DEEP,7.)
		b.line(end-Vector2.DOWN*10.,end+Vector2.DOWN*10.,tint,3.)

static func readout(b,r:Rect2,index:int,text:String,ink:Color)->void:
	var p:=r.position+Vector2.DOWN*24.
	D.fit(b,p,text,28,r.size.x-157.,ink,D.TITLE)
	D.fit(b,Vector2(r.end.x,p.y),altitude(b,index),22,150.,D.PAPER,b.strong,1.)
	var graph:=r.grow_individual(0.,-51.,-AXIS if b.sections else 0.,-44.)
	profile(b,graph,index,ink)
	var bottom:=r.end.y-16.
	b.copy(Vector2(graph.get_center().x,bottom),coordinates(b,index),21,D.PAPER,b.strong,.5)
	if not b.sections.is_empty():
		b.copy(Vector2(r.position.x,bottom),"2 km W",21,D.SILVER,b.strong)
		b.copy(Vector2(graph.end.x,bottom),"2 km E",21,D.SILVER,b.strong,1.)
