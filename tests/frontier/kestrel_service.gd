extends SceneTree
## Exercise the real S6 and Traverse skins. Run with a graphics backend
## as well as headless to inspect submitted MultiMesh transforms.
const Art:=preload("res://scripts/vehicles/kestrel_art.gd")
const Hands:=preload("res://scripts/crew/field_hands.gd")
const Boots:=preload("res://scripts/crew/field_lower.gd")
var _checks:=0
var _failures:=0


func _initialize()->void:
	RenderingServer.render_loop_enabled=false
	_run.call_deferred()


func check(ok:bool,label:String)->void:
	_checks+=1
	if ok:return
	_failures+=1
	push_error(label)


func _shape(mesh:Mesh,skin:Skin=null)->void:
	check(mesh is ArrayMesh and mesh.get_surface_count()==1,"One indexed surface")
	check(mesh.surface_get_material(0) is ShaderMaterial,"Packed hardware finish")
	if DisplayServer.get_name()=="headless":return
	var data:=mesh.surface_get_arrays(0)
	var p:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var n:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
	var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX]
	check(not p.is_empty() and n.size()==p.size(),"Position and normal streams")
	check(not indices.is_empty() and indices.size()%3==0,"Indexed triangles")
	for index in p.size():
		if not p[index].is_finite() or not n[index].is_normalized():
			check(false,"Bad generated vertex or normal")
			break
	if not skin:return
	var joints:PackedInt32Array=data[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=data[Mesh.ARRAY_WEIGHTS]
	check(joints.size()==p.size()*4 and weights.size()==joints.size(),"Skin streams")
	for index in range(0,joints.size(),4):
		if joints[index]<0 or joints[index]>=skin.get_bind_count() or weights[index]!=1.:
			check(false,"Fitting must track one valid bind slot")
			break


func _drive()->void:
	var art:=Art.new()
	root.add_child(art)
	art.make()
	art.set_detail(0)
	check(not art._service,"No service batches on Low")
	var eye:=art.eye.global_transform
	var lamp:=art._part("VacuumInterfaces") as MeshInstance3D
	art.set_detail(2)
	var s:=art._service
	check(s and s.visible and s.get_child_count()==5,"Three instanced and two fixed surfaces")
	for bank:MultiMeshInstance3D in [s.rotors,s.guards,s.links]:
		check(bank.multimesh.instance_count==6,"One instance per wheel")
		_shape(bank.multimesh.mesh)
	_shape(s.body.mesh)
	_shape(s.cabin.mesh)
	var slot:=s._lamp_slot
	check(slot>=0,"Isolated driving lenses on the imported vehicle")
	if slot>=0:
		check(lamp.get_active_material(slot)==s._dark,"Unlit driving lenses")
		art.set_lights(true)
		check(lamp.get_active_material(slot)==lamp.mesh.surface_get_material(slot),"Native lamp emission")
		art.set_lights(false)
	var reach:=s.rotors.visibility_range_end
	art.set_detail(3)
	check(s==art._service and s.rotors.visibility_range_end>reach,"Reuse drawing and extend range")
	var trailer:=Art.Service.wheel_bank(art.model,2)
	check(trailer.multimesh.mesh==s.rotors.multimesh.mesh,"Outrider shares the motor drawing")
	trailer.free()
	for i in 6:
		art.move_wheel(i,.392+i*.059,.18-i*.071,.92+i*.53,.194)
		if DisplayServer.get_name()=="headless":continue
		var datum:=art.model.global_transform.affine_inverse()
		var rotor:=Transform3D.IDENTITY if i%2 else Art.Service.PORT_ROTOR
		var left:=Transform3D.IDENTITY if i%2 else Art.Service.LEFT
		var hub:=datum*art.wheels[i].global_transform*rotor
		var guard:=datum*art.pivots[i].global_transform*left
		var fixing:=datum*art.arms[i].global_transform*left
		check(s.rotors.multimesh.get_instance_transform(i).is_equal_approx(hub),"Motor follows spin")
		check(s.guards.multimesh.get_instance_transform(i).is_equal_approx(guard),"Guard follows steer only")
		check(s.links.multimesh.get_instance_transform(i).is_equal_approx(fixing),"Damper follows moving jack")
	art.set_detail(0)
	check(not s.visible and art.eye.global_transform==eye,"Rollback leaves cockpit in place")
	if slot>=0:check(lamp.get_surface_override_material(slot)==null,"Rollback restores off-state material")
	art.free()


func _suit()->void:
	var eye:=Camera3D.new()
	root.add_child(eye)
	var hands:=Hands.new()
	hands.setup(eye,0)
	var gloves:=hands.skeleton.get_node("Gauntlets") as MeshInstance3D
	check(not gloves.has_node(^"TraverseTrim"),"No extra glove geometry on Low")
	hands.setup(eye,2)
	hands.show()
	var trim:=gloves.get_node("TraverseTrim") as MeshInstance3D
	_shape(trim.mesh,trim.skin)
	check(trim.skin==gloves.skin and trim.get_node(trim.skeleton)==hands.skeleton,"Use the live armature")
	check(trim.layers==gloves.layers and trim.is_visible_in_tree(),"Preserve glove lighting mask")
	hands.room(true)
	check(not trim.is_visible_in_tree(),"Stow EVA hardware with the suit")
	hands.room(false)
	hands.setup(eye,1)
	check(not trim.visible,"Hide on Medium")
	hands.setup(eye,3)
	check(trim.is_visible_in_tree() and gloves.get_child_count()==1,"Reuse the same skin on Ultra")
	eye.free()
	var boots:Node3D=(load(Boots.ASSET) as PackedScene).instantiate()
	root.add_child(boots)
	var pressure:=boots.find_child("Pressure",true,false) as MeshInstance3D
	var shoe:=Hands.Trim.apply(pressure,2,true)
	check(shoe.skin==pressure.skin and shoe.get_node(shoe.skeleton)==pressure.get_node(pressure.skeleton),"Foot rig")
	_shape(shoe.mesh,shoe.skin)
	Hands.Trim.apply(pressure,0,true)
	check(not shoe.visible,"Rollback conceals scuff plates")
	boots.free()


func _run()->void:
	_drive()
	_suit()
	await process_frame
	print("KESTREL SERVICE   %d checks   %d failed"%[_checks,_failures])
	quit(int(_failures>0))
