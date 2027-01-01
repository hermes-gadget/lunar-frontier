extends SceneTree
## Direct Halcyon presentation contract. No colony, save, launch or scene
## controller. Optional --preview --quality=high --only=contact,ignition
## writes selected PNGs to LF_CAPTURE_DIR on a display-backed renderer.
const Odyssey:=preload("res://scripts/frontier/orbit/odyssey.gd")
const Station:=preload("res://scripts/frontier/orbit/architecture.gd")
const Orbit:=preload("res://scripts/world/orbit.gd")
const LIMIT:=AABB(Vector3(-16.01,-8.31,-92.),Vector3(32.02,20.85,86.))
var rig:=Odyssey.new()
var checks:=0
var errors:=0
var tier:=0
var frames:=""
var only:=PackedStringArray()


func _initialize()->void:
	_run.call_deferred()


func check(ok:bool,label:String)->void:
	checks+=1
	if ok:return
	errors+=1
	if errors<=12:printerr("FAIL · ",label)


func _camera(key:String,u:float,aspect:=16./9.)->Transform3D:
	var view:=rig.shot(key,u,aspect)
	var pose:Transform3D=view.pose
	check(pose.is_finite() and pose.basis.is_equal_approx(pose.basis.orthonormalized())
		and pose.basis.determinant()>.999 and view.near>0. and view.far>700.
		and view.fov>5. and view.fov<125. and not rig.cut.is_empty(),"lens "+key+" "+str(u))
	return pose


func _assembly()->void:
	check(not rig._motion.visible and not rig._way.visible,"empty yard")
	var shapes:=rig._motion.find_children("*","MeshInstance3D",true,false)
	var moving:Array[Node3D]=[rig._motion,rig._radiators[0],rig._shields[0],
		rig.ship.parts.Habitat,rig._leaves[2]]
	for stage in range(1,6):
		var first:=Transform3D.IDENTITY
		for i in 9:
			var u:=i*.125
			rig.sample(stage,0,u*3.,0.,-1.,u)
			_camera("build",u,4./3.)
			if i==0:first=moving[stage-1].transform
			check(rig.assembled==stage and rig._motion.visible and rig._power.visible==(stage>=2)
				and rig._shields[0].visible==(stage>=3) and rig.ship.parts.Habitat.visible==(stage>=4)
				and rig._plant.visible==(stage==5),"assembly "+str(stage))
			for part:MeshInstance3D in shapes:
				if not part.is_visible_in_tree() or part.mesh is TextMesh:continue
				var pose:=rig.global_transform.affine_inverse()*part.global_transform
				check(LIMIT.encloses(pose*part.mesh.get_aabb()),"berth clearance "+str(part.name))
		check(not first.is_equal_approx(moving[stage-1].transform),"articulated stage "+str(stage))
	check(rig._leaves.size()==6 and rig._radiators.size()==2,"all unfolding panels")
	for leaf in rig._leaves:
		check(absf(leaf.basis.x.y)<.10,"array deployed")
	for fin in rig._radiators:
		check(absf(fin.basis.x.y)<.19,"radiator deployed")
	check(rig.ship.parts.DockRing.global_position.distance_to(
		rig.to_global(Vector3(0.,-8.19,-49.8)))<.001,"receiver datum")
	_camera("wide",.5,21./9.)


