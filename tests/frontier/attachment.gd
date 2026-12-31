extends SceneTree
## No world or scene required. Start at core 1. Rows are kind, parent,
## world face numbered north, west, south, east. Keep all allocated IDs.
const P := preload("res://scripts/frontier/orbit/plans.gd")
const Record := preload("res://scripts/frontier/orbit/station_record.gd")
const Station := preload("res://scripts/frontier/orbit/station.gd")
const Catalog := preload("res://scripts/frontier/industry/catalog.gd")
var items := Catalog.new().items
var failures := 0
var checks := 0


static func layout() -> Array:
	return [
		["spine",1,0],["wing",1,1],["radiator",1,3],          # 02–04   Core bus
		["wing",2,1],["radiator",2,3],                       # 05–06   North bus
		["lab",2,0],["workshop",7,1],["rack",7,3],           # 07–09   Precision deck
		["spine",7,0],["wing",10,1],["spine",10,3],         # 10–12   Yard junction
		["habitat",10,0],["radiator",13,1],["farm",13,3],    # 13–15   Crew services
		["gallery",13,0],["dock",16,1],["spine",16,0],      # 16–18   West approach
		["wheel",18,0],                                     # 19      North rim
		# Spin up and welcome a resident watch before ordering the gantry.
		["gantry",12,3],                                    # 20      East departure
	]


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)


func _init() -> void:
	_directions()
	var modules := P.first()
	for row: Array in layout():
		var id := modules.size()+1
		var m := P.offer(row[1],modules[row[1]],row[2],row[0])
		var issue := P.issue(modules,m,P.footprints(modules))
		check(issue == "","Attachment %d   %s"%[id,issue])
		modules[id] = m
		check(P.valid(modules,id+1) and P.id_for(modules,m.cell) == id,"Save after %d"%id)
	for k: String in P.PROJECTS:check(P.count(modules,k) >= 1,k)
	_corridors(modules)
	_archive(modules)
	print("Attachment   %d checks   %d failures"%[checks,failures])
	quit(int(failures > 0))


func _directions() -> void:
	var parent := P.offer(1,P.first()[1],0,"spine")
	var isolated := {2:parent}
	for face in 4:
		var socket := P.socket(parent,face)
		var direction := Vector3(P.DIR[face])
		check(socket.basis.z.dot(direction) > .9999,"Outward socket")
		for kind: String in P.PROJECTS:
			var m := P.offer(2,parent,face,kind)
			var blocked := P.issue(isolated,m,P.footprints(isolated)) != ""
			check(blocked == (kind == "wheel" and face != 0),kind+" orientation")
			var pose := P.location(m)
			var seam := pose*(Vector3.BACK*(-6. if kind == "dock" else 6.))
			check(seam.distance_to(socket.origin)<.0001,kind+" alignment")
			check(P.access(m,face) == (kind in P.PRESSURE and kind != "dock"),kind+" access")
			if kind in ["dock","gantry"]:
				var remote: Vector3i = m.cell+P.DIR[face]*8
				check(remote in P.envelope(m),kind+" clearance")


func _corridors(modules: Dictionary) -> void:
	var occupied := P.footprints(modules)
	check(occupied.size() == 20+8+8+6+24,"Exclusive reserved cells")
	for row in [[1,2,"spine"],[17,1,"wing"],[18,1,"dock"],[16,3,"gantry"]]:
		var m := P.offer(row[0],modules[row[0]],row[1],row[2])
		var issue := P.issue(modules,m,occupied)
		if row[0] == 18:check(issue == "","Open west lane beside rim")
		else:check(issue != "","Restricted approach or anchor")
	# West off 18 is available. Turning north there hits the rotating rim.
	var branch := modules.duplicate(true)
	branch[21] = P.offer(18,modules[18],1,"spine")
	check(P.valid(branch,22),"Adjacent cabin")
	branch[22] = P.offer(21,branch[21],0,"wing")
	check(not P.valid(branch,23),"Wheel sweep")
	branch[22] = P.offer(21,branch[21],2,"wing")
	check(not P.valid(branch,23),"Occupied dock")
	var east := P.offer(15,modules[15],3,"dock")
	check(P.issue(modules,east,occupied) != "","Gantry side clearance")


func _archive(modules: Dictionary) -> void:
	var station := Station.new()
	station.modules = modules
	station.serial = 21
	station.builds.crane = 18
	station.builds.eva = 1
	station.life.crew = 3
	var o := {"origin":3,"station":station.snapshot()}
	check(Record.valid(o,{},items),"Complete station")
	check(Record.racks({"orbit":o}) == 1,"Rack count")
	for pair in [["yaw",1],["parent",19],["cell",Vector3i.ZERO],["face",-1],
			["enabled",1],["kind","unknown"]]:
		var bad := o.duplicate(true)
		bad.station.modules[19][pair[0]] = pair[1]
		check(not Record.valid(bad,{},items),"Reject altered "+pair[0])
	for pair in [["charge",99.],["crew",7],["speed",INF],["call",4],["phase",NAN]]:
		var bad := o.duplicate(true)
		bad.station.life[pair[0]] = pair[1]
		check(not Record.valid(bad,{},items),"Reject "+pair[0])
	var piece := P.offer(16,modules[16],3,"spine")
	o.station.project = {"piece":piece,"method":"eva","elapsed":.5,
		"duration":Station.duration("spine"),"cost":P.COST.spine.duplicate()}
	check(Record.valid(o,{},items),"Valid lift")
	for pair in [["cost",{}],["duration",0.],["elapsed",NAN],["method","teleport"]]:
		var bad := o.duplicate(true)
		bad.station.project[pair[0]] = pair[1]
		check(not Record.valid(bad,{},items),"Reject lift "+pair[0])
	o.station.builds.eva = 0
	check(not Record.valid(o,{},items),"Construction count")
