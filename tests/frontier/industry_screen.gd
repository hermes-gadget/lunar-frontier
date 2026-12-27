extends SceneTree
## Verify the Low H01 occluder lifecycle and compare real cabin views
## against unculled references through its pressure windows and both collars.
const View=preload("res://scripts/frontier/industry/view.gd")
const Network=preload("res://scripts/frontier/industry/network.gd")
const Hearth=preload("res://scripts/structures/hearth.gd")
class Host extends Node3D:
	var hab_view:={"models":{}}
	var camera:=Camera3D.new()
	var book:={"visible":false}
	var map:={"visible":false}
	var work:={"mast":false}

var w:=Host.new()
var deck:=Node3D.new()
var cabin:=Hearth.new()
var view:=View.new()
var net:=Network.new()
var failed:=0

func _initialize()->void:
	RenderingServer.render_loop_enabled=false
	_run.call_deferred()

func check(ok:bool,why:String)->void:
	if not ok:
		failed+=1
		push_error(why)

func _run()->void:
	var saved:=root.use_occlusion_culling
	root.add_child(w)
	w.add_child(deck)
	w.add_child(w.camera)
	w.add_child(view)
	w.hab_view.models[1]=deck
	deck.position=Vector3(963,.9,-160)
	deck.rotation.y=PI*.5
	deck.add_child(cabin)
	cabin.position.y=-.9
	cabin.make()
	w.camera.current=true
	var inside:=deck.to_global(Vector3(0,1.7,-2.7))
	w.camera.position=inside
	net.consumer(1,deck.position,1.,0,Vector3(7.,4.,16.),{"kind":"hearth","yaw":1})
	view.setup(net,0)
	view.refresh(inside)
	var mask:=view._screen
	check(mask!=null,"Hearth not discovered")
	for original in [false,true]:
		root.use_occlusion_culling=original
		mask._process(0)
		check(root.use_occlusion_culling and mask.visible and mask.global_transform.is_equal_approx(deck.global_transform),"Interior activation")
		for option in [w.book,w.map]:
			option.visible=true
			mask._process(0)
			check(not mask.visible and root.use_occlusion_culling==original,"Menu retained insert")
			option.visible=false
			mask._process(0)
		deck.hide()
		mask._process(0)
		check(not mask.visible,"Hidden shell retained insert")
		deck.show()
		mask._process(0)
		w.camera.position=deck.to_global(Vector3(0,1.55,-4.55))
		mask._process(0)
		check(not mask.visible and root.use_occlusion_culling==original,"Exit restoration")
		w.camera.position=inside
		mask._process(0)
		w.work.mast=true
		mask._process(0)
		check(not mask.visible and root.use_occlusion_culling==original,"Mast retained insert")
		w.work.mast=false
		mask._process(0)
		paused=true
		mask._process(0)
		check(not mask.visible and root.use_occlusion_culling==original,"Pause restoration")
		paused=false
		mask._process(0)
		var other:=Camera3D.new()
		w.add_child(other)
		other.current=true
		mask._process(0)
		check(not mask.visible,"Other camera retained insert")
		w.camera.current=true
		other.free()
		mask._process(0)
		view.setup(net,2)
		view.refresh(inside)
		check(not mask.visible and root.use_occlusion_culling==original,"High retained insert")
		view.setup(net,0)
		view.refresh(inside)
		mask._process(0)
		view.remove_child(mask)
		check(original==root.use_occlusion_culling,"Unloading changed the viewport")
		view.add_child(mask)
	root.use_occlusion_culling=false
	if DisplayServer.get_name()!="headless":await _compare()
	w.free()
	root.use_occlusion_culling=saved
	print("HEARTH SCREEN   failures ",failed)
	quit(int(failed>0))

func _compare()->void:
	var landmark:=BoxMesh.new()
	var light:=StandardMaterial3D.new()
	light.albedo_color=Color("ff5731")
	light.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	landmark.material=light
	for row in 3:
		for i in 120:
			var part:=MeshInstance3D.new()
			part.mesh=landmark
			part.position=Vector3(23.*sin(i*TAU/120),row*1.8,23.*cos(i*TAU/120))
			deck.add_child(part)
	root.scaling_3d_scale=.6
	root.mesh_lod_threshold=3.8
	RenderingServer.render_loop_enabled=true
	for sample in [
		[Vector3(0,1.61,-2.6),Vector3(0,1.7,5.)],
		[Vector3(.64,1.65,-3.35),Vector3(3.,1.6,-1.17)],
		[Vector3(-1.40,1.44,2.95),Vector3(-3.,1.6,1.17)],
		[Vector3(.73,1.66,1.29),Vector3(0,1.51,5.)],
		[Vector3(-.38,1.38,-1.06),Vector3(0,1.54,-8.5)]]:
		if sample[1].x==0 and sample[0].x!=0:cabin.set_doors(1.,1.,1.)
		w.camera.position=deck.to_global(sample[0])
		w.camera.look_at(deck.to_global(sample[1]))
		var frames:=[]
		var draws:=[]
		for enabled in [false,true]:
			view._screen.watch(w,[1] if enabled else [])
			for i in 3:await process_frame
			await RenderingServer.frame_post_draw
			frames.append(root.get_texture().get_image())
			draws.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		var diff:=0
		for y in range(0,frames[0].get_height(),2):
			for x in range(0,frames[0].get_width(),2):
				if frames[0].get_pixel(x,y)!=frames[1].get_pixel(x,y):diff+=1
		print("Sightline ",sample[0],"   draws ",draws,"    pixels changed ",diff)
		check(diff<40,"Visible difference at "+str(sample[0]))
	RenderingServer.render_loop_enabled=false
