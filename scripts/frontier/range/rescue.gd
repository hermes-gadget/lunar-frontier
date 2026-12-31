extends RefCounted
## Surveyors follow distinct samples of the walked path, including the
## turns of a lava tube. A discontinuity never teleports them to the car.
const People:=preload("res://scripts/crew/crew_art.gd")
const Livery:=preload("res://scripts/frontier/crew/livery.gd")
const LABELS:=["Kite","Arun"]
const LEASH:=3.8
var r
var path:=PackedVector3Array()
var feet:=[Vector3.ZERO,Vector3.ZERO]
var index:=[0,0]
var rigs:=[]
var _rests:=[]
var indoors:=false
var _mode:=""
var _lag:=false

func snapshot()->Dictionary:
	if r.story.rescue!="escort":return {}
	return {"path":path.duplicate(),"feet":feet.duplicate(),"index":index.duplicate()}

func restore(s:Dictionary)->void:
	if s.is_empty():return
	_mode="escort"
	path=s.path.duplicate()
	feet=s.feet.duplicate()
	index=s.index.duplicate()

func together()->bool:
	if _mode!="escort":return false
	for point:Vector3 in feet:
		if point.distance_to(r.w.actor.position)>LEASH:return false
	return true

func distance()->float:
	if _mode!="escort":return 0.
	return maxf(feet[0].distance_to(r.w.actor.position),feet[1].distance_to(r.w.actor.position))

func _move(dt:float)->void:
	var p:Vector3=r.w.actor.position
	if path.is_empty():path.append(p)
	var d:=path[path.size()-1].distance_to(p)
	if d>10. or path.size()>=8192:
		r.story.abort(r)
		return
	if d>.67:path.append(p)
	for i:int in 2:
		var pace:float=dt*(2.71 if i==0 else 2.51)
		var last:=path.size()-1-i*2
		while index[i]<last and pace>.0001:
			var target:=path[index[i]+1]
			var delta:float=feet[i].distance_to(target)
			if delta>10.:
				r.story.abort(r)
				return
			var step:Vector3=feet[i].move_toward(target,pace)
			if r.w.geo.solid(step+Vector3.UP*1.16):break
			feet[i]=step
			pace-=delta
			if delta>.001 and not feet[i].is_equal_approx(target):break
			index[i]+=1
	var clear:=mini(index[0],index[1])
	if clear>96:
		path=path.slice(clear)
		for i in 2:index[i]-=clear
	if distance()>25. and not _lag:
		r.w.report("Escort falling behind","Pause to let the surveyors catch up")
		_lag=true
	if distance()<9.:_lag=false

func _berths()->bool:
	var id:int=r.story.home
	if not id in r.w.hab.pieces or not r.w.career.housing.by_home.get(id,{}).has("clinic"):
		id=r.clinic()
	if not id:return false
	var ward:int=r.w.career.housing.by_home[id].clinic
	if ward not in r.w.hab.pieces:return false
	var q:Dictionary=r.w.hab.pieces[ward]
	var left:=Vector3.LEFT.rotated(Vector3.UP,q.yaw*PI*.5)
	feet[0]=q.pos+left*.93
	feet[1]=q.pos-left*.93
	return true

func _seat()->bool:
	if not r.mobile:return false
	var bay:int=r.car.modules.find("jump_seats")
	if bay<0:return false
	for i in 2:
		feet[i]=r.mobile.transform*Vector3(1.34*(2*bay-1),1.55,.7465+i*1.149)
	return true

func _make(i:int)->void:
	var crew=r.w.crew
	var rig:=People.new()
	rig.name=LABELS[i]
	rig.configure(crew.NAMES[i+1].to_lower(),indoors)
	r.add_child(rig)
	if indoors:
		crew.Sleeves.new().fit(rig,i+1)
		var rest=crew.Rest.new()
		rig.skeleton.add_child(rest)
		var face=crew.Portrait.new().install(rig.skeleton,i+1)
		rest.setup(i+1,face)
		Livery.fit(rig,face,0 if i==0 else 10,i,true)
		rest.passenger=true
		_rests.append(rest)
	else:rig.set_lamp(true)
	rigs.append(rig)
	rig.position=feet[i]
	rig.reset_physics_interpolation()

func _clear()->void:
	for rig:Node3D in rigs:rig.queue_free()
	rigs.clear()
	_rests.clear()

func step(dt:float)->void:
	if _mode!=r.story.rescue:
		_mode=r.story.rescue
		_clear()
		path.clear()
		for i in 2:
			feet[i]=r.story.records[4]+Vector3.RIGHT*(i-.5)*1.26
			index[i]=0
		if _mode=="escort":
			# The player has made physical contact with both people.
			path.append(r.story.records[4])
			path.append(r.w.actor.position)
	if _mode=="escort":
		_move(dt)
		if r.story.rescue!="escort":return
	elif _mode=="aboard":
		if not _seat():return
	elif _mode=="home":
		if not _berths():
			_clear()
			return
	elif _mode!="window":return
	if r.w.actor.position.distance_squared_to(feet[0])>14400.:
		_clear()
		return
	var safe:bool=(_mode=="home" and r.w.hab.breathable(feet[0])) or (_mode=="aboard" and r.car.air>0. and r.car.energy>0.)
	if indoors!=safe:
		_clear()
		indoors=safe
	if rigs.size()<2:_make(rigs.size())
	for i in rigs.size():
		var rig=rigs[i]
		var diff:Vector3=feet[i]-rig.position
		var speed:=minf(3.,diff.length()/maxf(.001,dt)) if _mode=="escort" else 0.
		rig.position=feet[i]
		if _mode=="aboard":rig.basis=r.mobile.basis*Basis(Vector3.UP,(2*r.car.modules.find("jump_seats")-1)*PI*.5)
		else:
			if speed<.05:diff=r.w.actor.position-rig.position
			rig.rotation.y=lerp_angle(rig.rotation.y,atan2(-diff.x,-diff.z),minf(1.,dt*6.4))
		rig.set_activity("seated" if _mode=="aboard" else ("walk" if speed>.05 else "idle"),speed)
		if indoors:
			# Opening the seated pose refreshes the source rig's layers.
			# Hide its fallback hood and glasses exactly as on the town crew.
			var pose:={"post":{"lounge":true},"elapsed":r.w.elapsed,"timer":24.,"seat":1.}
			var delta:Vector3=r.w.actor.position-rig.position
			var eye:Vector3=r.w.actor.position+Vector3.UP*1.55
			var watching:bool=delta.length_squared()<12. and delta.dot(-rig.basis.z)>.25
			if watching:rig.set_look_target(eye)
			else:rig.clear_look_target()
			_rests[i].sample(rig,pose,eye if watching else Vector3.INF,null,dt)
