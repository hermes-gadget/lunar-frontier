extends "res://tests/routes/dispatch.gd"
## White-box contact, ring buffer and flight tests on the expedition heightfield.
const Traces:=preload("res://scripts/world/surface_traces.gd")
const Camp:=preload("res://scripts/structures/field_works.gd")
var t:=Traces.new()
var car:=Traces.Kestrel.new()
var camp:=Camp.new()


func soles() -> void:
	var point:=terrain.ground(Vector2(-61.,-59.))
	for q in range(1,5):
		t.set_detail(q)
		t.foot(point,Vector3.UP,true,true,1.,0.)
		t.foot(point+Vector3.UP,Vector3.UP,false,false,1.,0.)
		t.foot(point,Vector3.RIGHT,true,false,1.,0.)
		check(t.maps.count==0 and t.grains.generated==0,"No decks, rock tops or wall prints")
		t.foot(point,Vector3.UP,true,false,.62,0.)
		var p:=t.maps.data
		check(t.maps.resident==1 and p.r==0. and p.g<0.,"First left step")
		check(t.maps.latest.y.y>0.,"Heading")
		t.foot(point,Vector3.UP,false,false,1.7,PI)
		var r:=t.maps.data
		check(r.g>0. and r.a>p.a and r.a<=1. and t.maps.latest.y.y<0.,"Other sole, opposite direction, stronger landing")
		check(t.grains.generated>=4,"Eject dry grains")
		t.grains.advance(2.78)
		for volley in t.grains.batches:check(not volley.visible,"Ballistic flight ends")
		var limit:int=Traces.Maps.SHEETS[q]*Traces.Maps.PAGE
		for i in limit*2:
			t.maps.stamp(Transform2D(Vector2(.227,0.),Vector2(0.,.382),Vector2(.125*i,0.)),r)
		check(t.maps.count==limit*2+2 and t.maps.sheets.size()==Traces.Maps.SHEETS[q],"Bounded history")
		check(t.maps.resident==limit-Traces.Maps.PAGE+2,"Reclaimed whole page")
		check(t.maps.sheets[0].active==2,"Newest page after two wraps")
		var recent:=t.maps.snapshot()
		check(Traces.Maps.Record.valid(recent),"Chronological wrapped history is valid")
		check(recent[-6]==(limit*2-1)*.125,"Last entry matches newest step")
		var wrong:=recent.duplicate()
		wrong[6]=3.
		check(not Traces.Maps.Record.valid(wrong),"Unknown profile rejected")
		wrong[6]=1.
		wrong[7]=NAN
		check(not Traces.Maps.Record.valid(wrong),"NaN phase rejected")
		check(not Traces.Maps.Record.valid(recent.slice(1)),"Short record rejected")
		t.set_detail(0)
		check(t.maps.snapshot()==recent,"Paused history retained")
		t.set_detail(q)
		check(t.maps.snapshot()==recent,"Re-enabled history restored")
		t.set_detail(1)
		var keep:=mini(recent.size(),Traces.Maps.PAGE*Traces.Maps.SHEETS[1]*Traces.Maps.Record.STRIDE)
		check(t.maps.snapshot()==recent.slice(recent.size()-keep),"Low preserves most recent contact")
		t.set_detail(0)
		t.maps.restore(PackedFloat32Array())
		t.foot(point,Vector3.UP,true,false,1.,PI)
		check(t.maps.count==0 and t.grains.batches.is_empty() and t.maps.sheets.is_empty(),"Off releases both buffers")


func flight() -> void:
	t.set_detail(3)
	var random:=RandomNumberGenerator.new()
	random.seed=87180
	var high:=0.
	var total:=0.
	var count:=0
	for site:String in Region.SITES:
		var center:Vector3=terrain.site(site)
		for i in 130:
			var x:=center.x+random.randf_range(-65.,65.)
			var z:=center.z+random.randf_range(-65.,65.)
			var start:=terrain.ground(Vector2(x,z))
			var n:=terrain.up(x,z,.36)
			t.grains.scatter(start,n,Vector3.BACK.rotated(Vector3.UP,i),.16,random.randf_range(.4,1.38),1)
			var p:=t.grains.last_launch
			var v:=t.grains.last_velocity
			var dt:=t.grains.last_span
			var land:=p+v*dt-Vector3.UP*.81*dt*dt
			var gap:=absf(land.y-terrain.height(land.x,land.z))
			high=maxf(high,gap)
			total+=gap
			count+=1
			check(dt>0. and dt<Traces.Grains.WINDOW,"Finite flight inside lease")
			check(t.grains._above(p,v,dt-.01)>-.0001,"No buried grain before impact")
			check(t.grains._above(p,v,dt+.001)<.0001,"Descending into the grade")
			check(gap<.0005,"Land on actual grade %s  %.4f"%[site,gap])
	print("Grain impacts ",count," worst ",high," m   mean ",total/count," m")
	t.grains.advance(6.)
	for b in t.grains.batches:check(not b.visible,"Fast advance cannot revive old ejecta")


