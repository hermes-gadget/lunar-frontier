class_name WorksCatalog
extends RefCounted
## Authoritative installation data. Costs are in structural frames. Dimensions
## are horizontal x,z in local metres from the base of the Blender assembly.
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
		"capacity":72,"rail":true,"note":"Sort and store incoming material. Leave room in front for a freight apron."},
	"digger":{"name":"Surface miner","code":"M01","cost":2,"size":Vector2(5,5),
		"height":4.65,"kw":1.42,"priority":3,"unlock":1,"art":"industry/digger",
		"capacity":10,"rail":true,"note":"Follow a survey marker to a seam. Cut feedstock and send it out through the right-hand rail."},
	"press":{"name":"Sintering press","code":"P01","cost":3,"size":Vector2(5,4),
		"height":4.82,"kw":2.55,"priority":3,"unlock":1,"art":"industry/press",
		"capacity":16,"rail":true,"note":"Sinter two loads of quarry feed into a structural frame. Intake on the left, output on the right."},
	"purifier":{"name":"Ice purifier","code":"P05","cost":4,"size":Vector2(5,4),
		"height":4.52,"kw":2.15,"priority":2,"unlock":2,"art":"volatiles/purifier",
		"capacity":20,"rail":true,"note":"Wash and distil frozen feed from Cold Cut. Store water for the crew or pipe it to electrolysis."},
	"electrolyser":{"name":"Electrolyser","code":"P06","cost":5,"size":Vector2(5,4),
		"height":5.25,"kw":4.55,"priority":2,"unlock":3,"art":"volatiles/electrolyser",
		"capacity":32,"rail":true,"note":"Split water into oxygen and hydrogen. Both outputs need free space."},
	"thermal":{"name":"Thermal store","code":"P07","cost":5,"size":Vector2(5,4),
		"height":5.72,"kw":0.,"priority":0,"unlock":3,"art":"volatiles/thermal",
		"note":"Heat a core of sintered rock. Slow charging and deep reserves suit outposts in long shadow."}
}
const CARGO := {
	"ore":{"name":"Quarry feed","art":"industry/ore","kg":90.,"tone":Color("ffae64")},
	"frame":{"name":"Build frames","art":"industry/cassette","kg":142.,"tone":Color("e6edef")},
	"ice":{"name":"Frozen feed","art":"industry/ice","kg":105.,"tone":Color("74daf2")},
	"water":{"name":"Water","art":"volatiles/water","kg":36.,"tone":Color("629adc")},
	"oxygen":{"name":"Oxygen","art":"volatiles/oxygen","kg":32.,"tone":Color("75dfba")},
	"hydrogen":{"name":"Hydrogen","art":"volatiles/hydrogen","kg":4.,"tone":Color("b89ae7")}
}
const RAIL_GAUGE := .82
const RAIL_HEIGHT := 1.05
const PORT_OFFSET := 2.50
const RAIL_TIP := Vector3(PORT_OFFSET,RAIL_HEIGHT,0.)
const SEAMS := {"ore":"Kiln Quarry","ice":"Cold Cut","silica":"Glass Flats","ilmenite":"Far Spur"}
const SEAM_RADIUS := 26.


static func model(kind: String) -> String:
	return "res://assets/"+str(CARDS[kind].art)+".glb"


static func crate(key: String, low := false) -> String:
	return "res://assets/"+str(CARGO[key].art)+("_far" if low else "")+".glb"


static func rail_port(point: Vector3, yaw: float, inlet: bool) -> Vector3:
	var p := RAIL_TIP
	if inlet: p.x *= -1.
	return point + p.rotated(Vector3.UP,yaw)


static func footprint_center(kind: String, pos: Vector3, yaw: float) -> Vector3:
	var shift: Vector2 = CARDS[kind].get("offset",Vector2.ZERO)
	return pos + Vector3(shift.x,0,shift.y).rotated(Vector3.UP,yaw)


static func noun(kind: String) -> String:
	return CARDS[kind].name if CARDS.has(kind) else CARGO.get(kind,{}).get("name",kind.capitalize())


static func freight(item: String, amount: int) -> String:
	return "%d × %s" % [amount,noun(item)]
