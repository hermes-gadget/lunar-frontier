extends RefCounted
## One service socket per eligible lunar machine. Its serialised key owns
## one physical part, separate from the pilot's geological calibrations.
const SOCKET := {
	"press":"vacuum_spindle","assembler":"vacuum_spindle",
	"digger":"drift_meter","bore":"drift_meter",
	"smelter":"apex_glass","chemical":"apex_glass",
	"purifier":"hollow_fibre","separator":"hollow_fibre","cold":"hollow_fibre",
}
const BENEFITS := {
	"apex_glass":{
		"seconds":.90,"draw":.89,"machines":"vacuum furnace or chemical works",
		"note":"A clear sight into the hot zone shortens cycles by 10% and cuts drive draw by 11%."
	},
	"hollow_fibre":{
		"seconds":1.,"draw":.75,"machines":"purifier, isotope separator or cryogenic plant",
		"note":"An optical process monitor cuts drive draw by 25% at the same cycle time."
	},
	"drift_meter":{
		"seconds":.80,"draw":1.,"machines":"surface miner or gallery borer",
		"note":"Vibration feedback shortens cutting time by 20% at the same drive draw."
	},
	"vacuum_spindle":{
		"seconds":.74,"draw":1.10,"machines":"sintering press or precision cell",
		"note":"Run 26% shorter cycles at 10% higher drive draw. Check cooling before fitting."
	},
}


static func valid(m: Dictionary) -> bool:
	return not m.has("orbit_fit") or (m.orbit_fit is String
		and SOCKET.get(m.get("kind")) == m.orbit_fit)


static func draw(m: Dictionary) -> float:
	if not m.has("orbit_fit"):return 1.
	return BENEFITS[m.orbit_fit].draw


static func duration(m: Dictionary) -> float:
	if not m.has("orbit_fit"):return 1.
	return BENEFITS[m.orbit_fit].seconds


static func _check(w, id: int) -> String:
	if w.era() < 6 or w.orbit.where != "moon":return "Service this machine on the Moon."
	if not w.net.machines.has(id) or not w.ops.within_reach(id):
		return "Stand beside the machine to change its service part."
	var m: Dictionary = w.net.machines[id]
	if not SOCKET.has(m.kind):return "There is no orbital service socket here."
	return ""


static func install(w, id: int) -> String:
	var reason := _check(w,id)
	if reason:return reason
	var m: Dictionary = w.net.machines[id]
	if m.has("orbit_fit"):return "A service part is already fitted."
	if m.recipe == "":return "Choose a machine process first."
	var key: String = SOCKET[m.kind]
	if w.pilot.take(key,1) != 1:return "Bring one " + w.item(key) + " in your pack."
	m.orbit_fit = key
	return ""


static func recover(w, id: int) -> String:
	var reason := _check(w,id)
	if reason:return reason
	var m: Dictionary = w.net.machines[id]
	if not m.has("orbit_fit") or not valid(m):return "No service part fitted."
	if w.pilot.retain(m.orbit_fit,1) != 1:return "Make room in your pack first."
	m.erase("orbit_fit")
	return ""
