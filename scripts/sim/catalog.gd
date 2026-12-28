class_name WorksCatalog
extends RefCounted
## Authoritative installation data. Costs are in structural frames. Dimensions
## are horizontal x,z in local metres from the base of the Blender assembly.
const Book := preload("res://scripts/sim/process_book.gd")
const CARDS := {
	"hearth":{"name":"Hearth habitat","code":"H01","cost":4,"size":Vector2(7.5,17.8),
		"offset":Vector2(0,-3.8),"height":4.65,"kw":.84,"priority":0,"unlock":1,
		"note":"A warm cabin and double lock. Refill the suit, repair damage and bring the station online."},
	"solar":{"name":"Sundial array","code":"S01","cost":2,"size":Vector2(6,4),
		"height":4.48,"kw":0.,"priority":0,"unlock":1,"art":"works/solar",
		"note":"Unfold four photovoltaic leaves. Face the blue cells into the Sun for peak output."},
	"battery":{"name":"Reserve bank","code":"B01","cost":2,"size":Vector2(3,2),
		"height":2.58,"kw":0.,"priority":0,"unlock":1,"art":"works/battery",
		"note":"Store surplus power for shade and load spikes. Connect to the same cable network as the array."},
	"mast":{"name":"Survey relay","code":"R01","cost":1,"size":Vector2(3,3),
		"height":6.33,"kw":.14,"priority":1,"unlock":1,"art":"works/mast",
		"note":"Extend communications, operate distant equipment and plan construction from above."},
	"depot":{"name":"Harbor depot","code":"D01","cost":1,"size":Vector2(5,4),
		"height":3.34,"kw":.18,"priority":2,"unlock":1,"art":"works/depot",
		"capacity":72,"rail":true,"note":"Sort incoming freight. After First Light, link a row of tools to this depot and issue work orders."},
	"digger":{"name":"Surface miner","code":"M01","cost":2,"size":Vector2(5,5),
		"height":4.65,"kw":1.42,"priority":3,"unlock":1,"art":"industry/digger",
		"capacity":10,"rail":true,"note":"Follow a survey marker to a seam. Cut feedstock and send it out through the right-hand rail."},
	"press":{"name":"Sintering press","code":"P01","cost":3,"size":Vector2(5,4),
		"height":4.82,"kw":2.55,"priority":3,"unlock":1,"art":"industry/press",
		"capacity":16,"rail":true,"note":"Sinter two loads of quarry feed into a structural frame. Intake on the left, output on the right."},
	"smelter":{"name":"Vacuum furnace","code":"F01","cost":4,"size":Vector2(5,4),
		"height":5.32,"kw":5.8,"priority":3,"unlock":2,"art":"metals/smelter",
		"capacity":24,"rail":true,"note":"Use induction heat for metal recovery, glass and titanium. Check the grid before starting another batch."},
	"assembler":{"name":"Precision cell","code":"A02","cost":4,"size":Vector2(5,4),
		"height":4.47,"kw":3.2,"priority":3,"unlock":2,"art":"metals/assembler",
		"capacity":36,"rail":true,"note":"Machine complex parts from prepared stock. Fit a turnout to merge several delivery lines."},
	"junction":{"name":"Sled turnout","code":"J01","cost":2,"size":Vector2(5,5),
		"height":2.38,"kw":.21,"priority":2,"unlock":2,"art":"metals/junction",
		"capacity":1,"rail":true,"note":"Split freight by product or merge two feeds. Port A receives and B dispatches. Port C can do either."},
	"purifier":{"name":"Ice purifier","code":"P05","cost":4,"size":Vector2(5,4),
		"height":4.52,"kw":2.15,"priority":2,"unlock":2,"art":"volatiles/purifier",
		"capacity":20,"rail":true,"note":"Wash and distil frozen feed from Cold Cut. Store water for the crew or pipe it to electrolysis."},
	"electrolyser":{"name":"Electrolyser","code":"P06","cost":5,"size":Vector2(5,4),
		"height":5.25,"kw":8.0,"priority":2,"unlock":3,"art":"volatiles/electrolyser",
		"capacity":32,"rail":true,"note":"Split water into oxygen and hydrogen. Both outputs need free space."},
	"thermal":{"name":"Thermal store","code":"P07","cost":5,"size":Vector2(5,4),
		"height":5.72,"kw":0.,"priority":0,"unlock":3,"art":"volatiles/thermal",
		"note":"Heat a core of sintered rock. Slow charging and deep reserves suit outposts in long shadow."},
	"crew_wing":{"name":"Crew quarters","code":"C02","cost":8,"size":Vector2(9.4,10),
		"height":4.75,"kw":1.45,"priority":0,"unlock":2,"art":"settlement/crew_wing",
		"collar":"hearth","note":"Extend the rear of Hearth with three bunks, a mess and workstations for incoming specialists."},
	"workshop":{"name":"Field laboratory","code":"W03","cost":10,"size":Vector2(9.4,10),
		"height":5.03,"kw":2.64,"priority":1,"unlock":3,"art":"settlement/workshop",
		"collar":"crew_wing","note":"Connect to crew quarters to staff the environmental lab, propagation beds and mobility shop."},
	"cell":{"name":"Regenerative fuel cell","code":"P08","cost":6,"size":Vector2(5,4),
		"height":4.94,"kw":0.,"priority":0,"unlock":3,"art":"power/cell","capacity":24,"rail":true,
		"note":"Supply oxygen and hydrogen for up to 6.2 kW when sunlight falls short. Recover water after each batch."},
	"pylon":{"name":"Transmission pylon","code":"T12","cost":3,"size":Vector2(4,4),
		"height":9.4,"kw":.08,"priority":0,"unlock":3,"art":"power/pylon",
		"note":"Connect two pylons up to 1.4 km apart for efficient high voltage transmission between outposts."},
	"helios":{"name":"Helios field generator","code":"R04","cost":1,"size":Vector2(2,2),
		"height":1.84,"kw":0.,"priority":0,"unlock":2,"art":"field_generator/helios",
		"note":"A sealed 350 W radioisotope unit. Recover survey recorders to release one per site. Powers a relay and nearby depot in deep shade."},
	"iris":{"name":"Iris heat engine","code":"C16","cost":14,"size":Vector2(12,12),
		"height":11.8,"kw":0.,"priority":0,"unlock":4,"art":"iris/iris",
		"parts":{"mirror":6,"servo":1,"radiator":2,"stirling":1},
		"note":"Track the Sun with a mirror field. Store extra heat in the receiver, then use it to carry the grid through short shadows."},
	"receiver":{"name":"Meridian receiver","code":"O11","cost":10,"size":Vector2(6,6),
		"height":7.25,"kw":0.,"priority":0,"unlock":4,"art":"meridian/receiver",
		"parts":{"tracking_kit":1,"lenses":2,"heat_pipe":1,"capacitor":1},
		"note":"Receive short bursts of power from orbit even in shadow. Keep the sky clear and attach banks for the gap between passes."},
	"fission":{"name":"Surface fission lander","code":"F40","cost":18,"size":Vector2(12,12),
		"height":8.1,"kw":0.,"priority":0,"unlock":4,"art":"power/fission",
		"parts":{"radiator":2,"truss":1,"breaker":1},
		"note":"Deploy a sealed power lander at least 1 km from habitation. Its 40 kW peak is limited by heat rejection."},
	"dispatch":{"name":"Road exchange","code":"A04","cost":9,"size":Vector2(9,12),
		"height":7.32,"kw":.54,"priority":2,"unlock":3,"art":"freight/dispatch","capacity":108,"rail":true,
		"parts":{"railstock":1,"motor":1},
		"note":"Link road freight to a conveyor. Leave a clear approach through both ends of the marked lane."},
	"overpass":{"name":"Sled crossing","code":"S13","cost":5,"size":Vector2(48,4),
		"height":7.23,"kw":.06,"priority":2,"unlock":3,"art":"overpass/overpass","capacity":6,"rail":true,
		"parts":{"railstock":1,"drive":1,"truss":1},
		"note":"Carry six pallets over a road. Centre the raised span on the lane and connect power at the intake."},
	"launch":{"name":"Departure apron","code":"L01","cost":22,"size":Vector2(26,26),
		"height":15.46,"kw":3.6,"priority":2,"unlock":5,"art":"launchpad/launch",
		"parts":{"pad":2,"truss":2,"railstock":1,"motor":1,"breaker":1},
		"note":"Raise the launch tower at Departure Terrace. Park by the inspection ramp. Allow 19.6 kW for final conditioning."},
	"gallery":{"name":"Observation gallery","code":"G01","cost":7,"size":Vector2(13,12.6),
		"offset":Vector2(0,-.778),"height":4.32,"kw":2.4,"priority":0,"unlock":5,"art":"launchpad/gallery",
		"parts":{"air_loop":1,"glass":3,"seal_kit":1},
		"note":"Choose a clear bench 180–420 m from L01. The gallery faces the tanker. Power the airlock and supervise departure inside."},
	"cold":{"name":"Cryogenic plant","code":"P09","cost":10,"size":Vector2(5,4),
		"height":5.39,"kw":13.,"priority":3,"unlock":5,"art":"freight/cold","capacity":32,"rail":true,
		"parts":{"cryoloop":1,"valves":1},
		"note":"Chill oxygen or hydrogen for flight. Allow 13 kW for each two-stage cooler, on top of electrolysis."}
}
const BASIC_CARGO := {
	"ore":{"name":"Quarry feed","art":"industry/ore","kg":90.,"tone":Color("ffae64")},
	"frame":{"name":"Structural frame","art":"industry/cassette","kg":142.,"tone":Color("e6edef")},
	"ice":{"name":"Frozen feed","art":"industry/ice","kg":105.,"tone":Color("74daf2")},
	"silica":{"name":"Silica sand","art":"metals/silica","kg":84.,"tone":Color("ecc8a1")},
	"ilmenite":{"name":"Ilmenite","art":"metals/ilmenite","kg":126.,"tone":Color("b5a5d7")},
	"water":{"name":"Water","art":"volatiles/water","kg":36.,"tone":Color("629adc")},
	"oxygen":{"name":"Oxygen","art":"volatiles/oxygen","kg":32.,"tone":Color("75dfba")},
	"hydrogen":{"name":"Hydrogen","art":"volatiles/hydrogen","kg":4.,"tone":Color("b89ae7")}
}
static var CARGO := _inventory()
const RAIL_GAUGE := .82
const RAIL_HEIGHT := 1.05
const PORT_OFFSET := 2.50
const RAIL_TIP := Vector3(PORT_OFFSET,RAIL_HEIGHT,0.)
const SEAMS := {"ore":"Kiln Quarry","ice":"Cold Cut","basalt":"Switchback Pass","silica":"Glass Flats","ilmenite":"Far Spur"}
const SEAM_RADIUS := 26.
# Secondary outcrops sit on measured construction ground. No additional
# map landmark is awarded merely for detecting an unvisited outcrop.
const OUTCROPS:={
	"ore":[Vector2(586,708),Vector2(-1248,1378)],
	"ice":[Vector2(-759,-763),Vector2(356,-1286)],
	"basalt":[Vector2(-1542,-252),Vector2(1080,963)],
	"silica":[Vector2(1430,-1434),Vector2(-1806,1567)],
	"ilmenite":[Vector2(-2310,1370),Vector2(2261,-1445)]
}


