extends RefCounted
## A splice is an independent recording. The source remains available to
## the driver and to commissioned services until the two separate approvals.
const Trace:=preload("res://scripts/frontier/play/track_log.gd")
const Profile:=preload("res://scripts/frontier/transit/profile.gd")
var first:=-1
var last:=-1
var trace:=Trace.new()

func active()->bool:return first>=0

func clear()->void:
	first=-1
	last=-1
	trace=Trace.new()

func snapshot()->Dictionary:
	return {"first":first,"last":last,"points":trace.points.duplicate()}

func restore(data:Dictionary)->void:
	clear()
	if data.is_empty():return
	first=data.first
	last=data.last
	var points:Array[Vector3]=[]
	points.assign(data.points)
	trace.load_path(points)

static func valid(record:Dictionary)->bool:
	if not record.get("stretch") is Dictionary or record.has("trail_join") or not record.get("vehicle",0):return false
	var s:Dictionary=record.stretch
	if not s.get("first") is int or not s.get("last") is int or not s.get("points") is Array:return false
	if s.first<0 or s.last<=s.first or s.last>=record.get("trail",[]).size():return false
	if s.points.is_empty():return not record.get("recording",false)
	for p in s.points:
		if not p is Vector3 or not p.is_finite():return false
	return joined(s.points[0],record.trail[s.first])

static func joined(at:Vector3,anchor:Vector3)->bool:
	return at.distance_to(anchor)<=Trace.RESUME_RADIUS and absf(at.y-anchor.y)<=1.2

func start_reason(f,index:=-1)->String:
	if index==-1:index=first
	if f.recording or index<0 or index>=f.trail.size() or not f.rover or f.swing.active:return "Recorder unavailable"
	if not joined(f.rover.position,f.trail[index]):return "Park within 3 m of the start on the same level"
	if f.rover.linear_velocity.length()>1.2:return "Brake below 4 km/h to start"
	return ""

func begin(f)->String:
	var reason:=start_reason(f)
	if reason!="":return reason
	trace=Trace.new()
	trace.append(f.rover.position)
	f.recording=true
	return ""

# Keep both original anchors exact. Replace only the interior. Endpoint
# samples may be up to half a sampling interval from their anchors.
func splice(source:Array[Vector3])->Array[Vector3]:
	var points:Array[Vector3]=source.slice(0,first+1)
	for i in range(1,trace.points.size()-1):
		var p:=trace.points[i]
		if i==trace.points.size()-2 and p.distance_to(source[last])<1.:continue
		points.append(p)
	points.append_array(source.slice(last))
	return points

func check(w,source:Array[Vector3])->String:
	var points:=trace.points
	if not active() or last>=source.size() or points.is_empty():return "Select and drive a stretch first"
	if not joined(points.front(),source[first]):return "Start missed · re-drive from the first marker"
	if not joined(points.back(),source[last]):return "End missed · stop within 3 m on the same level"
	for i in range(1,points.size()):
		if points[i].distance_to(points[i-1])>Trace.INTERVAL+1.:return "Gap in the recording · re-drive this stretch"
	var result:=splice(source)
	var end:=result.size()-(source.size()-last)
	if end<=first+1:return "No interior sample · drive a longer stretch"
	for i in range(first+1,end+1):
		if result[i].distance_to(result[i-1])>Trace.INTERVAL+Trace.RESUME_RADIUS+1.:
			return "Gap at the join · re-drive closer to the markers"
	# Include the approach and exit. An unrelated bad grade elsewhere
	# must not prevent fixing several separate trouble spots in turn.
	var section:=result.slice(maxi(0,first-1),end+2)
	return Profile.inspect_road(w,section).get("error","")

func apply(f)->String:
	if f.recording:return "Stop the recorder first"
	var reason:=check(f.w,f.trail)
	if reason!="":return reason
	var revised:=splice(f.trail)
	f.trail.assign(revised)
	f.trace.load_path(f.trail)
	f.trail_id+=1
	if f.w.pilot.pin.has("trace"):f.w.pilot.pin={}
	clear()
	return ""
