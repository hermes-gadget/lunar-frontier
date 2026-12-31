extends Node3D
## Each watch is a sequence of walks and tasks on a connected pressure deck.
## The saved positions are on the floor, including the approach to a seat.
const Rig:=preload("res://scripts/crew/crew_art.gd")
const Aisles:=preload("res://scripts/frontier/crew/aisles.gd")
const Portrait:=preload("res://scripts/frontier/crew/portrait.gd")
const Rest:=preload("res://scripts/frontier/crew/rest.gd")
const Sleeves:=preload("res://scripts/frontier/crew/sleeves.gd")
const Ride:=preload("res://scripts/frontier/hab/lift_ride.gd")
const NAMES:=["Inez","Sam","Noor"]
const JOBS:=["workbench","greenhouse","control"]
const CALLS:=[["inez_aboard","inez_seals"],["sam_nursery","sam_water"],["noor_welcome","sam_fresh"]]
const SHIFT:=["work","meal","desk","rest","work","break"]
const STAY:={"work":29.,"meal":11.,"desk":19.,"rest":14.,"break":9.}
const PACE:=1.08
var w:Node
var staff:=[]
var residents:=preload("res://scripts/frontier/crew/residents.gd").new()
var models:=[]
var _rest:=[]
var _revision:=-1
var _chat:=0.
var _lanes:=Aisles.new()
var _meals:={}

func setup(owner:Node)->void:
	w=owner
	_lanes.setup(w.hab)
	process_physics_priority=5 # sample after the visible carriage

func _physics_process(_dt:float)->void:
	if staff.is_empty() and residents.people.is_empty():return
	var view=w.get("hab_view")
	if not view:return
	residents.lifts(view)
	for i in staff.size():
		var p:Dictionary=staff[i]
		if not p.route.is_empty() and p.route[0].get("shaft")==p.room:
			var car:Dictionary=view.animate.get(p.room,{})
			if car.has("lift"):models[i].position.y=car.base.position.y+car.lift.position.y

func _spawn(slot:int)->void:
	var art:=Rig.new()
	art.name=NAMES[slot]
	art.configure(NAMES[slot].to_lower(),true)
	add_child(art)
	Sleeves.new().fit(art,slot)
	var relaxed:=Rest.new()
	art.skeleton.add_child(relaxed)
	relaxed.setup(slot,Portrait.new().install(art.skeleton,slot))
	_rest.append(relaxed)
	models.append(art)

func _foyer(root:int,slot:int)->Vector3:
	# Start on the dry side of the lock. Never commandeer an active player
	# airlock cycle or overlap the pilot when the roster changes.
	var entry:Dictionary=w.hab.pieces[root]
	var best:Vector3=w.hab.inside(root)
	var gap:=-1.
	var occupied:=positions()+[w.actor.position]
	for z in [-3.91,-2.84,-1.69,-.51]:
		for x in [.39,-.39]:
			var origin:Vector3=entry.pos+w.hab.turn(Vector3(x if slot%2==0 else -x,0,z),entry.yaw)
			var distance:=INF
			for at:Vector3 in occupied:distance=minf(distance,origin.distance_to(at))
			if distance>.95:return origin
			if distance>gap:
				gap=distance
				best=origin
	return best

func _arrival_home()->int:
	# A newer outpost may be the global save point while the crew quarters
	# are still attached to the original Hearth. Prefer a furnished home.
	var best:int=w.career.safe_home
	var score:=-1
	for id in w.hab.pieces:
		var item:Dictionary=w.hab.pieces[id]
		if item.kind!="hearth" or not _lanes.safe(id):continue
		var amenities:={}
		for room in _lanes.connected(id,item.pos):
			for service in w.hab.room_functions(room):amenities[service]=true
		var rank:=int(id==w.career.safe_home)+3*int(amenities.has("bunk"))+3*int(amenities.has("mess"))+2*int(amenities.has("lab"))
		if rank>score:
			score=rank
			best=id
	return best

func arrive(number:int,quarters:=0)->void:
	var index:=number-1
	if index!=staff.size() or index>=NAMES.size():return
	var home:int=quarters if quarters else _arrival_home()
	if not home or not w.hab.pieces.has(home):return
	var face:=PI+float(w.hab.pieces[home].yaw)*PI*.5
	var person:={"pos":_foyer(home,index),"room":home,"dest":home,"timer":1.4+index*1.7,
		"route":[],"duty":0,"yaw":face,"post":{},"delay":0.,"elapsed":0.,"seat":0.,"onboard":true}
	staff.append(person)
	_spawn(index)
	_roster()
	_present(index,person,"idle",0.)
	w.channel.conversation(CALLS[index])
	w.report(NAMES[index]+" has arrived",["Systems engineer","Biosystems researcher","Flight specialist"][index])

