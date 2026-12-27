extends SceneTree
## Exercise actual terrain and structure collision, not just projected XZ.
## One isolated scene, no shell dependencies, saves or recorded inputs.
const Traces:=preload("res://scripts/frontier/geo/contact.gd")
const DT:=1./60.
var field:=Traces.Geo.new()
var eva:=Traces.Engineer.new()
var traces:=Traces.new()
var car:=Traces.Rover.new()
var checks:=0
var failures:=0
var quality:=0
var density:=1

func _initialize()->void:_run.call_deferred()

func check(condition:bool,label:String)->void:
	checks+=1
	if not condition:
		printerr("FAIL  ",label)
		failures+=1

func _setup(district:=0)->void:
	RenderingServer.render_loop_enabled=false
	field.configure(115810,district)
	field.set_quality(quality)
	root.add_child(field)
	field.follow(field.spawn)
	eva.make()
	root.add_child(eva)
	root.add_child(traces)
	traces.setup(field,eva,density)

func _walk(at:Vector3,steps:=214)->void:
	eva.seat(false)
	eva.warp(at+Vector3.UP*.1)
	for i in steps:
		await physics_frame
		eva.travel(DT,Vector2.UP if i>=36 else Vector2.ZERO,false,false)
		traces.update(DT,eva.eye_transform(),null)

func _last_foot()->Vector3:
	var page:=traces.maps.pages[0]
	return Vector3(page.entries[-6],page.entries[-4],page.entries[-5])

func _boots()->void:
	await _walk(field.ground(Vector2(field.spawn.x,field.spawn.z+4.3)))
	check(traces.footsteps>=5 and traces.dust.generated>10,"EVA strides on the real streamed tile")
	if not traces.footsteps:return
	var toe:=_last_foot()
	var count:=traces.footsteps
	var launch:=traces.dust.last_launch
	var duration:=traces.dust.last_span
	var landing:=launch+traces.dust.last_velocity*duration-Vector3.UP*.81*duration*duration
	check(duration>0. and duration<2.4 and not traces._soil(landing,.01).is_empty(),"One 1.62 m/s² hop to the collision surface")
	eva.step.emit(toe,Vector3.UP,true,true,1.)
	eva.step.emit(toe+Vector3.UP*.20,Vector3.UP,false,false,1.)
	eva.step.emit(toe,Vector3.RIGHT,false,false,1.)
	eva.comfortable=true
	eva.step.emit(toe,Vector3.UP,false,false,1.)
	eva.comfortable=false
	check(traces.footsteps==count,"Metal, missing soil, wall and indoor events ignored")
	await physics_frame
	eva.travel(DT,Vector2.ZERO,false,true)
	eva.step.emit(toe,Vector3.UP,true,false,1.)
	check(not eva.is_on_floor() and traces.footsteps==count,"No contacts while airborne")
	eva.seat(true)
	var prior:=traces.maps.resident
	var result:=field.edit({"mode":"dig","pos":toe,"size":Vector3.ONE*2.1})
	traces.update(DT,eva.eye_transform(),null)
	check(result.ok and traces.maps.resident<prior and traces.maps.resident>0,"Excavation retires only affected prints")
	for i in 165:traces.update(DT,eva.eye_transform(),null)
	for volley in traces.dust.batches:check(not volley.visible,"No lingering dust after impact")

func _drive(at:Vector3,metres:float,reverse:=false)->void:
	eva.seat(true)
	if not car.is_inside_tree():
		car.make(quality)
		root.add_child(car)
	car.recover(Transform3D(Basis.IDENTITY,at+Vector3.UP*.22))
	for i in 110:await physics_frame
	var start:=car.position
	var old:=traces.segments
	var grains:=traces.dust.generated
	car.drive(-1. if reverse else 1.,0.,0.,false)
	var elapsed:=0
	var ticks:=0
	for i in 540:
		await physics_frame
		var begin:=Time.get_ticks_usec()
		traces.update(DT,car.transform,car)
		elapsed+=Time.get_ticks_usec()-begin
		ticks+=1
		if absf(start.z-car.position.z)>=metres:break
	print("Drive %.2f m   %.2f m/s   %d strips   %d grains   %.1f µs/update"%[
		start.distance_to(car.position),car.speed_mps,traces.segments-old,
		traces.dust.generated-grains,float(elapsed)/ticks])
	check(absf(start.z-car.position.z)>=metres,"Powered drive covers test strip")

