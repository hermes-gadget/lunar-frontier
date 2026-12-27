extends "res://tests/frontier/pipe_span.gd"
## Run against the same 041 crossing as pipe_span, using dynamic shadows
## to sample the actual working suit. Include tube collars as well as barrels.
var rig
var joints:={}
var minimum:={&"Helmet":10.,&"Rucksack":10.}
var worst:={}
var last:=Vector3.INF
var previous:=Vector2.ZERO
var observed:=0
var span_count:=0
func _gear():
	rig=w.silhouette.skeleton
	for part:StringName in [&"Helmet",&"Rucksack"]:
		var mesh:Mesh=w.silhouette._layers[part].mesh
		var points:=PackedVector3Array()
		for s in mesh.get_surface_count():points.append_array(mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
		var id:int=rig.find_bone("Head" if part==&"Helmet" else "Chest")
		joints[part]=[id,rig.get_bone_global_rest(id).affine_inverse()*points]
func _gauge():
	if not is_instance_valid(w) or not w.live or not w.silhouette or not w.silhouette.visible:return
	if not is_instance_valid(rig) or rig!=w.silhouette.skeleton:_gear()
	var at:Vector3=w.actor.position
	var fold:Vector2=w.actor.suit_fold()
	if at.distance_to(last)<.015 and fold.distance_to(previous)<.012:return
	last=at
	previous=fold
	var path:PackedVector3Array=w.net.links[41].path
	for k in range(1,path.size()):
		var a:=path[k-1]
		var b:=path[k]
		var d:=a.direction_to(b)
		var length:=a.distance_to(b)
		var q:=Geometry3D.get_closest_point_to_segment(at+Vector3.UP*1.1,a,b)
		if q.distance_to(at+Vector3.UP*1.1)>.94:continue
		for part in joints:
			var row:Array=joints[part]
			var posed:Transform3D=rig.global_transform*rig.get_bone_global_pose(row[0])
			posed.origin-=a
			var vertices:PackedVector3Array=posed*row[1]
			var best:=INF
			var at_t:=0.
			for v in vertices:
				var t:=clampf(v.dot(d),0.,length)
				var rr:=(v-t*d).length()
				var gap:=rr-.145
				var joint:=clampf(roundf(t/2.5),0.,ceili(length/2.5)-1.)*2.5
				var along:=absf(t-joint)
				if along<.2:
					gap=minf(gap,Vector2(maxf(along-.08,0.),maxf(rr-.1682,0.)).length())
					gap=minf(gap,Vector2(maxf(along-.038,0.),maxf(rr-.17545,0.)).length())
				if gap<best:
					best=gap
					at_t=t
			if best<minimum[part]:
				minimum[part]=best
				worst[part]=[at,k,at_t,fold]
			observed+=vertices.size()
		span_count+=1
func crossing()->bool:
	physics_frame.connect(_gauge)
	var ok=await super.crossing()
	physics_frame.disconnect(_gauge)
	print("REAL GEAR ",span_count," snapshots ",observed," vertices ",minimum," ",worst)
	return verify(observed>0 and minimum[&"Helmet"]>.0 and minimum[&"Rucksack"]>.0,"SUIT clears the actual service hardware") and ok
