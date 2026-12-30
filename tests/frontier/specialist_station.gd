extends SceneTree
## Actual crew rigs, authored cabins and H01 pressure graph in a small test
## fixture. Graphical mode records selected work, meal and safety poses.
const Crew:=preload("res://scripts/frontier/play/specialists.gd")
const Hab:=preload("res://scripts/frontier/hab/habitat.gd")
const View:=preload("res://scripts/frontier/hab/view.gd")
class World:
	extends Node3D
	var actor:=Node3D.new()
	var hab:=Hab.new()
	var crew:=Crew.new()
	var career:={"safe_home":4,"rooms":{}}
	var freight:={"transit":{"trips":0}}
	var net
	var channel
	var calls:=[]
	var hab_view
	func event_in():return 900.
	func offer(_id):pass
	func conversation(lines):calls.append(lines)
	func report(_who,_title):pass
	func _ready():
		net=self
		channel=self
		add_child(actor)
		add_child(crew)
		crew.setup(self)

var w:=World.new()
var h:=w.hab
var crew:=w.crew
var failed:=0
var checks:=0
var images:=false
var camera:Camera3D
var shots:={}
var visits:=[{}, {}, {}]
var poses:=[{}, {}, {}]
var closest:=INF
var home:=Vector3(632,11,-58)
var frames:=OS.get_environment("LF_FRAMES")

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		push_error(message)
		failed+=1

func _initialize():
	images=DisplayServer.get_name()!="headless" and not frames.is_empty()
	start.call_deferred()

func world(p:Vector3)->Vector3:return home+h.turn(p,1)

func build(id:int,k:String,p:Vector3)->void:
	h.place({"id":id,"kind":k,"pos":world(p),"yaw":1})

func scene():
	root.add_child(w)
	w.actor.position=world(Vector3(1,0,2))
	h.height_at=func(_v):return 10.
	build(1,"hearth",Vector3.ZERO)
	build(2,"crew_wing",Vector3.BACK*10)
	build(3,"workshop",Vector3.BACK*20)
	build(4,"hearth",Vector3.RIGHT*42.)
	h.tick(7.)
	h.supply(1,"air",6)
	h.tick(40.)
	if images:
		var env:=WorldEnvironment.new()
		env.environment=Environment.new()
		env.environment.background_mode=Environment.BG_COLOR
		env.environment.background_color=Color("080d16")
		env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color=Color("c4d5e7")
		env.environment.ambient_light_energy=.205
		env.environment.tonemap_mode=Environment.TONE_MAPPER_FILMIC
		w.add_child(env)
		w.hab_view=View.new()
		w.add_child(w.hab_view)
		w.hab_view.setup(h)
		camera=Camera3D.new()
		w.add_child(camera)
		camera.current=true
		camera.fov=65.
		DirAccess.make_dir_recursive_absolute(frames)
	for i in 3:
		crew.arrive(i+1)
		check(crew.staff[i].room==1,"Arrive at furnished connected Hearth")
	crew.arrive(3)
	check(crew.staff.size()==3 and w.calls.size()==3,"One arrival and call per specialist")
	check(w.calls[0]==["inez_aboard","inez_seals"],"Greet the operator from the dry side of the lock")

func photo(label:String,at:Vector3,focus:Vector3)->void:
	if not images or shots.has(label):return
	shots[label]=true
	camera.position=world(at)
	camera.look_at(world(focus))
	RenderingServer.render_loop_enabled=true
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(frames.path_join(label+".png"))==OK,"capture")
	RenderingServer.render_loop_enabled=false

func run_shift():
	var workshop:=[{}, {}, {}]
	var expected:=["OperateInez","Inspect","OperateNoor"]
	for t in 1490:
		h.tick(.1,{1:true,4:true},crew.positions())
		crew.step(.1)
		if images and t%3==0:await process_frame
		var positions:=crew.positions()
		for i in 3:
			var p:Dictionary=crew.staff[i]
			poses[i][crew.models[i].player.current_animation]=true
			for j in range(i):
				closest=minf(closest,positions[i].distance_to(positions[j]))
			if p.route.is_empty() and p.post.has("role"):
				visits[i][p.post.role]=p.room
				# All three work cycles request operation at 6–8 s. Sam
				# reads the wrist unit here. Exclude meal and rest checks.
				if p.room==3 and p.post.role=="work" and p.post.get("station")==3 and p.post.get("action")=="operate" and p.elapsed>=6. and p.elapsed<8.:
					workshop[i][String(crew.models[i].player.current_animation)]=true
				if p.room==3 and p.post.role=="work" and p.elapsed>3.:
					var mark:=h.turn(p.pos-home,-1)
					await photo(["01-inez","02-sam","03-noor"][i],mark+Vector3(-1.84 if i==0 else 1.84,1.56,1.32),mark+Vector3.UP*1.26)
				if p.room==2 and p.post.role=="meal" and p.elapsed>2.:
					await photo("04-galley",Vector3(1.09,1.47,6.24),Vector3(-1.8,1.2,6.75))
				if crew.models[i].activity=="seated" and p.room==2 and p.elapsed>3.:
					var mark:=h.turn(p.pos-home,-1)
					await photo("05-shift",mark+Vector3(1.48,1.44,1.23),mark+Vector3(-.4,1.1,0))
		if t==46:
			var saved:=crew.staff.duplicate(true)
			var positions_before:=crew.positions()
			crew.restore(saved)
			check(positions_before==crew.positions(),"Restore in the aisle without displacement")
	print("Visited ",visits," closest ",closest)
	for i in 3:
		check(visits[i].get("work")==3,"Specialist reached assigned workshop mark "+str(i))
		check(visits[i].get("meal")==2,"Specialist visited the galley "+str(i))
		check(visits[i].get("rest")==2,"Specialist reached berth "+str(i))
		check(visits[i].get("desk")==2,"Specialist found their desk "+str(i))
		check(workshop[i].size()==1 and workshop[i].has(expected[i]),
			"%s workshop expected %s, observed %s"%[crew.NAMES[i],expected[i],workshop[i].keys()])
		check(poses[i].has("Seated") and poses[i].has("Walk"),"Walk and seated poses "+str(i))
	check(closest>=.68,"Maintain safe passing distance")

