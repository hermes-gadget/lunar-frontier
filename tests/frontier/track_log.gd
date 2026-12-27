extends SceneTree
const Recorder:=preload("res://scripts/frontier/play/track_log.gd")
const Profile:=preload("res://scripts/frontier/transit/profile.gd")
const Archive:=preload("res://scripts/frontier/sim/carrier_record.gd")
var checks:=0
var errors:=0

func expect(value:bool,what:String)->void:
	checks+=1
	if not value:
		errors+=1
		push_error(what)

func floor_at(_point:Vector3)->float:return 0.

func _resume()->void:
	var survey:=Recorder.new()
	var path:Array[Vector3]=[Vector3.LEFT*90.,Vector3(-30.,0.,7.),Vector3.LEFT*6.,Vector3.ZERO]
	survey.load_path(path)
	var a:={"id":3,"kind":"terminal","pos":path[0]}
	var b:={"id":7,"kind":"terminal","pos":path[-1]}
	var booked:=Profile.build({"geo":self},a,b,[],path)
	expect(booked.error=="" and booked.path.size()>20,"Assign a real Tern alignment")
	var service:=booked.duplicate(true)
	var saved:=path.duplicate()
	var length:=survey.length
	var join:=Vector3(2.9,0.,0.)
	for p:Vector3 in [join,join+Vector3.UP*.8,join+Vector3.LEFT*.8,Vector3.RIGHT*.65,Vector3.ZERO]:
		survey.join_at=join
		survey.survey(p,true)
		expect(path==saved and survey.length==length and not survey.join_at.is_finite(),"No spur at "+str(p))
	var record:={"recording":true,"trail":path,"trail_id":12,"trail_join":join}
	expect(Archive.valid(record),"Archive a stopped rejoin")
	for field in ["trail_id","trail","recording","trail_join"]:
		var bad:=record.duplicate(true)
		bad[field]={"trail_id":-1,"trail":[],"recording":false,"trail_join":Vector3.INF}[field]
		expect(not Archive.valid(bad),"Reject bad rejoin "+field)
	record.trail_join=Vector3.RIGHT*3.01
	expect(not Archive.valid(record),"A resume cannot bridge a gap")
	survey.join_at=join
	survey.survey(Vector3.RIGHT*5.99)
	expect(path==saved and survey.join_at==join,"Wait for normal sample spacing")
	survey.survey(Vector3.RIGHT*6.1)
	expect(path.size()==5 and not survey.join_at.is_finite(),"Insert first genuine new sample")
	survey.survey(Vector3.RIGHT*8.9,true)
	expect(path.size()==6 and is_equal_approx(survey.length,length+8.9),"Preserve the short final segment")
	expect(path.slice(0,4)==saved and booked==service,"Recorded extension cannot redirect the assigned Tern")
	path.clear()
	survey.load_path(path)
	survey.survey(Vector3.FORWARD*45.)
	expect(path.size()==1 and booked==service,"Replacing the trace cannot alter the assigned Tern")

func _initialize()->void:
	_resume()
	var trace:=Recorder.new()
	var points:Array[Vector3]=[]
	trace.load_path(points)
	expect(trace.read(Vector3.ZERO,true,0.).is_empty(),"No guidance before a drive")
	trace.append(Vector3.ZERO)
	expect(trace.read(Vector3.ZERO,true,0.).is_empty(),"One point is insufficient")
	trace.append(Vector3(3.,4.,0.))
	trace.append(Vector3(3.,4.,12.))
	expect(trace.length==17. and trace.measure()=="17 m","Length follows slopes")
	expect(trace.sample(2.5)==Vector3(1.5,2.,0.),"Interpolate inclined segment")
	expect(trace.sample(-6.)==points.front() and trace.sample(55.)==points.back(),"Clamp beyond ends")
	expect(trace.bounds==Rect2(0,0,3,12),"Horizontal overview bounds")
	expect(trace.read(points.back(),false,1.).arrived,"End arrival")
	expect(trace.read(points.front(),true,1.).arrived,"Return arrival")
	expect(trace.read(points.back(),true,1.).remaining==17.,"Direction change at terminus")
	var course:Array[Vector3]=[]
	for i in 401:course.append(Vector3(0.,0.,i*6.))
	for i in 5:course.append(Vector3((i+1)*6.,0.,2400.))
	for i in 400:course.append(Vector3(30.,0.,2394.-i*6.))
	var before:=course.duplicate()
	trace.load_path(course)
	expect(trace.measure()=="4.83 km","Long trip")
	var mid:=trace.read(Vector3(1.,0.,1200.),true,3.)
	expect(mid.drift==1. and mid.remaining==1201. and mid.aim.z<1200.,"Point along the return path")
	var missed:=trace.read(Vector3(14.,0.,1200.),true,5.)
	expect(missed.rejoin and missed.aim==Vector3(0,0,1200.),"Recover after an excursion")
	var bypass:=trace.read(Vector3(30.,0.,1206.),true,5.)
	expect(not bypass.rejoin and bypass.aim.z>1206.,"Acquire closer leg after changing paths")
	for i in 340:
		var p:=Vector3(30.,0.,i*6.)
		var next:=trace.read(p,true,8.)
		expect(next.drift==0. and next.aim.z>p.z and next.remaining==trace.length-i*6.,"Reverse %d"%i)
	expect(course==before,"Reading preserves source samples")
	course.append(Vector3.ZERO)
	trace.load_path(course)
	expect(trace.read(Vector3.ZERO,false,0.).remaining==trace.length,"Closed loop starts outbound")
	expect(trace.read(Vector3.ZERO,true,0.).remaining==trace.length,"Closed loop starts in reverse")
	print("Route recorder  %d checks  %d failures"%[checks,errors])
	quit(int(errors>0))
