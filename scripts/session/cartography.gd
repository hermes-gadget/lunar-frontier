class_name PolarSurvey
extends RefCounted
## Exploration and route evidence share the same physical traversal. A pin
## is a navigation aid. It cannot create a corresponding driving sample.
const RangeSite:=preload("res://scripts/sim/flight_range.gd")
const Guidance:=preload("res://scripts/routes/recon.gd")
const History:=preload("res://scripts/routes/survey.gd")
const Geography:=preload("res://scripts/world/region.gd")
const Catalog:=preload("res://scripts/sim/catalog.gd")
const DOCKS:=["digger","depot","dispatch","launch","press"]
const SITES:={
	"Landing Bench":["Hearth site","Warm pressurised shelter, useful power and safe approaches. Keep the lander ramp clear.","",1],
	"Kiln Quarry":["Frame production","Soft quarry feed in the shallow apron. A furnace also separates iron and aluminium.","ore",1],
	"Sun Saddle":["Power ridge","An exposed bench east of the lander. Test array headings here when the lower yard falls into shade.","",1],
	"Cold Cut":["Ice prospect","A shaded trench beneath a bright rim. Put a miner in the frozen patch. Wire it to power outside the shade.","ice",2],
	"Switchback Pass":["Basalt flows","Basalt fibre feeds insulation and reinforcement. Approach the saddle along the natural benches.","basalt",3],
	"Glass Flats":["Optical feedstock","Use the silica here for glazing, optical blanks and silicon. A remote furnace can save a trip.","silica",3],
	"Far Spur":["Titanium prospect","The long haul. Reduce ilmenite to titanium here or send ore back to your main furnace.","ilmenite",3],
	"Departure Terrace":["Mars staging","A level terrace for the tanker apron. Leave an open approach for freight and keep high structures back.","",5]
}
const ROCK:="Road boulder"
var road_rock:History.Clearance.Box
const WAYPOINT:="Field pin"
const ROVER:="Kestrel S6"
var game:Node
var field:Geography
var history:History
var surveyed:Dictionary={}
var waypoint:=""
var point:=Vector3.ZERO
var unit_id:=0
var kilometres:=0.
var _last_drive:=Vector3.INF
var _last_scan:=Vector3.INF
var guide:=Guidance.new()
var guided:=false
var progress:=0
var remaining:=0.
var offset:=0.
var toward:=Vector3.ZERO
var turn:=0.
var turn_distance:=0.
var _topology:=-1
var _sample_position:=Vector3.INF
var _retry:=0.


func setup(world:Node) -> void:
	game=world
	field=world.field
	history=world.yard.fleet.history
	guide.setup(field,world.yard.rocks)
	surveyed["Landing Bench"]=0.


func tick(dt:=1./60.) -> void:
	var feet:Vector3=game.actor.position
	if game.pilot.driving:
		var p:Vector3=game.pilot.rover.position
		history.record(p)
		if _last_drive.is_finite():
			var delta:=p.distance_to(_last_drive)
			if delta<2.: kilometres+=delta*.001
		_last_drive=p
	else: _last_drive=Vector3.INF
	if waypoint==ROCK:
		if not road_rock and feet.distance_to(point)<55.:
			road_rock=history.marked_rock(point)
			if not road_rock:clear()
		if road_rock and game.valley.geology.cuts.has(road_rock.key):clear()
	if waypoint in RangeSite.SHELF_NAMES:
		if not game.yard.closest("launch",feet) or game.yard.closest("gallery",feet):clear()
	if waypoint==ROVER: point=game.pilot.rover.position
	elif unit_id and game.yard.fleet.lines.has(unit_id):
		point=game.yard.fleet.pose(game.yard.fleet.lines[unit_id]).origin
	elif unit_id:
		if not game.yard.units.has(unit_id):clear()
		else:
			# Finish a trip to fixed equipment at the point of use. Without
			# this, driving away after delivery plots a new trip back to the
			# same depot. Hand-placed map pins and moving targets persist.
			var site:Dictionary=game.yard.units[unit_id]
			var base:=Catalog.receiving(site.kind,site.position,site.get("yaw",0.))
			if site.kind=="launch":point=base
			var docked:bool=game.pilot.driving and game.pilot.rover.speed_mps<.45 and game.pilot.rover.position.distance_to(base)<=game.yard.DOCK_RADIUS
			if docked or (not game.pilot.driving and feet.distance_to(base)<6.5):clear()
	if not waypoint.is_empty():_follow(dt)
	if feet.distance_squared_to(_last_scan)<9.: return
	_last_scan=feet
	var scanner=game.get("scanner")
	for location:String in SITES:
		if location in surveyed: continue
		if feet.distance_to(field.site(location))<=46.:
			surveyed[location]=game.yard.time
			game.report("Survey   /   "+location,SITES[location][0]+" entered in the region map.")
			game.audio.one("scan","Interface",-6.,1.25)
			# An explicitly selected resource stays visible from the survey
			# boundary (46 m) all the way into the mining radius (26 m).
			if waypoint==location and not (scanner and scanner._site==location and scanner.tracking()):clear()
	if scanner:
		for channel:String in scanner.channels:
			var points:=Catalog.deposits(field,channel)
			for i in range(1,points.size()):
				if feet.distance_to(points[i])<=46.:
					var label:=Catalog.outcrop_name(field,channel,points[i])
					if not surveyed.has(label):
						surveyed[label]=game.yard.time
						game.report("Survey   /   "+label,"Deposit visited. Open the map to compare sites.")


func open_label(label:String) -> bool:
	return not SITES.has(label) or game.creative or game.yard.phase>=SITES[label][3]


