extends RefCounted
## A dragged area operates on the installed pieces' pivots, so the same
## corner pair can select one storey without catching the ceiling above.
const MODES:=["piece","floor","box"]
const TITLE:={"piece":"Individual pieces","floor":"This storey","box":"Box selection"}

static func point(kit)->Vector3:
	return kit.w.works.sites.get(kit.target,{}).get("pos",kit._point)

static func bounds(a:Vector3,z:Vector3,mode:String)->AABB:
	var start:=a.min(z)
	var end:=a.max(z)
	if mode=="floor":
		start.y=a.y-.3
		end.y=a.y+3.65
	else:
		start.y-=.35
		end.y+=.35
	return AABB(start,end-start).grow(.15)

static func gather(works,volume:AABB)->Array:
	var ids:=[]
	for p in works.sites.values():
		if volume.has_point(p.pos):ids.append(p.id)
	return ids

static func preview(kit)->void:
	kit.title=TITLE[kit.selection_mode]+"    /    %d selected"%kit.selection.size()
	for id in kit.selection:
		if id in kit.w.works.sites:kit._boxes.append(kit.w.works.box(kit.w.works.sites[id]))
	if kit.anchor.is_empty():
		kit._boxes.append(AABB(point(kit)-Vector3.ONE*.21,Vector3.ONE*.42))
		kit.subtitle="Select the first corner"
		return
	var area:=bounds(kit.anchor.pos,point(kit),kit.selection_mode)
	kit._boxes.append(area)
	var picked:=gather(kit.w.works,area)
	for id in picked:
		if id not in kit.selection:kit._boxes.append(kit.w.works.box(kit.w.works.sites[id]))
	kit.subtitle="Add %d pieces, then select individually to refine"%picked.size()
	if not picked:kit.problem="Include a piece inside the outline"

static func apply(kit)->void:
	if kit.anchor.is_empty():
		kit.anchor={"pos":point(kit)}
		return
	var area:=bounds(kit.anchor.pos,point(kit),kit.selection_mode)
	for id in gather(kit.w.works,area):
		if id not in kit.selection:kit.selection.append(id)
	kit.anchor.clear()
	kit.selection_mode="piece"
