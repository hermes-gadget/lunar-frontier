extends SceneTree
const Region=preload("res://scripts/frontier/geo/region.gd")
const HOME:=Vector3(0.,0.,0.)
var errors:=0
var checks:=0


func _initialize()->void:
	_run.call_deferred()


func expect(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		errors+=1
		if errors<15:printerr("Failed: "+why)


func _run()->void:
	var start:=Time.get_ticks_msec()
	var region:=Region.new()
	region.configure(7118,0)
	print("Survey in %d ms, %d deposits, %d caves"%[Time.get_ticks_msec()-start,region.deposits.size(),region.caves.size()])
	expect(region.caves.size()==48,"major and minor caves")
	expect(region.spawn.is_equal_approx(HOME),"bench starts on level bedrock")
	for i in 5:
		var home:Vector3=region.survey.landings[i]
		expect(region.sun_visible(home+Vector3.UP*1.6,Vector3(0,.128,-.991774)),"Earth visible from "+Region.SPAWNS[i])
		for j in 12:
			var p:=Vector2(home.x,home.z)+Vector2.RIGHT.rotated(TAU*j/12.)*7.
			expect(absf(region.height_at(p)-home.y)<.09,"flat pod zone")
		for item in ["ore","silica","basalt"]:
			var samples:=region.nearest(item,home,3,"sample")
			expect(samples.size()==3 and samples[2].pos.distance_to(home)<200.,"reachable samples")
			var distance:=home.distance_to(region.nearest(item,home,1,"seam")[0].pos)
			expect(distance>=150. and distance<=500.,"starter seam distance")
		for item in ["ice","ilmenite","sulphur","nickel","zircon"]:
			var r:=home.distance_to(region.nearest(item,home,1,"seam")[0].pos)
			var ok:bool=(r>760. and r<2010.) if item=="ice" else ((r>1950. and r<5100.) if item in ["ilmenite","sulphur"] else (r>4500. and r<9100.))
			expect(ok,"district %s resource %s range %.1f"%[Region.SPAWNS[i],item,r])
	for cave in region.caves:
		var base:Vector3=cave.center
		expect(not region.solid(base+Vector3.UP*2.) and region.solid(base-Vector3.UP),"gallery clear "+cave.name)
		expect(absf(region.floor_at(base+Vector3.UP)-base.y)<.2,"gallery floor")
		var previous:=base.y
		var blocked:=false
		for j in range(-100,101):
			var t:=j*.01
			var axis:Vector2=cave.axis
			var side:=axis.orthogonal()
			var bend:float=sin(base.x+base.z)*cave.width*.48*sin(t*TAU)*(1.-absf(t))
			var q:Vector2=Vector2(base.x,base.z)+axis*t*cave.length-side*bend
			var y:=region.bed.column(q.x,q.y)[0]
			if j> -100 and (absf(y-previous)>1.65 or region.solid(Vector3(q.x,y+2.,q.y))):
				blocked=true
			previous=y
		expect(not blocked,"passable "+cave.name)
	var other:=Region.Survey.new()
	var other_bed:=Region.Bed.new()
	other_bed._map=region.bed._map
	other_bed._drift=region.bed._drift
	other.generate(other_bed,931,{})
	for d:Dictionary in region.deposits:
		if d.kind=="seam":
			expect(other.catalog[d.id].pos==d.pos,"fixed seams")
	expect(other.caves.back().center!=region.caves.back().center,"variable side caves")
	expect(other.deposits[1].pos!=region.deposits[1].pos,"variable samples")
	for item:String in Region.Survey.FIELD:
		var finds:=region.nearest(item,HOME,200,"rare")
		expect(finds.size()==Region.Survey.FIELD[item],"find count "+item)
		for d:Dictionary in finds:expect(not region.solid(d.pos+Vector3.UP*.17),"accessible "+d.id)
	var gem:Dictionary=region.nearest("crystal",HOME,1)[0]
	var seam:Dictionary=region.nearest("ore",HOME,1,"seam")[0]
	expect(region.take(gem.id,3)==1 and region.take(gem.id,1)==0,"unique")
	expect(region.take(seam.id,191)==191 and seam.amount==-1,"permanent")
	var cut:={"mode":"dig","pos":Vector3.ZERO,"size":Vector3.ONE*4.}
	var box:=[AABB(Vector3(-3,-3,-3),Vector3.ONE*6.)]
	expect(not region.preview(cut,box).ok,"occupied")
	expect(region.edit(cut).ok and not region.edit(cut).ok,"no repeated excavation")
	var tunnel:={"mode":"tunnel","pos":Vector3(32,-6,0),"size":Vector3(6,4,26),"yaw":PI/2.}
	expect(region.edit(tunnel).ok,"3D bore")
	for x in range(20,44):
		expect(region.solid(Vector3(x,-1,0)) and not region.solid(Vector3(x,-3,0)) and region.solid(Vector3(x,-7,0)),"overhang")
		expect(is_equal_approx(region.floor_at(Vector3(x,-3,0)),-6.),"floor beneath overhang")
	var saved:=region.snapshot()
	region.free()
	var second:=Region.new()
	second.configure(489,3,saved)
	expect(second.take(gem.id)==0 and second.spawn.is_equal_approx(HOME),"persistent seed and rare identity")
	expect(is_equal_approx(second.floor_at(Vector3(32,-3,0)),-6.),"persistent dig")
	second.set_quality(0)
	root.add_child(second)
	start=Time.get_ticks_msec()
	second.follow(Vector3(32,-3,0))
	print("Loaded edited site in %d ms"%[Time.get_ticks_msec()-start])
	for frame in 3:await physics_frame
	for x in [31.88,32.0,32.17]:
		for z in [-.12,0.,.11]:
			var p:=Vector3(x,-4.,z)
			for dir in [Vector3.UP,Vector3.DOWN,Vector3.BACK,Vector3.FORWARD]:
				var ray:=PhysicsRayQueryParameters3D.create(p,p+dir*8.,1)
				var hit:=second.get_world_3d().direct_space_state.intersect_ray(ray)
				expect(not hit.is_empty(),"solid crossing %s %s"%[p,dir])
				if not hit.is_empty() and absf(dir.y)>.5:
					expect(absf(hit.position.y-(-6. if dir.y<0. else -2.))<.05,"correct floor and ceiling")
	var vent:={"mode":"dig","pos":Vector3(32,-1.4,0),"size":Vector3.ONE*6.}
	start=Time.get_ticks_msec()
	expect(second.edit(vent).ok,"skylight")
	print("4-chunk cut in %d ms"%[Time.get_ticks_msec()-start])
	for frame in 2:await physics_frame
	var ray:=PhysicsRayQueryParameters3D.create(Vector3(32,8,0),Vector3(32,-10,0),1)
	var hit:=second.get_world_3d().direct_space_state.intersect_ray(ray)
	expect(not hit.is_empty() and absf(hit.position.y+6.)<.05,"skylight crosses chunk border")
	var grade:={"mode":"grade","pos":Vector3(0,.5,0),"size":Vector3(10,6,10)}
	expect(second.edit(grade).fill>0. and second.height(0,0)==.5,"grade and fill")
	expect(not second.edit(grade).ok,"repeated grade")
	second.queue_free()
	await process_frame
	print("%d terrain checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)
