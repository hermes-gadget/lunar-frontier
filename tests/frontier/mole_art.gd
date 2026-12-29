extends SceneTree
## Blender axis, colour and motion contracts shared by the two game assets.
const Machine:=preload("res://scripts/frontier/dig/machine.gd")
const Course:=preload("res://scripts/frontier/dig/course.gd")
const PARTS=["Cradle","Reel","Beacon","Crawler","Shoes","Hubs","Boom","Rams","Feed","Scavenge","Drum","Guard"]
var checks:=0
var errors:=0


func _initialize()->void:
	if not OS.get_environment("LF_PROFILE").begins_with("/tmp/lf-"):
		printerr("Use a disposable LF_PROFILE under /tmp/lf-")
		quit(2)
		return
	_run.call_deferred()


func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		errors+=1
		printerr("FAIL · ",label)


func _mesh(high:bool)->int:
	var kit:=Machine._drawings(high)
	var count:=0
	var coats:={}
	for key in PARTS:
		check(key in kit,"exported "+key)
		if key not in kit:continue
		var mesh:ArrayMesh=kit[key]
		var copies:=1
		if key=="Shoes":copies=Machine.LINKS
		if key=="Hubs":copies=2
		if key in ["Feed","Scavenge"]:copies=Machine.SPANS
		for i in mesh.get_surface_count():
			var coat:StandardMaterial3D=mesh.surface_get_material(i)
			coats[coat.resource_name]=coat
			check((mesh.surface_get_format(i)&Mesh.ARRAY_FORMAT_COLOR)!=0 and coat.vertex_color_use_as_albedo,"retained finish on "+key)
			count+=mesh.surface_get_array_index_len(i)/3*copies
	for name in ["MoleCeramic","MoleSteel","MoleGraphite","MoleLight"]:check(name in coats,"imported "+name)
	for name in ["MoleCeramic","MoleSteel"]:
		if name in coats:check(coats[name].normal_enabled==high,"normal map tier · "+name)
	var bounds:AABB=kit.Cradle.get_aabb()
	check(bounds.size.x<=4.81 and bounds.size.z<=5.21 and bounds.end.y<=3.41,"stowed build envelope")
	check(bounds.position.y>-.02 and bounds.position.y<.02,"jack contacts")
	check(kit.Drum.get_aabb().size.x>2.95 and kit.Drum.get_aabb().size.y>1.35,"transverse cutting axis")
	var radius:=0.
	for i in kit.Drum.get_surface_count():
		var vertices:PackedVector3Array=kit.Drum.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		for p in vertices:radius=maxf(radius,Vector2(p.y,p.z).length())
	check(radius>.78 and radius<.831,"picks clear the inside of the cowl")
	return count


func _folded(rig:Node3D)->void:
	var bay:=AABB(Vector3(-2.405,-.012,-2.605),Vector3(4.81,3.425,5.21))
	for part:MeshInstance3D in rig.find_children("*","MeshInstance3D",true,false):
		check(bay.encloses(part.global_transform*part.mesh.get_aabb()),"folded bounds of "+part.name)


func _drive(level:int)->void:
	var rig:=Machine.new()
	root.add_child(rig)
	rig.build(false,level)
	_folded(rig)
	var folded:=rig._drum.position
	var m:={"running":false,"drive":{"phase":"cutting","index":0,"spent":0.,"plan":Course.STANDARD.duplicate()}}
	rig.sample(m,.1)
	check(rig._deployed==0. and rig._lights.all(func(light):return not light.visible),"no deployment without power")
	m.running=true
	m.drive.index=1
	var wheel:Transform3D=rig._hubs[0].transform
	for frame in 100:rig.sample(m,1./60.)
	check(rig._crawler.position.z< -8. and rig._hubs[0].transform!=wheel,"advance and rotate drive wheels")
	check(rig._lights.size()==4 and rig._lights.all(func(light):return light.visible and not light.shadow_enabled and light.distance_fade_enabled),"work lights")
	check(rig._guard.position==rig._drum.position,"stationary cowl follows pickup")
	check((rig._rams.transform*(Vector3.FORWARD*.61)).distance_to(rig._drum.position+Vector3.BACK*.67)<.001,"ram end in bearing")
	if level>=2:
		var pose:=rig._drum.global_transform
		var shapes:=rig.find_children("*","CollisionShape3D",true,false)
		for tier:int in [0,3]:
			rig.set_quality(tier)
			var kit:=Machine._drawings(tier>=2)
			check(rig._drum.get_child(0).mesh==kit.Drum and rig._shoes.mesh==kit.Shoes,"Switch cutting head and tracks")
			check(rig._hubs[0].mesh==kit.Hubs and rig._hubs[1].mesh==kit.Hubs,"Switch both hubs")
			check(rig._hoses[0].mesh==kit.Feed and rig._hoses[1].mesh==kit.Scavenge,"Switch both hoses")
			check(rig._drum.global_transform==pose and rig.find_children("*","CollisionShape3D",true,false)==shapes,"Unchanged mechanism and collision")
	var prev:=rig._drum.transform
	rig.sample(m,.2)
	check(prev!=rig._drum.transform and rig._guard.rotation==Vector3.ZERO,"spindle rotates independently")
	m.running=false
	prev=rig._drum.transform
	rig.sample(m,.2)
	check(prev==rig._drum.transform and not rig._live.visible,"freeze tool during interruption")
	m.drive.phase="finished"
	for frame in 120:rig.sample(m,1./60.)
	check(rig._deployed==0. and rig._drum.position.is_equal_approx(folded),"stow after finishing")
	# Read back the source transform. Godot's headless rendering server
	# returns identity for every MultiMesh instance, even after a write.
	var i:=int(Machine.LINKS*.625)
	var shoe:=Machine._link(0.,i)
	var contact:=Machine._link(.1,i)
	check(shoe.origin.distance_to(contact.origin+Vector3.FORWARD*.1)<.0001,"no track slip")
	check(shoe.is_equal_approx(Machine._link(Machine.LOOP,i)),"closed track loop")
	check(rig._hubs[0].transform.is_equal_approx(wheel),"wheel phase on retraction")
	rig.free()


func _run()->void:
	var low:=_mesh(false)
	_drive(0)
	check(not Machine._kits.has(true),"no High kit resident on Low")
	var high:=_mesh(true)
	_drive(2)
	check(low>0 and low*2<high and high<115000,"triangle budget")
	var preview:=Machine.new()
	root.add_child(preview)
	preview.build(true,0)
	check(preview.find_children("*","CollisionObject3D",true,false).is_empty() and preview._lights.is_empty(),"ghost is mesh-only")
	preview.free()
	print("Mole art · %d Low / %d High triangles · %d checks · %d failures"%[low,high,checks,errors])
	quit(int(errors>0))
