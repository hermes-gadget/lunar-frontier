extends RefCounted
## Profiles use cumulative arc length for constant wheel speed on slopes.
## Curved survey paths are frozen on dispatch. Replaying a recorded drive
## never teleports a vehicle from the end of the road to its beginning.
const CAPACITY={"terminal":48,"station":192,"hopper":8}
const LIMIT_KG={"terminal":1250.,"station":9600.,"hopper":96.}
const SPEED={"terminal":13.5,"station":35.}
const MIN_DISTANCE:=48.
const BED_HEIGHT:=.44
const MAX_SHIM:=.55
const MAX_GRADE:=.14
const MAX_SPAN_HEIGHT:=29.
const Flight=preload("res://scripts/frontier/transit/ballistic.gd")


static func build(w,a:Dictionary,b:Dictionary,via:Array,trail:Array,platforms:Dictionary={},traffic:Dictionary={},siding:Dictionary={})->Dictionary:
	var p:Vector3=a.pos
	var q:Vector3=b.pos
	if p.distance_to(q)<MIN_DISTANCE:return {"error":"Keep stops at least 48 m apart"}
	var route:=[]
	var signals:=[]
	var intermediate:={}
	var profile:Dictionary
	match a.kind:
		"terminal":
			if trail.size()<2:return {"error":"Drive and record a route between Tern terminals first"}
			route=trail.duplicate()
			if p.distance_to(route.back())<p.distance_to(route.front()):route.reverse()
			if p.distance_to(route.front())>40. or q.distance_to(route.back())>40.:
				var start:=p.distance_to(route.front())
				var finish:=q.distance_to(route.back())
				return {"error":"Drive ends %.0f m from origin and %.0f m from destination · both must be within 40 m"%[start,finish],
					"road_fault":route.front() if start>40. else route.back()}
			route.push_front(p)
			route.append(q)
			profile=_road(w,route)
		"station":
			route.append(p)
			for uid in via:
				var m:Dictionary=w.works.sites.get(uid,{})
				if m.get("kind") not in ["signal","station"] or uid in signals or uid in [a.id,b.id]:return {"error":"Invalid or repeated stop or signal"}
				if m.kind=="station":
					if intermediate.size()>=preload("res://scripts/frontier/transit/calls.gd").LIMIT:return {"error":"Use up to eight intermediate stations"}
					intermediate[uid]=true
				route.append(m.pos)
				signals.append(uid)
			route.append(q)
			# A later service at an existing station must use the track
			# through its gantry. Ease out to a switch beyond the platform.
			var skip_origin:=false
			# Insert straight throats on either side of a station. The marked
			# centre stays exactly on the platform after the bends are eased.
			var select:=[]
			if intermediate or siding:
				var original:=route.duplicate()
				route=[p]
				for idx in signals.size():
					var uid:int=signals[idx]
					var point:Vector3=original[idx+1]
					if uid in siding:
						# A diverging service gets its own length of rail. Keep the
						# adjacent main track open between the two protected frogs.
						var lead:Vector3=(point-original[idx]).slide(Vector3.UP)
						var exit:Vector3=(original[idx+2]-point).slide(Vector3.UP)
						if minf(lead.length(),exit.length())<81. or lead.normalized().dot(exit.normalized())<.96:
							return {"error":"Signal %03d needs a straight 81 m approach on both sides for a siding. Move the post or use the main track."%uid}
						var offset:Vector3=(lead.normalized()+exit.normalized()).normalized().cross(Vector3.UP)*float(siding[uid])*7.4
						for i:int in [-1,0,1]:
							if i==0:select.append(route.size()-1)
							route.append(point+offset+(lead if i<0 else exit).normalized()*float(i)*28.)
						continue
					if not intermediate.has(uid):
						select.append(route.size()-1)
						route.append(point)
						continue
					var inbound:Vector3=(point-original[idx]).slide(Vector3.UP)
					var outbound:Vector3=(original[idx+2]-point).slide(Vector3.UP)
					if minf(inbound.length(),outbound.length())<41.:return {"error":"Leave 41 m clear on both sides of "+str(uid)}
					var axis:Vector3=platforms.get(uid,(inbound.normalized()+outbound.normalized()).normalized())
					if axis.dot(inbound)<0.:axis=-axis
					if axis.dot(inbound.normalized())<.4 or axis.dot(outbound.normalized())<.4:
						return {"error":"Add a signal to straighten the approach to platform %d"%uid}
					route.append(point-axis*16.)
					select.append(route.size()-1)
					route.append(point)
					route.append(point+axis*16.)
				route.append(q)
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
			if not profile.has("error") and (intermediate or siding):
				var original:Array=profile.markers
				profile.markers=[]
				for idx in select:profile.markers.append(original[idx])
		"hopper":
			profile=Flight.plan(w,a,b,traffic)
		_:return {"error":"Choose an origin terminal"}
	if profile.has("error"):return profile
	var path:PackedVector3Array=profile.path
	var offsets:=_offsets(path)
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
	var result:={"error":"","path":path,"length":length,"offsets":offsets,"blocks":boundaries,
		"duration":seconds,"signals":limits,"via":signals,"kind":a.kind,"a":a.id,"b":b.id}
	if a.kind=="station":result.bed=profile.bed
	if intermediate:
		result.calls=[]
		for uid in intermediate:
			var point:Vector3=sample(result,limits[uid])
			if absf(point.y-w.works.sites[uid].pos.y-BED_HEIGHT)>1.05:
				return {"error":"Track would miss platform %03d. Level the approach or move the stop."%uid}
			result.calls.append(preload("res://scripts/frontier/transit/calls.gd").ticket(uid,limits[uid]))
	if siding:result.siding=siding.duplicate()
	if a.kind=="hopper":result.ballistic=profile.ballistic
	return result


