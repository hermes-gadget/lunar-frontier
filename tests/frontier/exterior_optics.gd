extends SceneTree
## Small display fixture, original hardware and a neutral test floor.
## With Forward+ and --frames=/absolute/fresh/path compare probe off/on.
const Exterior:=preload("res://scripts/world/exterior_optics.gd")
const Hearth:=preload("res://scripts/structures/hearth.gd")
const Kestrel:=preload("res://scripts/vehicles/kestrel_art.gd")
const Layout:=preload("res://scripts/frontier/hab/layout.gd")
var failures:=0

class Surface:
	extends RefCounted
	var revision:=0
	var _surface:={"_tiles":{}}
	var top:=0.
	func height(_x:float,_z:float)->float:return top

class Port:
	extends RefCounted
	var flying:=false
	func in_flight()->bool:return flying

class Rover:
	extends Node3D
	var art:=Kestrel.new()
	var speed_mps:=0.

class Field:
	extends Node3D
	var geo:=Surface.new()
	var port:=Port.new()
	var actor:={"comfortable":false}
	var work:={"mast":0}
	var freight:={}
	var lighting:={}
	var net:={"revision":1}
	var net_view:={"stations":{}}
	var hab:=Layout.new()
	var hab_view:={"animate":{},"models":{}}
	var camera:=Camera3D.new()
	var lamp:={"visible":false}
	var pod:=Node3D.new()
	var _mesh:={}
	var fast:=0
	var descent:=0.


func _initialize()->void:
	_run.call_deferred()


func _check(ok:bool,reason:String)->void:
	if not ok:
		push_error(reason)
		failures+=1


func _frame(directory:String,label:String,count:int)->Image:
	for tick in count:await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var path:=directory.path_join("exterior-"+label+".png")
	_check(not FileAccess.file_exists(path) and image.save_png(path)==OK,"Write "+path)
	return image


