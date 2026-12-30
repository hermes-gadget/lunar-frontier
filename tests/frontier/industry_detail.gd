extends SceneTree
## Headless checks for the distance rigs. Running with a display also
## compares silhouettes across the close/far boundary on the same machines.
const View=preload("res://scripts/frontier/industry/view.gd")
const Net=preload("res://scripts/frontier/industry/network.gd")
const Detail=View.Detail
var _failures:=0
var _cases:=0
var _profile:=OS.get_environment("LF_PROFILE")
var _net:=Net.new()
var _view:=View.new()

func _initialize()->void:
	RenderingServer.render_loop_enabled=false
	_run.call_deferred()

func check(ok:bool,why:String)->void:
	_cases+=1
	if not ok:
		_failures+=1
		push_error(why)

func _run()->void:
	root.add_child(_view)
	_view.setup(_net,0)
	var keys:={}
	var id:=0
	for key:String in _net.cards:
		var art:String=_net.cards[key].art
		if art not in View.Old.CARDS or art in ["receiver","iris"]:continue
		id+=1
		keys[art]=id
		check(_net.add(id,key,Vector3((id%6)*15.,0.,floori(id/6.)*15.),.3,"ice"),"Place "+key)
	for ore in ["silica","ilmenite"]:
		id+=1
		check(_net.add(id,"digger",Vector3(id,0,-12),0.,ore),"Mount "+ore+" kit")
	_view.refresh(Vector3.ZERO)
	var covered:Dictionary=Detail.Assemblies.get_meta("parts",{})
	check(covered.size()==keys.size(),"Regenerate the complete rig set")
	for entry in _view.stations.values():
		var machine:Dictionary=entry.model
		var rig:Node3D=entry.rig
		var art:String=_net.cards[machine.kind].art
		check(art in covered and rig.has_meta(Detail.PARTS),"Missing reduced mesh "+art)
		check(rig.get_meta(&"piece_id")==machine.id,"Lost interaction target")
		for body in rig.find_children("*","StaticBody3D",true,false):
			check(body.get_meta(&"piece_id")==machine.id,"Lost collision ownership")
		if art not in covered:continue
		for state in ["live","fault","off","idle"]:
			var level:float={"live":1.,"fault":.81,"off":0.,"idle":.5}[state]
			rig.sample(2.*level,level,state=="live",level,state,level,level)
			for group in covered[art]:
				var pivot:=rig.model.get_node(group.pivot) as Node3D
				var shell:=pivot.get_node("DistanceShell") as MeshInstance3D
				for binding in group.materials:
					var source:=rig.model.get_node(binding[1]) as MeshInstance3D
					check(shell.get_active_material(binding[0])==source.get_active_material(binding[2]),"Mismatched "+state+" coating on "+art)
				for path in group.parts:
					var full:=rig.model.get_node(path) as MeshInstance3D
					check(shell.is_visible_in_tree()==full.is_visible_in_tree(),"Level indicator mismatch "+art)
					var centre:=shell.global_transform*shell.custom_aabb.get_center()
					check(centre.distance_to(full.global_transform*full.custom_aabb.get_center())<.001,"LOD centre "+art)
					if state=="live":
						var near_end:=full.visibility_range_end-full.visibility_range_end_margin
						var far_begin:=shell.visibility_range_begin+shell.visibility_range_begin_margin
						check(near_end==far_begin,"No missing or doubled geometry at first sight of "+art)
				check(shell.visibility_range_begin==Detail.RANGE[0],"Wrong Low distance")
	var ghost:=_view._station(_net.machines[keys.press],true)
	check(not ghost.has_meta(Detail.PARTS),"No LOD on construction previews")
	ghost.free()
	_view.setup(_net,3)
	_view.refresh(Vector3.ZERO)
	for entry in _view.stations.values():
		for batch in entry.rig.get_meta(Detail.PARTS,[]):
			check(batch[1].visibility_range_begin==Detail.RANGE[3],"Change quality in place")
			check(batch[1].visibility_range_begin_margin==0.,"No gap on a quality switch")
			for part:GeometryInstance3D in batch[0]:
				check(part.visibility_range_end==Detail.RANGE[3] and part.visibility_range_end_margin==0.,"Fine geometry covers up to the distant shell")
	_view.refresh(Vector3(10000.,0.,0.))
	check(_view.stations.is_empty(),"Release streamed rigs")
	await process_frame
	_routes()
	if DisplayServer.get_name()!="headless":await _pictures()
	_view.queue_free()
	await process_frame
	print("INDUSTRY DETAIL   %d checks   %d failed"%[_cases,_failures])
	quit(int(_failures>0))

