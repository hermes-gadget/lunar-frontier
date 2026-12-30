extends SceneTree
## The two drawings share materials and keep independent histories.
const Art:=preload("res://scripts/vehicles/kestrel_art.gd")
const Iris:=preload("res://scripts/structures/iris.gd")
const Coatings:=preload("res://scripts/frontier/industry/coatings.gd")
var failed:=0


func _initialize()->void:
	_run.call_deferred()


func check(ok:bool,what:String)->void:
	if ok:return
	failed+=1
	push_error(what)


func surface(part:MeshInstance3D,key:String)->Material:
	for i in part.mesh.get_surface_count():
		if part.mesh.surface_get_material(i).resource_name==key:
			return part.get_active_material(i)
	return null


func _run()->void:
	var art:=Art.new()
	var twin:=Art.new()
	for rover:Art in [art,twin]:
		rover.make()
		root.add_child(rover)
		rover.set_detail(2)
	var roof:=art.model.find_child("Sunshield",true,false) as MeshInstance3D
	var shared:=surface(roof,"K6_Solar") as ShaderMaterial
	check(shared!=null and shared.get_shader_parameter("finish")==Coatings.TRICKLE,"Roof glass finish")
	check(shared==surface(twin.model.find_child("Sunshield",true,false) as MeshInstance3D,"K6_Solar"),"Shared material")
	check(roof in art._service._exterior_parts and art.wheels[0] in art._service._exterior_parts,"Roof and wheel receivers")
	check(art.model.find_child("PilotSeat",true,false) not in art._service._exterior_parts,"Clean cabin")
	art.travel(0.)
	art.travel(NAN)
	check(art._service._dust_step==0,"No distance")
	art.travel(180.)
	check(art._service._dust_step==32 and twin._service._dust_step==0,"Independent travel histories")
	art.set_detail(0)
	check(surface(roof,"K6_Solar") is StandardMaterial3D,"Low restores solid glass")
	art.travel(360.)
	art.set_detail(3)
	check(art._service._dust_step==48 and shared==surface(roof,"K6_Solar"),"Restore after Low")
	art.free()
	twin.free()
	var iris:=Iris.make(true,2)
	root.add_child(iris)
	Coatings.apply(iris,2)
	var base:=iris.find_child("Footplate",true,false) as MeshInstance3D
	var head:=iris.find_child("Elevation",true,false) as MeshInstance3D
	var radiator:=surface(base,"LF_Iris_cold") as ShaderMaterial
	check(radiator!=null and radiator.get_shader_parameter("finish")==Coatings.RADIATOR,"Thermal tile finish")
	check(surface(head,"LF_Iris_cold") is StandardMaterial3D,"Concentrator unchanged")
	Coatings.apply(iris,1)
	check(surface(base,"LF_Iris_cold") is StandardMaterial3D,"Restore thermal tile")
	iris.free()
	print("S6 AND IRIS EXPOSURE   %d failed"%failed)
	quit(int(failed>0))
