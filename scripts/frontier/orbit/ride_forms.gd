extends "res://scripts/frontier/industry/machining.gd"
## The two vehicles and the seat surround use the factory's indexed stock.
## A profile is a list of [radius, height, finish of the preceding span].
## Reverse either coordinate to turn a lip, face or bore in the same pass.
var detailed:=false


func _skin(at:Vector3,path:Array,n:=24,rot:=Basis.IDENTITY)->void:
	var radial:=PackedVector3Array()
	for i in n:
		var angle:=TAU*i/n
		radial.append(rot.x*sin(angle)+rot.z*cos(angle))
	var last:=Vector2(path[0][0],path[0][1])
	var finish:="alloy"
	for j in range(1,path.size()):
		var step:Array=path[j]
		var point:=Vector2(step[0],step[1])
		if step.size()>2:finish=step[2]
		var colour:=Color(Fittings.TINT[finish])
		var rm:=Fittings.metal_rough(finish)
		var edge:=last.direction_to(point)
		var start:=_vertices.size()
		var bottom:=at+rot.y*last.y
		var top:=at+rot.y*point.y
		for i in n:
			var normal:=radial[i]*edge.y-rot.y*edge.x
			_vertices.append(bottom+radial[i]*last.x)
			_vertices.append(top+radial[i]*point.x)
			for k in 2:
				_normals.append(normal)
				_colours.append(colour)
				_finishes.append(rm)
			# Clockwise faces. A turned cap uses one triangle per sector.
			var a:=start+i*2
			var b:=start+((i+1)%n)*2
			if last.x>0.:_indices.append_array([a,a+1,b])
			if point.x>0.:_indices.append_array([b,a+1,b+1])
		last=point


func _face(points:PackedVector3Array,outward:Vector3,finish:String)->void:
	var normal:=(points[2]-points[0]).cross(points[1]-points[0]).normalized()
	if normal.dot(outward)<0.:
		normal=-normal
		points.reverse()
	var first:=_vertices.size()
	var tint:=Color(Fittings.TINT[finish])
	var rm:=Fittings.metal_rough(finish)
	_vertices.append_array(points)
	for i in points.size():
		_normals.append(normal)
		_colours.append(tint)
		_finishes.append(rm)
	for i in range(1,points.size()-1):
		_indices.append_array([first,first+i,first+i+1])


# Cut every corner in the same physical plane. The sight glasses and
# pressure hatches use stepped, tapered coamings instead of painted seams.
static func _lip(half:Vector2,cut:float,z:float)->PackedVector3Array:
	var w:=half.x
	var h:=half.y
	return PackedVector3Array([
		Vector3(-w+cut,h,z),Vector3(w-cut,h,z),Vector3(w,h-cut,z),Vector3(w,-h+cut,z),
		Vector3(w-cut,-h,z),Vector3(-w+cut,-h,z),Vector3(-w,-h+cut,z),Vector3(-w,h-cut,z)
	])


func _bezel(p:Vector3,rot:Basis,profile:Array,seal:=true)->void:
	var pose:=Transform3D(rot,p)
	var start:Array=profile[0]
	var a:=pose*_lip(Vector2(start[0],start[1]),start[2],start[3])
	if seal:_face(a.duplicate(),-rot.z,start[4])
	for i in range(1,profile.size()):
		var s:Array=profile[i]
		var b:=pose*_lip(Vector2(s[0],s[1]),s[2],s[3])
		# The profile walks from the outer wall to the inside of the
		# aperture. Its return leg faces the opening, including at bevels.
		for j in 8:
			var k:=(j+1)%8
			var edge:=a[j].direction_to(a[k])
			var normal:=(b[j]-a[j]).cross(edge)
			_face(PackedVector3Array([a[j],a[k],b[k],b[j]]),normal,s[4])
		a=b
	if seal:_face(a,rot.z,profile[-1][4])


func _strut(a:Vector3,b:Vector3,width:float,thickness:float,front:Vector3,finish:String)->void:
	var y:=a.direction_to(b)
	var x:=y.cross(front).normalized()
	put("box",finish,(a+b)*.5,Vector3(width,a.distance_to(b),thickness),Basis(x,y,x.cross(y)))


func _bird(p:Vector3,frame:Basis,scale_m:float)->void:
	# A swept orange wing, trailing graphite pinions and an ivory eye.
	# Raised metal avoids a second decal pass and stays sharp at the dock.
	var pose:=Transform3D(frame.scaled_local(Vector3.ONE*scale_m),p)
	_face(pose*PackedVector3Array([Vector3(-.54,.04,0),Vector3(.31,.16,0),
			Vector3(.54,.04,0),Vector3(.04,-.08,0)]),frame.z,"dark")
	_face(pose*PackedVector3Array([Vector3(.12,.093,.006),Vector3(-.43,.46,.006),
			Vector3(-.26,.05,.006)]),frame.z,"amber")
	_face(pose*PackedVector3Array([Vector3(-.1,-.02,.01),Vector3(.14,-.04,.01),
			Vector3(-.21,-.48,.01)]),frame.z,"copper")
	_face(pose*PackedVector3Array([Vector3(-.04,-.06,.012),Vector3(-.28,-.28,.012),
			Vector3(-.27,-.014,.012)]),frame.z,"dark")
	bolt(pose*Vector3(.29,.094,.002),frame.z,.048*scale_m,"shell")
