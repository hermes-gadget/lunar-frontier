extends "res://tests/frontier/specialist_station.gd"
## A furnished common room in a rotated module. Specialists must walk from
## their own Hearth, sit at different places and resume their saved watches.
const HIGH := 2
const Editions := preload("res://scripts/frontier/hab/editions.gd")
var high := "--quality=high" in OS.get_cmdline_user_args()
var view := View.new()
var sites:={2:{"label":"LOW TIDE"}}

func room_point(x:float,z:float,y:=0.)->Vector3:
	return world(Vector3(x,y,z+9.))

func put(id:int,kind:String,x:float,z:float,yaw:int)->void:
	var p:={"id":id,"kind":kind,"pos":room_point(x,z),"yaw":posmod(yaw+1,4)}
	check(h.validate(p)=="",kind+" fit "+h.validate(p))
	h.place(p)

func fit_out()->void:
	root.add_child(w)
	h.water_supply=func(sources:Array,litres:float):return 1 in sources and litres<=.25
	h.height_at=func(_v):return home.y-.9
	build(1,"hearth",Vector3.ZERO)
	build(2,"room",Vector3.BACK*9.)
	put(3,"mess",.25,1.5,1)
	put(4,"workbench",2.25,-2.5,2)
	put(5,"clinic",-2.25,-2.5,2)
	put(6,"lamp",-2.5,0.,0)
	put(7,"plant",2.5,0.,0)
	w.actor.position=room_point(.95,-1.2)
	h.tick(7.)
	check(crew.tea_requirements(2).contains("air"),"No break without air")
	h.supply(1,"cartridge",1)
	h.tick(18.,{1:true})
	check(crew.tea_requirements(2).contains("first specialist"),"The table includes real benches")
	put(8,"recreation",-2.25,1.75,3)
	put(9,"chair",2.5,1.5,1)
	put(10,"greenhouse",2.25,3.25,0)
	h.tick(.1,{1:true})
	check(crew.tea_requirements(2).contains("first specialist"),"No imagined crew")
	build(20,"hearth",Vector3.RIGHT*42.)
	build(21,"room",Vector3(42.,0.,9.))
	build(22,"mess",Vector3(44.,0.,10.))
	h.tick(7.,{1:true})
	h.supply(20,"cartridge",1)
	h.tick(18.,{1:true,20:true})
	h.tick(120.,{1:true,20:true})
	check(h.galley.ripe(10),"The powered, accessible rack grows a crop")
	h.galley.choose(10,1)
	check(h.galley.beds[10].next==1 and h.galley.beds[10].crop==0,"A new planting keeps the ripe crop")
	w.hab_view=view
	w.add_child(view)
	view.setup(h,null,sites)
	view.set_quality(HIGH if high else 0)
	if images:
		DirAccess.make_dir_recursive_absolute(frames)
		var environment:=WorldEnvironment.new()
		var env:=Environment.new()
		env.background_mode=Environment.BG_COLOR
		env.background_color=Color("090f16")
		env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color=Color("c4d5e7")
		env.ambient_light_energy=.18
		env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
		environment.environment=env
		w.add_child(environment)
		camera=Camera3D.new()
		w.add_child(camera)
		camera.current=true
		camera.fov=64.
	for i in 3:crew.arrive(i+1,1)
	view.sync()
	check(view.animate[3].station._place.visible and not view.animate[22].station._place.visible,"Set tables only at the occupied home")
	check(crew.tea_requirements(21).contains("Step into"),"No remote invitations")
	check(crew.tea_requirements(2)=="","Welcome three specialists")
	check(crew.assisted(1) and not crew.assisted(20),"A staffed cot helps its own Hearth")
	check(crew.supper_source(2)==10,"The harvest belongs to this home")
	for index in range(1,Editions.TITLES.size()):
		for block in Editions.shapes(index):
			check(not Geometry2D.triangulate_polygon(block[1]).is_empty(),"Engrave %d "%index+str(block[1]))
		check(Editions.mesh(index)==Editions.mesh(index),"Use one wall mesh per edition")

func step()->void:
	h.tick(.1,{1:true,20:true},crew.positions()+[w.actor.position])
	crew.step(.1)

func seat_count()->int:
	var total:=0
	for p in crew.staff:
		if p.seat>.98 and p.post.get("tea",false):total+=1
	return total

