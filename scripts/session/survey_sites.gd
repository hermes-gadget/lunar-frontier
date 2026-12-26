extends Node3D
## Each survey signal leads to a physical recorder. Cross-country discovery is
## passive, a suit scan opens the hatch, and taking the cassette commits the
## recovery exactly once. The animations can safely finish on a later tick.
const Archive:=preload("res://scripts/sim/polar_archive.gd")
const Rig:=preload("res://scripts/structures/relic.gd")
const PREPARE:=750.
const SHOW:=490.
const KEEP:=830.
var game:Node
var book:Archive
var instances:Dictionary={}
var nearby:=""
var focus:=""
var _locations:Dictionary={}
var _loading:Dictionary={}
var _hatches:Dictionary={}
var _slides:Dictionary={}
var _spoken:Dictionary={}
var _quality:=1


func setup(world:Node) -> void:
	name="Polar archive"
	game=world
	book=game.yard.archives
	_quality=game.quality
	for key:String in Archive.SITES:
		_locations[key]=game.field.ground(Archive.site(key).point)


func set_detail(detail:int) -> void:
	_quality=detail
	for rig:Rig in instances.values():rig.set_detail(detail)


func _prepare(key:String) -> void:
	if _loading.has(key):return
	var table:Dictionary={}
	for suffix:String in [".glb","_far.glb"]:
		var path:=Rig.DIRECTORY+key+suffix
		if ResourceLoader.load_threaded_request(path)==OK:table[path]=null
	_loading[key]=table


func _prepared(key:String,finish:=false) -> bool:
	var table:Dictionary=_loading[key]
	var done:=true
	for path:String in table:
		if table[path]:continue
		var status:=ResourceLoader.load_threaded_get_status(path)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS and not finish:
			done=false
		elif status!=ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			table[path]=ResourceLoader.load_threaded_get(path)
	return done


func _exit_tree() -> void:
	for key:String in _loading:_prepared(key,true)
	_loading.clear()


func _arrive(key:String) -> void:
	var obj:=Rig.new().make(key,true,_quality)
	instances[key]=obj
	add_child(obj)
	obj.position=_locations[key]
	obj.rotation.y=Archive.site(key).yaw
	obj.fit_ground(game.field.height)
	obj.reset_physics_interpolation()
	var stage:int=book.logbook.get(key,0)
	_hatches[key]=1. if stage==Archive.SCANNED else 0.
	_slides[key]=1. if stage==Archive.RECOVERED else 0.
	_loading.erase(key)


static func label(key:String) -> String:
	var details:Dictionary=Archive.SITES[key]
	return details.code+" "+details.name


func _visible(obj:Rig,to:Vector3) -> bool:
	var eye:Vector3=game.camera.global_position
	var line:=PhysicsRayQueryParameters3D.create(eye,to,1)
	var hit:=get_world_3d().direct_space_state.intersect_ray(line)
	return hit.is_empty() or hit.collider==obj.body


func _signal(key:String) -> void:
	if book.record(key,Archive.CONTACT):
		game.report("Survey signal   /   "+label(key),"Recorder nearby. See Topography on the map or scan to mark it.")
		game.audio.one("scan","Interface",-4.,.72)
	if _spoken.has(key) or book.ready(key):return
	var team:int=game.orders.residents
	if key=="hopper" and team>=1:
		game.channel.offer("inez_snipe")
		_spoken[key]=true
	if key=="crawler" and team>=2:
		game.channel.offer("sam_samples")
		_spoken[key]=true


