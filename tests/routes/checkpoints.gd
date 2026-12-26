extends RefCounted
## QA inputs for the polar routes. Never loaded in a play session.
const Survey := preload("res://scripts/routes/survey.gd")
const Region := preload("res://scripts/world/region.gd")
const ROADS := {
	"Base -> Pass": [Vector2(-19, -14), Vector2(-48, -61), Vector2(-352, -312), Vector2(-456, -504), Vector2(-520, -576), Vector2(-624, -592), Vector2(-984, -432), Vector2(-1180, -485)],
	"Cold Cut -> Pass": [Vector2(-583, -705), Vector2(-646, -689), Vector2(-727, -613), Vector2(-848, -552), Vector2(-984, -432), Vector2(-1180, -485)],
	"Base -> Flats": [Vector2(10, -8), Vector2(99, -76), Vector2(448, -176), Vector2(552, -240), Vector2(872, -496), Vector2(1232, -736), Vector2(1368, -1128), Vector2(1360, -1200), Vector2(1336, -1400), Vector2(1300, -1430)],
	"Base -> Spur": [Vector2(-10, 8), Vector2(-720, 616), Vector2(-1258, 605), Vector2(-1308, 701), Vector2(-1416, 896), Vector2(-1456, 936), Vector2(-1513, 1026), Vector2(-1696, 1520), Vector2(-1848, 1720), Vector2(-1850, 1730)],
	"Base -> Terrace": [Vector2(13, 2), Vector2(96, 16), Vector2(280, 128), Vector2(584, 264), Vector2(912, 544), Vector2(1240, 728), Vector2(1370, 850)],
	"Base -> Quarry": [Vector2(-10, -8), Vector2(-70, -57)],
	"Base -> Saddle": [Vector2(10, -8), Vector2(99, -76)],
}


static func measure(field: Region, survey: Survey, checkpoints: Array) -> PackedVector3Array:
	survey.restore({})
	var last: Vector2 = checkpoints[0]
	survey.record(field.ground(last))
	for next: Vector2 in checkpoints:
		var n := ceili(last.distance_to(next))
		for i in range(1, n + 1):
			survey.record(field.ground(last.lerp(next, float(i) / n)))
		last = next
	return survey.trace(field.ground(checkpoints[0]), field.ground(checkpoints[-1]))
