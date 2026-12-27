extends RefCounted
## Profiles use cumulative arc length for constant wheel speed on slopes.
## Curved survey paths are frozen on dispatch. Replaying a recorded drive
## never teleports a vehicle from the end of the road to its beginning.
const CAPACITY={"terminal":48,"station":192,"hopper":8}
const LIMIT_KG={"terminal":1250.,"station":9600.,"hopper":96.}
const SPEED={"terminal":13.5,"station":35.}
const MIN_DISTANCE:=48.


static func build(w,a:Dictionary,b:Dictionary,via:Array,trail:Array,platforms:Dictionary={})->Dictionary:
	var p:Vector3=a.pos
	var q:Vector3=b.pos
	if p.distance_to(q)<MIN_DISTANCE:return {"error":"Keep stops at least 48 m apart"}
	var route:=[]
	var signals:=[]
	var profile:Dictionary
	match a.kind:
		"terminal":
			if trail.size()<2:return {"error":"Drive and record a route between Tern terminals first"}
			route=trail.duplicate()
			if p.distance_to(route.back())<p.distance_to(route.front()):route.reverse()
			if p.distance_to(route.front())>40. or q.distance_to(route.back())>40.:
				return {"error":"Park within 40 m of both terminals at the start and end of the recording"}
			route.push_front(p)
			route.append(q)
			profile=_road(w,route)
		"station":
			route.append(p)
			for uid in via:
				var m:Dictionary=w.works.sites.get(uid,{})
				if m.get("kind")!="signal" or uid in signals:return {"error":"Invalid or repeated signal"}
				route.append(m.pos)
				signals.append(uid)
			route.append(q)
			# A later service at an existing station must use the track
			# through its gantry. Ease out to a switch beyond the platform.
			var skip_origin:=false
			var first:Vector3=route[1]
			var last:Vector3=route[-2]
			for start in [true,false]:
				var id:int=a.id if start else b.id
				if not platforms.has(id):continue
				var station:=p if start else q
				var reach:=((first if start else last)-station).slide(Vector3.UP)
				var axis:Vector3=platforms[id]
				if axis.dot(reach)<0.:axis=-axis
				if axis.dot(reach.normalized())>.99995:continue
				if reach.length()<31.:return {"error":"Keep signals at least 31 m from station %d to fit the turnout"%id}
				var turnout:=station+axis*clampf(reach.length()*.33,14.,24.)
				route.insert(1 if start else route.size()-1,turnout)
				if start:skip_origin=true
			profile=_rail(w,route)
			if not profile.has("error") and skip_origin:profile.markers.pop_front()
		"hopper":
			profile=_flight(w,p,q)
		_:return {"error":"Choose an origin terminal"}
	if profile.has("error"):return profile
	var path:PackedVector3Array=profile.path
	var offsets:=PackedFloat32Array([0.])
	for i in range(1,path.size()):offsets.append(offsets[-1]+path[i-1].distance_to(path[i]))
	var length:=float(offsets[-1])
	var limits:={}
	var boundaries:=[0.]
	for i in signals.size():
		var mark:float=offsets[profile.markers[i]]
		limits[signals[i]]=mark
		boundaries.append(mark)
	if a.kind!="station" or signals.is_empty():
		var step:=100. if a.kind=="terminal" else 420.
		if a.kind!="hopper":
			for j in range(1,ceili(length/step)):boundaries.append(step*j)
	boundaries.append(length)
	var seconds:float=profile.get("duration",length/float(SPEED.get(a.kind,1.)))
	return {"error":"","path":path,"length":length,"offsets":offsets,"blocks":boundaries,
		"duration":seconds,"signals":limits,"via":signals,"kind":a.kind,"a":a.id,"b":b.id}


static func _road(w,points:Array)->Dictionary:
	var path:=PackedVector3Array()
	for i in range(1,points.size()):
		var a:Vector3=points[i-1]
		var b:Vector3=points[i]
		var n:=maxi(1,ceili(a.distance_to(b)/3.))
		for j in n:
			var pt:=a.lerp(b,float(j)/n)
			if not pt.is_finite() or absf(pt.x)>8000. or absf(pt.z)>8000.:return {"error":"Drive stays outside the survey"}
			pt.y=w.geo.floor_at(pt+Vector3.UP*.8)
			if not path.is_empty() and pt.distance_to(path[-1])<1.:continue
			path.append(pt)
	var end:Vector3=points.back()
	if path.size()>1 and path[-1].distance_to(end)<.7:path.resize(path.size()-1)
	path.append(end)
	# Smooth only interior recorded headings. Preserve exact terminal stops.
	for i in range(1,path.size()-1):
		var at:=path[i].lerp((path[i+1]+path[i-1])*.5,.38)
		at.y=w.geo.floor_at(at+Vector3.UP)
		path[i]=at
	for i in range(1,path.size()):
		if absf(path[i].y-path[i-1].y)>path[i].distance_to(path[i-1])*.55:
			return {"error":"Road grade too steep near %.0f, %.0f m · drive a gentler approach"%[path[i].x,path[i].z]}
	return {"path":path}