func snapshot()->void:
	var positions:=crew.positions()
	var duty:=crew.staff.duplicate(true)
	h.restore(h.save())
	crew.restore(duty)
	view.sync()
	check(crew.positions()==positions and crew.staff==duty,"Load without advancing watch or moving a seat")

func lost_home()->void:
	var original:=h.save()
	var team:=crew.staff.duplicate(true)
	w.career.safe_home=1
	check(team.any(func(p):return p.room==1 and p.route),"Crew walking from the original Hearth")
	h.remove(1)
	crew.step(.01)
	check(crew.staff.all(func(p):return p.room!=1 and not p.post.get("tea",false)),"Losing an origin cancels the walk")
	crew.restore(team)
	for i in 3:
		var p:Dictionary=crew.staff[i]
		check(p.room==20 and p.route.is_empty() if team[i].room==1 else p.pos==team[i].pos,"Relocate only a missing floor")
	h.restore(original)
	crew.restore(team)
	view.sync()

func missing_place()->void:
	var original:=h.save()
	var team:=crew.staff.duplicate(true)
	h.remove(3)
	crew.step(.1)
	check(crew.staff.all(func(p):return not p.post.get("tea",false)),"A removed table clears the invitation")
	crew.restore(team)
	view.sync()
	check(not h.galley.servings.has(3) and not view.models.has(3),"No invisible table, meal or place settings")
	for i in 3:
		check(crew.staff[i].seat==0. and crew.positions()[i]==team[i].pos,"Reload at the saved approach when a seat is gone")
	var leak:=original.duplicate(true)
	leak.zones[2].air=0.
	h.restore(leak)
	crew.restore(team)
	check(not crew.assisted(1),"An evacuated cot gives no recovery bonus")
	for i in 3:
		var rig:Node3D=crew.models[i]
		check(not rig.inside and not rig.skeleton.get_node("Portrait").visible and not crew._rest[i].active,"Load in EVA after pressure loss")
		check(crew.staff[i].post.is_empty() and crew.positions()[i]==team[i].pos,"No stale meal pose or jump to a safe home")
	h.restore(original)
	crew.restore(team)
	view.sync()

# Skeleton modifiers restore the underlying animation after rendering.
# Inspect the actual hand positions while the final pose is still applied.
func arms(slot:int,samples:Array)->void:
	var rig:Skeleton3D=crew.models[slot].skeleton
	var table:Node3D=view.animate[3].table._base
	var local:=table.global_transform.affine_inverse()*rig.global_transform
	for side in ["Left","Right"]:
		for joint in ["Hand","Index3","Little3"]:
			var point:Vector3=local*rig.get_bone_global_pose(rig.find_bone(side+joint)).origin
			if absf(point.z)<.392:check(point.y>.716+(.042 if joint=="Hand" else .011),"Keep hands above the tabletop")
			for bowl in [Vector2(.509,-.084),Vector2(-.51,.096)]:
				check(point.y>.854 or Vector2(point.x,point.z).distance_to(bowl)>.143,"Keep the soup clear")
			if slot==2 and side=="Right" and joint=="Index3":
				var cup:Vector3=view.animate[3].table.cup_at(0).position
				if cup.y>.93:check(point.distance_to(cup+Vector3.UP*.065)<.18,"Fingers stay with the raised mug")
	samples.append(slot)

func pose()->void:
	for i in 3:await physics_frame
	var samples:=[]
	for slot in 3:crew.models[slot].skeleton.skeleton_updated.connect(arms.bind(slot,samples),CONNECT_ONE_SHOT)
	await physics_frame
	check(samples.size()==3,"All three rigs evaluated")

