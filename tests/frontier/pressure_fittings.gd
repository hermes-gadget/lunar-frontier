extends SceneTree
## No save or display. Exercise quality changes on installed modules, their
## real door mechanisms, lighting masks, and shared pieces of equipment.
const Hab := preload("res://scripts/frontier/hab/habitat.gd")
const View := preload("res://scripts/frontier/hab/view.gd")
const Hardware := preload("res://scripts/frontier/hab/architecture.gd")
const Rim := preload("res://scripts/world/rim_light.gd")
const KINDS := ["hearth","room","room","control","crew_wing","workshop","lab","mess","greenhouse","bunk"]
var _view := View.new()
var _hab := Hab.new()
var _checks := 0
var _failures := 0


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	_run.call_deferred()


func check(ok:bool,why:String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		push_error(why)


func _check_drawings() -> void:
	for key:String in _view._architecture._drawings:
		var mesh:ArrayMesh = _view._architecture._drawings[key]
		check(mesh.get_surface_count()==1,key+" is a single draw")
		var arrays := mesh.surface_get_arrays(0)
		var points:PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals:PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices:PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var good := points.size()==normals.size() and not indices.is_empty()
		for i in range(0,indices.size(),3):
			var a := indices[i]
			var b := indices[i+1]
			var c := indices[i+2]
			var n := (points[c]-points[a]).cross(points[b]-points[a])
			if not n.is_finite() or n.dot(normals[a]+normals[b]+normals[c])<=0.:
				good=false
				break
		check(good,key+" finite outward faces")
		if key=="Dogs":
			var ends := mesh.get_aabb()
			check(ends.position.z>-.117 and ends.end.z<.117,"Cam clears both faces of the H01 door pocket")
		if key in ["lab","mess","greenhouse","bunk"]:
			var span:Vector3 = _hab.catalog[key].size
			var envelope := AABB(Vector3(-span.x*.5,0,-span.z*.5),span)
			check(envelope.grow(.001).encloses(mesh.get_aabb()),key+" within fixture footprint")
		if key in ["Drives","Liner","AnnexLiner","room","control"]:
			var open := true
			for p in points:
				if absf(p.x)<.92 and p.y>.029 and p.y<2.2:
					open=false
					break
			check(open,key+" clear centre aisle")


func _run() -> void:
	root.add_child(_view)
	for i in KINDS.size():
		_hab.place({"id":i+1,"kind":KINDS[i],"pos":Vector3(i*31.,.9,0.),"yaw":i%4,"color":0})
	_hab.tick(5.)
	_view.set_quality(0)
	_view.setup(_hab)
	var bodies := _view.find_children("*","CollisionShape3D",true,false)
	var bulbs := _view.find_children("*","OmniLight3D",true,false)
	check(_view._architecture._drawings.is_empty(),"Low skips all fabrication")
	var base:Node3D = _view.models[1]
	var home:View.Hearth = _view.animate[1].hearth
	var panel:MeshInstance3D = home.leaves.LockOuter[0]
	var exits:MeshInstance3D = home.get_node(^"BulkheadLegends")
	check(exits.layers==home.LIGHT_MASK and exits.mesh.get_surface_count()==1,"Single protected hatch legend batch")
	var print_faces:=exits.mesh.surface_get_arrays(0)
	var normals:PackedVector3Array=print_faces[Mesh.ARRAY_NORMAL]
	var corners:PackedVector3Array=print_faces[Mesh.ARRAY_VERTEX]
	check(corners.size()==24 and normals.size()==24,"Four double-triangle prints")
	for i in range(0,corners.size(),3):
		var face:Vector3=(corners[i+2]-corners[i]).cross(corners[i+1]-corners[i])
		check(face.dot(normals[i])>0. and corners[i].y>3.11,"Print faces outward above opening")
	_view.set_quality(2)
	var preview := _view._spawn(_hab.pieces[1],true)
	check(not preview.has_meta(Hardware.GROUP),"Preview keeps original outline")
	preview.free()
	check(_view._architecture._drawings.size()==12,"Generate only the unique drawings")
	check(_view.models[2].get_node("Detail_room").mesh==_view.models[3].get_node("Detail_room").mesh,"Repeated rooms share a mesh")
	_check_drawings()
	_check_planters()
	var dog := panel.get_node("Detail_Dogs") as MeshInstance3D
	var start := dog.global_position
	home.set_doors(0.,1.)
	check(dog.global_position.distance_to(start)>.65 and dog.transform==Transform3D.IDENTITY,"Mechanism follows the outer leaf")
	check(dog.layers==panel.layers,"Mechanism follows the leaf light mask")
	var original := dog.visibility_range_end
	var liner := base.get_node("Detail_Liner") as MeshInstance3D
	var shell := base.get_node("Detail_Jacket") as MeshInstance3D
	check(liner.layers==View.Hearth.LIGHT_MASK and shell.layers==Rim.DIRECT,"Separate pressure and vacuum")
	_view._architecture.circuit(base,true,1)
	var lit := liner.material_override as ShaderMaterial
	_view._architecture.circuit(base,false,1)
	var dark := liner.material_override as ShaderMaterial
	check(lit.get_shader_parameter("power")>dark.get_shader_parameter("power"),"Emergency lighting on power loss")
	var rim := Rim.new()
	rim._set_layers(base,true)
	base.set_meta("in_terrain_shadow",true)
	_view.set_quality(3)
	check(panel.get_child_count()>=1 and panel.get_node("Detail_Dogs").visibility_range_end>original,"Ultra extends visibility")
	check(base.get_node("Detail_Jacket").layers==Rim.INDIRECT,"Preserve eclipsed exterior on live preset change")
	check(_view.find_children("*","CollisionShape3D",true,false)==bodies,"All original pick and collision shapes")
	check(_view.find_children("*","OmniLight3D",true,false)==bulbs,"No new lights")
	_view.set_quality(1)
	check(not panel.has_node("Detail_Dogs") and not base.has_meta(Hardware.GROUP),"Medium removes near hardware")
	check(_view._architecture._drawings.is_empty(),"Release the geometry cache on downgrade")
	_view.free()
	print("Pressure fittings · ",_checks," checks · ",_failures," errors")
	quit(int(_failures>0))


func _check_planters() -> void:
	var id := KINDS.find("greenhouse")+1
	var rack:View.Nursery = _view.animate[id].garden
	var galley := preload("res://scripts/frontier/hab/galley.gd").new()
	galley.install(_hab.pieces[id])
	check(rack._sprouts.size()==6 and rack._plates.size()==2,"Two tiers and both live rack labels")
	var loose := _view._draw(_view,"Planter")
	check(loose.mesh==View.Nursery.planter() and loose.mesh.get_aabb().end.y<1.,"Freestanding planter fits its pick volume")
	loose.free()
	var palettes := {}
	for crop in galley.PLANTS.size():
		var last := .32
		for stage in 5:
			galley.beds[id].crop=crop
			galley.beds[id].growth=galley.GROW*.25*stage
			rack.sample(galley,id,true)
			var mesh:ArrayMesh = rack._sprouts[0].mesh
			var top := mesh.get_aabb().end.y
			check(top>last and 1.13+top*.91<1.841,"Increasing stage height clears the upper lamp")
			last=top
			var shared := mesh==View.Nursery.planter(stage,crop) and mesh.get_surface_count()==1
			for pot:MeshInstance3D in rack._sprouts:
				shared=shared and pot.mesh==mesh and (pot.layers & View.Hearth.LIGHT_MASK)!=0
				shared=shared and pot.get_active_material(0)==mesh.surface_get_material(0)
			check(shared,"Same single surface and pressure lighting on both tiers")
			var status := "PICK" if stage==4 else "%02d%%"%(25*stage)
			check(rack._plates[0].text==galley.PLANTS[crop].to_upper()+"   /   "+status,"Live crop plate")
			if stage==4:
				var arrays := mesh.surface_get_arrays(0)
				check(arrays[Mesh.ARRAY_INDEX].size()<=3988*3,"Within the original planter triangle count")
				palettes[hash(arrays[Mesh.ARRAY_COLOR])]=true
	check(palettes.size()==galley.PLANTS.size(),"Each crop has its own pigments")
	rack.sample(_hab.galley,id,false)
	check(rack._plates[1].text.ends_with("HOLD"),"Unpowered tray on the reverse plate")
	galley.beds[id].growth=galley.GROW*.5
	galley.grow([id],1.)
	rack.sample(galley,id,true)
	check(rack._plates[0].text.ends_with("DRY") and rack._plates[1].text==rack._plates[0].text,"Both labels flag water loss")
	rack.sample(galley,id,false)
	check(rack._plates[0].text.ends_with("HOLD"),"Power loss takes precedence over dry supply")
	galley.grow([id],galley.GROW*.25,func(_sources,_amount)->bool:return true)
	rack.sample(galley,id,true)
	check(rack._plates[1].text.ends_with("75%"),"Water delivery restores the live growth reading")
