extends SceneTree
## Geometry and contact checks. Append -- --frames=/absolute/path on a display
## to capture inspection frames at the actual Low profile.
const View=preload("res://scripts/frontier/transit/view.gd")
const Dispatch=preload("res://scripts/frontier/transit/dispatch.gd")
const Options=preload("res://scripts/core/options.gd")
const Lighting=preload("res://scripts/world/lighting.gd")

class Site extends Node3D:
	const Road=Dispatch.Road
	var works=self
	var geo=self
	var freight=self
	var train:=0
	var quality:=0
	var active:=true
	func floor_at(_p:Vector3)->float:return 0.
	func power(_id:int)->bool:return active
	var w=self
	var CLASS=Dispatch.CLASS
	var cards=Dispatch.CARDS
	var revision:=0
	var stops:={}
	var lines:={}
	var fleet:={}
	var _fraction:=0.
	var time:=0.
	var TICK:=Dispatch.TICK
	func signal_owner(_id:int)->int:return 1 if active else 0
	func capacity(_kind:String,_item:String)->int:return 48
	func pose(id:int)->Transform3D:
		var s:Dictionary=stops[id]
		var height:float={"station":.44,"terminal":.04,"hopper":.21}[s.kind]
		return Transform3D(Basis.IDENTITY,s.pos+Vector3.UP*height)


func _init()->void:call_deferred("run")


func run()->void:
	var destination:=""
	for arg:String in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):destination=arg.trim_prefix("--frames=")
	var stage:=Site.new()
	root.add_child(stage)
	var v:=View.new()
	stage.add_child(v)
	v.d=stage
	var i:=0
	for kind:String in ["station","terminal","hopper","signal"]:
		i+=1
		var pos:=Vector3((i-1)*19.,0.,0.) if i!=4 else Vector3(0,0,15)
		stage.stops[i]={"id":i,"kind":kind,"pos":pos,"yaw":0,"path":false}
		if i==4:break
		var path:=PackedVector3Array()
		for z in range(-72,73,3):path.append(Vector3(0,.44,z))
		stage.lines[i]={"id":i,"kind":kind,"path":path,"length":144.,"offsets":PackedFloat32Array(range(0,145,3)),"item":"frame","a":i,"b":101+i,"via":[]}
		stage.fleet[i]={"id":i,"line":i,"mode":"home","phase":0.,"timer":2.0,"previous":0.,"s":0.,"load":38}
	v.refresh(Vector3.ZERO)
	assert(v._signals[4].stop.visible and not v._signals[4].go.visible)
	assert(v._signals[1].go.visible)
	assert(v._vehicles[2].get_node("Docked").collision_layer==1)
	var chassis:=v._vehicles[2].get_node("Docked").get_child(0) as CollisionShape3D
	assert(chassis.shape is BoxShape3D and chassis.shape.size==Dispatch.Road.HAULER)
	assert(v._stops[1].get_node("SwitchyardFar").visibility_range_begin>0.)
	for s:Dictionary in stage.stops.values():
		var ghost:=v._station(s,true)
		assert(not ghost.find_children("*","MeshInstance3D",true,false).is_empty())
		ghost.free()
	if destination!="":
		DirAccess.make_dir_recursive_absolute(destination)
		root.size=Vector2i(1040,620)
		var options:=Options.new()
		options.load_player(true)
		options.set_preset(0)
		options.render(root)
		var light:=Lighting.new()
		stage.add_child(light)
		light.setup(ShaderMaterial.new(),0)
		light.set_quality(maxi(0,options.data.shadow-1),options.data.shadow>0)
		light.contacts.enabled=false
		light.env.glow_enabled=options.data.bloom
		light.env.ssao_enabled=options.data.ao>0
		light.set_phase(.0)
		var ground:=MeshInstance3D.new()
		ground.mesh=PlaneMesh.new()
		ground.mesh.size=Vector2(2100,2100)
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=Color("706e70")
		ground.material_override=mat
		stage.add_child(ground)
		var camera:=Camera3D.new()
		stage.add_child(camera)
		camera.current=true
		camera.far=2500.
		for key:int in [1,2,3,4]:
			var s:Dictionary=stage.stops[key]
			var target:Vector3=s.pos+Vector3.UP*1.1
			var offset:=Vector3(9.,6.7,11.5)
			if key==3:offset=Vector3(5.,7.,7.)
			if key==4:
				offset=Vector3(3.4,1.9,4.)
				target+=Vector3(1.8,.6,0.)
			camera.fov=43.
			camera.position=target+offset
			camera.look_at(target)
			v.refresh(camera.position)
			for sample in 3:await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(destination+"/"+s.kind+".png")
	stage.active=false
	stage.fleet[2].mode="out"
	stage.fleet[2].s=15.
	v.refresh(Vector3.ZERO)
	assert(v._vehicles[2].get_node("Docked").collision_layer==0)
	assert(not v._signals[4].stop.visible and v._signals[4].go.visible)
	assert(v._signals[1].stop.visible)
	stage.fleet[2].mode="home"
	stage.fleet[2].load=38
	stage.fleet[2].timer=0.
	stage.fleet[2].plug_kw=2.4
	stage.active=true
	v.refresh(Vector3.ZERO)
	assert(v._vehicles[2].get_node("DockingCable").visible)
	stage.active=false
	v.refresh(Vector3.ZERO)
	assert(v._vehicles[2].get_node("DockingCable").visible)
	stage.fleet[2].plug_kw=0.
	v.refresh(Vector3.ZERO)
	assert(not v._vehicles[2].get_node("DockingCable").visible)
	stage.queue_free()
	await process_frame
	print("Transit staging OK")
	quit()