func restore(data:Array)->void:
	residents.clear(self)
	for art in models:
		remove_child(art)
		art.queue_free()
	models.clear()
	_rest.clear()
	staff=data.duplicate(true)
	_revision=w.hab.revision
	_meals.clear()
	for i in staff.size():
		var p:Dictionary=staff[i]
		# Legacy centre-point paths have no crossing guards. Replan those on
		# their current deck, preserving the standing position and duty index.
		if not p.has("post"):
			p.route=[]
			p.timer=0.
		p.merge({"post":{},"delay":0.,"elapsed":0.,"seat":0.,"onboard":false})
		var ride:=Ride.current(p)
		var missing:bool=not p.post.is_empty() and not w.hab.pieces.has(p.post.get("station",0))
		var unsafe:bool=ride.is_empty() and not _lanes.safe(p.room)
		var closed:bool=p.post.get("tea",false) and not w.hab.working(p.dest)
		if missing or closed or unsafe and (not p.post.is_empty() or not p.route.is_empty()):
			# A stale seat must not place a resident in empty space. Restore
			# the saved standing mark without advancing the simulation.
			p.seat=0.
			if ride.is_empty():_cancel(p)
			else:
				ride.replan=true
				ride.verify=true
		if not w.hab.pieces.has(p.room):_find_deck(i,p)
		_spawn(i)
		_present(i,p,_activity(i,p),0.)
	Ride.reconcile(w.hab,staff)
	_roster()

func _roster()->void:
	w.hab.residents.clear()
	for i in staff.size():
		if not _away(i):w.hab.residents.append(staff[i].room)
	for p in residents.people.values():w.hab.residents.append(p.room)
	w.hab.crew_count=w.hab.residents.size()

func _point(person:Dictionary)->Vector3:
	if person.get("recover",0.)>0.:
		return person.pos.lerp(person.brace,smoothstep(0.,.6,person.recover))
	return person.pos.lerp(person.get("post",{}).get("seat",person.pos),smoothstep(0.,1.,person.get("seat",0.)))

func _away(i:int)->bool:
	return w.get("districts")!=null and w.districts.away(i)

func _neighbours()->Array:
	var nearby:=[]
	for i in staff.size():
		if not _away(i):nearby.append(staff[i])
	if residents.people:nearby.append_array(residents.people.values())
	return nearby

func positions()->Array:
	var out:=[]
	for i in staff.size():
		if not _away(i):out.append(_point(staff[i]))
	for p in residents.people.values():out.append(_point(p))
	return out

func _outside_work(spot:Vector3,boxes:Array)->bool:
	var bounds:=AABB(spot+Vector3(-.4,.06,-.4),Vector3(.8,1.74,.8))
	for box:AABB in boxes:
		if box.intersects(bounds):return false
	return true

func _refuge(p:Dictionary,boxes:Array)->Vector3:
	# Stay on the same walkable floor, outside the preview and clear of
	# the operator, other residents, and their pending destinations.
	for radius:float in [.9,1.4,1.95,2.6,3.45]:
		for i in 16:
			var end:Vector3=p.pos+Vector3.RIGHT.rotated(Vector3.UP,TAU*i/16.)*radius
			if not _lanes.clear(p.room,p.pos,end) or not _outside_work(end,boxes):continue
			if w.actor.position.distance_to(end)<1.:continue
			var valid:=true
			for peer:Dictionary in _neighbours():
				if is_same(peer,p):continue
				var mark:Vector3=peer.post.get("pos",peer.pos)
				if end.distance_to(mark)<.9 or end.distance_to(_point(peer))<.9:
					valid=false
					break
			if valid:return end
	return Vector3.INF