func _delivery(n:int,t:float)->void:
	var u:=t/18.
	rig.sample(5,n,t,0.,u)
	check(rig.visitor!=null and rig.visitor.link!=null,"paid transfer hardware")
	if not rig.visitor or not rig.visitor.link:return
	var link:=rig.visitor.link
	var source:=rig.visitor.source
	var pose:=_camera("dock",u)
	var contact:=t>=6.2 and t<=14.55
	check(link.contact==contact and link.latched==(t>=7.75 and t<=13.)
		and link.engaged==(t>=8.5 and t<=12.4),"coupling sequence "+str(t))
	check(link.parts.Verified.visible==link.engaged,"mechanical witness")
	var a:Transform3D=source.parts.CaptureRing.global_transform
	var b:Transform3D=rig.ship.parts.DockRing.global_transform
	check((a.origin.distance_to(b.origin)<.00015)==contact
		and a.basis.is_equal_approx(b.basis),"registered faces")
	if rig.cut in ["manifold","collar"]:
		var lens:="ports" if rig.cut=="manifold" else "approach"
		check((rig.global_transform*pose).is_equal_approx(link.view(lens)),"inspection lens")
	for j in 2:
		var units:=smoothstep(8.72,12.31,t) if j==0 else smoothstep(8.5,12.07,t)
		var ticks:=(n-1)*8+floori(8.*units+.0001)
		check(rig._gauges[j].visible_instance_count==ticks,"receipt "+str(n))
		var tank:="Hydrogen" if j==0 else "Oxygen"
		check(source.parts[tank+"01"].visible==(units<=.875),"source level "+tank)


func _docking()->void:
	rig.sample(5,0,9.,0.,.5)
	check(not rig.visitor,"unpaid flight absent")
	for n in range(1,4):
		for t:float in [0.,4.3,5.8,6.23,7.4,7.82,8.38,9.4,11.2,12.35,12.95,13.7,14.48,15.,18.]:
			_delivery(n,t)
		_delivery(n,9.4)
		_camera("approach",.2,4./3.)
		_camera("transfer",.5,4./3.)
		rig.sample(5,n,18.)
		check(not rig.visitor and rig.shipped==n and rig._gauges[0].visible_instance_count==8*n,
			"independent paid visit "+str(n))


func _departure()->void:
	var previous:=0.
	var cuts:Array[String]=[]
	for i in 129:
		var t:=i*.25
		var u:=t/32.
		rig.sample(5,3,t,u)
		var pose:=_camera("departure",u)
		if not cuts.has(rig.cut):cuts.append(rig.cut)
		var travelled:=Odyssey.DATUM.z-rig._motion.position.z
		check(travelled>=previous and absf(travelled-Odyssey.travel(u))<.0002,
			"downrange "+str(t))
		previous=travelled
		if t<5.15:check(absf(travelled)<.001,"stationary during release")
		else:
			check(rig._mounts[0].rotation.x>.49 and absf(rig._slides[1].position.x)>1.2,
				"clear driving shoes")
		if t>=32.:continue
		if t<27.35:
			check((pose.affine_inverse()*rig._motion.position).z<0.,"ship ahead of lens")
		var hot:=t>18.55
		check(rig.ship.parts.CruiseHot.visible==hot,"ignition timeline")
		if not hot:continue
		check(travelled>54. and rig._burn.outlets.size()==3,"safe start")
		for key:String in rig._burn.outlets:
			var jet=rig._burn.outlets[key]
			var flame:Transform3D=jet.field.global_transform
			check(jet.field.is_visible_in_tree() and flame.origin.distance_to(rig.ship.socket(key))<.001,
				"live exit "+key)
			var tip:=rig.to_local(flame*(Vector3.BACK*float(jet.run)))
			check(tip.z< -6.,"full plume support clear "+key)
	check(cuts==["shoes","castoff","yardwatch","ignition","outbound","horizon"],"all six cuts")
	check(not rig._motion.visible and rig._way.visible and previous>620.,"vacated berth")
	for aspect:float in [4./3.,16./9.,32./9.]:
		var view:=rig.shot("departure",1.,aspect)
		var pose:Transform3D=view.pose
		var local:=pose.affine_inverse()*rig._motion.position
		var width:float=-local.z*tan(deg_to_rad(view.fov)*.5)*aspect
		check(local.x>width+16.,"ship cleared the last shot at "+str(aspect))
	rig.sample(5,3,6.,6./32.)
	check(rig._motion.visible and rig._push.visible and not rig.ship.parts.CruiseHot.visible,
		"seek from end to cold separation")
	var far:=Odyssey.new()
	root.add_child(far)
	far.make(tier,true)
	far.sample(5,3,24.,.75)
	check(not far.ship and far._far_hot.visible and far._motion.position.z< -150.,"distant ship")
	far.free()