func run_wheels() -> void:
	t.set_detail(2)
	var site:=Vector2(0.,-12.)
	var p:=terrain.ground(site)
	for i in 66:
		t.tick+=1
		t._roll(2,p,Vector3.FORWARD,Vector3.UP,false,.016,1.,0.)
	check(t.maps.count==0,"Stationary wheels draw no bands")
	for i in 11:
		p=terrain.ground(site+Vector2.UP*.48*(i+1))
		t.tick+=1
		t._roll(2,p,Vector3.FORWARD,Vector3.UP,false,.016,.82,.4)
		check(t.maps.count==i+1 and is_equal_approx(t.maps.data.r,1.),"Each forward segment registered")
		check(t.maps.latest.y.y>.477 and is_equal_approx(t.maps.latest.x.length(),.556),"Rover tyre width and forward axis")
		var phase:=fposmod(t.maps.data.g+t.maps.data.b/Traces.PITCH_K,1.)
		if i>0:
			var overlap:=.021*t.maps.data.b/t.maps.latest.y.length()
			check(absf(wrapf(phase-overlap/Traces.PITCH_K-t._last[2].phase-.48*overlap/.021/Traces.PITCH_K,-.5,.5))<.001,"Tooth spacing")
	for i in 10:
		p=terrain.ground(site+Vector2.UP*.48*(10-i))
		t.tick+=1
		t._roll(2,p,Vector3.FORWARD,Vector3.UP,false,.08,.9,.02)
		check(t.maps.latest.y.y>.477 and t.maps.count==12+i,"Reverse maintains tread orientation")
	t.tick+=2
	t._roll(2,terrain.ground(site),Vector3.FORWARD,Vector3.UP,false,.016,1.,0.)
	t.tick+=1
	t._roll(2,terrain.site("Cold Cut"),Vector3.FORWARD,Vector3.UP,false,.016,1.,0.)
	check(t.maps.count==21,"No bands across jumps or recovery")


func haul() -> void:
	t.set_detail(1)
	commissioning()
	if failures:return
	camp.setup(yard,0)
	for reverse:bool in [false,true]:
		if not until("moving",reverse):return
		var before:=t.tern_segments
		var start:=f.pose(task).origin
		for i in 1800:
			yard.tick(1./60.)
			var eye:=f.pose(task,yard._accum).origin+Vector3.UP*2.
			camp.update(1./60.,eye,eye)
			t.update(1./60.,Transform3D(Basis.IDENTITY,eye),car,camp.trucks)
			if task.stage!="moving":break
		var n:=t.tern_segments-before
		print("Tern reverse ",reverse," elapsed ",yard.time,"  segments ",n,"  distance ",start.distance_to(f.pose(task).origin))
		check(n>345 and n<=544,"H8 moving on eight hubs")
		check(is_equal_approx(t.maps.data.r,2.) and is_equal_approx(t.maps.latest.x.length(),.683),"H8 profile")
		check(t.maps.latest.y.normalized().dot(Vector2.DOWN)>.9,"Same tread facing while reversing")
		keep_accounts()


func _run() -> void:
	if not terrain.read():
		quit(1)
		return
	root.add_child(t)
	t.setup(null,terrain,0)
	soles()
	flight()
	run_wheels()
	root.add_child(rocks)
	rocks.prepare(terrain,0)
	root.add_child(camp)
	haul()
	car.free()
	camp.free()
	rocks.free()
	t.free()
	await process_frame
	print("Soil contacts and flights. Checks ",checks,"  errors ",failures)
	quit(int(failures>0))
