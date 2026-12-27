extends "res://tests/frontier/specialist_station.gd"
## Sealed transport regression using a rotated shaft. Both landings open
## towards real modules. The workbenches are above the crew's home deck.
const Eva := preload("res://scripts/actors/eva.gd")
const Lift := preload("res://scripts/frontier/hab/pressure_lift.gd")
const Ride := preload("res://scripts/frontier/hab/lift_ride.gd")
const SHAFT := Vector3(0,0,11)
var ascents := [0,0,0]
var descents := [0,0,0]
var previous := []
var interrupted := false
var edited := false
var resumed := false
var recalled := false
var unsafe := false
var off_car := false
var jumps := 0
var quarter := 1


func world(p:Vector3)->Vector3:
	return home + h.turn(p,quarter)


func build(id:int,k:String,p:Vector3)->void:
	h.place({"id":id,"kind":k,"pos":world(p),"yaw":quarter})


func tower():
	root.add_child(w)
	w.career.safe_home=1
	w.actor.position=world(Vector3(1.15,0,2.))
	h.height_at=func(_v):return 10.
	build(1,"hearth",Vector3.ZERO)
	build(2,"corridor",Vector3.BACK*7)
	build(3,"shaft",SHAFT)
	build(4,"crew_wing",Vector3.BACK*18)
	build(5,"workshop",Vector3(0,4,18))
	h.tick(8.)
	h.supply(1,"air",8)
	h.tick(49.,{1:true})
	check(h.lift_online(3),"Connected and pressurised")
	check(h.accessible(2,2) and h.accessible(3,0),"Car at lower landing")
	check(not h.accessible(3,6) and not h.accessible(5,0),"Both upper doors interlocked")
	check(crew._lanes.connected(1,home).has(5),"Planner can call a car on a different deck")
	h.zones[5].air=0.
	check(not crew._lanes.connected(1,home).has(5),"No route through a vented module")
	h.supply(1,"air",4)
	h.tick(24.,{1:true})
	for i in 3:crew.arrive(i+1)
	previous=crew.positions()


func restore_ride():
	var archive:Dictionary=h.save()
	var saved:=crew.staff.duplicate(true)
	var positions_before:=crew.positions()
	var level:float=h.state[3].lift
	var owner:int=h.state[3].driver
	h.restore(archive)
	crew.restore(saved)
	check(crew.positions()==positions_before,"No displacement on restore")
	check(h.state[3].lift==level and h.state[3].driver==owner,"Drive and reservation restored")


func tick(dt:=.1):
	h.tick(dt,{1:true},[w.actor.position]+crew.positions())
	crew.step(dt)


func monitor():
	var positions:=crew.positions()
	for i in positions.size():
		var at:Vector3=positions[i]
		var p:Dictionary=crew.staff[i]
		var before:Vector3=previous[i]
		if not h.breathable(at) and (at!=before or crew.models[i].inside):unsafe=true
		for j in i:closest=minf(closest,at.distance_to(positions[j]))
		if p.room==3 and absf(at.y-home.y-h.state[3].lift)>.02:off_car=true
		if absf(before.y-at.y)>.141:jumps+=1
		if absf(before.y-at.y)>.001 and p.room!=3:jumps+=1
		if p.room==3 and before.y!=at.y:
			if before.y==home.y:ascents[i]+=1
			if before.y==home.y+4.:descents[i]+=1
		if p.route.is_empty() and p.post.has("role"):visits[i][p.post.role]=p.room
	previous=positions