func make_room(boxes:Array)->void:
	for p:Dictionary in _neighbours():
		if p.room not in w.hab.pieces or not _lanes.safe(p.room):continue
		if not Ride.current(p).is_empty() or w.hab.shape(w.hab.pieces[p.room])!="module":continue
		if _outside_work(_point(p),boxes):continue
		if p.post.get("role")=="clear" and _outside_work(p.post.pos,boxes):continue
		var stand:=_refuge(p,boxes)
		if not stand.is_finite():continue
		_cancel(p)
		var delta:Vector3=stand-p.pos
		p.post={"pos":stand,"station":p.room,"role":"clear","action":"idle","room":p.room,"face":atan2(delta.x,delta.z)}
		p.route=[{"pos":stand,"room":p.room}]
		p.timer=6.

func _assign(i:int,p:Dictionary)->void:
	var ways:=_lanes.connected(p.room,p.pos)
	var reserved:=[]
	for other:Dictionary in _neighbours():
		if is_same(other,p):continue
		reserved.append(other.post.get("pos",other.pos))
		if other.post.has("seat"):reserved.append(other.post.seat)
	var role:String=SHIFT[p.duty%SHIFT.size()]
	var choice:Dictionary=residents.choose(self,p,reserved,ways) if p.has("person") else _lanes.destination(ways,i,role,reserved)
	if choice:role=choice.role
	if choice.is_empty():
		p.post={}
		p.dest=p.room
		p.timer=2.5
		p.duty+=1
		return
	p.route=choice.path
	choice.erase("path")
	p.post=choice
	p.dest=choice.room
	p.timer=STAY[role]+2.4*i
	p.duty+=1
	p.onboard=false
	p.elapsed=0.
	p.delay=0.

func tea_requirements(room:int)->String:
	var h=w.hab
	if room<=0:return "Choose a table in a pressure module"
	if not h.working(room):return "Restore air and power"
	if h.zone_at(w.actor.position)!=room:return "Step into the common room"
	if h.stations_at(w.actor.position,"mess").is_empty():return "Add a reachable Galley table"
	if staff.is_empty() and residents.people.is_empty():return "Welcome your first specialist"
	for p in _neighbours():
		if p.post.get("tea",false) and p.dest==room:return "Tea break in progress"
	return ""

func assisted(home:int)->bool:
	return recovery_room(home)!=0

func recovery_room(home:int)->int:
	# A staffed clinic at another outpost cannot accelerate this return.
	# Use the same corridors and carriage landings as the physical crew.
	if staff.is_empty() or not w.hab.working(home):return 0
	var ways:=_lanes.connected(home,w.hab.inside(home))
	var helper:=false
	for p in staff:
		if ways.has(p.room) and _lanes._walk([],p.room,ways[p.room].pos,p.pos):
			helper=true
			break
	if not helper:return 0
	for room in ways:
		if not w.hab.working(room):continue
		for id in w.hab.fittings.installed[room].get("clinic",[]):
			if _lanes.reachable(ways,room,id):return room
	return 0

func supper_source(room:int)->int:
	var h=w.hab
	if room<=0 or not h.working(room) or h.zone_at(w.actor.position)!=room:return 0
	var ways:=_lanes.connected(room,w.actor.position)
	for deck in ways:
		if not h.working(deck):continue
		for id:int in h.fittings.installed[deck].get("greenhouse",[]):
			if h.galley.ripe(id) and (deck==id or _lanes.reachable(ways,deck,id)):return id
	return 0

func invite(room:int,table:=0,harvest:=0)->String:
	# Reuse the normal navigation, lift reservations, seats and saved watch.
	# A blocked or mid-crossing specialist simply continues their shift.
	var note:=tea_requirements(room)
	if not note.is_empty():return note
	if table and table not in w.hab.stations_at(w.actor.position,"mess"):return "Choose a reachable Galley table"
	if harvest:
		if not table or w.hab.galley.servings.has(table):
			return "Choose a free Galley table"
		if supper_source(room)!=harvest:return "Harvest changed   ·   check the rack"
	var reserved:=[w.actor.position]
	var invited:PackedStringArray=[]
	for key in range(staff.size())+residents.people.keys():
		var employee:bool=key>=3
		var p:Dictionary=residents.people[key] if employee else staff[key]
		var i:int=p.slot if employee else key
		if employee:
			if w.districts.paused(p.home) or room not in w.districts.town.floorplan(p.home).rooms:continue
		elif _away(i) or (w.get("districts") and w.districts.report_to(i)):continue
		if not Ride.current(p).is_empty() or p.post.get("role")=="clear" or p.get("recover",0.)>0.:continue
		var ways:=_lanes.connected(p.room,p.pos)
		var spot:=_lanes.tea(ways,room,i,reserved,table)
		if spot.is_empty():continue
		invited.append(residents.Town.TEAMS[p.team][4][p.local] if employee else NAMES[i])
		reserved.append(spot.pos)
		if spot.has("seat"):reserved.append(spot.seat)
		_cancel(p)
		p.route=spot.path
		spot.erase("path")
		spot.tea=true
		if harvest:spot.supper=table
		spot.revision=w.hab.revision
		p.post=spot
		p.dest=room
		p.timer=45.
		p.onboard=false
	if invited.is_empty():return "No one can reach the table right now"
	var meal:String=w.hab.galley.serve(harvest,table) if harvest else "Tea break"
	return meal+"   ·   "+", ".join(invited)

