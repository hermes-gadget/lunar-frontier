extends SceneTree
## Test actual streamed hulls. No fixture boulders or edited survey data.
const Region=preload("res://scripts/frontier/geo/region.gd")
var errors:=0
var checks:=0


func _initialize()->void:
	_run.call_deferred()


func expect(ok:bool,why:String)->void:
	checks+=1
	if ok:return
	errors+=1
	printerr("Failed: ",why)


func _spawn(saved:Dictionary={})->Region:
	var geo:=Region.new()
	geo.configure(227 if saved.is_empty() else 8801,0,saved)
	geo.set_quality(0)
	root.add_child(geo)
	geo.follow(geo.spawn)
	return geo


func _hit(geo:Region,row:Array)->Dictionary:
	var p:Vector3=row[0].origin
	return geo.target_rock(p+Vector3.UP*6.,Vector3.DOWN,RID(),8.)


func _group(geo:Region)->Array:
	# Four separated, exposed rocks belonging to a single compound body.
	var rocks:=geo._geology
	for k:Vector2i in rocks._physical:
		if k.x>=0 and k.y>=0:continue
		if rocks._zones[k].size()<4:continue
		var found:=[]
		for row:Array in rocks._zones[k]:
			if row[0].basis.x.length()>3.:continue
			var isolated:=true
			for peer:Array in rocks._zones[k]:
				if peer[3]!=row[3] and row[0].origin.distance_to(peer[0].origin)<5.:isolated=false
			if isolated and _hit(geo,row).get("id")==row[3]:found.append(row)
		if found.size()>=4:return found
	return []


func _scatter(geo:Region,where:Vector3)->Dictionary:
	var result:={}
	geo._geology._scatter(Vector2(where.x,where.z),result)
	return result


func _visible_count(geo:Region)->int:
	var total:=0
	var rocks:=geo._geology
	for key:int in rocks._groups:
		var group:=rocks._groups[key]
		if group.visible and key<rocks._rocks.size():total+=group.multimesh.visible_instance_count
	return total


func _stream_slots(rows:Array)->void:
	var previous:=[rows[0],rows[1],rows[2]]
	var replacement:=Region.Outcrops._stable_slots(previous,[rows[2],rows[3],rows[0]])
	expect(replacement==[rows[0],rows[3],rows[2]],"stream entrants replace only vacated slots")
	var smaller:=Region.Outcrops._stable_slots(previous,[rows[2],rows[1]])
	expect(smaller==[rows[2],rows[1]],"a shrinking batch compacts only its tail")
	var larger:=Region.Outcrops._stable_slots(previous,[rows[3],rows[2],rows[0],rows[1]])
	expect(larger==[rows[0],rows[1],rows[2],rows[3]],"growing a batch preserves surviving indices")


func _seated_gravel(geo:Region)->void:
	var drops:=0
	var suspended:=0
	for tile:Array in geo._geology._gravel.values():
		for row:Array in tile:
			var p:Vector3=row[0].origin
			var ground:=geo.bed.base(p.x,p.z)
			var triangle:=geo._geology._gravel_floor(Vector2(p.x,p.z))
			if p.y<ground-.0001:drops+=1
			if p.y>minf(ground,triangle)+.00001:suspended+=1
	expect(drops>0 and suspended==0,"loose chips settle onto the visible one-metre triangles")


func _detail(geo:Region,quality:int)->void:
	var rocks:=geo._geology
	expect(geo.material.get_shader_parameter("surface_detail")==quality and
		geo.rock_material.get_shader_parameter("surface_detail")==quality,"live geological materials %d"%quality)
	var small:=Transform3D(Basis.from_scale(Vector3.ONE*.52),Vector3.RIGHT*65.)
	var large:=Transform3D(Basis.from_scale(Vector3.ONE*4.),small.origin)
	expect(rocks._clast_detail(small,Vector2.ZERO)==0,"small distant fragment stays inexpensive")
	expect(rocks._clast_detail(large,Vector2.ZERO)==quality,"retain the wider silhouette up to the preset cap")
	expect(rocks._gravel.size()<=25,"bounded decorative cache")
	expect(rocks._spray.size()<=36 and (not rocks._spray.is_empty())==(quality>=2),
		"centimetre chips stay local and retire completely below High")
	if quality>=2:
		var seated:=true
		var total:=0
		for cell:Vector2i in rocks._spray:
			for chip:Array in rocks._spray[cell]:
				var p:Vector3=chip[0].origin
				var horizontal:=Vector2(p.x,p.z)
				var key:=Vector2i((horizontal/rocks.SPRAY_CELL).floor())*rocks.SPRAY_CELL
				seated=seated and key==cell and p.y<=rocks._gravel_floor(horizontal)+.00001 and chip[3].r>2.
				total+=1
		expect(seated and total>50,"local fans meet the supporting triangles inside their owner cell")
		var first:Vector2i=rocks._spray.keys()[0]
		expect(rocks._spray[first]==rocks._fan(first),"stable fragment poses after recycling")


