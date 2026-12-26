extends RefCounted
## Sun visibility outside the real-time directional cascades. Keep lamp,
## cabin and camera layers intact. Data lives and dies with a visual rig.
const Region:=preload("res://scripts/world/region.gd")
const DIRECT:=1
# Bits 18 and 19 are hidden by the reverse camera.
const INDIRECT:=1<<17
const HOLD:=&"_rim_sample"
const INTERVAL:=3.
var cutoff_squared:=INF
var _eye:=Vector3.INF
var _checked:=-1.


func set_range(distance:float) -> void:
	cutoff_squared=(distance*.78)**2
	_checked=-1.


func illuminate(obj:Node3D,point:Vector3,range_squared:float,land:Region,direction:Vector3,now:float) -> void:
	var sample:Dictionary=obj.get_meta(HOLD,{})
	if range_squared<cutoff_squared or range_squared<0.:
		if not sample.is_empty():
			if sample.shade:_set_layers(obj,false)
			obj.remove_meta(HOLD)
		return
	if not sample.is_empty() and now>=sample.time and now<sample.until and point.distance_squared_to(sample.position)<16.:
		return
	var shade:=not land.sun_visible(point,direction)
	if sample.get("shade",false)!=shade:_set_layers(obj,shade)
	# Stagger the second and following samples over three seconds.
	var span:=INTERVAL if not sample.is_empty() else .2+2.8*float(obj.get_instance_id()%53)/53.
	obj.set_meta(HOLD,{"shade":shade,"time":now,"until":now+span,"position":point})


func _set_layers(node:Node,blocked:bool) -> void:
	if node is GeometryInstance3D:
		var geo:=node as GeometryInstance3D
		if blocked and geo.layers&DIRECT:
			geo.layers=(geo.layers&~DIRECT)|INDIRECT
		elif not blocked and geo.layers&INDIRECT:
			geo.layers=(geo.layers&~INDIRECT)|DIRECT
	for child:Node in node.get_children():
		if child is Node3D:_set_layers(child,blocked)


func observe(game:Node) -> void:
	var eye:Vector3=game.camera.position
	var current:float=game.yard.time+game.yard._accum
	if current>=_checked and current<_checked+.18 and eye.distance_squared_to(_eye)<4.:return
	_checked=current
	_eye=eye
	var direction:Vector3=game.valley.lighting.direction
	var land:Region=game.field
	var works=game.camp
	for unit:Dictionary in game.yard.units.values():
		var rig:Node3D=works.rigs[unit.id]
		if not rig.visible:continue
		var center:=rig.position+Vector3.UP*2.
		var distance:=eye.distance_squared_to(center)
		# A departing tanker can climb right out of the surface shadow.
		if unit.kind=="launch" and rig.sequence:distance=-1.
		illuminate(rig,center,distance,land,direction,current)
	for track:Node3D in works.tracks.values():
		var path:PackedVector3Array=track.route.points
		var center:=path[path.size()>>1]
		illuminate(track,center,eye.distance_squared_to(center),land,direction,current)
	for cable:Node3D in works.wires.values():
		var center:Vector3=(cable.contact_a+cable.contact_b)*.5
		center.y=land.height(center.x,center.z)+1.
		illuminate(cable,center,eye.distance_squared_to(center),land,direction,current)
	for car:Node3D in works.trucks.values():
		var center:=car.position+Vector3.UP*1.9
		illuminate(car,center,eye.distance_squared_to(center),land,direction,current)
	var rover:Node3D=game.pilot.rover
	var cab:=rover.position+Vector3.UP*1.7
	illuminate(rover,cab,eye.distance_squared_to(cab),land,direction,current)
	var berth:=Vector3.UP*4.
	illuminate(game.ship,berth,eye.distance_squared_to(berth),land,direction,current)
