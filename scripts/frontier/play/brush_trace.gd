extends RefCounted
## Draw the same ball, tunnel or grading envelope used by the terrain
## sampler. The axis-aligned survey bounds alone hide grade and direction.
const Bed:=preload("res://scripts/frontier/geo/bedrock.gd")
const SEGMENTS:=32

static func frame(op:Dictionary)->Transform3D:
	var brush:=Bed.prepare(op)
	var across:=Vector3(brush.side.x,0.,brush.side.y)
	var along:=Vector3(brush.front.x,brush.slope,brush.front.y)
	return Transform3D(Basis(across*brush.half.x,Vector3.UP*brush.size.y,along*brush.half.z),brush.pos)

static func _quad(glow:ImmediateMesh,a:Vector3,b:Vector3,c:Vector3,d:Vector3)->void:
	glow.surface_add_vertex(a)
	glow.surface_add_vertex(b)
	glow.surface_add_vertex(c)
	glow.surface_add_vertex(a)
	glow.surface_add_vertex(c)
	glow.surface_add_vertex(d)

static func _pass(kit,op:Dictionary,tint:Color)->void:
	var pose:=frame(op)
	var bed:=pose*PackedVector3Array([Vector3(-1,0,-1),Vector3(1,0,-1),Vector3(1,0,1),Vector3(-1,0,1)])
	var grade:bool=op.mode=="grade"
	var lo:=PackedVector3Array()
	var hi:=PackedVector3Array()
	for p in bed:
		lo.append(p-pose.basis.y if grade else p)
		hi.append(p+pose.basis.y)
	_quad(kit._glow,hi[0],hi[1],hi[2],hi[3])
	_quad(kit._glow,lo[0],lo[1],lo[2],lo[3])
	for i in 4:
		var j:=(i+1)%4
		_quad(kit._glow,lo[i],hi[i],hi[j],lo[j])
		kit._segment(lo[i],hi[i],tint)
		kit._segment(lo[i],lo[j],tint)
		kit._segment(hi[i],hi[j],tint)
		if grade:kit._segment(bed[i],bed[j],kit.PALE)
	# Show which end will rise with a positive grade. Keep the arrow on
	# the actual floor, including the midplane of a cut-and-fill brush.
	var tip:=pose*Vector3(0,0,.72)
	var side:=pose.basis.x.normalized()*minf(op.size.x*.26,op.size.z*.14)
	var tail:=pose*Vector3(0,0,.28)
	kit._segment(pose*Vector3(0,0,-.72),tip,kit.PALE)
	kit._segment(tip,tail-side,kit.PALE)
	kit._segment(tip,tail+side,kit.PALE)

static func _round(kit,op:Dictionary,tint:Color)->void:
	var at:Vector3=op.pos
	var radius:float=op.size.x*.5
	var last:=PackedVector3Array()
	for ring in range(-4,5):
		var angle:=PI*ring/8.
		var height:=Vector3.UP*sin(angle)*radius
		var breadth:=cos(angle)*radius
		var points:=PackedVector3Array()
		for i in SEGMENTS:
			var a:=TAU*i/SEGMENTS
			points.append(at+height+Vector3(cos(a),0.,sin(a))*breadth)
		for i in SEGMENTS:
			var j:=(i+1)%SEGMENTS
			if ring in [-2,0,2]:kit._segment(points[i],points[j],tint)
			if last.is_empty():continue
			if i%8==0:kit._segment(points[i],last[i],tint)
			_quad(kit._glow,last[i],last[j],points[j],points[i])
		last=points

static func draw(kit,tint:Color)->void:
	kit._stroke.surface_begin(Mesh.PRIMITIVE_LINES)
	kit._glow.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	kit._glow.surface_set_color(Color(tint,.13))
	if kit._op.mode in ["dig","fill"]:_round(kit,kit._op,tint)
	else:_pass(kit,kit._op,tint)
	kit._glow.surface_end()
	kit._stroke.surface_end()