static func deposits(field:RefCounted,key:String) -> PackedVector3Array:
	var points:=PackedVector3Array([field.site(SEAMS[key])])
	for xz:Vector2 in OUTCROPS[key]:points.append(field.ground(xz))
	return points


static func outcrop_name(field:RefCounted,key:String,point:Vector3) -> String:
	var positions:=deposits(field,key)
	var best:=0
	for i in range(1,positions.size()):
		if point.distance_squared_to(positions[i])<point.distance_squared_to(positions[best]):best=i
	return SEAMS[key] if best==0 else "%s   /   %02d"%[noun(key),best+1]


static func _inventory() -> Dictionary:
	var result := BASIC_CARGO.duplicate(true)
	for key: String in Book.PARTS:
		var row: Array = Book.PARTS[key]
		var model_name := "cargo/"+str(row[2])
		if key=="basalt": model_name="industry/ore"
		if key in ["titanium","glass","lenses","valves"]: model_name="metals/"+key
		result[key]={"name":row[0],"kg":row[1],"group":row[2],"code":row[3],
			"tone":Book.COLORS[row[2]],"art":model_name}
	return result


static func model(kind: String) -> String:
	return "res://assets/"+str(CARDS[kind].art)+".glb"


static func crate(key: String, low := false) -> String:
	return "res://assets/"+str(CARGO[key].art)+("_far" if low else "")+".glb"