static func _offsets(path:PackedVector3Array)->PackedFloat32Array:
	var offsets:=PackedFloat32Array([0.])
	for i in range(1,path.size()):offsets.append(offsets[-1]+path[i-1].distance_to(path[i]))
	return offsets

# The recorded samples lie at axle height. Before endpoints are assigned,
# seat the final sample on the terrain just like the rest of the road.
static func inspect_road(w,trail:Array)->Dictionary:
	if trail.size()<2:return {"error":"Drive farther before checking grade"}
	var points:=trail.duplicate()
	var end:Vector3=points.back()
	end.y=w.geo.floor_at(end+Vector3.UP*.8)
	points[-1]=end
	var road:=_road(w,points)
	if road.has("error"):return road
	var offsets:=_offsets(road.path)
	return {"path":road.path,"kind":"terminal","offsets":offsets,"length":offsets[-1]}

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
			return {"road_fault":path[i],"error":"Road grade too steep near %.0f, %.0f m · drive a gentler approach"%[path[i].x,path[i].z]}
	return {"path":path}


static func _append_span(path:PackedVector3Array,q:Vector3)->void:
	var p:=path[-1]
	var segments:=maxi(1,ceili(p.distance_to(q)/4.))
	for j in range(1,segments+1):path.append(p.lerp(q,float(j)/segments))


static func _support_shoulders(w,path:PackedVector3Array)->bool:
	# Sleepers span both rails. On a transverse slope, the uphill end can
	# hit ground while the centre is clear. Allow a short adjustable foot
	# under either end of the span. Never add offsets cumulatively.
	var lift:=PackedFloat32Array()
	var changed:=false
	lift.resize(path.size())
	for i in range(1,path.size()):
		var step:=path[i]-path[i-1]
		var side:=Vector3(step.z,0.,-step.x).normalized()*1.4
		for sample in 4:
			var point:=path[i].lerp(path[i-1],float(sample)/3.)
			for offset:Vector3 in [-side,Vector3.ZERO,side]:
				var edge:=point+offset
				if not w.geo.solid(edge):continue
				var shoulder:float=w.geo.floor_at(edge+Vector3.UP*MAX_SHIM)
				var need:=shoulder-edge.y+.10
				if need<=0. or need>MAX_SHIM:continue
				changed=true
				lift[i]=maxf(lift[i],need)
				lift[i-1]=maxf(lift[i-1],need)
	for i in path.size():
		if lift[i]>0.:path[i]+=Vector3.UP*lift[i]
	return changed