func _deck()->void:
	var body:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=Vector3(8.,.1,26.)
	body.add_child(shape)
	root.add_child(body)
	var start:=field.ground(Vector2(field.spawn.x+18.,field.spawn.z+5.))
	body.position=start+Vector3(0.,.95,-4.)
	await physics_frame
	var prints:=traces.footsteps
	await _walk(start+Vector3.UP,102)
	check(eva.is_on_floor() and traces.footsteps==prints,"Untagged construction is not soil")
	var count:=traces.dust.generated
	await _drive(start+Vector3.UP,6.)
	check(traces.segments==0 and traces.dust.generated==count,"No tyre pressure on a deck")
	car.drive(0.,0.,1.,true)
	body.queue_free()
	await physics_frame

func _road()->void:
	var start:=field.ground(Vector2(field.spawn.x-12.,field.spawn.z+8.))
	for detail in [1,3]:
		traces.set_detail(detail)
		var count:=traces.segments
		var grains:=traces.dust.generated
		await _drive(start,12.,detail==3)
		check(traces.segments-count>70 and traces.dust.generated>grains,"Loaded suspension on soil in either direction")
		var prior:=traces.segments
		car.drive(0.,0.,1.,true)
		traces.update(DT,car.transform,car)
		car.recover(Transform3D(Basis.IDENTITY,start+Vector3.UP*2.))
		car.drive(1.,0.,0.,false)
		for i in 12:
			await physics_frame
			traces.update(DT,car.transform,car)
		check(traces.segments==prior and car.grounded_wheels==0,"Parked and airborne rover leaves no bridge")
	car.drive(0.,0.,1.,true)

func _tunnel()->void:
	var floor_centre:=field.spawn+Vector3(8.,-8.,8.)
	var result:=field.edit({"mode":"tunnel","pos":floor_centre,"size":Vector3(6.,4.,14.)})
	check(result.ok,"New gallery under the same XZ")
	field.follow(floor_centre)
	traces.update(DT,eva.eye_transform(),null)
	var count:=traces.footsteps
	await _walk(floor_centre+Vector3.BACK*2.5,141)
	check(traces.footsteps>count+2 and eva.is_on_floor(),"EVA inside an excavated tunnel")
	check(field.height(eva.position.x,eva.position.z)-eva.position.y>6.,"Actual underground floor chosen")

func _bounded()->void:
	traces.set_detail(1)
	var limit:int=Traces.Pressure.PAGES[1]*Traces.Pressure.Maps.PAGE
	for i in limit*2+9:
		traces.maps.stamp(Transform2D(0.,Vector2(i*.34,-4100.)),110.,0.,.34,.8)
	check(traces.maps.pages.size()==Traces.Pressure.PAGES[1] and traces.maps.resident<=limit,"Bounded ring beyond first district")
	var prior:=traces.maps.resident
	var last:=traces.maps.pages[traces.maps._head].entries[-6]
	traces.set_detail(3)
	check(traces.maps.resident==prior and traces.maps.pages.back().entries[-6]==last,"Density change keeps newest pressure")
	traces.set_detail(0)
	check(traces.maps.pages.is_empty() and traces.dust.batches.is_empty(),"Off frees both effects")
	for detail in [1,2,3,4,0]:
		traces.set_detail(detail)
		check(traces.maps.level==detail and traces.dust.level==detail,"Track and particle preference "+str(detail))

func _finish()->void:
	traces.free()
	eva.free()
	car.free()
	field.free()
	await process_frame
	print("Contact   ",checks," checks   ",failures," failures")
	quit(int(failures>0))

func _run()->void:
	_setup(4)
	await _boots()
	await _deck()
	await _road()
	await _tunnel()
	_bounded()
	await _finish()
