extends "res://scripts/frontier/crew/aisles.gd"
## Deck, pressure and a power supply are separate requirements. Cache the
## standing places with the layout. Test the route from the actual pilot
## when using equipment, even if another desk in that room is accessible.
const BUILT_IN := {
	"hearth":["home","workbench"], "control":["control"],
	"crew_wing":["bunk","mess","recreation"], "workshop":["lab","greenhouse","workbench"]
}
const SERVICES := ["workbench","lab","observatory","clinic","greenhouse","bunk","mess","recreation","chair"]
const BENCH_RATE := 1.5
const CLINIC_RATE := 3.
const PERSON_KW := .49
const TRAY_KW := .12
const MAX_TRAYS := 2
var installed := {}
var blocked := {}
var _marks := {}

func rebuild(h)->void:
	setup(h,true)
	installed.clear()
	blocked.clear()
	_marks.clear()
	for room:int in h.zones:
		var equipment:={}
		if room>0:
			for key in BUILT_IN.get(h.pieces[room].kind,[]):equipment[key]=[room]
		for id:int in h.fixtures.get(room,[]):
			var kind:String=h.pieces[id].kind
			if kind in SERVICES:
				var points:=[]
				for mark:Dictionary in approaches(room,id):
					if room>0:
						if not _inside(deck(room),_local(h.pieces[room],mark.pos)):continue
					elif not _hall_clear(room,mark.pos,mark.pos):continue
					points.append(mark.pos)
				if points.is_empty():
					blocked[id]=_clearance(kind)
					continue
				_marks[id]=points
			equipment.get_or_add(kind,[]).append(id)
		installed[room]=equipment
		if equipment.has("greenhouse"):
			h._circuit(room).trays[room]=equipment.greenhouse.size()

static func _clearance(kind:String)->String:
	match kind:
		"chair","recreation":return "Clear the front of the seat"
		"workbench","lab","observatory":return "Clear the front or an end of the bench"
		"greenhouse":return "Clear one long side of the rack"
	return "Leave a clear approach beside this fixture"

# A rated industrial hall can cover several floors and hundreds of metres.
# Work at a local, unobstructed station on the same deck. A shared air
# volume alone must not turn an entire factory into a laboratory.
func _hall_clear(room:int,from:Vector3,to:Vector3,target:=0)->bool:
	if absf(from.y-to.y)>.45 or from.distance_squared_to(to)>64.:return false
	if hab.hull.locate(to+Vector3.UP*.1)!=room:return false
	for p:Dictionary in hab.near(to,14.):
		if p.id==target:continue
		if hab.shape(p) not in ["wall","furniture","rail","column"]:continue
		var box:AABB=hab.bounds(p).grow(.29)
		if box.has_point(to+Vector3.UP*.5) or box.intersects_segment(from+Vector3.UP*.5,to+Vector3.UP*.5)!=null:return false
	return true

func can_reach(room:int,id:int,feet:Vector3)->bool:
	# On an open deck there are no marked aisles. Require a direct reach
	# to the drawer, including after losing the enclosing pressure volume.
	if not room:return _hall_clear(0,feet,hab.pieces[id].pos,id)
	if blocked.has(id):return false
	if not _marks.has(id):return true
	for mark:Vector3 in _marks[id]:
		if room>0:
			if _walk([],room,feet,mark):return true
		elif _hall_clear(room,feet,mark):return true
	return false

func stations(room:int,key:String,feet:Vector3)->Array:
	var local:=[]
	for id:int in installed.get(room,{}).get(key,[]):
		if can_reach(room,id,feet):local.append(id)
	return local

func public_use(room:int)->String:
	if not hab.working(room):return ""
	var home:int=hab._source(room)
	if home<=0 or not hab.working(home):return ""
	var ways:=connected(home,hab.pieces[home].pos)
	if room not in ways:return ""
	var n:={}
	for kind in installed.get(room,{}):
		for item in installed[room][kind]:
			if item==room or kind not in SERVICES or reachable(ways,room,item):
				n[kind]=n.get(kind,0)+1
	var deck:String=hab.pieces[room].kind
	if n.has("clinic") and n.has("air_reservoir"):return "Emergency shelter"
	if n.has("clinic"):return "Clinic"
	if n.has("bunk"):return "Private apartment" if n.bunk==1 else "Residential quarters"
	if n.has("greenhouse"):
		if n.has("mess"):return "Watch kitchen"
		if n.has("plant") and n.has("recreation"):return "Public garden"
		return "Growing hall"
	if n.has("lab"):
		if n.get("chair",0)>=2 and n.has("observatory"):return "Survey classroom"
		return "Research laboratory"
	if deck=="portico" and n.has("chair"):return "Passenger lounge"
	if n.has("mess"):return "Canteen"
	if n.has("workbench"):return "Maintenance shop"
	if n.has("recreation"):return "Recreation room"
	if n.has("observatory") or n.has("control"):return "Observation lounge"
	return ""

func trays(circuit:Dictionary)->int:
	var count:=0
	for room:int in circuit.trays:
		var z:Dictionary=hab.zones[room]
		if hab.seal_stage(room)==4 and z.leak==null and hab._safe(z):count+=circuit.trays[room]
	return mini(count,MAX_TRAYS)