static func _grade(path:PackedVector3Array)->void:
	# The backward pass starts the climb early enough for both directions.
	for reverse in [false,true]:
		for j in range(1,path.size()):
			var i:=path.size()-1-j if reverse else j
			var prev:=i+1 if reverse else i-1
			var at:=path[i]
			var delta:=path[prev]-at
			var step:=Vector2(delta.x,delta.z).length()
			at.y=maxf(at.y,path[prev].y-step*MAX_GRADE)
			path[i]=at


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
		at.y=floor_m+BED_HEIGHT
		path[i]=at
	# Check the shoulder against the true graded track, including viaducts.
	# Correct a shortfall once and enforce approach grades again.
	_grade(path)
	if _support_shoulders(w,path):_grade(path)
	for i in path.size():
		var at:=path[i]
		var rise:=at.y-bed[i]
		if rise>MAX_SPAN_HEIGHT or (rise>1.05 and i in [0,path.size()-1]):
			return {"error":"Track exceeds a 14% approach or 29 m bridge. Add signals along a gentler route or excavate.","fault":"Grade limit",
				"obstruction":Vector3(at.x,bed[i],at.z),"fault_index":i,"path":path,"bed":bed}
		if i==0:continue
		var flat:=path[i]-path[i-1]
		var side:=Vector3(flat.z,0.,-flat.x).normalized()*1.4
		for sample in 4:
			var q:=at.lerp(path[i-1],float(sample)/3.)
			for offset:Vector3 in [-side,Vector3.ZERO,side]:
				var ground:bool=w.geo.solid(q+offset)
				if ground or w.geo.solid(q+offset+Vector3.UP*3.1):
					return {"error":"Clear a 3 m wide, 3.6 m high rail bore near %.0f, %.0f or route via a signal"%[q.x,q.z],
						"fault":"Cut the bank" if ground else "Low ceiling","obstruction":q+offset,"fault_index":i,"path":path,"bed":bed}
	return {"path":path,"markers":markers,"bed":bed}


# Compute the overview once per survey. Horizontal positions follow arc
# length, even where a curve has more samples than a straight segment.
static func elevations(line:Dictionary)->Dictionary:
	var path:PackedVector3Array=line.path
	var bed:PackedFloat32Array=line.bed
	var length:=0.
	var distance:=PackedFloat32Array([0.])
	var grade:=0.
	var tallest:=0.
	var top:float=path[0].y
	var bottom:float=bed[0]
	for i in path.size():
		if i:
			var delta:=path[i]-path[i-1]
			length+=delta.length()
			distance.append(length)
			grade=maxf(grade,absf(delta.y)/maxf(.001,Vector2(delta.x,delta.z).length()))
		top=maxf(top,path[i].y)
		bottom=minf(bottom,bed[i])
		tallest=maxf(tallest,path[i].y-bed[i])
	var low:=floorf(bottom)-1.
	var high:=maxf(low+4.,ceilf(top)+1.)
	var surface:=PackedVector2Array()
	var track:=PackedVector2Array()
	for i in path.size():
		var u:=distance[i]/maxf(length,.001)
		surface.append(Vector2(u,(high-bed[i])/(high-low)))
		track.append(Vector2(u,(high-path[i].y)/(high-low)))
	return {"surface":surface,"track":track,"low":low,"high":high,"length":length,
		"grade":grade*100.,"height":tallest,"fault_metres":distance[line.get("fault_index",0)]}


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