func tick(dt:float) -> void:
	nearby=""
	focus=""
	var feet:Vector3=game.pilot.rover.position if game.pilot.driving else game.actor.position
	for key:String in _locations:
		var distance:=feet.distance_to(_locations[key])
		if not instances.has(key):
			if distance<PREPARE:_prepare(key)
			if _loading.has(key) and _prepared(key):
				if distance<SHOW:_arrive(key)
				elif distance>KEEP:_loading.erase(key)
			if not instances.has(key):continue
		var rig:Rig=instances[key]
		if distance>KEEP:
			rig.queue_free()
			instances.erase(key)
			continue
		if distance<Archive.RANGE:_signal(key)
		var stage:int=book.logbook.get(key,0)
		var lift:float=_slides[key]
		if stage==Archive.RECOVERED:lift=move_toward(lift,1.,dt*1.3)
		var opening:=stage==Archive.SCANNED or (stage==Archive.RECOVERED and lift<1.)
		_hatches[key]=move_toward(_hatches[key],float(opening),dt*1.15)
		_slides[key]=lift
		rig.sample(stage>=Archive.SCANNED,smoothstep(0.,1.,_hatches[key]),smoothstep(0.,1.,lift),game.elapsed)
		if distance>Archive.RANGE:continue
		nearby=key
		if game.pilot.driving or distance>8. or not game.free_look:continue
		var target:=rig.socket("Recorder")
		var delta:Vector3=target-game.camera.global_position
		if delta.length()>Archive.HAND_RANGE or -game.camera.global_basis.z.dot(delta.normalized())<.78:continue
		var local:=rig.to_local(game.actor.position)
		if local.z>=rig.to_local(target).z+.08:continue
		if _visible(rig,target):focus=key


func _scan(key:String) -> void:
	if book.ready(key):
		game.report(label(key)+"   /   "+Archive.SITES[key].log,Archive.SITES[key].note)
		return
	if book.record(key,Archive.SCANNED):
		game.audio.one("latch","Suit",-4.,.84)
	game.report(label(key)+"   /   Archive unlocked","Take the sample from the yellow hatch to claim an R04 reserve.")


func survey() -> bool:
	if nearby.is_empty():return false
	var obj:Rig=instances[nearby]
	var at:=obj.socket("Indicator")
	var d:float=game.camera.global_position.distance_to(at)
	if d<=Archive.READ_RANGE and (_visible(obj,at) or _visible(obj,obj.socket("Recorder"))):
		_scan(nearby)
	else:
		var title:=label(nearby)
		game.report(title+"   /   %.0f m"%d,"Approach to 18 m and scan with a clear view of the beacon.")
		game.chart.set_marker(title,game.field.ground(Archive.site(nearby).stand))
	return true


func offer() -> String:
	if focus.is_empty():return ""
	match book.logbook.get(focus,0):
		Archive.RECOVERED:return "Read "+Archive.SITES[focus].name+" log"
		Archive.SCANNED:return "Recover sample   /   "+label(focus) if _hatches[focus]>=1. else "Opening recorder…"
	return "Scan recorder   /   "+label(focus)


func operate() -> bool:
	if focus.is_empty():return false
	var key:=focus
	if book.logbook.get(key,0)!=Archive.SCANNED:
		game.hands.event(&"survey")
		game.audio.one("scan","Interface")
		_scan(key)
		return true
	if _hatches[key]<1.:return true
	if book.record(key,Archive.RECOVERED):
		game.hands.event(&"reach")
		game.audio.one("lock","Suit",-1.,1.2)
		game.inputs.rumble(.28,.21,.2)
		var title:=label(key)
		if game.chart.waypoint==title:game.chart.clear()
		game.yard.changed.emit("archive",0)
		game.report(title+"   /   Sample recovered","R04 Helios assigned. "+Archive.SITES[key].process+" added to your process book.")
	return true


func guide(key:String) -> String:
	if book.ready(key):return Archive.SITES[key].note
	if book.logbook.get(key,0)==Archive.SCANNED:return "Open the yellow hatch on foot to release one R04."
	return "Scan within 18 m. Take the sample on foot to release one R04."


func target() -> Vector3:
	if nearby.is_empty() or book.ready(nearby):return Vector3.INF
	var obj:Rig=instances[nearby]
	return obj.socket("Recorder") if book.logbook[nearby]==Archive.SCANNED else obj.socket("Indicator")