func set_marker(label:String, pos:Vector3, id:=0, announce:=true) -> void:
	road_rock=null
	waypoint=label
	point=pos
	unit_id=id
	if id>0 and game.yard.units.has(id) and game.yard.units[id].kind=="launch":
		var site:Dictionary=game.yard.units[id]
		point=Catalog.receiving(site.kind,site.position,site.yaw)
	_end_guidance()
	if announce:game.report("Waypoint   /   "+label,"The visor will guide you there.")


func clear() -> void:
	waypoint=""
	road_rock=null
	unit_id=0
	_end_guidance()


func break_trace() -> void:
	_last_drive=Vector3.INF
	history.break_trace()


func snapshot() -> Dictionary:
	return {"seen":surveyed.duplicate(),"pin":waypoint,"at":point,"site":unit_id,"km":kilometres,"trail":history.snapshot()}


func restore(data:Dictionary) -> void:
	surveyed=data.get("seen",{"Landing Bench":0.}).duplicate()
	road_rock=null
	waypoint=data.get("pin","")
	point=data.get("at",Vector3.ZERO)
	unit_id=data.get("site",0)
	kilometres=data.get("km",0.)
	history.restore(data.get("trail",{}))
	_end_guidance()
	_last_drive=Vector3.INF
	_last_scan=Vector3.INF


func _end_guidance() -> void:
	guide.cancel()
	_topology=-1
	_sample_position=Vector3.INF
	guided=false
	remaining=0.
	progress=0
	_retry=0


## The guide path ends in a safe parking area. Its remaining road length
## differs from the actual distance used to transfer cargo at the stop.
func dock_distance() -> float:
	if not unit_id or not game.pilot.driving or not game.yard.units.has(unit_id):return INF
	var target:Dictionary=game.yard.units[unit_id]
	if target.kind not in DOCKS:return INF
	var bay:=Catalog.receiving(target.kind,target.position,target.get("yaw",0.))
	return game.pilot.rover.position.distance_to(bay)


func _follow(dt:float) -> void:
	var pilot=game.pilot
	guided=false
	if not pilot.unlocked or waypoint==ROVER or game.yard.fleet.lines.has(unit_id):return
	var vehicle:Vector3=pilot.rover.position
	var here:=Vector2(vehicle.x,vehicle.z)
	var goal:=Vector2(point.x,point.z)
	var distance:=here.distance_to(goal)
	var dock:bool=unit_id>0 and game.yard.units.has(unit_id) and game.yard.units[unit_id].kind in DOCKS
	if distance<(11.75 if dock else 28.) or (distance<(20. if dock else 90.) and guide.state==Guidance.IDLE):
		if guide.state!=Guidance.IDLE:_end_guidance()
		return
	_retry=maxf(0.,_retry-dt)
	if _topology!=game.yard.revision or (not _retry and (
			guide.state==Guidance.NO_ROUTE and here.distance_to(guide.start)>20.
			or guide.state==Guidance.READY and offset>28.)):
		guide.begin(here,goal,game.yard.obstacles(),dock)
		_topology=game.yard.revision
		progress=0
		_retry=2.4
		_sample_position=Vector3.INF
		remaining=0.
	if guide.pending():guide.advance()
	if guide.state!=Guidance.READY or guide.path.size()<2:return
	if vehicle.distance_squared_to(_sample_position)>.45:
		_sample_position=vehicle
		_update_direction(vehicle)
	guided=pilot.driving and remaining>(1. if dock else 20.) and offset<44.


func _update_direction(vehicle:Vector3) -> void:
	var minimum:=INF
	var nearest:=progress
	var path:=guide.path
	for i in range(maxi(0,progress-20),mini(path.size(),progress+22)):
		var error:=path[i].distance_squared_to(vehicle)
		if error<minimum:
			nearest=i
			minimum=error
	progress=nearest
	offset=sqrt(minimum)
	remaining=guide.total()-guide.metres[nearest]+offset
	turn_distance=0.
	turn=0.
	# Give the pilot enough warning to slow a loaded Kestrel. Ignore
	# small corrections on a rolling grade and vertices under the wheels.
	var last:=mini(path.size()-4,nearest+36)
	for i in range(nearest+2,last):
		var incoming:Vector3=path[i]-path[maxi(0,i-3)]
		var outgoing:Vector3=path[i+3]-path[i]
		var angle:=Vector2(incoming.x,incoming.z).angle_to(Vector2(outgoing.x,outgoing.z))
		if absf(angle)>.32:
			turn_distance=guide.metres[i]-guide.metres[nearest]
			turn=angle
			break
	var lookahead:=clampi(roundi(6.+game.pilot.rover.speed_mps*.70),7,15)
	if turn_distance>0. and turn_distance<26.:lookahead=6
	if offset>11.:lookahead=4
	toward=path[mini(path.size()-1,nearest+lookahead)]


func drive_note() -> String:
	if guide.pending():return "Surveying the terrain…"
	if guide.state==Guidance.NO_ROUTE:return "No clear route     /     Direct bearing"
	if guide.state!=Guidance.READY:return ""
	var load_kg:float=game.pilot.rover.load_kg
	var energy:=guide.consumption(load_kg)*remaining/maxf(1.,guide.total())
	var left:=roundi(100.*(game.pilot.charge-energy)/game.pilot.BATTERY)
	var reserve:="~%d%% on arrival"%left if left>0 else "Recharge before driving"
	return "By road   %.2f km   /   ~%.1f kWh\nPeak %d%%   /   %s"%[
		remaining*.001,energy,roundi(guide.peak*100.),reserve]
