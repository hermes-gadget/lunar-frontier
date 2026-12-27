extends SceneTree
## Exercise the real imported meshes, gallery margins and deposit batches.
## No graphical transform readback is needed by the headless renderer.
const Region=preload("res://scripts/frontier/geo/region.gd")
const Specimen=preload("res://scripts/frontier/geo/specimen.gd")
const Cavern=preload("res://scripts/frontier/geo/cavern.gd")
const PHASE={"Shelf":[0,3,4],"Scarp":[0,3,4],"Resonance":[0,5],"Inclusion":[0,6,9],
	"Vitreous":[0,7],"Strike":[0,2],"Spall":[0,2]}
const CENTRAL={"ore":5,"silica":4,"ice":1,"inclusion":3,"crystal":2}
var checks:=0
var faults:=0


func _initialize()->void:
	if not OS.get_environment("LF_PROFILE").begins_with("/tmp/lf-"):
		printerr("Use an isolated LF_PROFILE under /tmp/lf-")
		quit(2)
		return
	_run.call_deferred()


func expect(ok:bool,label:String)->void:
	checks+=1
	if ok:return
	faults+=1
	printerr("FAIL ",label)


func _meshes(quality:int)->int:
	var count:=0
	for name:String in PHASE:
		var mesh:=Specimen.piece(name,quality)
		expect(mesh.get_surface_count()==1,"one draw for "+name)
		var arrays:=mesh.surface_get_arrays(0)
		var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
		var colours:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
		var faces:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		expect(uv.size()==vertices.size() and colours.size()==vertices.size(),"facet channels "+name)
		var bounds:=mesh.get_aabb()
		expect(bounds.position.y<-.1 and bounds.end.y>.29,"buried foot and visible crown "+name)
		var observed:={}
		for texel in uv:observed[roundi(texel.x*10.)]=true
		for phase:int in PHASE[name]:expect(phase in observed,"%s phase %d"%[name,phase])
		count+=faces.size()/3
		# A cap must rotate with its blade, without long detached triangles.
		if name=="Resonance":
			var longest:=0.
			for i in range(0,faces.size(),3):
				var a:=vertices[faces[i]]
				var b:=vertices[faces[i+1]]
				var c:=vertices[faces[i+2]]
				if minf(a.y,minf(b.y,c.y))<.59:continue
				for edge in [a-b,b-c,c-a]:
					longest=maxf(longest,Vector2(edge.x,edge.z).length())
			expect(longest>.04 and longest<.32,"crystal cap width %.3f"%longest)
	for name in ["Instrument","Record","Mast"]:
		var mesh:=Specimen.piece(name,quality)
		for slot in mesh.get_surface_count():
			count+=mesh.surface_get_array_index_len(slot)/3
	return count


func _deposits(region:Region,quality:int)->void:
	var rocks:=region._geology
	rocks.set_quality(quality)
	for item:String in CENTRAL:
		var d:Dictionary=region.nearest(item,Vector3.ZERO,1,"seam" if item in ["ore","ice","silica"] else "rare")[0]
		var q:=Vector2(d.pos.x,d.pos.z)
		var first:={}
		var second:={}
		rocks._ore(q,first,{})
		rocks._ore(q,second,{})
		expect(first==second,"repeatable mineral slots "+item)
		var variant:int=CENTRAL[item]
		var key:=rocks._rocks.size()*2+variant
		var found:=false
		for row in first.get(key,[]):
			var pivot:Vector3=row[0].origin
			if pivot.distance_to(d.pos)<.015 and region.solid(pivot-Vector3.UP*.06):found=true
		expect(found,"supported core on survey return "+item)
		rocks.follow(d.pos,d.pos)
		var batch:MultiMesh=rocks._groups[key].multimesh
		expect(batch.mesh==Specimen.piece(Specimen.KINDS[variant],quality),"correct tier "+item)
	for item in ["instrument","log"]:
		var d:Dictionary=region.nearest(item,Vector3.ZERO,1,"rare")[0]
		rocks.follow(d.pos,d.pos)
		var rig:Node3D=rocks._finder[d.id]
		expect(rig.position==d.pos and rig.get_child_count()==2,"complete archive "+item)
		var expected:=Specimen.piece("Instrument" if item=="instrument" else "Record",quality)
		expect(rig.get_child(1).mesh==expected,"archive detail "+item)


func _portals(region:Region)->void:
	var art:=region._galleries
	var count:=0
	for c:Dictionary in region.caves:
		if not c.major:continue
		for retreat:bool in [false,true]:
			var shelves:={}
			art._portal(shelves,c,retreat)
			var end:Vector3=c.exit if retreat else c.pos
			var origin:=Vector2(end.x,end.z)
			var clear:=true
			var attached:=true
			var pieces:=0
			for kind:String in shelves:
				for row in shelves[kind]:
					var p:Vector3=row[0].origin
					attached=attached and region.solid(p-Vector3.UP*.06)
					clear=clear and absf((Vector2(p.x,p.z)-origin).dot(c.axis.orthogonal()))>2.6
					pieces+=1
			expect(clear and attached and pieces>0,"usable margin "+c.name+" "+str(retreat))
			count+=1
	expect(count==40,"all primary portals and returns")


func _run()->void:
	var low:=_meshes(0)
	expect(not Specimen._drawings.has(true),"Low avoids High resources")
	var region:=Region.new()
	region.configure(7118,0)
	region.set_quality(0)
	root.add_child(region)
	var before:=region.snapshot().duplicate(true)
	_deposits(region,0)
	_portals(region)
	var high:=_meshes(2)
	expect(low<high*.68 and high<42000,"mesh kit budgets")
	_deposits(region,2)
	expect(region.snapshot()==before,"inspection preserves campaign state")
	var archive:Dictionary=region.nearest("instrument",Vector3.ZERO,1,"rare")[0]
	region._geology.follow(archive.pos,archive.pos)
	expect(region.take(archive.id)==1 and not region._geology._finder.has(archive.id),"recovered case despawns immediately")
	region.free()
	await process_frame
	print("Lithology   %d checks   %d failures   %d Low / %d High kit triangles"%[checks,faults,low,high])
	quit(int(faults>0))