static func _append_span(path:PackedVector3Array,q:Vector3)->void:
	var p:=path[-1]
	var segments:=maxi(1,ceili(p.distance_to(q)/4.))
	for j in range(1,segments+1):path.append(p.lerp(q,float(j)/segments))


static func _rail(w,controls:Array)->Dictionary:
	var path:=PackedVector3Array([controls[0]])
	var markers:=[]
	for i in range(1,controls.size()):
		var prev:Vector3=controls[i-1]
		var point:Vector3=controls[i]
		if prev.distance_to(point)<14.:return {"error":"Space signal posts at least 14 m apart"}
		if i==controls.size()-1:
			_append_span(path,point)
			break
		var next:Vector3=controls[i+1]
		var bend:=minf(18.,minf(prev.distance_to(point),point.distance_to(next))*.32)
		if prev.direction_to(point).dot(point.direction_to(next))<-.65:
			return {"error":"Turn too sharp · move the signal or add another bend"}
		var u:=point.move_toward(prev,bend)
		var v:=point.move_toward(next,bend)
		_append_span(path,u)
		for j in range(1,9):
			var f:=float(j)/8.
			path.append(u.lerp(point,f).lerp(point.lerp(v,f),f))
			if j==4:markers.append(path.size()-1)
	var bed:=PackedFloat32Array()
	for i in path.size():
		var at:=path[i]
		var floor_m:float=w.geo.floor_at(at+Vector3.UP*.8)
		if i==0 or i==path.size()-1:floor_m=maxf(floor_m,at.y)
		bed.append(floor_m)
		at.y=floor_m+.44
		path[i]=at
	# Build short viaducts over hollows. A cutting through high ground must
	# already exist, so a route cannot be drawn through solid terrain.
	for reverse in [false,true]:
		for j in range(1,path.size()):
			var i:=path.size()-1-j if reverse else j
			var prev:=i+1 if reverse else i-1
			var at:=path[i]
			var delta:=path[prev]-at
			var step:=Vector2(delta.x,delta.z).length()
			at.y=maxf(at.y,path[prev].y-step*.14)
			path[i]=at
	for i in path.size():
		var at:=path[i]
		var rise:=at.y-bed[i]
		if rise>29. or (rise>1.05 and i in [0,path.size()-1]):
			return {"error":"Track exceeds a 14% approach or 29 m bridge. Add signals along a gentler route or excavate."}
		if i==0:continue
		var flat:=path[i]-path[i-1]
		var side:=Vector3(flat.z,0.,-flat.x).normalized()*1.4
		for sample in 3:
			var q:=at.lerp(path[i-1],float(sample)/3.)
			for offset:Vector3 in [-side,Vector3.ZERO,side]:
				if w.geo.solid(q+offset) or w.geo.solid(q+offset+Vector3.UP*3.1):
					return {"error":"Clear a 3 m wide, 3.6 m high rail bore near %.0f, %.0f or route via a signal"%[q.x,q.z]}
	return {"path":path,"markers":markers}


static func _flight(w,a:Vector3,b:Vector3)->Dictionary:
	var distance:=a.distance_to(b)
	var height:=maxf(22.,distance*.19)
	var n:=maxi(40,ceili(distance/14.))
	for i in range(1,n):
		var t:=float(i)/n
		var p:=a.lerp(b,t)
		var ground:float=w.geo.height(p.x,p.z)
		height=maxf(height,(ground+2.-p.y)/(4.*t*(1.-t)))
	if height>distance*.66+40.:return {"error":"Flight corridor blocked. Move pads out of steep walls and underground chambers."}
	var path:=PackedVector3Array()
	for i in n+1:
		var t:=float(i)/n
		path.append(a.lerp(b,t)+Vector3.UP*(.21+4.*height*t*(1.-t)))
	return {"path":path,"duration":sqrt(8.*height/1.62)}


static func sample(line:Dictionary,s:float)->Vector3:
	var path:PackedVector3Array=line.path
	if s<=0.:return path[0]
	if s>=line.length:return path[-1]
	var distances:PackedFloat32Array=line.offsets
	var i:=clampi(distances.bsearch(s),1,path.size()-1)
	var f:=inverse_lerp(distances[i-1],distances[i],s)
	return path[i-1].lerp(path[i],f)


static func pose(line:Dictionary,v:Dictionary)->Transform3D:
	var point:=sample(line,v.s)
	if line.kind=="hopper":return Transform3D(Basis.IDENTITY,point)
	var fore:=sample(line,v.s+3.5)-sample(line,v.s-3.5)
	if fore.length_squared()<.0001:fore=Vector3.FORWARD
	return Transform3D(Basis.looking_at(fore,Vector3.UP),point)


# A 3-D crossing index lets a viaduct above a road stay independent. Include
# a one-cell shoulder so a near-parallel track shares the interlock as well.
static func occupied(line:Dictionary)->Dictionary:
	var cells:={}
	if line.kind=="hopper":return cells
	for p:Vector3 in line.path:
		var k:=Vector3i((p/6.).floor())
		for i in 2:
			for j in 2:cells[k+Vector3i(i,0,j)]=true
	return cells
