extends RefCounted
## Each site owns its people. Only the nearest shifts need a visible rig.
## Movement, hatch sensors, meals and lift reservations use the lead crew's
## deck coordinates. The simulation keeps going outside the viewing range.
const Town:=preload("res://scripts/frontier/sim/neighbourhood.gd")
const Ride:=preload("res://scripts/frontier/hab/lift_ride.gd")
const Livery:=preload("res://scripts/frontier/crew/livery.gd")
const RADIUS:=64.
const SURFACE_LIMIT:=12
const SEQUENCE:=["work","desk","meal","work","break","rest"]
var fittings:=preload("res://scripts/frontier/crew/service_fit.gd").new()
var people:={}
var agents:={}
var _sample:=0.
var _version:=-1

func clear(crew)->void:
	fittings.clear()
	for id in agents.keys():_close(crew,id)
	people.clear()
	_sample=0.
	_version=-1

func _close(crew,id:int)->void:
	var rig=agents[id].rig
	crew.remove_child(rig)
	rig.queue_free()
	agents.erase(id)

func _arrive(crew,town,i:int,local:int)->void:
	var id:=3+3*i+local
	if id in people:return
	var g:Dictionary=town.groups[i]
	if g.arrival>0.:return
	var home:int=g.home
	var prior:Dictionary=town.shifts.get(id,{})
	var room:int=prior.get("room",0)
	# A cold restart may find a lift between floors. A resident without
	# a saved ride returns to their own airlock, never to open vacuum.
	if room not in crew.w.hab.pieces or crew.w.hab.pieces[room].kind=="shaft" or crew.w.hab.zone_at(prior.pos)!=room:
		prior={"pos":crew._foyer(home,local),"room":home,"yaw":PI}
	var slot:=posmod(local+i,3)
	var p:={"person":id,"slot":slot,"team":i,"local":local,"home":home,
		"pos":prior.pos,"room":prior.room,"yaw":prior.yaw,"dest":prior.room,
		"timer":1.+1.6*local,"route":[],"duty":posmod(local*2+i,SEQUENCE.size()),
		"post":{},"delay":0.,"elapsed":0.,"seat":0.,"onboard":true,"action":"idle","catchup":0.}
	people[id]=p

func _match(crew,town)->void:
	for id in people.keys():
		var p:Dictionary=people[id]
		if town.groups.has(p.team) and town.groups[p.team].home==p.home:continue
		var ride:=Ride.current(p)
		if not ride.is_empty() and ride.shaft in crew.w.hab.state:
			Ride.Lift.release(crew.w.hab.state[ride.shaft],id+1)
		if id in agents:_close(crew,id)
		people.erase(id)
	for i in town.groups:
		for j in 3:_arrive(crew,town,i,j)

func _costume(crew,p:Dictionary)->Dictionary:
	var rig=crew.Rig.new()
	rig.name=Town.TEAMS[p.team][4][p.local]
	rig.configure(crew.NAMES[p.slot].to_lower(),true)
	crew.add_child(rig)
	crew.Sleeves.new().fit(rig,p.slot)
	var rest=crew.Rest.new()
	rig.skeleton.add_child(rest)
	var face=crew.Portrait.new().install(rig.skeleton,p.slot)
	rest.setup(p.slot,face)
	Livery.fit(rig,face,p.team,p.local)
	return {"rig":rig,"rest":rest}

func _view(crew)->void:
	var closest:=[]
	for id in people:
		var p:Dictionary=people[id]
		var d:float=p.pos.distance_squared_to(crew.w.actor.position)
		if d>RADIUS*RADIUS:continue
		closest.append({"id":id,"distance":d-9. if id in agents else d})
	closest.sort_custom(func(a,b):return a.distance<b.distance)
	var keep:={}
	for j in mini(SURFACE_LIMIT,closest.size()):keep[closest[j].id]=true
	for id in agents.keys():
		if not keep.has(id):_close(crew,id)
	for id in keep:
		if id not in agents:
			var p:Dictionary=people[id]
			agents[id]=_costume(crew,p)
			crew._present(p.slot,p,p.action,0.,agents[id])
			# Pace model uploads when approaching a crowded settlement.
			break

func lifts(view)->void:
	for id in agents:
		var p:Dictionary=people[id]
		if p.route.is_empty() or p.route[0].get("shaft")!=p.room:continue
		var car:Dictionary=view.animate.get(p.room,{})
		if car.has("lift"):agents[id].rig.position.y=car.base.position.y+car.lift.position.y

func choose(crew,p:Dictionary,reserved:Array,ways:Dictionary)->Dictionary:
	var town=crew.w.districts.town
	var group:Dictionary=town.groups[p.team]
	var role:String=SEQUENCE[p.duty%SEQUENCE.size()]
	var lanes=crew._lanes
	var map:Dictionary=town.floorplan(p.home)
	var options:=[]
	var key:String=Town.TEAMS[p.team][3]
	var slot:int={"bench":0,"clinic":1,"greenhouse":1,"control":2,"lab":2}.get(key,1)
	# Work belongs to this invitation, even when another lab is closer.
	if role=="work":
		var room:int=crew.w.hab.owners.get(group.work,group.work)
		if ways.has(room) and map.rooms.has(room):
			for stop in lanes._stations(room,slot,role):
				if stop.station==group.work:options.append(stop)
			if not options and group.work!=room and group.work in crew.w.hab.pieces:
				options=lanes.approaches(room,group.work)
	else:
		for room in ways:
			if room in map.rooms:options.append_array(lanes._stations(room,p.slot,role))
	# Stagger station use so the first dining table isn't everyone's
	# favourite. Preserve the preference for usable seats over standing.
	if options:
		var shift:int=(p.person+p.duty)%options.size()
		options=options.slice(shift)+options.slice(0,shift)
	return lanes._choose(ways,options,role,reserved)

func step(crew,dt:float)->void:
	if not crew.w.get("districts"):return
	var town=crew.w.districts.town
	if town.groups.is_empty() and people.is_empty() and fittings.mounts.is_empty():return
	_sample-=dt
	var changed:bool=_version!=crew.w.hab.revision
	if _sample<=0. or changed or town.total()!=people.size():
		fittings.sync(crew,town)
		_match(crew,town)
		_view(crew)
		_sample=.24
	_version=crew.w.hab.revision
	for id in people:
		var p:Dictionary=people[id]
		var ride:=Ride.current(p)
		if changed:
			if not ride.is_empty() and ride.stage>Ride.CALL:
				ride.replan=true
				ride.verify=true
			elif p.route or p.post:crew._cancel(p)
		p.catchup+=dt
		if id not in agents and ride.is_empty() and p.catchup<.32:continue
		var left:float=p.catchup
		p.catchup=0.
		while left>0.:
			var quantum:=minf(.12,left)
			p.action=crew._step_person(p.slot,p,quantum)
			left-=quantum
		if id in agents:crew._present(p.slot,p,p.action,dt,agents[id])
		if p.person not in town.shifts:town.shifts[id]={}
		var mark:Dictionary=town.shifts[id]
		mark.room=p.room
		mark.pos=p.pos
		mark.yaw=p.yaw