# Long installations have an operator station and feed point well away
# from their geometric centre. Distances to them are measured in world space.
static func receiving(kind:String,at:Vector3,yaw:float) -> Vector3:
	if kind=="launch":return at+Vector3(-5.83,.90,-9.115).rotated(Vector3.UP,yaw)
	return at


static func panel(u:Dictionary) -> Vector3:
	if u.get("kind","")=="launch":return u.position+Vector3(-5.83,2.172,-8.316).rotated(Vector3.UP,u.yaw)
	if u.get("kind","")=="gallery":return u.position+Vector3(0,1.661,3.588).rotated(Vector3.UP,u.yaw)
	if u.get("kind","")=="iris":return u.position+Vector3(-.29,1.24,-4.79).rotated(Vector3.UP,u.yaw)
	if u.get("kind","")=="helios":return u.position+Vector3(-.13,1.06,-.87).rotated(Vector3.UP,u.yaw)
	if u.get("kind","")=="overpass":
		return u.position+Vector3(-21.952,1.378,-1.795).rotated(Vector3.UP,u.yaw)
	return u.position


static func power_point(u:Dictionary) -> Vector3:
	if u.kind=="launch":return u.position+Vector3(10.09,.843,-4.733).rotated(Vector3.UP,u.yaw)
	if u.kind=="gallery":return u.position+Vector3(-1.933,.785,-3.94).rotated(Vector3.UP,u.yaw)
	if u.kind=="iris":return u.position+Vector3(.62,.87,-4.84).rotated(Vector3.UP,u.yaw)
	if u.kind=="helios":return u.position+Vector3(.24,.76,-.92).rotated(Vector3.UP,u.yaw)
	if u.kind=="overpass":
		return u.position+Vector3(-22.913,.746,-1.835).rotated(Vector3.UP,u.yaw)
	return u.position