func _preview()->void:
	var surface:=Orbit.new()
	root.add_child(surface)
	check(surface.setup(tier),"orbital background")
	if errors:return
	surface.stage(98000.,112000.,Vector2.ONE)
	root.add_child(Station.make("gantry",tier,false))
	var light:=DirectionalLight3D.new()
	light.light_energy=3.25
	light.light_color=Color("fffaf2")
	light.shadow_enabled=tier>0
	light.directional_shadow_max_distance=220.
	light.basis=Basis.looking_at(-Orbit.MORNING)
	root.add_child(light)
	var env:=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	var sky:=ShaderMaterial.new()
	sky.shader=preload("res://shaders/firmament.gdshader")
	sky.set_shader_parameter("sun_vector",Orbit.MORNING)
	sky.set_shader_parameter("earth_map",preload("res://assets/terrain/home.png"))
	sky.set_shader_parameter("earth_vector",Vector3(-.704,.087,-.704))
	env.sky.sky_material=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("879ab2")
	env.ambient_light_energy=.91
	env.tonemap_mode=Environment.TONE_MAPPER_AGX
	env.tonemap_exposure=1.19
	var eye:=Camera3D.new()
	eye.environment=env
	root.add_child(eye)
	eye.make_current()
	var views:={
		"spine":["build",1,.94],"propulsion":["build",2,.86],"shielding":["build",3,.91],
		"cabins":["build",4,.94],"panels":["build",5,.85],"wide":["wide",5,.21],
		"approach":["dock",5,.082],"contact":["dock",5,.402],"transfer":["dock",5,.535],
		"fuelled":["dock",5,.693],"castoff":["departure",5,.253],
		"ignition":["departure",5,.632],"outbound":["departure",5,.749]}
	var saved:=0
	for label:String in views:
		if not only.is_empty() and label not in only:continue
		var spec:Array=views[label]
		var key:String=spec[0]
		var u:float=spec[2]
		var seconds:=u*(32. if key=="departure" else 18.)
		if key=="build":seconds=3.*u
		rig.sample(spec[1],0 if key=="build" else 3,seconds,u if key=="departure" else 0.,
			u if key=="dock" else -1.,u if key=="build" else 1.)
		var view:=rig.shot(key,u,root.get_visible_rect().size.aspect())
		eye.global_transform=rig.global_transform*view.pose
		eye.fov=view.fov
		eye.near=view.near
		eye.far=view.far
		eye.reset_physics_interpolation()
		for j in 2:await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		var path:=frames.path_join("odyssey-"+label+".png")
		check(image!=null and not image.is_empty() and image.save_png(path)==OK,"write "+label)
		saved+=1
		print("Odyssey · ",path)
	check(saved>0 and (only.is_empty() or saved==only.size()),"all requested stills")


func _run()->void:
	var args:=OS.get_cmdline_user_args()
	for arg:String in args:
		if arg.begins_with("--only="):only=arg.trim_prefix("--only=").split(",",false)
		if arg in ["--quality=high","--quality=2"]:tier=2
	# check.sh passes --preview to every headless group.
	if "--preview" in args and (DisplayServer.get_name()!="headless" or OS.has_environment("LF_CAPTURE_DIR")):
		frames=OS.get_environment("LF_CAPTURE_DIR")
		if DisplayServer.get_name()=="headless" or not frames.is_absolute_path() \
				or DirAccess.make_dir_recursive_absolute(frames)!=OK:
			printerr("--preview needs a display and an absolute LF_CAPTURE_DIR")
			rig.free()
			quit(2)
			return
	root.add_child(rig)
	rig.make(tier)
	_assembly()
	_docking()
	_departure()
	if errors==0 and not frames.is_empty():await _preview()
	rig.free()
	print("Odyssey · ",checks," checks, ",errors," failures")
	quit(int(errors>0))