func _run()->void:
	var directory:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):directory=arg.trim_prefix("--frames=")
	var visual:=not directory.is_empty()
	# tools/replay.sh suspends drawing until a shot is requested.
	if visual and DisplayServer.get_name()!="headless":RenderingServer.render_loop_enabled=true
	if visual and (DisplayServer.get_name()=="headless" or not RenderingServer.render_loop_enabled or
			RenderingServer.get_current_rendering_method()!="forward_plus" or not directory.is_absolute_path() or
			DirAccess.make_dir_recursive_absolute(directory)!=OK):
		push_error("Use Forward+ and a fresh absolute --frames path")
		quit(1)
		return
	var w:=Field.new()
	root.add_child(w)
	w.add_child(w.pod)
	w.pod.position=Vector3(180.,0.,150.)
	var rig:=Hearth.new()
	w.add_child(rig)
	rig.make()
	var floor_mesh:=MeshInstance3D.new()
	var tile:=BoxMesh.new()
	tile.size=Vector3(50.,.08,50.)
	floor_mesh.mesh=tile
	floor_mesh.position=Vector3(0.,-.04,-11.)
	w.add_child(floor_mesh)
	w.geo._surface._tiles[Vector3i(0,32,-32)]=floor_mesh
	w.hab.index_piece({"kind":"hearth","id":7,"pos":Vector3.ZERO})
	var room:={"base":rig,"powered":true}
	w.hab_view.models[7]=rig
	w.hab_view.animate[7]=room
	var rover:=Rover.new()
	w.add_child(rover)
	rover.position=Vector3(-1.,0.,-13.)
	rover.add_child(rover.art)
	rover.art.make()
	rover.art.set_detail(2)
	w.freight.rover=rover
	var sun:=DirectionalLight3D.new()
	w.add_child(sun)
	sun.rotation_degrees=Vector3(-23.,137.,0.)
	sun.light_energy=2.9
	w.lighting={"direction":sun.basis.z,"sun":sun}
	w.add_child(w.camera)
	w.camera.position=Vector3(3.7,1.93,-18.3)
	w.camera.look_at(Vector3(-.65,1.6,-13.))
	w.camera.fov=43.
	w.camera.environment=Environment.new()
	w.camera.environment.background_mode=Environment.BG_COLOR
	w.camera.environment.background_color=Color.BLACK
	w.camera.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	w.camera.environment.ambient_light_color=Color("696973")
	w.camera.make_current()
	# A non-static visitor and private task lamp bit must never be
	# enrolled even if they are attached below an enrolled assembly.
	var visitor:=MeshInstance3D.new()
	visitor.name="Visitor"
	visitor.mesh=BoxMesh.new()
	visitor.layers=1|8|(1<<14)
	visitor.position=Vector3(1.,1.,.75)
	rig.add_child(visitor)
	var shell:=rig.find_child("HabShell",true,false) as MeshInstance3D
	var leaf:=rig.find_child("LockOuterL",true,false) as MeshInstance3D
	var pane:=rover.art.model.find_child("Windshield",true,false) as MeshInstance3D
	var initial:=shell.layers
	var applied:=Exterior.new()
	applied.tick(w,1.)
	_check(not applied._probe,"Disabled by default")
	var before:Image
	if visual:before=await _frame(directory,"off",6)
	applied.configure(true)
	applied.tick(w,.5)
	var probe:=applied._probe
	_check(probe!=null and probe.update_mode==ReflectionProbe.UPDATE_ONCE,"One-shot apron capture")
	_check(probe.cull_mask==Exterior.SOURCE and probe.reflection_mask==Exterior.RECEIVER,"Isolated optical masks")
	_check((floor_mesh.layers&Exterior.SOURCE)!=0 and (shell.layers&Exterior.SOURCE)!=0,"Terrain and shell contribute")
	_check((pane.layers&Exterior.RECEIVER)!=0 and not (pane.layers&Exterior.SOURCE),"Rover receives but never appears")
	_check(visitor.layers==(1|8|(1<<14)) and not (leaf.layers&Exterior.SOURCE),"Exclude crew, private lamps and moving doors")
	if visual:
		var after:Image=await _frame(directory,"on",26)
		var changed:=0
		for y in range(0,after.get_height(),2):
			for x in range(0,after.get_width(),2):
				var difference:=after.get_pixel(x,y)-before.get_pixel(x,y)
				if absf(difference.r)+absf(difference.g)+absf(difference.b)>.024:changed+=1
		print("Exterior optical comparison, changed samples at 2 px pitch: ",changed)
		_check(changed>8,"Visible change on real receivers")
	# Exercise refresh admission independently of the test renderer's rate.
	room.powered=false
	for i in 5:applied.tick(w,.4)
	_check(applied._refreshes==1,"Rate limit changes while faces are in flight")
	applied._last_frame=-100
	applied.tick(w,1.)
	_check(applied._refreshes==2 and applied._probe==probe,"One power update, no new atlas slot")
	w.geo.revision+=1
	applied._last_frame=-100
	applied.tick(w,3.)
	_check(applied._refreshes==3,"Rebuild after excavation")
	applied._last_frame=-100
	applied.tick(w,3.)
	_check(applied._refreshes==3,"No new work for a stable shot")
	w.lighting.direction=Vector3.UP
	applied.tick(w,1.)
	_check(applied._refreshes==4,"Respond to a new solar angle")
	shell.layers=(shell.layers&~1)|(1<<17)
	w.actor.comfortable=true
	applied.tick(w,.01)
	_check(not applied._probe and not probe.visible,"Retire immediately on cabin handoff")
	_check(shell.layers==((initial&~1)|(1<<17)) and floor_mesh.layers==1,"Keep newly changed terrain shade")
	w.actor.comfortable=false
	w.hab_view.animate.clear()
	applied._last_frame=-100
	applied.tick(w,3.)
	_check(applied._source_id==-1,"Stationary vehicle away from a pressure deck")
	rover.speed_mps=12.
	applied.tick(w,.4)
	_check(not applied._probe,"No camera chase at driving speed")
	applied.configure(false)
	_check(not (pane.layers&Exterior.RECEIVER),"Restore glass on rollback")
	w.free()
	print("Exterior optics failures: ",failures)
	quit(1 if failures else 0)