static func span(a:Dictionary,b:Dictionary) -> float:
	return power_point(a).distance_to(power_point(b))


static func rail_port(point: Vector3, yaw: float, inlet: bool) -> Vector3:
	var p := RAIL_TIP
	if inlet: p.x *= -1.
	return point + p.rotated(Vector3.UP,yaw)


static func port(u: Dictionary, socket: String) -> Vector3:
	if socket=="C": return u.position+Vector3(0,RAIL_HEIGHT,PORT_OFFSET).rotated(Vector3.UP,u.yaw)
	if u.kind=="overpass":
		return u.position+Vector3(-24. if socket=="A" else 24.,1.05,0).rotated(Vector3.UP,u.yaw)
	if u.kind=="dispatch":
		return u.position+Vector3(3.48,RAIL_HEIGHT,6. if socket=="A" else -6.).rotated(Vector3.UP,u.yaw)
	return rail_port(u.position,u.yaw,socket=="A")


static func axis(u: Dictionary, socket: String, inlet: bool) -> Vector3:
	var direction:=Vector3.RIGHT
	if socket=="C": direction=Vector3.FORWARD if inlet else Vector3.BACK
	if u.kind=="dispatch": direction=Vector3.FORWARD
	return direction.rotated(Vector3.UP,u.yaw)


static func footprint_center(kind: String, pos: Vector3, yaw: float) -> Vector3:
	var shift: Vector2 = CARDS[kind].get("offset",Vector2.ZERO)
	return pos + Vector3(shift.x,0,shift.y).rotated(Vector3.UP,yaw)


static func noun(kind: String) -> String:
	return CARDS[kind].name if CARDS.has(kind) else CARGO.get(kind,{}).get("name",kind.capitalize())


## Regular English count nouns used on instruments and in field notices.
static func counted(n:int, singular:String) -> String:
	return str(n)+" "+singular+("" if n==1 else "s")


static func freight(item: String, amount: int) -> String:
	return "%d × %s" % [amount,noun(item)]
