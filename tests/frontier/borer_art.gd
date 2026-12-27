extends SceneTree
## Verify the imported G12 against the original mining footprint and the
## actual industrial network. Run this with tools/check.sh frontier/borer_art.
const View=preload("res://scripts/frontier/industry/view.gd")
const Net=preload("res://scripts/frontier/industry/network.gd")
const Borer=View.Borer
var checks:=0
var errors:=0


func check(ok:bool,label:String)->void:
	checks+=1
	if ok:return
	errors+=1
	push_error(label)


func _geometry(asset:String)->int:
	var data:=Borer._drawing(asset)
	var triangles:=0
	var cuts:=0
	var fittings:={}
	for key in data:
		var mesh:ArrayMesh=data[key]
		for i in mesh.get_surface_count():
			var mat:=mesh.surface_get_material(i) as StandardMaterial3D
			fittings[mat.resource_name]=mat
			check(mat.vertex_color_use_as_albedo and (mesh.surface_get_format(i)&Mesh.ARRAY_FORMAT_COLOR)!=0,"Vertex coat on "+key)
			triangles+=mesh.surface_get_array_index_len(i)/3
			var lane:=true
			var envelope:=true
			for p:Vector3 in mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				if key in [&"RotorA",&"RotorB"]:
					if Vector2(p.x,p.z).length()>.78:envelope=false
					if p.y<.001:cuts+=1
				elif key not in [&"GaugeA",&"GaugeB"]:
					if absf(p.z)<.65 and p.y>1.051 and p.y<2.50:lane=false
					if absf(p.x)>2.501 or absf(p.z)>2.501 or p.y>4.651 or p.y<-.001:envelope=false
			check(lane,"Clear central rail on "+key)
			check(envelope,"Ground and shop envelope on "+key)
	if asset!=Borer.FAR:
		check(cuts>10,"Carbide lands at grade")
	if asset==Borer.HIGH:
		for finish in ["GalleryCeramic","GallerySteel"]:
			check(finish in fittings and fittings[finish].normal_enabled,"Surface maps on "+finish)
	else:
		check(data.Cradle.get_surface_count()==1,"Single distance coat")
		var stock:={}
		for uv:Vector2 in data.Cradle.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]:
			stock[Vector2i((100.*uv).round())]=true
		check(stock.has_all([Vector2i(18,37),Vector2i(64,36),Vector2i(27,55)]),"Metallic and roughness pairs after V flip")
	return triangles


func _contacts(drill:Node3D,mine:Node3D)->void:
	var shapes:=drill.find_children("*","CollisionShape3D",true,false)
	var old:=mine.find_children("*","CollisionShape3D",true,false)
	check(shapes.size()==old.size(),"Shape count")
	for i in mini(shapes.size(),old.size()):
		var a:CollisionShape3D=shapes[i]
		var b:CollisionShape3D=old[i]
		check(a.get_parent().get_meta(&"piece_id")==1,"Interaction ID")
		check(a.transform==b.transform and a.shape.get_class()==b.shape.get_class(),"Mining contacts")
		if b.shape is BoxShape3D:check(a.shape.size==b.shape.size,"Body size")
		else:check(a.shape.radius==b.shape.radius and a.shape.height==b.shape.height,"Front guard")


func _grid(view:View,rig:Node3D)->void:
	var net:Net=view.net
	check(net.add(3,"fission",rig.position-Vector3.RIGHT*16.,0.),"Test supply")
	check(net.wire(4,"power",3,1)=="" and net.set_pace(1,90),"Connected gallery at 90 percent")
	check(is_equal_approx(net.process_kw(net.machines[1],100),12.) and is_equal_approx(net.process_kw(net.machines[1]),10.92),"Rated nameplate and reduced load")
	net.step(Net.TICK)
	net.step(1./60.)
	var record:Dictionary=net.snapshot()
	view._sample(rig,net.machines[1],Vector3.FORWARD)
	var pose:Transform3D=rig.get_node("RotorA").transform
	var radians:float=-8.*TAU*(Net.TICK+1./60.)*.9/net.recipes.nickel.seconds
	check(net.machines[1].running and pose.basis.is_equal_approx(Basis(Vector3.UP,radians)),"Interpolate at actual drive speed")
	check(record==net.snapshot(),"Sampling cannot spend resources or advance the network")
	var saved:=Net.new()
	check(saved.restore(record),"Reload between ticks")
	view.setup(saved,0)
	rig.sample(0.,20.,"off")
	view._sample(rig,saved.machines[1],Vector3.FORWARD)
	check(rig.get_node("RotorA").transform.is_equal_approx(pose),"Exact pose after restore")
	saved.unwire(4)
	saved.step(Net.TICK)
	view._sample(rig,saved.machines[1],Vector3.FORWARD)
	var stopped:Transform3D=rig.get_node("RotorA").transform
	saved.step(1./60.)
	view._sample(rig,saved.machines[1],Vector3.FORWARD)
	check(not saved.machines[1].running and rig.get_node("RotorA").transform==stopped and not rig.get_node("Work").visible,"No interpolation while stranded")