func outage():
	var selected:Dictionary=crew.staff[0]
	var room:int=selected.room
	var before:Vector3=selected.pos
	var previous:float=h.zones[room].air
	h.zones[room].air=0.
	for t in 25:
		crew.step(.1)
		if images:await process_frame
	check(not crew.models[0].inside and selected.pos==before,"Suit up and stay on the affected deck")
	check(crew.models[0]._layers["Helmet"].visible and not crew.models[0]._layers["Coveralls"].visible,"Pressure layers are visible")
	var origin:=h.turn(before-home,-1)
	await photo("06-breach",origin+Vector3(-1.74 if origin.x>0 else 1.74,1.56,-1.34),origin+Vector3.UP*1.12)
	h.zones[room].air=previous
	crew.step(.1)
	check(crew.models[0].inside and selected.pos.distance_to(before)<.14,"Recovery without teleport")
	# Ensure routes from a different room stop before a failed collar.
	var start:=crew._lanes.connected(1,h.pieces[1].pos)
	check(start.has(3) and not start.has(4),"Exclude unattached home")
	h.zones[2].air=0.
	check(not crew._lanes.connected(1,h.pieces[1].pos).has(3),"Closed intermediate hatch blocks route")
	h.zones[2].air=h.zones[2].volume
	check(crew._lanes.connected(1,h.pieces[1].pos).has(3),"Route recovers with pressure")
	# Simulate the loss of a neighbouring room while preparing to cross.
	var attached:=crew._lanes.connected(1,h.pieces[1].pos)
	var cross:Dictionary=attached[2].path.back()
	var traveler:Dictionary=crew.staff[1].duplicate(true)
	traveler.pos=world(Vector3(-.39,0.,4.))
	traveler.room=1
	traveler.route=[cross]
	var held:Vector3=traveler.pos
	h.zones[2].air=0.
	check(not crew._walk(traveler,.1) and traveler.pos==held and traveler.route.is_empty(),"Interlock closes before a prepared crossing")
	h.zones[2].air=h.zones[2].volume

func furniture():
	# Replace the rear wing with a player-furnished module. This simulates a
	# rebuilt network while specialists still have stale destinations.
	for i in 3:
		var p:Dictionary=crew.staff[i]
		p.pos=world(Vector3(-.8+i*.79,0.,0.))
		p.room=1
		p.route=[{"room":3,"pos":h.pieces[3].pos}]
		p.post={}
		p.duty=0
	h.remove(3)
	build(5,"room",Vector3.BACK*19)
	build(6,"workbench",Vector3(2.,0.,21.7))
	build(7,"greenhouse",Vector3(-2.,0.,21.7))
	build(8,"mess",Vector3(0.,0.,18.4))
	build(9,"observatory",Vector3(2.52,0.,17.))
	h.supply(1,"air",4)
	h.tick(20.,{1:true})
	var reached:={}
	var clean:=true
	for t in 333:
		crew.step(.1)
		for i in 3:
			var p:Dictionary=crew.staff[i]
			if p.room==3:clean=false
			if p.room!=5:continue
			for f in [6,7,8,9]:
				if h.bounds(h.pieces[f]).grow(.255).has_point(p.pos):clean=false
			if p.route.is_empty():reached[i]=p.post.get("station")
	print("Fixtures ",reached)
	check(clean,"Routes clear inflated furnishing footprints and deleted wing")
	check(reached.get(0)==6 and reached.get(1)==7 and reached.get(2)==9,"Use installed furnishings")
	var path:=crew._lanes._path(crew._lanes.deck(5),Vector3(0,0,-.6),Vector3(2,0,.3))
	check(path.size()>1,"Walk out from a new obstructing table")
	var snapshot:=crew.staff.duplicate(true)
	for record in snapshot:record.erase("post")
	crew.restore(snapshot)
	crew.step(.1)
	check(crew.staff.size()==3 and crew.staff[0].has("post"),"Upgrade legacy schedules")

func start():
	scene()
	await run_shift()
	await outage()
	furniture()
	w.queue_free()
	await process_frame
	print("Specialists  ",checks," checks  ",failed," failures")
	quit(1 if failed else 0)
