extends SceneTree
const Recorder:=preload("res://scripts/frontier/play/track_log.gd")
var checks:=0
var errors:=0

func expect(value:bool,what:String)->void:
	checks+=1
	if not value:
		errors+=1
		push_error(what)

func _initialize()->void:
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
