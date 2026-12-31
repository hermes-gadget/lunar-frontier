extends RefCounted
## The pad and the passenger camera read the same time and placement.
## An airborne ship never retains the collisions of a parked hull.
const Oriole:=preload("res://scripts/frontier/orbit/oriole.gd")
const S:=preload("res://scripts/frontier/orbit/services.gd")
const Solid:=preload("res://scripts/structures/solid.gd")
const SCENE:="res://scripts/frontier/orbit/crossing_view.gd"
var o
var limb:Node3D
var film
var models:={}
var _level:=-1
var _t:=0.
var _reported:=false

func detach()->Node3D:
	var old:=limb
	limb=null
	return old

func begin()->void:
	var w=o.w
	o.intercom.start(o.where=="up",o.progress()*(S.UP if o.where=="up" else S.DOWN))
	for id:int in models:
		if id==o.boarding_pad:models[id].body.visible=false
	var script=load(SCENE) if DisplayServer.get_name()!="headless" and ResourceLoader.exists(SCENE) else null
	if not script or not script.can_instantiate():
		if limb:detach().free()
		return
	film=script.new()
	o.add_child(film)
	film.station_factory=o.room.showcase
	if limb:film.limb=detach()
	film.begin(w,o.where=="up",o.target(),w.quality,o.where=="escape")
	camera(o.progress())

func camera(u:float)->void:
	if is_instance_valid(film):film.sample(u)

func cycle()->void:
	if film:film.cycle()

func finish()->void:
	if not film:return
	if o.where=="up":limb=film.detach_limb()
	film.end()
	film.queue_free()
	film=null

func _clear(id:int)->void:
	if not models.has(id):return
	var body:Node3D=models[id].body
	if is_instance_valid(body):
		body.hide()
		body.queue_free()
	models.erase(id)

func update_pad(id:int)->void:
	var w=o.w
	if not w:return
	var r:Dictionary=o.routes.fleet.get(id,{})
	if not r or not r.installed or not id in w.port.rigs:
		_clear(id)
		return
	if not models.has(id):
		var vehicle:=Oriole.new()
		w.port.rigs[id].add_child(vehicle)
		vehicle.make(w.quality)
		var hull:=Solid.fixed(vehicle,"OrioleHull")
		hull.set_meta("piece_id",id)
		Solid.box(hull,Vector3(0,6.3,0),Vector3(5.8,10.2,5.8))
		hull.collision_mask=0
		models[id]={"body":vehicle,"hull":hull}
	_place(r,models[id])

func _place(r:Dictionary,row:Dictionary)->void:
	var body=row.body
	var local:bool=r.phase in ["stand","apron"]
	var d:float=r.elapsed if r.phase=="climb" else S.DOWN-r.elapsed if r.phase=="fall" else 0.
	var airborne:bool=r.phase in ["climb","fall"] and d<11.
	body.visible=(airborne or local) and not o.away() and not o.w.port.in_flight()
	var layer:=1 if local else 0
	if row.hull.collision_layer!=layer:row.hull.set_deferred("collision_layer",layer)
	if not body.visible:return
	var lift:=0. if local else Oriole.lift(d)
	body.position=Vector3.UP*(1.2+lift)
	body.above_deck=lift
	body.sample(Oriole.burn(d) if airborne else 0.,Oriole.gear(d),_t)

func animate(dt:float)->void:
	_t+=dt
	if o.w.quality!=_level:
		_level=o.w.quality
		for id:int in models.keys():_clear(id)
		for id:int in o.routes.fleet:update_pad(id)
	for id:int in models.keys():
		if not id in o.routes.fleet:_clear(id)
		elif not is_instance_valid(models[id].body):_clear(id)
		else:_place(o.routes.fleet[id],models[id])