func start()->void:
	fit_out()
	await physics_frame
	await photo("00-harvest",Vector3(.65,1.65,10.5),Vector3(2.26,1.22,12.25))
	for i in 23:step()
	var request:=crew.invite(2,3,10)
	print(request)
	check(request.contains("Inez, Sam, Noor"),"Whole watch can reach the common room")
	check(h.galley.harvests==1 and h.galley.servings[3].crop==0 and h.galley.beds[10].crop==1,"One harvest, one supper and automatic replanting")
	h.state[2].edition=4
	view.sync()
	check(view.animate[3].table._bowl.visible and view.animate[3].table._cups[1].visible,"Set a fresh dish and mugs on the shared table")
	var at_rest:Transform3D=view.animate[3].table.cup_at(0).transform
	check(view.animate[2].cabin._inscription.text=="LOW TIDE" and view.models[2].has_node("WallPrint"),"A named room and personal print")
	check(crew.invite(2).contains("in progress"),"Requests do not interrupt an existing break")
	h.galley.servings[3].time=5.
	for tick in 380:
		step()
		if tick==0:check(h.galley.servings[3].time>45.,"Keep supper set while guests are walking")
		var pos:=crew.positions()
		for i in 3:
			for j in i:closest=minf(closest,pos[i].distance_to(pos[j]))
		if tick==25:
			snapshot()
			lost_home()
		if images and tick%4==0:await process_frame
		if seat_count()==3:break
	print("Seated ",seat_count(),"  clearance ",closest)
	if seat_count()!=3:print("Unable to gather ",crew.staff)
	check(seat_count()==3 and closest>=.68,"Three places with passing space")
	snapshot()
	for i in 20:step()
	for rig in crew.models:
		rig.player.advance(1.36)
		check(rig.inside and rig.activity=="seated","Shirtsleeves on a break")
	await pose()
	check(view.animate[3].table.cup_at(0).position.y>.93,"A seated specialist lifts the actual enamel cup")
	await photo("01-tea",Vector3(.48,1.58,7.45),Vector3(.05,1.09,10.65))
	await photo("02-station",Vector3(1.16,1.45,9.27),Vector3(-.38,1.21,10.27))
	await photo("03-tools",Vector3(0,1.66,9.4),Vector3(-.05,1.04,6.34))
	await photo("04-plate",Vector3(.7,1.66,9.76),Vector3(-.63,2.23,12.78))
	await photo("05-food",Vector3(.25,1.61,9.24),Vector3(.28,.95,10.5))
	await photo("05a-mug",Vector3(-1.38,1.49,9.74),Vector3(-.19,1.13,10.48))
	await photo("05b-watch",Vector3(.92,1.49,10.62),Vector3(-.04,1.18,10.12))
	var raised:Transform3D=view.animate[3].table.cup_at(0).transform
	snapshot()
	for rig in crew.models:rig.player.advance(1.36)
	for i in 4:await physics_frame
	check(view.animate[3].table.cup_at(0).transform.is_equal_approx(raised),"Resume the same gesture on load")
	for i in 47:
		step()
		if images and i%3==0:await physics_frame
	await pose()
	check(view.animate[3].table.cup_at(0).transform.is_equal_approx(at_rest),"Return the cup to its own place")
	await photo("05c-talk",Vector3(.25,1.61,9.24),Vector3(.28,.95,10.5))
	await photo("05d-reverse",Vector3(-1.38,1.49,9.74),Vector3(-.19,1.13,10.48))
	h.state[2].lighting=2
	view.sync()
	await photo("06-light",Vector3(-.85,1.58,7.82),Vector3(.05,1.22,10.7))
	check(view.animate[2].lamps[0][0].light_color==view.Cabin.HUES[2],"Selected lighting")
	missing_place()
	sites[2].erase("label")
	h.state[2].edition=0
	view.sync()
	check(not is_instance_valid(view.animate[2].cabin._inscription) and not view.models[2].has_node("WallPrint"),"Removing a print and name leaves no floating marks")
	sites[2].label="SECOND SHIFT"
	h.state[2].edition=2
	view.sync()
	check(view.animate[2].cabin._inscription.text=="SECOND SHIFT" and view.models[2].has_node("WallPrint"),"Re-fit an enamel plate and a different print")
	for i in 490:step()
	check(crew.staff.all(func(p):return not p.post.get("tea",false)),"Natural shift resumes")
	check(not h.galley.servings.has(3),"Clear the setting after the last guest")
	check(view.animate[3].table.cup_at(0).transform.is_equal_approx(at_rest),"No cup follows a departing operator")
	h.state[1].charge=0.
	h.tick(.25,{20:true})
	check(crew.invite(2).contains("power"),"An outage cannot start a new meeting")
	h.tick(.25,{1:true,20:true})
	check(crew.tea_requirements(2)=="","A new request is possible after power returns")
	h.remove(8)
	h.remove(9)
	check(crew.tea_requirements(2)=="","Table benches survive lounge remodelling")
	view.sync()
	check(not view.models.has(8) and not view.models.has(9),"No stale geometry after removal")
	w.queue_free()
	await process_frame
	print("Common room   ",checks," checks   ",failed," failures")
	quit(int(failed>0))
