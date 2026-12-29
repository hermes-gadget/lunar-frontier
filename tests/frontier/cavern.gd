extends SceneTree
## Survey locomotion checks through all existing entrances, not just metadata.
const Region=preload("res://scripts/frontier/geo/region.gd")
var errors:=0
var checks:=0
var greatest:=0.
var narrowest:=1000.
var routes:=0


func _initialize()->void:_run.call_deferred()


func expect(ok:bool,why:String)->void:
	checks+=1
	if ok:return
	errors+=1
	if errors<=18:printerr("Failed: "+why)


func _path(field,c:Dictionary,points:PackedVector2Array,title:String)->void:
	routes+=1
	var worst:=0.
	var tight:=100.
	var prev:=Vector3.INF
	var gap:=false
	for j in points.size():
		var q:=points[j]
		var stack:Array=field.column(q.x,q.y)
		var foot:=Vector3(q.x,stack[0],q.y)
		if j>0:
			var distance:=points[j-1].distance_to(q)
			worst=maxf(worst,absf(foot.y-prev.y)/maxf(.001,distance))
		prev=foot
		if stack.size()>1:tight=minf(tight,stack[1]-foot.y)
		# Four additional rays around a 75 cm diameter walking capsule.
		for side in [Vector2(.38,0),Vector2(-.38,0),Vector2(0,.38),Vector2(0,-.38)]:
			var p:Vector2=q+side
			var wall:Array=field.column(p.x,p.y)
			if wall[0]-foot.y>.43 or (wall.size()>1 and wall[1]-foot.y<2.):gap=true
	greatest=maxf(greatest,worst)
	narrowest=minf(narrowest,tight)
	expect(worst<.69,"%s %s steep ramp %.3f"%[c.name,title,worst])
	expect(tight>2.12 and not gap,"%s %s narrow %.3f"%[c.name,title,tight])


func _run()->void:
	var region:=Region.new()
	region.configure(7118,0)
	var sum:=Vector3.ZERO
	var legacy:=region.deposits.filter(func(d):return d.kind in ["sample","seam","rare"])
	for d in legacy:sum+=d.pos
	expect(legacy.size()==432 and sum.distance_to(Vector3(-233280.5,23107.11,-45363.94))<.25,"legacy seed positions")
	var art:=Region.GalleryArt.new()
	art.prepare(region.bed,region.survey,0)
	root.add_child(art)
	for c in region.caves:
		if c.major:
			expect(c.crests.size()>=2,"both portals marked "+c.name)
			art.follow(c.center)
			var group:Node3D=art._groups[c.name]
			expect(group.has_node("Pointer/Lead") and group.has_node("Survey"),"survey hardware "+c.name)
		var points:=PackedVector2Array()
		var origin:=Vector2(c.center.x,c.center.z)
		var n:=ceili(2.*c.length/.45)
		for i in n+1:
			var t:=(2.*i)/n-1.
			var bend:float=sin(origin.x+origin.y)*c.width*.48*sin(t*TAU)*(1.-absf(t))
			points.append(origin+c.axis*t*c.length-c.axis.orthogonal()*bend)
		_path(region.bed,c,points,"through")
		for op in c.passages:
			var passage:=PackedVector2Array()
			var count:=ceili(c.length*(op.span.y-op.span.x)/.35)
			for j in count+1:
				passage.append(Region.Bed.Cavern.axis_point(op,float(j)/count))
			_path(region.bed,c,passage,c.formation)
	art.free()
	for seed_value in [931,17,142139]:
		var field:=Region.Bed.new()
		field._map=region.bed._map
		field._drift=region.bed._drift
		var survey:=Region.Survey.new()
		survey.generate(field,seed_value,{})
		expect(survey.caves.size()==48 and survey.deposits.filter(func(d):return d.kind in ["sample","seam","rare"]).size()==432,"legacy seed counts")
		for c in survey.caves:
			if c.major:continue
			var points:=PackedVector2Array()
			for j in 140:points.append(Region.Bed.Cavern.axis_point(c.passages[0],j/139.))
			_path(field,c,points,"seed %d"%seed_value)
		for d in survey.deposits:
			if d.kind=="rare":expect(not field.solid(d.pos+Vector3.UP*.25),"find "+d.id)
			if d.kind=="seam":expect(d.pos==region.survey.catalog[d.id].pos,"fixed seam "+d.id)
	await _contacts(region)
	print("%d paths, %d checks · %d failures · maximum grade %.3f · minimum overhead %.2f m"%[routes,checks,errors,greatest,narrowest])
	region.free()
	quit(1 if errors else 0)

func _contacts(region)->void:
	var site:Dictionary=region.caves[3]
	var crest:Vector3=site.crests[0].pos
	crest.y=region.height(crest.x,crest.z)
	expect(region.edit({"pos":crest,"size":Vector3.ONE*4.,"mode":"dig"}).ok,"excavatable skyline")
	var altered:float=region.height(crest.x,crest.z)
	expect(altered<crest.y-1.9,"cut crest")
	var clone:=Region.new()
	clone.configure(77,1,region.snapshot())
	expect(is_equal_approx(clone.height(crest.x,crest.z),altered),"replay earthworks")
	clone.free()
	region.set_quality(0)
	root.add_child(region)
	var arc:Dictionary=site.passages[0]
	region.follow(site.center)
	var section:=CapsuleShape3D.new()
	section.height=1.86
	section.radius=.36
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=section
	query.collision_mask=1
	# Wait only for the nearby gallery meshes. Bodies and visuals are
	# published together in follow(). Trace a full side route with Jolt.
	for j in range(100):
		var q:=Region.Bed.Cavern.axis_point(arc,j/99.)
		var p:=Vector3(q.x,region.bed.column(q.x,q.y)[0],q.y)
		region.follow(p)
		await physics_frame
		var space:=region.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
		var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP,p-Vector3.UP,1)
		var hit:=space.intersect_ray(ray)
		expect(not hit.is_empty() and absf(hit.position.y-p.y)<.26,"Jolt floor at %d"%j)
		query.transform=Transform3D(Basis.IDENTITY,p+Vector3.UP*1.14)
		expect(space.intersect_shape(query,1).is_empty(),"EVA clearance at %d"%j)
	var instrument:Node3D=region._galleries._groups[site.name].get_node("Pointer")
	var lead:Label3D=instrument.get_node("Lead")
	for d in region.deposits:
		if d.kind=="rare" and d.name.begins_with(site.name+" · "):region.take(d.id)
	region._galleries.follow(site.center)
	expect(lead.text=="Exit","route to egress when exhausted")
	region._galleries.set_quality(2)
	region._galleries.follow(site.center)
	expect(region._galleries._groups[site.name].has_node("Pointer/Range"),"quality refresh")
