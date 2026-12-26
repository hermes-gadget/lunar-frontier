class_name PolarSurvey
extends RefCounted
## Exploration and route evidence share the same physical traversal. A pin
## is a navigation aid. It cannot create a corresponding driving sample.
const History:=preload("res://scripts/routes/survey.gd")
const Geography:=preload("res://scripts/world/region.gd")
const Catalog:=preload("res://scripts/sim/catalog.gd")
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


func setup(world:Node) -> void:
	game=world
	field=world.field
	history=world.yard.fleet.history
	surveyed["Landing Bench"]=0.


func tick() -> void:
	var feet:Vector3=game.actor.position
	if game.pilot.driving:
		var p:Vector3=game.pilot.rover.position
		history.record(p)
		if _last_drive.is_finite():
			var delta:=p.distance_to(_last_drive)
			if delta<2.: kilometres+=delta*.001
		_last_drive=p
	else: _last_drive=Vector3.INF
	if waypoint==ROVER: point=game.pilot.rover.position
	elif unit_id and game.yard.fleet.lines.has(unit_id):
		point=game.yard.fleet.pose(game.yard.fleet.lines[unit_id]).origin
	elif unit_id and not game.yard.units.has(unit_id):clear()
	if feet.distance_squared_to(_last_scan)<9.: return
	_last_scan=feet
	for location:String in SITES:
		if location in surveyed: continue
		if feet.distance_to(field.site(location))<=46.:
			surveyed[location]=game.yard.time
			game.report("Survey   /   "+location,SITES[location][0]+" entered in the region map.")
			game.audio.one("scan","Interface",-6.,1.25)
			if waypoint==location: clear()


func open_label(label:String) -> bool:
	return not SITES.has(label) or game.creative or game.yard.phase>=SITES[label][3]


func set_marker(label:String, pos:Vector3, id:=0) -> void:
	waypoint=label
	point=pos
	unit_id=id
	game.report("Waypoint   /   "+label,"The visor will guide you there.")


func clear() -> void:
	waypoint=""
	unit_id=0


func break_trace() -> void:
	_last_drive=Vector3.INF
	history.break_trace()


func snapshot() -> Dictionary:
	return {"seen":surveyed.duplicate(),"pin":waypoint,"at":point,"site":unit_id,"km":kilometres,"trail":history.snapshot()}


func restore(data:Dictionary) -> void:
	surveyed=data.get("seen",{"Landing Bench":0.}).duplicate()
	waypoint=data.get("pin","")
	point=data.get("at",Vector3.ZERO)
	unit_id=data.get("site",0)
	kilometres=data.get("km",0.)
	history.restore(data.get("trail",{}))
	_last_drive=Vector3.INF
	_last_scan=Vector3.INF