func _cut_normals(geo:Region,tile:Vector2i)->void:
	# Inspect the worker's data directly, before GPU upload or compression.
	var net:=Region.Surface.Net.new(geo.bed,tile)
	net.build()
	var intact:=false
	var tunnel:=false
	for uv:Vector2 in net.tint:
		if uv.x==2. and uv.y==0.:intact=true
		if uv.x==1. and uv.y>.45:tunnel=true
	expect(intact and tunnel,"survey normals and underground cut normals coexist in a single tile")


func _run()->void:
	var geo:=_spawn()
	await physics_frame
	await physics_frame
	var rows:=_group(geo)
	expect(rows.size()>=4,"four distinct live clasts")
	if rows.size()<4:
		geo.free()
		quit(1)
		return
	_stream_slots(rows)
	_seated_gravel(geo)
	var rock:Array=rows[0]
	var id:Vector3i=rock[3]
	var tile:=Vector2i(id.x,id.y)
	var cut:Vector3=rows[1][0].origin
	var fill:Vector3=rows[2][0].origin
	var spare:Array=rows[3]
	var world:Vector3=rock[0].origin
	for sample:Array in rows:
		var hull:ConvexPolygonShape3D=geo._geology._hulls[sample[1]]
		var axes:Basis=sample[0].basis
		var height:=0.
		for vertex in hull.points:height=maxf(height,(axes*vertex).y)
		var path:=geo._geology._track_height(sample,Vector3.RIGHT,0.)
		expect(is_equal_approx(path,height),"Wheel path samples the actual hull")
		var shoulder:=geo._geology._track_height(sample,Vector3.RIGHT,2.35)
		expect(shoulder>=0. and shoulder<=path+.001,"Suppress empty bounding corners")
		expect(geo._geology._track_height(sample,Vector3.RIGHT,-8.)==0.,"No obstruction outside the vehicle width")
	geo.follow(world)
	await physics_frame
	var target:=_hit(geo,rock)
	expect(target.id==id and target.position.is_equal_approx(world),"stable ID and centre")
	expect(target.contact.y>world.y and target.contact.y<world.y+4.,"real convex contact")
	expect(target.tint==rock[2] and is_equal_approx(target.width,rock[0].basis.x.length()),"source finish and width")
	expect(target.cost>=2 and target.cost<=4 and geo.spall_mesh()!=null,"split charge and fragment mesh")
	var eye:=world+Vector3.UP*6.
	expect(geo.target_rock(eye,Vector3.DOWN*42.,RID(),1.).is_empty(),"reach is in metres")
	expect(geo.target_rock(eye,Vector3.ZERO).is_empty(),"invalid aim")
	var block:=StaticBody3D.new()
	var plate:=CollisionShape3D.new()
	plate.shape=BoxShape3D.new()
	block.add_child(plate)
	block.position=eye+Vector3.DOWN*1.4
	root.add_child(block)
	await physics_frame
	expect(geo.target_rock(eye,Vector3.DOWN).is_empty(),"nearer structure blocks the cutter")
	expect(geo.target_rock(eye,Vector3.DOWN,block.get_rid()).get("id")==id,"operator body is excluded")
	block.collision_layer=4
	await physics_frame
	expect(geo.target_rock(eye,Vector3.DOWN).is_empty(),"parked vehicle blocks the cutter")
	block.free()
	await physics_frame
	var count:=_visible_count(geo)
	var before:=geo.snapshot()
	var original:=geo._geology._physical[tile]
	expect(not geo.clear_rock(Vector3i(id.x,id.y,991)),"reject nonexistent slots")
	expect(geo.clear_rock(id) and not geo.clear_rock(id),"cut exactly once")
	expect(_hit(geo,rock).is_empty(),"immediate targeting no longer hits split shape")
	expect(geo._geology._physical[tile]==original,"neighbouring colliders stay attached")
	expect(_visible_count(geo)==count-1,"stationary cutter sees exactly one clast disappear")
	expect(before.cleared_rocks.is_empty() and geo.snapshot().cleared_rocks==[id],"independent save snapshot")
	await physics_frame
	expect(_hit(geo,rock).is_empty(),"no stale hull")
	expect(_hit(geo,spare).get("id")==spare[3],"compound neighbour survived")
	for quality in [3,1,2,0]:
		geo.set_quality(quality)
		_detail(geo,quality)
		expect(spare in geo._geology._zones[tile] and rock not in geo._geology._zones[tile],"stable LOD %d"%quality)
	geo.follow(world+Vector3.RIGHT*680.)
	expect(not geo._geology._physical.has(tile),"unloaded collision tile")
	expect(not geo._geology._gravel.has(tile),"unloaded decorative tile")
	geo.follow(world)
	await physics_frame
	expect(_hit(geo,rock).is_empty() and _hit(geo,spare).get("id")==spare[3],"stream out and back")
	var grit:=_scatter(geo,cut)
	var cached:Array=geo._geology._gravel[tile]
	_scatter(geo,cut+Vector3.RIGHT*9.)
	expect(is_same(cached,geo._geology._gravel[tile]),"movement reuses overlapping gravel tiles")
	expect(geo.edit({"mode":"tunnel","pos":cut-Vector3.UP*9.,"size":Vector3(4.,3.,5.)}).ok,"bore below a clast")
	expect(not grit.is_empty() and grit==_scatter(geo,cut),"underground edits preserve surface gravel")
	expect(not is_same(cached,geo._geology._gravel[tile]),"a cut rechecks the supporting column")
	_cut_normals(geo,tile)
	await physics_frame
	expect(_hit(geo,rows[1]).get("id")==rows[1][3],"intact roof still supports clast")
	expect(geo.edit({"mode":"dig","pos":cut,"size":Vector3.ONE*5.}).ok,"undermine rock")
	expect(geo.edit({"mode":"fill","pos":fill,"size":Vector3.ONE*5.}).ok,"bury rock")
	await physics_frame
	expect(_hit(geo,rows[1]).is_empty() and _hit(geo,rows[2]).is_empty(),"buried and unsupported hulls removed")
	expect(_hit(geo,spare).get("id")==spare[3],"unaffected neighbour in edited sector")
	var hidden:=0
	var intact:=0
	var after:=_scatter(geo,cut)
	for style:int in grit:
		for gravel:Array in grit[style]:
			var p:Vector3=gravel[0].origin
			if Region.Bed.key(p.x,p.z)!=tile:continue
			if gravel in after.get(style,[]):intact+=1
			else:hidden+=1
	expect(intact>0 and hidden>0,"local gravel changes without removing every chip in tile")
	var saved:Dictionary=bytes_to_var(var_to_bytes(geo.snapshot()))
	expect(saved.taken==before.taken and saved.cleared_rocks==[id],"no mined material or redundant cuts")
	geo.free()
	geo=_spawn(saved)
	geo.follow(world)
	await physics_frame
	await physics_frame
	expect(geo.world_seed==before.seed and geo.snapshot()==saved,"round-trip seed, cuts and CSG")
	expect(_hit(geo,rock).is_empty() and not geo.clear_rock(id),"split persisted")
	expect(_hit(geo,rows[1]).is_empty() and _hit(geo,rows[2]).is_empty(),"terrain masking persisted")
	expect(_hit(geo,spare).get("id")==spare[3] and spare in geo._geology._zones[tile],"stable surviving slot")
	geo.free()
	before.erase("cleared_rocks")
	geo=_spawn(before)
	geo.follow(world)
	await physics_frame
	await physics_frame
	expect(_hit(geo,rock).get("id")==id,"pre-split save loads with uncut geology")
	geo.free()
	await process_frame
	print("%d clast checks, %d failures"%[checks,errors])
	quit(1 if errors else 0)
