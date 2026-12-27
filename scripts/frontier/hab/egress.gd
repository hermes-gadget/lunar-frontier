extends RefCounted
## The last way out can be several modules from the occupied room. Check
## the whole proposed removal at once, even when it is an old build undo.
const CLEAR:="Clear occupants on both sides before removing a pressure panel."
const EXIT:="Move everyone out or provide another airlock before removing this route."
const DIVIDE:="Leave the bay or add an airlock on the occupied side before dividing it."

static func _exit(h,room:int,removed:Dictionary,live:bool)->bool:
	if room<0:
		for lock in h._circuit(room).locks:
			if not removed.has(lock):return true
		return false
	var queue:=[room]
	var seen:={}
	while queue:
		var id:int=queue.pop_back()
		if seen.has(id) or removed.has(id):continue
		seen[id]=true
		if h.pieces[id].kind=="hearth" and h.seal_stage(id)==4:return true
		for slot in h.links.get(id,{}):
			var other:int=h.links[id][slot]
			if removed.has(other) or seen.has(other):continue
			# Either hatch can be cranked. The automatic collars between
			# accommodation modules require a safe room on both sides.
			if h.pieces[other].kind=="airlock":return true
			if h.zones.has(other) and (not live or h.passage(id,slot)):queue.append(other)
	return false

static func removal(h,removed:Dictionary,occupants:Array)->String:
	var route:=false
	var boundary:=false
	for id in removed:
		var p:Dictionary=h.pieces[id]
		if h.shape(p) in ["module","lock"]:route=true
		if h.catalog[p.kind].rated:boundary=true
	if not route and not boundary:return ""
	var occupied:={}
	for feet:Vector3 in occupants:
		var zone:int=h.zone_at(feet)
		if not zone:zone=h.owners.get(h.chamber_at(feet),0)
		if zone:occupied[zone]=true
	for room in occupied:
		# An interior wall, or the floor of the storey above, can be a
		# pressure boundary for more than one room. owners names only one.
		if boundary and room<0:
			for id in removed:
				if h.hull.boundaries[room].has(id):return CLEAR
		if not route:continue
		# Keep a usable route when there is one. If a temporary outage
		# already closed the collars, retain a route for when it clears.
		for live in [true,false]:
			if _exit(h,room,removed,live):break
			if _exit(h,room,{},live):return EXIT
	return ""

static func _panel(h,p:Dictionary)->bool:
	return p.kind=="airlock" or h.catalog.get(p.kind,{}).get("rated",false)

static func addition(h,parts:Array,first:int,occupants:Array)->String:
	if not h._faces_dirty and h.hull.cells.is_empty():return ""
	if not parts.any(func(p):return _panel(h,p)):return ""
	var inside:={}
	for feet:Vector3 in occupants:
		var zone:int=h.zone_at(feet)
		if zone<0 and h._circuit(zone).locks:inside[feet]=true
	if not inside:return ""
	# Dry-run just the pressure panels and locks, with the same door
	# pairing and enclosure solver as the final installation. A stamp
	# can provide a second exit alongside its new partition.
	var trial=h.get_script().new()
	for p in h.pieces.values():
		if _panel(h,p):trial.place(p)
	for i in parts.size():
		if not _panel(h,parts[i]):continue
		var panel:Dictionary=parts[i].duplicate()
		panel.id=first+i
		trial.place(panel)
	trial.tick(0.)
	for feet in inside:
		var zone:int=trial.zone_at(feet)
		if not zone or not trial._circuit(zone).locks:return DIVIDE
	return ""
