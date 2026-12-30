extends SceneTree
## Deterministic rig exercise. No renderer, profile or input needed.
const Art:=preload("res://scripts/vehicles/kestrel_art.gd")
var failed:=0


func _initialize()->void:
	_run.call_deferred()


func check(ok:bool,what:String)->void:
	if ok:return
	failed+=1
	push_error(what)


func _run()->void:
	var car:=Art.new()
	car.make()
	root.add_child(car)
	car.set_detail(0)
	car.display_speed(0.)
	check(car._inspection==null,"No parked bank")
	car.display_speed(3.)
	var bank:=car._inspection
	check(bank.spots.size()==2 and car.lights.size()==2,"Independent lamp pairs")
	bank._advance(.05,9.)
	var lamp:=bank.spots[0]
	var first:=lamp.light_energy
	bank._advance(.5,9.)
	var low:=lamp.light_energy
	check(first>0. and first<low and low<1.,"Moving on Low")
	check(bank.visible and bank.glass.emission_energy_multiplier>0.,"Lit practicals")
	var liner:=car.model.find_child("PressureLiner",true,false) as MeshInstance3D
	var bounds:=liner.get_aabb()
	for i in 2:
		var side:=-1. if i==0 else 1.
		var beam:=bank.spots[i]
		var fender:=car.pivots[i+2].get_node("Fender_"+Art.WHEEL_IDS[i+2]) as MeshInstance3D
		var foot:=Vector3(.243*side,.725,0.)
		var saddle:=AABB(foot-Vector3(.114,.016,.059),Vector3(.228,.032,.118))
		var attached:=false
		for vertex:Vector3 in fender.mesh.get_faces():
			if saddle.has_point(vertex):
				attached=true
				break
		check(attached,"Saddle intersects actual fender crown")
		car.move_wheel(i+2,.84,0.,1.4)
		var origin:=beam.position
		check(origin.distance_to(Vector3(1.911*side,1.484,0.))<.001,"Bump datum")
		check((-beam.basis.z).is_equal_approx(Vector3.DOWN),"Downward cone")
		var spread:=(origin.y-bounds.position.y)*tan(deg_to_rad(beam.spot_angle))
		check(absf(origin.x)-spread>maxf(absf(bounds.position.x),absf(bounds.end.x)),"Cabin clearance")
		check(not beam.shadow_enabled and beam.spot_range<=2.15,"Bounded lighting")
		car.move_wheel(i+2,.38,0.,3.2)
		check(beam.position.is_equal_approx(origin+Vector3.DOWN*.46),"Follows droop without tyre spin")
	car.set_lights(true)
	car.set_detail(3)
	bank._advance(.01,9.)
	check(lamp.light_energy>low and lamp.light_energy<low+.03,"Smooth quality transition")
	bank._advance(.5,30.)
	check(lamp.light_energy>0. and lamp.light_energy<low,"Distance falloff")
	bank._advance(.5,40.)
	check(not bank.visible and bank.is_processing(),"Cull and retain moving rig")
	car.display_speed(-2.)
	bank._advance(.5,9.)
	check(bank.visible,"Reverse motion")
	car.display_speed(0.)
	bank._advance(.05,9.)
	check(bank.visible,"Soft stop")
	bank._advance(.5,9.)
	check(not bank.visible and not bank.is_processing(),"Idle bank sleeps")
	check(car.lights[0].visible and is_equal_approx(car.lights[0].light_energy,34.5),"Road lights independent")
	car.free()
	print("FENDER INSPECTION   %d failed"%failed)
	quit(int(failed>0))