func _run()->void:
	var net:=Net.new()
	var view:=View.new()
	root.add_child(view)
	view.setup(net,0)
	var pos:=Vector3(2.7,11.,-3.8)
	check(net.add(1,"bore",pos,PI*.5,"nickel"),"Gallery placement")
	check(net.add(2,"digger",pos+Vector3.RIGHT*11.,0.,"ore"),"Unchanged M01")
	check(net.cards.bore.size==net.cards.digger.size,"Same placement datum")
	view.refresh(pos)
	var rig:Node3D=view.stations[1].rig
	check(rig is Borer and view.stations[2].rig is View.Plant,"Independent machine drawings")
	_contacts(rig,view.stations[2].rig)
	check(rig.get_meta(&"piece_id")==1,"Rig ID")
	check(rig.get_node("RailRight").global_position.is_equal_approx(net.port(1,"belt",true)),"Aligned sled")
	check(rig.get_node("PowerPort").global_position.is_equal_approx(net.port(1,"power",true)),"Aligned insulator")
	check(rig.get_node("RotorA").position.is_equal_approx(Vector3(0,0,1.6)),"First flight")
	check(rig.get_node("RotorB").position.is_equal_approx(Vector3(0,0,-1.6)),"Return flight")
	var ghost:=view._station(net.machines[1],true)
	check(not ghost.has_meta(View.Detail.PARTS),"Single preview shell")
	for type in ["CollisionObject3D","Light3D"]:
		check(ghost.find_children("*",type,true,false).is_empty(),"No "+type+" in projection")
	ghost.free()
	var far:=_geometry(Borer.FAR)
	var low:=_geometry(Borer.LOW)
	check(not Borer._kits.has(Borer.HIGH),"Low loads no High geometry")
	var high:=_geometry(Borer.HIGH)
	check(far>0 and far*3<low and low*3<high and high<115000,"Geometry budget")
	for quality in [2,3,1,0]:
		view.setup(net,quality)
		view.refresh(pos)
		var kit:=Borer._drawing(Borer.HIGH if quality>=2 else Borer.LOW)
		check(rig==view.stations[1].rig and rig.get_node("Cradle").mesh==kit.Cradle,"Switch detail in place")
		check((rig.get_node("Cradle").material_override is ShaderMaterial)==(quality<2),"Correct coating for tier")
		for batch in rig.get_meta(View.Detail.PARTS):
			var part:MeshInstance3D=batch[0][0]
			var shell:MeshInstance3D=batch[1]
			check(shell.get_parent()==part and part.custom_aabb==shell.custom_aabb,"Coincident articulation")
			check(part.visibility_range_end==shell.visibility_range_begin and part.visibility_range_end==View.Detail.RANGE[quality],"Detail threshold")
	rig.sample(.42,20.,"live")
	var saved:Transform3D=rig.get_node("RotorA").transform
	check(not saved.basis.is_equal_approx(Basis.IDENTITY) and saved.basis.is_equal_approx(rig.get_node("RotorB").basis.inverse()),"Opposite handed screws")
	check(rig.get_node("Headstock").position.y<-.1,"Hydraulic travel")
	check(rig._lights.size()==4 and rig._lights.all(func(l):return l.visible and not l.shadow_enabled and l.distance_fade_enabled),"Work lamps")
	var cold:Basis=rig.get_node("GaugeA").basis
	rig.sample(.42,90.,"fault")
	check(rig.get_node("RotorA").transform==saved and not rig.get_node("Work").visible,"Freeze at outage")
	check(rig._lights.all(func(l):return not l.visible) and rig._pilot.emission==View.Plant.LAMPS.fault,"Cut work lamps, keep warning")
	check(rig.get_node("GaugeA").basis!=cold,"Gauge follows heat")
	rig.sample(.9,75.,"live")
	check(rig.get_node("Hatch").position.x< -1.2,"Release the batch")
	_grid(view,rig)
	view.refresh(pos+Vector3.ONE*1200.)
	check(view.stations.is_empty(),"Stream out")
	view.queue_free()
	await process_frame
	print("G12   %d far / %d Low / %d High triangles   %d checks   %d failures"%[far,low,high,checks,errors])
	quit(int(errors>0))


func _initialize()->void:
	_run.call_deferred()
