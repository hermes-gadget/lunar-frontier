extends SceneTree
## Real, furnished 8 m pressure cabin. Every station must expose a safe
## front edge to both the crew planner and the player's interaction ray.
const Hab := preload("res://scripts/frontier/hab/habitat.gd")
const View := preload("res://scripts/frontier/hab/view.gd")
const Fixtures := preload("res://scripts/frontier/hab/interiors.gd")
const Aisles := preload("res://scripts/frontier/crew/aisles.gd")
const Rig := preload("res://scripts/crew/crew_art.gd")
const CENTRE := Vector3(628.,11.,232.)
const POSTS := {
	3:["workbench",-2.4,2.94,0,0,"work"],
	4:["lab",2.4,2.94,0,1,"work"],
	5:["observatory",2.4,-2.91,2,2,"work"],
	6:["clinic",-2.4,-2.88,2,1,"work"],
	7:["mess",0.,0.,1,0,"meal"]
}
var h:=Hab.new()
var view:=View.new()
var lens:=Camera3D.new()
var aisles:=Aisles.new()
var frames:=OS.get_environment("LF_FRAMES")
var high:="--quality=high" in OS.get_cmdline_user_args()
var checks:=0
var failures:=0
var spots:={}


func _initialize():
	if DisplayServer.get_name()=="headless":frames=""
	if frames!="":DirAccess.make_dir_recursive_absolute(frames)
	start.call_deferred()


func check(ok:bool,note:String):
	checks+=1
	if not ok:
		push_error(note)
		failures+=1


func colony():
	h.height_at=func(_pos):return CENTRE.y-.9
	h.place({"id":1,"kind":"hearth","pos":CENTRE+9.*Vector3.BACK,"yaw":2})
	h.place({"id":2,"kind":"room","pos":CENTRE,"yaw":0})
	for id:int in POSTS:
		var s:Array=POSTS[id]
		var plan:={"id":id,"kind":s[0],"pos":CENTRE+Vector3(s[1],0.,s[2]),"yaw":s[3],"color":0}
		var result:=h.validate(plan)
		check(result=="","Place "+s[0]+" "+result)
		h.place(plan)
	h.tick(7.)
	h.supply(1,"air",6)
	h.tick(42.,{1:true})
	check(h.inspect(2).safe and h.accessible(2,2),"Breathable central room")
	aisles.setup(h)
	root.add_child(view)
	root.add_child(lens)
	lens.current=true
	lens.fov=62.
	lens.near=.045
	view.setup(h)
	view.set_quality(2 if high else 0)


func clearances():
	var ways:=aisles.connected(1,h.inside(1))
	check(ways.has(2),"Reach living module")
	var capsule:=CapsuleShape3D.new()
	capsule.radius=.315
	capsule.height=1.78
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=capsule
	query.collision_mask=5
	var physics:=view.get_world_3d().direct_space_state
	for id:int in POSTS:
		var s:Array=POSTS[id]
		var p:Dictionary=h.pieces[id]
		var size:Vector3=h.catalog[p.kind].size
		var marks:=[]
		aisles._add_furniture(marks,2,id,s[4],s[5])
		var mark:Dictionary=marks[0]
		var approach:Vector3=p.pos+h.turn(Vector3.FORWARD,p.yaw)*(size.z*.5+.46)
		check(mark.pos.distance_to(approach)<.002,"Front edge "+p.kind)
		check(aisles._walk([],2,ways[2].pos,mark.pos),"Walk through real aisle "+p.kind)
		query.transform=Transform3D(Basis.IDENTITY,approach+Vector3.UP*.913)
		check(physics.intersect_shape(query,1).is_empty(),"Standing clearance "+p.kind)
		var ray:=PhysicsRayQueryParameters3D.create(mark.pos+Vector3.UP*1.59,p.pos+Vector3.UP*.57,5)
		var hit:=physics.intersect_ray(ray)
		check(not hit.is_empty() and hit.collider.get_meta("piece_id",0)==id,"Selectable "+p.kind)
		var footprint:=AABB(Vector3(-size.x*.5,0.,-size.z*.5),size).grow(.002)
		var hulls:Array=view.models[id].find_children("*","CollisionShape3D",true,false)
		check(hulls.size()>1,"Shaped hulls "+p.kind)
		for node:CollisionShape3D in hulls:
			var box:=AABB(node.position-node.shape.size*.5,node.shape.size)
			check(footprint.encloses(box),"Hull respects dimensions "+p.kind)
		spots[id]=mark