func _routes()->void:
	for kind in ["power","pipe","belt","lift"]:
		var a:=Vector3(-2300,10,1586)
		var path:=PackedVector3Array([a,a+Vector3(7,0,0),a+Vector3(7,0,96)])
		if kind=="lift":path=PackedVector3Array([a,a+Vector3(0,36,0)])
		var line:={"id":120,"kind":kind,"path":path}
		var old:=_view.tools.route(line)
		var active:=_view.tools.route(line,Callable(),true)
		Detail.configure(active,0)
		check(not old.has_meta(Detail.PARTS),"No double shell on previews")
		check(active.has_meta(Detail.PARTS),"Missing distant "+kind)
		var original:=old.find_children("*","CollisionShape3D",true,false)
		var current:=active.find_children("*","CollisionShape3D",true,false)
		check(original.size()==current.size(),"Changed collision shape count")
		for i in original.size():
			check(original[i].transform==current[i].transform,"Changed route collision")
			check(current[i].get_parent().get_meta(&"piece_id")==120,"Lost route target")
		for pair in active.get_meta(Detail.PARTS):
			var box:AABB=pair[1].custom_aabb
			check(box.get_longest_axis_size()<22.,"Unbounded "+kind+" detail group")
			for part in pair[0]:
				check(part.custom_aabb==box and part.visibility_range_end==pair[1].visibility_range_begin,"Distance gap on "+kind)
		active.free()
		old.free()
	var cable:={"id":424,"kind":"power","path":PackedVector3Array([Vector3(0,7,0),Vector3(6,9,0),Vector3(36,7,2)])}
	var ground:=func(p:Vector3)->float:return p.x*.5
	for manual in [false,true]:
		cable.via=[cable.path[1]] if manual else []
		var run:=_view.tools.route(cable,ground,true)
		var supports:=0
		for hit in run.find_children("*","CollisionShape3D",true,false):
			if hit.shape is CylinderShape3D:
				supports+=1
				check(hit.position.is_equal_approx(Vector3(6,6,0)) and is_equal_approx(hit.shape.height,6.),"Support meets ground below the marked point")
				check(hit.get_parent().get_meta(&"piece_id")==424,"Cable can be selected from the foot")
		check(supports==int(manual),"Only actual support points have a physical post")
		run.free()

# Create a new rig at each distance. Walking in from outside the
# transition can leave one shell visible and conceal a first-frame gap.
func _first_sight(camera:Camera3D)->void:
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=6.5
	RenderingServer.render_loop_enabled=true
	for id in [2,3]:
		var machine:Dictionary=_net.machines[id]
		for level in Detail.RANGE.size():
			_view.setup(_net,level)
			var reference:=0
			for offset in [-3.5,-.6,.6,3.5]:
				var rig:=_view._station(machine)
				var far:GeometryInstance3D=rig.get_meta(Detail.PARTS)[0][1]
				var centre:=far.global_transform*far.custom_aabb.get_center()
				var metres:float=Detail.RANGE[level]+offset
				camera.position=centre+Vector3(.47,.18,1.).normalized()*metres
				camera.look_at(centre)
				await process_frame
				await process_frame
				await RenderingServer.frame_post_draw
				var frame:=root.get_texture().get_image()
				var pixels:=0
				for y in range(0,frame.get_height(),4):
					for x in range(0,frame.get_width(),4):
						pixels+=int(frame.get_pixel(x,y).a>.5)
				if offset==-3.5:reference=pixels
				check(reference>100 and pixels>=reference*.9,"%s at %.1f m · %d of %d silhouette samples"%[machine.kind,metres,pixels,reference])
				rig.free()
	camera.projection=Camera3D.PROJECTION_PERSPECTIVE

func _pictures()->void:
	if not _profile.begins_with("/tmp/lf-") or not OS.get_user_data_dir().begins_with(_profile+"/"):
		check(false,"Use an isolated LF_PROFILE for captures")
		return
	root.transparent_bg=true
	root.mesh_lod_threshold=3.8
	var camera:=Camera3D.new()
	camera.fov=54.
	root.add_child(camera)
	var light:=DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-32,-28,0)
	light.light_energy=1.8
	root.add_child(light)
	var world:=WorldEnvironment.new()
	world.environment=Environment.new()
	world.environment.background_mode=Environment.BG_COLOR
	world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color=Color("d3e0ff")
	world.environment.ambient_light_energy=.44
	root.add_child(world)
	_net=Net.new()
	var id:=0
	for kind in ["digger","press","depot","purifier","electrolyser"]:
		id+=1
		_net.add(id,kind,Vector3(6.*(id-3),0,0),.38,"ice")
	await _first_sight(camera)
	_view.setup(_net,0)
	_view.refresh(Vector3.ZERO)
	for entry in _view.stations.values():
		entry.rig.sample(1.1,.52,true,.5,"live",.64,.57)
	RenderingServer.render_loop_enabled=true
	for distance in [15,19,24,56,95]:
		camera.position=Vector3(0,4.,distance)
		camera.look_at(Vector3(0,1.9,0))
		var captures:=[]
		for quality in [3,0]:
			_view.setup(_net,quality)
			for i in 2:await process_frame
			await RenderingServer.frame_post_draw
			var image:=root.get_texture().get_image()
			captures.append(image)
			var file:="industry-%d-%d.png"%[distance,quality]
			check(image.save_png(_profile.path_join(file))==OK,file)
			print(file,"    draws ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				"    primitives ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		var covered:=0
		var different:=0
		for y in range(0,captures[0].get_height(),2):
			for x in range(0,captures[0].get_width(),2):
				var a:bool=captures[0].get_pixel(x,y).a>.5
				var b:bool=captures[1].get_pixel(x,y).a>.5
				if a or b:covered+=1
				if a!=b:different+=1
		print("SILHOUETTE   %d m   %.2f%% changed"%[distance,100.*different/maxi(1,covered)])
		check(covered>100 and different<covered*.06,"Visible gap at %d m"%distance)
	RenderingServer.render_loop_enabled=false
	for node in [camera,light,world]:node.queue_free()
