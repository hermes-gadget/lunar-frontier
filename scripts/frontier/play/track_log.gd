extends RefCounted
## Cumulative odometry over the unedited recorder samples. Guidance and
## freight share the survey, but a driver's position never edits the route.
var points:Array[Vector3]=[]
var offsets:=PackedFloat64Array()
var length:=0.
var bounds:=Rect2()
var _segment:=-1
var _back:=false
var _last:=Vector3.INF

func load_path(samples:Array[Vector3])->void:
	points=samples
	offsets.clear()
	length=0.
	_segment=-1
	_last=Vector3.INF
	for i in points.size():_measure(i)

func append(p:Vector3)->void:
	points.append(p)
	_measure(points.size()-1)

func _measure(i:int)->void:
	var p:=Vector2(points[i].x,points[i].z)
	if i==0:bounds=Rect2(p,Vector2.ZERO)
	else:
		length+=points[i-1].distance_to(points[i])
		bounds=bounds.expand(p)
	offsets.append(length)

func measure()->String:
	return "%.2f km"%(length*.001) if length>=1000. else "%.0f m"%length

func _closest(p:Vector3,begin:int,end:int,back:bool)->Dictionary:
	var best:=INF
	var result:={}
	# Prefer the segment adjoining the selected departure at overlapping
	# endpoints. Stay on the local branch while crossing another leg.
	for index in range(begin,end):
		var i:=end-1-(index-begin) if back else index
		var q:=Geometry3D.get_closest_point_to_segment(p,points[i],points[i+1])
		var d:=p.distance_squared_to(q)
		if d>=best:continue
		best=d
		result={"index":i,"s":offsets[i]+q.distance_to(points[i]),"drift":sqrt(d),"nearest":q}
	return result

func sample(s:float)->Vector3:
	if s<=0.:return points.front()
	if s>=length:return points.back()
	var i:=offsets.bsearch(s)
	var span:=offsets[i]-offsets[i-1]
	return points[i-1].lerp(points[i],(s-offsets[i-1])/maxf(.0001,span))

func read(p:Vector3,back:bool,speed:float)->Dictionary:
	if points.size()<2 or length<1.:return {}
	var row:={}
	if _segment>=0 and _back==back and _last.distance_squared_to(p)<32.*32.:
		row=_closest(p,maxi(0,_segment-5),mini(points.size()-1,_segment+6),back)
	# Avoid scanning kilometres of distant samples on every frame. A
	# deliberate detour or a reload can reacquire the full recording.
	if row.is_empty() or (row.drift>16. and _last.distance_squared_to(p)>8.*8.):
		row=_closest(p,0,points.size()-1,back)
		_last=p
	elif row.drift<=16.:_last=p
	_segment=row.index
	_back=back
	var dir:float=-1. if back else 1.
	var along:float=row.s if back else length-row.s
	var lead:=clampf(7.+absf(speed)*1.08,8.,21.)
	row.rejoin=row.drift>9.
	row.remaining=along+row.drift
	row.aim=row.nearest if row.rejoin else sample(row.s+lead*dir)
	row.arrived=along<4. and row.drift<5.
	return row
