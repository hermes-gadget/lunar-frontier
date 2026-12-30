extends SceneTree
## Check the assembled toggle against the actual GLB and live press sampler.
const Hardware:=preload("res://scripts/frontier/industry/service_hardware.gd")
var _failures:=0


func _initialize()->void:
	RenderingServer.render_loop_enabled=false
	_run.call_deferred()


func _check(ok:bool,label:String)->void:
	if ok:return
	_failures+=1
	push_error(label)


func _run()->void:
	var hardware:=Hardware.new()
	var rig:=Hardware.Plant.new()
	rig.make("press","",false)
	rig.position=Vector3(12,.8,7)
	rig.rotation.y=.7
	var platen:Node3D=rig.hinge.Platen
	hardware.configure(rig,"press",0)
	_check(not platen.has_node(^"PressLinks"),"No extra Low nodes")
	hardware.configure(rig,"press",2)
	root.add_child(rig)
	var links:=platen.get_node(^"PressLinks") as Node3D
	var left:=links.get_node(^"LeftShoeBar") as MeshInstance3D
	var right:=links.get_node(^"RightShoeBar") as MeshInstance3D
	_check(left.mesh==right.mesh and left.visibility_range_end==23.,"Shared High drawing and range")
	for cycle:float in [0.,.35,.48,.71,.9]:
		rig.sample(0.,cycle,true,0.,"live")
		await process_frame
		for side:String in ["Left","Right"]:
			var a:=links.get_node(NodePath(side+"CrownBar")) as Node3D
			var b:=links.get_node(NodePath(side+"ShoeBar")) as Node3D
			var knee:=Vector3.RIGHT*Hardware.Links.LENGTH
			var delta:=rig.to_local(a.to_global(knee))-rig.to_local(b.to_global(knee))
			_check(delta.distance_to(Vector3.BACK*.063)<.0001,"Coincident hinge axis "+side)
			_check(absf(rig.to_local(a.global_position).y-2.825)<.0001,"Fixed crown pin")
			_check(absf(b.position.y-.189)<.0001,"Follower tracks the shoe")
	var parked:=left.transform
	hardware.configure(rig,"press",1)
	rig.sample(0.,.5,false,0.,"off")
	await process_frame
	_check(not links.visible and left.transform==parked,"Disable hidden rig")
	hardware.configure(rig,"press",3)
	_check(links.visible and left.transform!=parked,"Restore loaded pose with power off")
	_check(links.get_child_count()==4 and right.visibility_range_end>32.,"Reuse on Ultra")
	var held:=left.transform
	rig.sample(100.,.5,false,0.,"fault")
	await process_frame
	_check(left.transform==held,"No independent motion on fault")
	rig.free()
	print("Press linkage failures: ",_failures)
	quit(1 if _failures else 0)