func exercise_lifts():
	for t in 2460:
		tick()
		monitor()
		var u:Dictionary=h.state[3]
		if interrupted and u.driver==Lift.HALL and not u.open:recalled=true
		if u.driver<=0 or not u.aboard:continue
		if u.lift>0. and u.lift<4.:
			check(not h.accessible(3,6) and not h.accessible(3,0) and not h.accessible(2,2),"Sealed in transit")
			if not interrupted and u.lift>1.3:
				interrupted=true
				var slot:int=u.driver-1
				h.interact(3,world(Vector3.BACK*7.))
				check(u.hall==0 and u.open,"Player call waits for the current crew trip")
				h.state[1].charge=0.
				var before:Vector3=crew.positions()[slot]
				var at:float=u.lift
				for j in 24:
					h.tick(.1,{},crew.positions())
					crew.step(.1)
				check(not h.lift_online(3) and u.lift==at and crew.positions()[slot]==before,"Brake holds passenger through power loss")
				check(crew.models[slot].activity=="idle","Stationary feet while stopped")
				h.zones[3].air=0.
				h.tick(.1,{},crew.positions())
				crew.step(.1)
				check(not crew.models[slot].inside and crew.positions()[slot]==before,"Suit up and stay on the stopped deck")
				h.supply(1,"air",2)
				restore_ride()
			elif interrupted and not edited and not u.open:
				edited=true
				build(90,"deck",Vector3(16,0,10))
			elif edited and not resumed and not u.open:
				resumed=true
				restore_ride()
	print("Lifts ",ascents," / ",descents," visits ",visits," gap ",closest)
	check(interrupted and edited and resumed and recalled,"Both directions include an interrupted crossing")
	check(not jumps and not off_car and not unsafe,"Move only aboard a real carriage between breathable landings")
	check(closest>.67,"Separation at the landing")
	for i in 3:
		check(ascents[i]>0 and descents[i]>0,"Round trip "+str(i))
		check(visits[i].get("work")==5 and visits[i].get("meal")==4,"Shift and meal "+str(i))


func exercise_interlocks():
	tick()
	var u:Dictionary=h.state[3]
	var low:Vector3=world(SHAFT+Vector3(0,0,-3.))
	var high:Vector3=world(SHAFT+Vector3(0,4,3.))
	var sill:Vector3=world(SHAFT+Vector3(0,0,1.82))
	var motor_off:float=h.demand()[1]
	check(h.interact(3,high).begins_with("Call lift"),"Remote landing requests empty car")
	check(is_equal_approx(h.demand()[1]-motor_off,Lift.MOTOR_KW),"Lift demand belongs to this pressure circuit")
	h.tick(.6,{1:true},[sill])
	check(u.lift==0. and u.blocked and h.accessible(3,0),"Obstructed threshold holds the lower doors open")
	h.tick(1.,{1:true},[world(SHAFT)])
	check(u.lift==0. and u.blocked,"Empty call cannot strand a rider on an upper floor")
	h.tick(.2,{1:true},[high])
	check(u.lift==0. and not h.accessible(3,0),"Seal before starting")
	h.tick(4.,{1:true},[high])
	check(u.lift==4. and not u.driver,"Automatic release at upper landing")
	check(not Lift.reserve(u,1,false),"Passenger has time to board the called car")
	h.tick(5.,{1:true},[world(SHAFT+4.*Vector3.UP)])
	check(h.interact(3,low).begins_with("Call lift after") and u.hall==0,"Queued call respects occupied car")
	h.tick(5.,{1:true},[high])
	check(u.lift==0. and not u.driver,"Queued service starts when clear")


func exercise_rebuild(sill:=false):
	var removed:=false
	var returned:=false
	var continuous:=true
	var p:Dictionary=crew.staff[0]
	for t in 680:
		var before:Vector3=p.pos
		tick()
		if before.distance_to(p.pos)>.141 or not h.breathable(p.pos):continuous=false
		var u:Dictionary=h.state[3]
		if not removed and u.aboard and u.lift>1.4 and (not sill or u.lift==4. and u.sill):
			h.remove(5)
			removed=true
		elif removed and not u.driver and p.room==2:
			returned=true
			break
	check(removed and returned and continuous,"Dismantled destination · retreat from "+("sill" if sill else "transit"))


func exercise_connections(solo:Array):
	build(6,"shaft",Vector3(0,4,25))
	h.place({"id":7,"kind":"control","pos":world(Vector3(0,8,31)),"yaw":(quarter+2)%4})
	tick()
	h.supply(1,"air",7)
	tick(42.)
	var routes:Dictionary=crew._lanes.connected(1,home)
	var rides:=[]
	for point in routes.get(7,{}).get("path",[]):
		if point.has("shaft"):rides.append(point.shaft)
	check(rides==[3,6],"Multi-storey routes use separate pressure lifts and an intermediate deck")
	crew.restore(solo)
	var p:Dictionary=crew.staff[0]
	for destination in [7,1]:
		p.route=crew._lanes.connected(p.room,p.pos).get(destination,{}).get("path",[])
		var safe:=true
		for t in 920:
			if p.route.is_empty():break
			var before:Vector3=p.pos
			tick()
			if before.distance_to(p.pos)>.141 or not h.breathable(p.pos):safe=false
		check(safe and p.room==destination and p.route.is_empty(),"Continuous two-lift trip to "+str(destination))
	crew.restore([])
	h.zones[5].temperature=0.
	check(not crew._lanes.connected(1,home).has(7),"Closed intermediate deck breaks the route")


