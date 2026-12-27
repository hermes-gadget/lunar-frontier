extends RefCounted
## The local camera takes only mast power. A distant operator also needs
## a commissioned link and a breathable post. Opening a view never spends
## stock or chooses a design on the player's behalf.
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const REACH:=36.

static func nearby(w:Node)->int:
	# A tripped mast must not hide a second, live camera within reach.
	var result:=0
	var best:=REACH
	for p:Dictionary in w.works.sites.values():
		if p.kind!="mast" or not w.works.power(p.id):continue
		var distance:float=p.pos.distance_to(w.actor.position)
		if distance>best or (distance==best and result and p.id>result):continue
		best=distance
		result=p.id
	return result

static func supplies(w:Node,mast:int,p:Dictionary)->bool:
	return p.kind=="depot" and w.works.power(p.id) and p.pos.distance_to(w.works.sites[mast].pos)<=Supply.RADIUS

static func link_issue(w:Node,id:int,remote:=true)->String:
	if w.works.sites.get(id,{}).get("kind")!="mast":return "gone"
	if not w.works.power(id):return "power"
	if not remote:return ""
	if not w.pilot.visited.has(id):return "visit"
	for p:Dictionary in w.works.sites.values():
		if p.kind=="depot" and supplies(w,id,p):return ""
	return "depot"

static func issue(w:Node,id:int,remote:=true)->String:
	var problem:=link_issue(w,id,remote)
	if problem or not remote:return problem
	if not w.sandbox and not w.career.has("robotics"):return "research"
	if not w.actor.comfortable:return "air"
	return ""

static func reason(problem:String,id:int)->String:
	match problem:
		"gone":return "Mast %03d has been removed"%id
		"power":return "Restore power at mast %03d"%id
		"visit":return "Unvisited mast %03d · approach within 16 m"%id
		"depot":return "Place a powered depot within 22 m of mast %03d"%id
		"research":return "Research Robotics at an Analysis bench"
		"air":return "Operate from inside a breathable room"
		"riding":return "Disembark to use the survey camera"
		"project":return "Finish or cancel the current placement first"
	return ""

static func report(w:Node,id:int)->Dictionary:
	var site:Dictionary=w.works.sites.get(id,{})
	if site.get("kind")!="mast":return {}
	var metres:float=w.actor.position.distance_to(site.pos)
	var remote:=metres>REACH
	var result:={"id":id,"metres":metres,"remote":remote,"online":w.works.power(id),
		"visited":w.pilot.visited.has(id),"robotics":w.sandbox or w.career.has("robotics"),
		"air":w.actor.comfortable,"issue":issue(w,id,remote),"depot":0,"gap":INF,
		"powered":false,"stores":0,"stock":{},"origins":{},"designs":w.works.templates.size()}
	# Keep locked geometry and unfinished recordings at their original
	# site. Looking down on that same site with a local camera is fine.
	if not result.issue:
		var switching:bool=(w.work.mast and id!=w.work.mast) or remote!=(w.work.remote!=0)
		if w.freight.riding:result.issue="riding"
		elif switching and (w.work.locked or w.work.start or w.work.anchor or w.work.selection):result.issue="project"
		elif remote and w.work.tool not in ["","stamp"]:result.issue="project"
	# Show the nearest qualifying store even if a closer one is shed. If
	# none qualify, point out the closest site and why it cannot supply.
	for p:Dictionary in w.works.sites.values():
		if p.kind!="depot":continue
		var distance:float=site.pos.distance_to(p.pos)
		var ready:=supplies(w,id,p)
		if not ready and result.stores:continue
		var first:bool=ready and not result.stores
		if ready:
			var stock:Dictionary=w.net.machines[p.id].stock
			Supply.add(result.stock,stock)
			for item in stock:
				if stock[item]:result.origins.get_or_add(item,{})[p.id]=stock[item]
			result.stores+=1
		if first or distance<result.gap or (distance==result.gap and p.id<result.depot):
			result.depot=p.id
			result.gap=distance
			result.powered=w.works.power(p.id)
	return result