func equipment():
	var high_meshes:={}
	var low_meshes:={}
	for level in [2,0,2,0]:
		view.set_quality(level)
		view.sync()
		for id:int in POSTS:
			var station:Fixtures=view.animate[id].station
			var model:MeshInstance3D=station._main
			var key:String=POSTS[id][0]
			var size:Vector3=h.catalog[key].size
			var footprint:=AABB(Vector3(-size.x*.5,0.,-size.z*.5),size)
			check(footprint.grow(.002).encloses(model.get_aabb()),"Art within footprint "+key)
			check(station._power and (station._lamp.light_energy>0.)==(level>0),"Task light tier "+key)
			check(station._circuits.size()>=2,"Status and illumination surfaces "+key)
			var meshes:Dictionary=high_meshes if level else low_meshes
			check(meshes.get(key,model.mesh)==model.mesh,"Mesh reused on tier change "+key)
			meshes[key]=model.mesh
	for key in high_meshes:
		var fine:int=high_meshes[key].get_faces().size()
		var light:int=low_meshes[key].get_faces().size()
		check(light<.3*fine and light>0,"Reduced detail "+key)
	for id:int in POSTS:
		var stamp:Dictionary=h.pieces[id].duplicate()
		stamp.color=4
		stamp.id=-1
		var preview:=view._spawn(stamp,true)
		var mark:MeshInstance3D=preview.get_node(Fixtures.KIT[stamp.kind])
		var placed:MeshInstance3D=view.animate[id].station._main
		check(mark.mesh==placed.mesh,"Preview shares installed mesh "+stamp.kind)
		var tinted:=false
		for index in mark.mesh.get_surface_count():
			var mat:=mark.mesh.surface_get_material(index) as StandardMaterial3D
			if mat.resource_name!="Hearth_orange":continue
			var custom:=mark.get_active_material(index) as StandardMaterial3D
			tinted=custom.albedo_color.is_equal_approx(Color(Fixtures.Catalog.PAINT[4]))
			check(placed.get_active_material(index)==mat,"Paint is local to the new "+stamp.kind)
		check(tinted,"Repaintable trim "+stamp.kind)
		preview.free()
	view.set_quality(2 if high else 0)
	check(not view.animate[7].station._place.visible,"Table set for the engineer alone")
	h.crew_count=1
	view.sync()
	check(view.animate[7].station._place.visible,"First specialist joins the table")


func ambient():
	var light:=WorldEnvironment.new()
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("0a0f17")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("c4d5e7")
	env.ambient_light_energy=.18
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	light.environment=env
	root.add_child(light)


func snap(title:String,eye:Vector3,target:Vector3):
	if frames=="":return
	lens.position=eye
	lens.look_at(target)
	RenderingServer.render_loop_enabled=true
	for i in 2:await RenderingServer.frame_post_draw
	var frame:=root.get_texture().get_image()
	check(frame.save_png(frames.path_join(title+".png"))==OK,"Image "+title)
	RenderingServer.render_loop_enabled=false


func stills():
	if frames=="":return
	ambient()
	await snap("01-cabin",CENTRE+Vector3(-.6,1.613,-3.12),CENTRE+Vector3(-.25,1.07,2.02))
	for id:int in POSTS:
		var p:Dictionary=h.pieces[id]
		var near:Vector3=Vector3(.592,1.595,-1.807) if id!=7 else Vector3(-.792,1.573,-1.792)
		var look:Vector3=Vector3(0.,.905 if id not in [6,7] else .68,0.)
		await snap("0"+str(id-1)+"-"+p.kind,p.pos+h.turn(near,p.yaw),p.pos+h.turn(look,p.yaw))
	var worker:=Rig.new()
	worker.configure("inez",true)
	root.add_child(worker)
	worker.position=spots[3].pos
	worker.rotation.y=spots[3].face
	worker.set_inside(true)
	worker.set_activity("operate")
	worker.player.advance(1.25)
	await snap("07-service",CENTRE+Vector3(-.612,1.561,1.214),CENTRE+Vector3(-2.361,1.114,2.432))
	worker.queue_free()


func blackout():
	h.state[1].charge=0.
	h.tick(.25)
	view.sync()
	for id:int in POSTS:
		var station:Fixtures=view.animate[id].station
		check(not station._power and station._lamp.light_energy==0.,"Lights out "+POSTS[id][0])
		for c:Array in station._circuits:
			check(c[0].get_surface_override_material(c[1])==c[2],"Emergency insert "+POSTS[id][0])
	await snap("08-outage",CENTRE+Vector3(1.752,1.578,-1.382),CENTRE+Vector3(2.4,.993,-2.936))
	h.tick(.25,{1:true})
	view.sync()
	for id:int in POSTS:
		var station:Fixtures=view.animate[id].station
		check(station._power,"Powered "+POSTS[id][0])
		for c:Array in station._circuits:
			check(not c[0].get_surface_override_material(c[1]),"Reset "+POSTS[id][0])


func start():
	colony()
	await physics_frame
	await physics_frame
	clearances()
	equipment()
	await stills()
	await blackout()
	h.remove(3)
	view.sync()
	check(not view.models.has(3) and not view.animate.has(3),"Dismantle without stale fixtures")
	view.queue_free()
	lens.queue_free()
	await process_frame
	print("Fitted living module  ",checks," checks  ",failures," failures")
	quit(int(failures>0))