var eva:Eva
var ticks:=0
var gap:=0.
var peak:=0.
var previous_y:=0.
var partial_doors:=false
var paired_doors:=true


func move_player(frames_count:int,axes:=Vector2.ZERO):
	for i in frames_count:
		await physics_frame
		eva.travel(1./60.,axes,false,false)
		ticks+=1
		if ticks%6==0:h.tick(.1,{1:true},[eva.position])
		var shaft:float=w.hab_view.animate[3].doors[6][0].position.x
		var module:float=w.hab_view.animate[5].doors[0][0].position.x
		if shaft<-.51 and shaft>-1.43:partial_doors=true
		if absf(shaft-module)>.002:paired_doors=false
		var here:=h.turn(eva.position-home,-quarter)
		if absf(here.z-SHAFT.z)<1.2:
			var offset:float=w.hab_view.animate[3].lift.position.y
			gap=maxf(gap,absf(here.y-offset))
			peak=maxf(peak,absf(previous_y-here.y))
		previous_y=here.y


func press(point:Vector3)->String:
	var eye:=eva.position+Vector3.UP*Eva.EYE
	var ray:=PhysicsRayQueryParameters3D.create(eye,point+(point-eye).normalized()*.19,5)
	var hit:=eva.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit or hit.collider.get_meta("piece_id",0)!=3:
		check(false,"Cannot reach actuator "+str(point)+" from "+str(eye)+" on "+str(hit.get("collider")))
		return ""
	return h.interact(3,eva.position)


func pilot_trip():
	eva=Eva.new()
	w.hab_view=View.new()
	w.add_child(w.hab_view)
	w.hab_view.setup(h)
	w.add_child(eva)
	eva.make()
	eva.comfortable=true
	eva.warp(world(SHAFT+Vector3(0,4.035,3.82)),quarter*PI*.5)
	await move_player(34)
	var buttons:Dictionary=w.hab_view.animate[3]
	check(buttons.halls[6].plate.visible and not buttons.halls[4].plate.visible,"Expose pads only on joined faces")
	var high:Vector3=buttons.halls[6].label.global_position
	check(press(high).begins_with("Call lift"),"Upper landing call")
	await move_player(227)
	check(h.accessible(5,0) and h.state[3].lift==4.,"Upper landing opens only after arrival")
	for i in 34:
		if h.turn(eva.position-home,-quarter).z<=SHAFT.z+.48:break
		await move_player(5,Vector2.UP)
	await move_player(34)
	var board:=h.turn(eva.position-home,-quarter)
	print("PLAYER upper ",board)
	check(absf(board.z-SHAFT.z)<.48 and absf(board.y-4.)<.05,"Embark at upper landing")
	check(press(buttons.cab[0].global_position).begins_with("Ride to the lower"),"Use downward control")
	await move_player(226)
	var below:=h.turn(eva.position-home,-quarter)
	print("PLAYER lower ",below," gap ",gap," step ",peak)
	check(h.accessible(2,2) and absf(below.y)<.05,"Car physically lowers the player")
	check(press(buttons.cab[1].global_position).begins_with("Ride to the upper"),"Use upward control")
	await move_player(226)
	var above:=h.turn(eva.position-home,-quarter)
	print("PLAYER back ",above," gap ",gap," step ",peak)
	check(above.y>3.96 and h.accessible(5,0),"Car physically lifts the player")
	check(gap<.085 and peak<.079,"Feet remain on moving deck")
	check(partial_doors and paired_doors,"The landing doors and collar slide together")
	await move_player(95,Vector2.DOWN)
	await move_player(40)
	check(h.zone_at(eva.position)==5,"Walk through the upper doors")


func start():
	tower()
	var archive:=h.save()
	var solo:=crew.staff.slice(0,1,1,true)
	exercise_lifts()
	h.restore(archive)
	crew.restore(solo)
	exercise_rebuild()
	h.restore(archive)
	crew.restore(solo)
	exercise_rebuild(true)
	h.restore(archive)
	crew.restore([])
	exercise_connections(solo)
	h.restore(archive)
	exercise_interlocks()
	h.restore(archive)
	tick()
	await pilot_trip()
	w.queue_free()
	await process_frame
	print("Crew lifts  ",checks," checks  ",failed," failures")
	quit(int(failed>0))