func _cancel(p:Dictionary)->void:
	if p.seat>0.:
		p.brace=_point(p)
		p.recover=.6
	if p.post and not p.post.get("tea",false) and p.post.get("role")!="clear":p.duty=maxi(0,p.duty-1)
	p.route=[]
	p.post={}
	p.dest=p.room
	p.timer=.08
	p.elapsed=0.
	p.seat=0.
	p.delay=0.

func _spacing(p:Dictionary,candidate:Vector3)->bool:
	for other:Dictionary in _neighbours():
		if is_same(other,p):continue
		var there:=_point(other)
		if candidate.distance_squared_to(there)<minf(.69*.69,p.pos.distance_squared_to(there)):return false
		if other.seat>0. and candidate.distance_squared_to(other.pos)<minf(.69*.69,p.pos.distance_squared_to(other.pos)):return false
	var player:Vector3=w.actor.position
	return candidate.distance_squared_to(player)>=minf(.72*.72,p.pos.distance_squared_to(player))

func _walk(p:Dictionary,dt:float)->bool:
	var target:Dictionary=p.route[0]
	var gate:=target.has("from")
	if absf(target.pos.y-p.pos.y)>.02 or gate and not _lanes.open(target.from,target.slot,target.room):
		_cancel(p)
		return false
	var delta:Vector3=target.pos-p.pos
	var stride:=minf(delta.length(),PACE*dt)
	var forward:=delta.normalized()
	var next:Vector3=p.pos+forward*stride
	if not _spacing(p,next):
		# Queue on the approach lane. Walking around the first person in
		# line would block the sill sensor and strand the current rider.
		if p.route.size()>1 and p.route[1].has("shaft") and delta.length()<1.8:
			return false
		# Sidestep on the room floor. At a hatch the two approach lanes
		# already occupy all the clear width, so wait for the threshold.
		var yielded:=false
		if not gate:
			for angle in [-.92,.92,-1.58,1.58,-2.07,2.07]:
				next=p.pos+forward.rotated(Vector3.UP,angle)*stride
				if _spacing(p,next) and _lanes.clear(p.room,p.pos,next) and _lanes.clear(p.room,next,target.pos):
					yielded=true
					break
		p.delay+=dt
		if p.delay>4.:
			_cancel(p)
			p.duty+=1
			return false
		if not yielded:return false
	else:p.delay=0.
	if delta.length_squared()>.0001:p.yaw=atan2(-forward.x,-forward.z)
	p.pos=next
	if gate:
		var here:int=w.hab.zone_at(next)
		if here==target.room:p.room=here
	if next.distance_to(target.pos)<.012:
		p.room=target.room
		p.route.pop_front()
	return true

func _activity(i:int,p:Dictionary)->String:
	if not Ride.current(p).is_empty():return "idle"
	if not p.route.is_empty():return "walk"
	if p.seat>.22:return "seated"
	if p.post.is_empty():return "idle"
	var phase:float=p.elapsed
	if p.post.role=="work" and p.post.action=="operate":
		# Each operator has a dedicated animation in Traverse. Break its
		# repetitions with a check of the wrist log or a bedside sample.
		if i==0 and fmod(phase,13.)>9.:return "inspect"
		if i==1 and fmod(phase,18.)>13.:return "crouch"
		if i==2 and fmod(phase,17.)<5.:return "inspect"
	if p.post.role=="meal" and phase>3. and phase<7.:return "inspect"
	if p.post.role=="rest" and phase<4.:return "inspect"
	return p.post.action

