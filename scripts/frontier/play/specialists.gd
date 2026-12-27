extends Node3D
## Walking graph follows the collars of the player's actual pressurised home.
const Rig:=preload("res://scripts/crew/crew_art.gd")
const NAMES:=["Inez","Sam","Noor"]
const JOBS:=["workbench","greenhouse","control"]
const CALLS:=[["inez_ramp","inez_seals"],["sam_nursery","sam_water"],["noor_welcome","sam_fresh"]]
var w:Node
var staff:=[]
var models:=[]
var _revision:=-1
var _chat:=0.

func setup(owner:Node)->void:w=owner

func _spawn(slot:int)->void:
	var art:=Rig.new()
	art.configure(NAMES[slot].to_lower(),true)
	add_child(art)
	models.append(art)

func arrive(number:int)->void:
	var index:=number-1
	var root:int=w.career.safe_home
	if root==0 or index in range(staff.size()):return
	_spawn(index)
	var origin:Vector3=w.hab.inside(root)
	staff.append({"pos":origin,"room":root,"dest":root,"timer":2.,"route":[],"duty":0,"yaw":0.})
	w.channel.conversation(CALLS[index])
	w.report(NAMES[index]+" has arrived",["Systems engineer","Biosystems researcher","Flight specialist"][index])

func restore(data:Array)->void:
	staff=data
	for i in staff.size():_spawn(i)
	w.hab.crew_count=staff.size()

func positions()->Array:
	var out:=[]
	for person in staff:out.append(person.pos)
	return out

func _route(origin:int,target:int)->Array:
	var queue:=[origin]
	var previous:={origin:0}
	while not queue.is_empty():
		var at:int=queue.pop_front()
		if at==target:break
		for next in w.hab.links.get(at,{}).values():
			if previous.has(next) or not w.hab.zones.has(next):continue
			if not w.hab.inspect(next).safe:continue
			previous[next]=at
			queue.append(next)
	if not previous.has(target):return []
	var path:=[]
	var cursor:=target
	while cursor!=origin:
		path.push_front(cursor)
		cursor=previous[cursor]
	return path

func _assign(i:int,person:Dictionary)->void:
	var role:String=[JOBS[i],"mess",JOBS[i],"bunk","recreation"][person.duty%5]
	person.duty+=1
	var dest:int=w.career.rooms.get(role,w.career.safe_home)
	if not dest or not w.hab.pieces.has(dest):return
	var path:=_route(person.room,dest)
	if path.is_empty() and person.room!=dest:return
	var here:Dictionary=w.hab.pieces[person.room]
	person.route.append({"pos":here.pos,"room":here.id})
	for next in path:
		for slot in w.hab.links.get(here.id,{}):
			if w.hab.links[here.id][slot]!=next:continue
			for socket in w.hab.sockets(here):
				if socket.slot==slot:person.route.append({"pos":socket.pos,"room":next})
		here=w.hab.pieces[next]
		person.route.append({"pos":here.pos,"room":next})
	var end:Vector3=here.pos+w.hab.turn(Vector3(.72*(i-1),0,.8-i*.51),here.yaw)
	for item in w.hab.fixtures.get(dest,[]):
		var p:Dictionary=w.hab.pieces[item]
		if p.kind==role:
			end=p.pos+w.hab.turn(Vector3(0,0,-1.08),p.yaw)
			break
	person.route.append({"pos":end,"room":dest})
	person.dest=dest
	person.timer=34.+8.*i

func step(dt:float)->void:
	if staff.is_empty():return
	if w.freight.transit.trips>0:w.channel.offer("inez_dispatch")
	if w.net.event_in()<90. and w.net.event_in()>0:w.channel.offer("inez_shadow")
	_chat+=dt
	if _chat>146. and staff.size()>=2:
		_chat=0.
		w.channel.conversation(["inez_parts","sam_basil","inez_keep"])
	for i in staff.size():
		var person:Dictionary=staff[i]
		var art:Node3D=models[i]
		var room:int=person.room
		if _revision!=w.hab.revision:person.route=[]
		if room not in w.hab.pieces or not w.hab.inspect(room).safe:
			if w.career.safe_home:
				person.room=w.career.safe_home
				person.pos=w.hab.inside(person.room)
			person.route=[]
		person.timer-=dt
		if person.timer<=0. and person.route.is_empty() and person.room in w.hab.pieces:_assign(i,person)
		var walking:bool=not person.route.is_empty()
		if walking:
			var target:Dictionary=person.route[0]
			var dir:Vector3=target.pos-person.pos
			if dir.length()>.02:person.yaw=atan2(-dir.x,-dir.z)
			person.pos=person.pos.move_toward(target.pos,1.08*dt)
			if person.pos.distance_to(target.pos)<.02:
				person.room=target.room
				person.route.pop_front()
		art.position=person.pos
		art.rotation.y=lerp_angle(art.rotation.y,person.yaw,clampf(dt*6.,0.,1.))
		art.visible=art.position.distance_to(w.actor.position)<150.
		art.set_inside(w.hab.breathable(person.pos))
		art.set_activity("walk" if walking else ("operate" if person.duty%2 else "inspect"),1.08 if walking else 0.)
	_revision=w.hab.revision
