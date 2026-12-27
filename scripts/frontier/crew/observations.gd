extends RefCounted
## Review observations at a speaking opportunity. They must still be true
## when the map closes, or when a long accelerated shift finishes.
const WEATHER:="inez_shadow"
const DEPARTURE:="inez_dispatch"

static func first_tern(d)->bool:
	if d.by_mode.get("terminal",0)>0:return false
	for vehicle:Dictionary in d.fleet.values():
		if vehicle.mode!="out" or vehicle.load<=0:continue
		if d.time-vehicle.departed>12.:continue
		if d.lines[vehicle.line].kind=="terminal":return true
	return false

static func sample(w:Node,clear:bool)->void:
	var radio=w.channel
	# A previous save can contain observations queued before a panel opened.
	# Persistent conversations take priority over both one-shot observations.
	if not radio.pending.is_empty():
		radio.pending.erase(WEATHER)
		radio.pending.erase(DEPARTURE)
	if not clear or w.fast or not radio.current.is_empty() or radio.silence>0.:return
	if not radio.pending.is_empty() or w.crew.staff.is_empty():return
	if not radio.played.has(WEATHER) and w.daylight.shade_soon(w.elapsed):
		radio.offer(WEATHER)
	elif not radio.played.has(DEPARTURE) and first_tern(w.freight.transit):
		radio.offer(DEPARTURE)