# The construction guard ordinarily keeps every occupied deck intact.
# If a saved deck vanished, prefer the floor under the person's feet.
# Only an orphaned standing mark needs relocation to a working Hearth.
func _find_deck(i:int,p:Dictionary)->bool:
	var here:int=w.hab.zone_at(p.pos)
	if not w.hab.pieces.has(here):
		here=w.career.safe_home
		if w.hab.pieces.get(here,{}).get("kind")!="hearth" or not w.hab.working(here):
			here=0
			var distance:=INF
			for home in w.hab.pieces:
				var room:Dictionary=w.hab.pieces[home]
				if room.kind!="hearth" or not w.hab.working(home):continue
				var gap:float=room.pos.distance_squared_to(p.pos)
				if gap<distance:
					here=home
					distance=gap
			if not here:return false
		p.pos=_foyer(here,i)
	p.room=here
	p.seat=0.
	p.erase("recover")
	_cancel(p)
	return true

# In refuge, clear occupied seats first. Follow the physical aisle,
# finish a reserved lift ride and wait inside the assigned Hearth.
func _shelter(i:int,p:Dictionary,home:int,dt:float)->String:
	if p.post.get("role")!="refuge" or p.dest!=home:
		_cancel(p)
		if p.get("recover",0.)>0.:return "idle"
		p.dest=home
		p.post={"role":"refuge","action":"idle","station":home,"revision":w.hab.revision}
		p.timer=0.
	if not p.route.is_empty():return "walk" if _walk(p,dt) else "idle"
	if p.room==home:return "inspect" if fmod(w.elapsed+float(i)*4.,19.)<2. else "idle"
	p.timer-=dt
	if p.timer>0.:return "idle"
	p.timer=2.
	var ways:=_lanes.connected(p.room,p.pos)
	if ways.has(home):
		var leg:Dictionary=ways[home]
		p.route=leg.path.duplicate()
		_lanes._walk(p.route,home,leg.pos,_foyer(home,i))
	return "idle"

func _step_person(i:int,p:Dictionary,dt:float)->String:
	if p.get("recover",0.)>0.:
		p.recover=maxf(0.,p.recover-dt)
		return "idle"
	if not w.hab.pieces.has(p.room) and not _find_deck(i,p):return "idle"
	if w.hab.pieces[p.room].kind=="shaft" and Ride.current(p).is_empty():
		Ride.recover(self,p)
		return "idle"
	if not Ride.current(p).is_empty():
		return "walk" if Ride.step(self,p.get("person",i)+1,p,dt) else "idle"
	var muster:int=w.districts.report_to(i) if w.get("districts") else 0
	if p.has("person"):muster=p.home if w.districts.paused(p.home) else 0
	if muster and _lanes.safe(p.room):return _shelter(i,p,muster,dt)
	if not muster and p.post.get("role")=="refuge":_cancel(p)
	if not _lanes.safe(p.room):
		if not p.post.is_empty() or not p.route.is_empty():_cancel(p)
		return "idle"
	if p.post.get("tea",false) and not w.hab.working(p.dest):
		_cancel(p)
		return "idle"
	if not p.route.is_empty():return "walk" if _walk(p,dt) else "idle"
	p.timer-=dt
	p.elapsed+=dt
	if p.post.has("face"):p.yaw=p.post.face
	if p.post.has("seat"):
		var goal:=1. if p.timer>.8 and p.elapsed>.4 else 0.
		p.seat=move_toward(p.seat,goal,dt*1.52)
	if p.timer<=0. and p.seat<=0.:
		_assign(i,p)
	return _activity(i,p)

func _present(i:int,p:Dictionary,action:String,dt:float,employee:Dictionary={})->void:
	var art:Node3D=employee.rig if employee else models[i]
	var rest:Node=employee.rest if employee else _rest[i]
	var at_person:=_point(p)
	var travel:=at_person-art.position
	travel.y=0.
	var speed:=0.
	var facing:float=p.yaw
	if dt>0. and action=="walk":
		# A yield step may be oblique to the planned route. Animate the
		# actual displacement, including a short final step and a held lift.
		speed=minf(PACE,travel.length()/dt)
		if speed<.01:action="idle"
		elif travel.length()<=PACE*dt+.015:facing=atan2(-travel.x,-travel.z)
	art.position=at_person
	art.rotation.y=lerp_angle(art.rotation.y,facing,1.-exp(-14.*dt)) if dt>0. else facing
	var delta:Vector3=w.actor.position-art.position
	var inside:bool=w.hab.breathable(art.position)
	art.set_inside(inside)
	var visible_now:=(p.has("person") or not _away(i)) and delta.length_squared()<150.*150.
	if art.visible!=visible_now:
		art.visible=visible_now
		art.player.active=visible_now
		if visible_now:art.reset_physics_interpolation()
		else:rest.set_down()
	if not visible_now:return
	if inside and action=="idle" and delta.length_squared()<17. and delta.dot(-art.basis.z)>.2:
		art.set_look_target(w.actor.position+Vector3.UP*1.59)
	else:art.clear_look_target()
	var station:Dictionary=w.hab.pieces.get(p.post.get("station",0),{})
	var fixture:String=station.get("kind","")
	# No exposed key plane on a growing rack or a cot. Read the existing
	# wrist unit there, keeping hands inside the service aisle.
	if action=="operate" and (fixture in ["greenhouse","clinic"] or (fixture=="workshop" and i==1)):
		action="inspect"
	art.set_activity(action if inside or action=="walk" else "idle",speed)
	rest.station=fixture
	var focus:=Vector3.INF
	var cup:MeshInstance3D
	if inside and action=="seated" and p.post.get("dining",false):
		for j in range(1,staff.size()):
			var other:Dictionary=staff[posmod(i+j,staff.size())]
			if other.post.get("station")!=p.post.station or other.seat<.5:continue
			var at:=_point(other)+Vector3.UP*1.34
			if (at-art.position).dot(-art.basis.z)<.3:continue
			focus=at
			break
		if not employee and i==2 and p.post.has("cup") and w.hab_view!=null:
			var table:Dictionary=w.hab_view.animate.get(p.post.station,{})
			if table.has("table"):cup=table.table.cup_at(p.post.cup)
	rest.sample(art,p,focus,cup,dt)
	if dt==0.:art.reset_physics_interpolation()

func _table()->void:
	_roster()
	var view=w.get("hab_view")
	if view==null:return
	var meals:={}
	for i in staff.size():
		var p:Dictionary=staff[i]
		if p.post.get("role")=="meal" and p.route.is_empty():
			meals[p.room]=meals.get(p.room,0)|(1<<i)
			if i==1 and p.post.get("tea",false) and p.elapsed>=.75 and not p.post.has("greeting"):
				p.post.greeting=true
				if staff[0].post.get("tea",false) and staff[0].dest==p.room:
					w.channel.offer("sam_crew" if p.post.has("supper") else "sam_tea")
	for p in residents.people.values():
		if p.post.get("role")=="meal" and p.route.is_empty():
			meals[p.room]=meals.get(p.room,0)|(1<<int(p.slot))
	for room in meals.keys()+_meals.keys():
		if meals.get(room,0)==_meals.get(room,0):continue
		var rig:Dictionary=view.animate.get(room,{})
		if rig.has("wing"):rig.wing.set_crew(w.hab.local_crew(room),meals.get(room,0))
	_meals=meals

func step(dt:float)->void:
	residents.step(self,dt)
	if staff.is_empty():
		if residents.people or w.hab.residents:_roster()
		return
	_chat+=dt
	if _chat>146. and staff.size()>=2 and not _away(0) and not _away(1):
		_chat=0.
		w.channel.conversation(["inez_parts","sam_basil","inez_keep"])
	var changed:bool=_revision!=w.hab.revision
	for i in staff.size():
		var p:Dictionary=staff[i]
		if w.get("districts") and w.districts.passage(i,dt):
			_present(i,p,"idle",0.)
			continue
		if changed and p.post.get("revision",-1)!=w.hab.revision and (not p.route.is_empty() or not p.post.is_empty() and not w.hab.pieces.has(p.post.get("station",0))):
			var ride:=Ride.current(p)
			if not ride.is_empty() and ride.stage>Ride.CALL:
				# Finish the reserved crossing before recomputing the route.
				# Never drop an operator in an empty mid-shaft waypoint.
				ride.replan=true
				ride.verify=true
			else:_cancel(p)
		var remaining:float=dt
		var action:="idle"
		while remaining>0.:
			var tick:=minf(.12,remaining)
			action=_step_person(i,p,tick)
			remaining-=tick
		if p.post.has("supper"):w.hab.galley.keep_place(p.post.supper,p.timer+1.)
		_present(i,p,action,dt)
	_table()
	_revision=w.hab.revision
