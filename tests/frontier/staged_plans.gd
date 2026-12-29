extends "res://tests/frontier/transactions.gd"
## Controlled construction transactions. Use real terrain, machinery,
## receipts and stable world IDs, with only the test stock supplied by hand.
const Manifest=preload("res://scripts/frontier/sim/manifest.gd")
const Service=preload("res://scripts/frontier/sim/section_service.gd")

# Record the tracing table's actual strokes at a scale below the machine
# artwork threshold. This runs headlessly without a rendering device.
class Drawing:
	var w:Node
	var context:Dictionary
	var strong:Font
	var points:=PackedVector2Array()
	func current()->Dictionary:return {}
	func draw_rect(_rect,_colour,_filled:=true,_width:=-1.):pass
	func copy(_at,_label,_size,_colour,_font,_align:=0.):pass
	func area(_rect,_id):pass
	func draw_circle(_at,_radius,_colour):pass
	func draw_line(a,b,_colour,width:=-1.,_smooth:=false):
		if width==4.:
			if points.is_empty():points.append(a)
			points.append(b)

func _drawing(plan:Dictionary,q:Dictionary,path:PackedVector3Array)->void:
	var plot:=Drawing.new()
	plot.w=w
	plot.context={"mode":"plan","selected":q.indices,"quote":q}
	# Simulate an older trace whose route no longer matches a paid or
	# currently quoted bypass. Keep the real saved plan untouched.
	var draft:=plan.duplicate(true)
	draft.paths[0]=PackedVector3Array([path[0],path[-1]])
	w.book.SitePlans._map(plot,draft,Rect2(0,0,260,180))
	verify(draft.paths[0].size()==2,"Drawing does not rewrite the stored trace")
	var points:=plot.points
	if not verify(points.size()==path.size(),"Draw every section of the priced bypass instead of a pivot chord"):return
	var zoom:float=(points[-1].x-points[0].x)/(path[-1].x-path[0].x)
	for i in path.size():
		var delta:=path[i]-path[0]
		verify(points[i].is_equal_approx(points[0]+Vector2(delta.x,delta.z)*zoom),"Drawing follows priced bend %d"%i)

func _reject(q:Dictionary,what:String)->void:
	var before:=current()
	var error:String=works.build_plan(q)
	verify(error!="" and current()==before,"No mutation · "+what+" · "+error)

func _reload()->void:
	var saved:Dictionary=w.snapshot().duplicate(true)
	verify(Manifest.valid(saved),"Valid mid-project world manifest")
	var bytes:=var_to_bytes(saved.construction)
	works.restore(bytes_to_var(bytes))
	verify(works.snapshot()==saved.construction,"Reload slot, placement and connection records")

func _overlapping_stores()->void:
	var stores:={1:{"frame":4,"wire":2},2:{"frame":4,"wire":4},3:{"frame":4,"wire":8}}
	var jobs:=[{"sources":[1,2],"cost":{"frame":4,"wire":2}},
		{"sources":[1,2,3],"cost":{"frame":4,"wire":2}},{"sources":[1],"cost":{"frame":3}}]
	var before:=stores.duplicate(true)
	var q:Dictionary=works.Staged._allocate(jobs,stores,{"frame":11,"wire":4})
	verify(not q.missing and stores==before,"Preview leaves all three stores untouched")
	verify(q.allocations.frame=={1:{0:1,2:3},2:{0:3,1:1},3:{1:3}},"Move three frame claims across pack, rover and depot for a pack-only job")
	verify(q.allocations.wire=={1:{0:2},2:{1:2}},"Independent wire draws keep pack and rover priority")
	# Stress the allocator separately from terrain and geometry. The last
	# eight pieces need claims held by the first eight, across 32 depots.
	stores={1:{"frame":16},2:{"frame":16}}
	for i in 32:stores[i+3]={"frame":128 if i<24 else 124,"wire":64}
	jobs.clear()
	for i in 1024:jobs.append({"sources":[1,2,3+i%32] if i<1016 else [1,2],"cost":{"frame":4}})
	for i in 2048:jobs.append({"sources":[1,2,3+i%32],"cost":{"wire":1}})
	var cost:={"frame":4096,"wire":2048}
	var start:=Time.get_ticks_usec()
	q=works.Staged._allocate(jobs,stores,cost)
	print("ALLOCATE ",jobs.size()," jobs   ",stores.size()," sources   ",(Time.get_ticks_usec()-start)*.001," ms   missing ",q.missing)
	verify(not q.missing and q.paid==cost and q.lines.size()==34,"All pieces and routes funded by their own reachable stores")
	# A shortage at one end cannot borrow an inaccessible surplus.
	stores[2].frame+=4
	stores[3].frame+=4
	stores[34].frame-=4
	q=works.Staged._allocate(jobs,stores,cost)
	verify(not q.missing,"Four spare frames in the rover cover the overlap")
	stores[34].frame-=36
	stores[3].frame+=36
	q=works.Staged._allocate(jobs,stores,cost)
	verify(q.missing=={"frame":36},"Keep isolated jobs short despite spare frames elsewhere")

func _load_floor_stores(first:int,edge:int)->bool:
	# Ordinary handovers of at most 12 frames per trip. The two central
	# plates in each half can only draw from the engineer's pack.
	for slot in [edge,edge+1,4,5]:
		var id:int=first+slot
		w.actor.warp(works.sites[id].pos+Vector3.BACK*5.+Vector3.UP*.3)
		for i in (2 if slot<4 else 1):
			var count:=12 if slot<4 else 8
			if not verify(w.pilot.retain("frame",count)==count and w.pilot.load_kg()<=135.,"Carry a depot load within the starting limit"):return false
			var message:String=w.ops.transfer(1,id,"frame",count)
			if not verify(not w.pilot.cargo,"Deliver the whole load · "+message):return false
	w.actor.warp(foundation+Vector3(12.,0.,-7.))
	return verify(w.pilot.retain("frame",8)==8 and w.pilot.load_kg()==64.,"Carry the final eight frames")

func _ordinary_floor()->bool:
	at(42.,-16.)
	foundation.y+=.8
	var grid:Array=w.hab.cell_range(piece("deck"),foundation+Vector3(40,0,40),"rectangle")
	for slab in grid:
		for point in w.hab.footings(slab):foundation.y=maxf(foundation.y,w.geo.height(point.x,point.z)+.25)
	for slab in grid:slab.pos.y=foundation.y
	w.actor.warp(foundation+Vector3(12.,0.,-7.))
	w.pilot.load_limit=w.pilot.MAX_KG
	w.pilot.cargo.clear()
	var depots:=[]
	for delta in [Vector3(-9,0,3),Vector3(-9,0,37),Vector3(49,0,3),Vector3(49,0,37),Vector3(20,0,-8),Vector3(20,0,48)]:
		var depot:=piece("depot",delta)
		depot.pos.y=w.geo.floor_at(depot.pos+Vector3.UP*4.)
		depots.append(depot)
	var first:int=w.next_id
	for key in works.cards.depot.cost:w.pilot.retain(key,6*works.cards.depot.cost[key])
	var error:String=works.place(depots)
	if not verify(not error and not w.pilot.cargo,"Pay six outside depots from an 84 kg load · "+error):return false
	if not _load_floor_stores(first,0):return false
	var direct:Dictionary=works.proposal(grid)
	var before:=current()
	if not verify(works.place(grid)!="" and before==current(),"No direct partial purchase at half stock"):return false
	var saved:Dictionary=works.stage(grid,[],0,0,"Working floor")
	if not verify(not saved.error,"Save the full working floor · "+saved.error):return false
	var id:int=saved.id
	var q:Dictionary=works.plan_quote(id,range(18))
	var middle:Dictionary=works.plan_quote(id,[14,15]+range(14)+[16,17])
	print("LIMIT ",w.pilot.load_limit," kg   anchor ",direct.receipt.missing,"   full ",saved.missing,"   west ",q.missing,"   centre first ",middle.missing)
	verify(saved.cost=={"frame":144} and saved.missing=={"frame":72},"Use every reachable frame for the 6 × 6 estimate")
	if not verify(not q.error and not middle.error and q.receipt.paid=={"frame":72},"Either selection order can pay the western half · "+q.error):return false
	var tampered:=q.duplicate(true)
	var carried:Dictionary=tampered.receipt.allocations.frame[1]
	if not verify(carried=={14:4,15:4},"Save the carried frames for both central plates"):return false
	carried.erase(14)
	carried[0]=4
	_reject(tampered,"Edited per-plate assignment with the same aggregate bill")
	var b=w.book
	before=current()
	b.open("outlines",{"mode":"plan","plan":id,"selected":range(18),"remote":0,"connect":true})
	b.choose(b.rows.find_custom(func(row):return row.id=="build"))
	b.accept()
	if not verify(b.context.get("armed")=="build","Review the funded section"):return false
	b.back()
	verify(not b.visible and before==current(),"Cancel without paying or occupying any plates")
	# Walk the last four frames out of range without changing total stock.
	w.actor.warp(works.sites[first].pos+Vector3.BACK*5.)
	w.ops.transfer(first,1,"frame",4)
	w.actor.warp(works.sites[first+2].pos+Vector3.BACK*5.)
	w.ops.transfer(1,first+2,"frame",4)
	verify(works.plan_quote(id,range(18)).missing=={"frame":4},"An out-of-range depot cannot replenish a missing supply")
	_reject(q,"A supply moved outside the selected section")
	w.ops.transfer(first+2,1,"frame",4)
	w.actor.warp(works.sites[first].pos+Vector3.BACK*5.)
	w.ops.transfer(1,first,"frame",4)
	w.actor.warp(foundation+Vector3(12.,0.,-7.))
	q=works.plan_quote(id,range(18))
	if not verify(not works.build_plan(q) and w.hab.pieces.size()==18 and not w.pilot.cargo,"Install the supplied half"):return false
	var paid:Dictionary=works.plans[id].built.duplicate()
	_reject(q,"Refuse a second payment for those 18 plates")
	if not verify(shell._save("quick",true),"Archive the half-built floor · "+shell.archive.error):return false
	if not verify(not works.discard_plan(id) and not works.plans and w.hab.pieces.size()==18,"Discard leaves the 18 paid plates"):return false
	await shell._load("quick")
	if not await settle():return false
	w=shell.world
	works=w.works
	if not verify(w.pilot.load_limit==135. and works.plans[id].built==paid and works.history.is_empty(),"Archive restores paid IDs and the starting pack without undo history"):return false
	q=works.plan_quote(id)
	if not verify(q.indices==range(18,36) and q.cost=={"frame":72} and q.missing==q.cost,"Only the unpaid half remains"):return false
	if not _load_floor_stores(first,2):return false
	q=works.plan_quote(id)
	print("RELOAD ",paid.size()," paid   remaining ",q.cost,"   sources ",q.receipt.lines)
	if not verify(not works.build_plan(q) and w.hab.pieces.size()==36 and not works.plans and not w.pilot.cargo,"Finish exactly 36 plates with ordinary carry limits · "+q.error):return false
	for slot in 6:verify(not w.net.machines[first+slot].stock,"All reachable depot stock spent exactly once")
	_reject(q,"No second payment on completion")
	return verify(not works.salvage(works.sites.keys()),"Clear the ordinary floor")

func _floor()->void:
	var initial_cases:Dictionary=w.caches.duplicate(true)
	at(42.,-16.)
	foundation.y+=.8
	w.actor.position=foundation+Vector3.FORWARD*7.
	var tile:=piece("deck")
	var grid:Array=w.hab.cell_range(tile,foundation+Vector3(40,0,40),"area")
	for slab in grid:
		for point in w.hab.footings(slab):foundation.y=maxf(foundation.y,w.geo.height(point.x,point.z)+.25)
	for slab in grid:slab.pos.y=foundation.y
	var first:int=w.next_id
	w.pilot.cargo={"frame":72}
	var plan:Dictionary=works.stage(grid,[],0,0,"East hall")
	print("FLOOR ",plan)
	if not verify(plan.error=="","Save 6 × 6 at half stock · "+plan.error):return
	var id:int=plan.id
	verify(w.next_id==first and w.pilot.cargo.frame==72 and w.hab.pieces.is_empty() and works.sites.is_empty(),"No live sites or reservation")
	grid[0].pos=Vector3.INF
	var q:Dictionary=works.plan_quote(id)
	verify(q.indices.size()==36 and q.cost=={"frame":144} and q.missing=={"frame":72},"Full quote and shortfall")
	_reject(q,"Half supplied floor")
	_reject(works.plan_quote(id,[0,0]),"Repeated slot")
	_reject(works.plan_quote(id,[36]),"Bad slot")
	q=works.plan_quote(id,range(18))
	var floor_test:Callable=w.hab.solid
	w.hab.solid=func(_pos:Vector3):return true
	_reject(q,"Ground raised under the planned floor")
	w.hab.solid=floor_test
	w.pilot.cargo.frame=71
	_reject(q,"Stale stock")
	w.pilot.cargo.frame=72
	w.actor.position=foundation+Vector3.LEFT*95.
	_reject(q,"Walked out of reach")
	w.actor.position=foundation+Vector3.FORWARD*7.
	var err:String=works.build_plan(q)
	if not verify(err=="","Place first 18 · "+err):return
	verify(w.pilot.cargo.is_empty() and works.plans[id].built.size()==18 and w.next_id==first+18,"Exact half payment")
	_reject(q,"Double submit")
	_reject(works.plan_quote(id,[2,20]),"Reselect a completed slot")
	_reload()
	q=works.plan_quote(id)
	verify(q.indices==range(18,36) and q.cost=={"frame":72} and q.missing==q.cost,"Only unpaid work remains")
	w.pilot.cargo=q.cost.duplicate()
	q=works.plan_quote(id)
	verify(works.build_plan(q)=="" and not works.plans and works.sites.size()==36 and not w.pilot.cargo,"Finish 36 decks once")
	_reject(q,"Duplicate completion")
	verify(works.undo()=="" and works.undo()=="" and not works.sites,"Two complete undo groups")
	var recovered:Dictionary=w.pilot.cargo.duplicate()
	for box in w.caches.values():
		if box.id in initial_cases:verify(box==initial_cases[box.id],"Landing supplies are untouched by construction")
		else:Supply.add(recovered,box.stock)
	verify(recovered=={"frame":144},"Distant refunds stay at their worksites")

func _mixed()->void:
	at(42,15)
	w.pilot.cargo={}
	var run:={"kind":"belt","a":0,"b":1,"filter":"frame","tier":1,"priority":3,"via":[]}
	var power:={"kind":"power","a":1,"b":0,"filter":"","tier":1,"via":[]}
	var press:=piece("press")
	press.recipe="press"
	press.start_runs=2
	var plant:=[press,piece("depot",Vector3.RIGHT*12.)]
	var normal:Dictionary=works.proposal(plant,0,[run,power])
	var saved:Dictionary=works.stage(plant,[run,power])
	if not verify(saved.error=="","Stage an unsupplied line · "+saved.error):return
	var id:int=saved.id
	var q:Dictionary=works.plan_quote(id)
	verify(q.paths==normal.paths and q.cost==normal.cost and q.cost==q.missing,"Matches ordinary layout pricing")
	var extension:=[piece("deck",Vector3.LEFT*12.)]
	var extra:Dictionary=works.stage(extension,[],0,id)
	if not verify(extra.error=="" and extra.id==id,"Append platform to machine layout · "+extra.error):return
	verify(not w.net.machines and not w.net.links and not w.hab.pieces,"No projected machines, jobs, power or pressure pieces")
	w.pilot.cargo=extra.cost.duplicate()
	q=works.plan_quote(id,[0])
	if not verify(works.build_plan(q)=="" and not w.net.links,"Install only press · "+q.error):return
	var start:int=works.plans[id].built[0]
	var m:Dictionary=w.net.machines[start]
	verify(m.jobs.size()==1 and m.jobs[0].remaining==2,"Planned work starts only after installation")
	m.stock={"ore":2}
	_reload()
	q=works.plan_quote(id,[1])
	verify(q.paths.size()==2 and q.receipt.lines.size()==1,"Quote terminal and both deferred lines")
	var wrong:=q.duplicate(true)
	wrong.routes[0].filter=""
	_reject(wrong,"Edited route")
	var err:String=works.build_plan(q)
	if not verify(err=="","Wire existing and new terminals · "+err):return
	var linked:Dictionary=works.plans[id]
	var belt:Dictionary=w.net.links[linked.wired[0]]
	verify(belt.a==start and belt.b==linked.built[1] and belt.priority==3 and belt.filter=="frame","Correct endpoint IDs and filter")
	verify(is_same(m,w.net.machines[start]) and m.stock=={"ore":2} and m.jobs.size()==1,"Never replace the live press")
	_reload()
	var last:Dictionary=works.plan_quote(id)
	verify(last.cost==works.cards.deck.cost and last.routes.is_empty(),"Already paid connections omitted")
	verify(works.discard_plan(id)=="" and w.net.links.size()==2 and works.sites.size()==2,"Cancel remaining work only")
	_reject(last,"Cancelled selection")
	verify(works.undo()=="" and works.undo()=="" and not works.sites and not w.net.links,"Undo after cancellation")

func _support()->void:
	at(-26.,-30.)
	var deck:=piece("deck")
	var wall:=piece("wall",Vector3.FORWARD*4.)
	var high:=piece("deck",Vector3.UP*4.)
	var saved:Dictionary=works.stage([deck])
	if not verify(saved.error=="","Stage the base"):return
	var id:int=saved.id
	var more:Dictionary=works.stage([wall,high],[],0,id)
	if not verify(more.error=="","Extend with the next floor · "+more.error):return
	w.pilot.cargo=more.cost.duplicate()
	_reject(works.plan_quote(id,[2]),"Unbuilt walls cannot support a platform")
	verify(works.check(wall).contains("support"),"No substitute for real construction")
	var q:Dictionary=works.plan_quote(id,[0])
	var prior:=current()
	verify(works.stage([deck],[],0,id).error!="" and current()==prior,"Cannot append a duplicate")
	verify(works.place([deck])=="","A ghost does not obstruct real placement")
	_reject(q,"Real site took priority")
	_reject(works.plan_quote(id,[0]),"Still blocked")
	verify(works.undo()=="","Clear blocking piece")
	q=works.plan_quote(id,[0,1])
	if not verify(works.build_plan(q)=="","Only ground and wall"):return
	verify(works.undo()=="" and not works.plans[id].built,"Undo reopens the refunded slots")
	_reject(works.plan_quote(id,[2]),"Cannot use refunded support")
	verify(works.discard_plan(id)=="" and w.pilot.cargo==more.cost,"Discard leaves supplies intact")

func _routes()->void:
	at(42,15)
	var saved:Dictionary=works.stage([piece("deck",Vector3.LEFT*12.)])
	if not verify(saved.error=="","Start a mixed plan"):return
	var id:int=saved.id
	var run:={"kind":"belt","a":0,"b":1,"filter":"frame","tier":1,"via":[]}
	var power:={"kind":"power","a":2,"b":1,"filter":"","tier":1,"via":[]}
	var add:Dictionary=works.stage([piece("press"),piece("depot",Vector3.RIGHT*12.)],[run],0,id)
	if not verify(add.error=="" and works.plans[id].links[0].a==1,"Rebase appended blueprint terminals"):return
	add=works.stage([],[power],0,id)
	if not verify(add.error=="","Extend with a new internal connection"):return
	w.pilot.cargo=add.cost.duplicate()
	var q:Dictionary=works.plan_quote(id,[],0,false)
	if not verify(works.build_plan(q)=="" and not w.net.links,"Defer all routes"):return
	_reload()
	var broken:Dictionary=w.snapshot().duplicate(true)
	broken.construction.plans[id].links[0].a=444
	verify(not Manifest.valid(broken),"Reject invalid endpoint")
	broken=w.snapshot().duplicate(true)
	broken.construction.plans[id].parts[0].pos=Vector3.INF
	verify(not Manifest.valid(broken),"Reject invalid positions")
	broken=w.snapshot().duplicate(true)
	broken.construction.plans[id].built[2]=broken.construction.plans[id].built[1]
	verify(not Manifest.valid(broken),"Reject duplicate live ownership")
	broken=w.snapshot().duplicate(true)
	broken.construction.erase("plans")
	broken.construction.erase("next_plan")
	verify(Manifest.valid(broken),"Legacy manifest without plans")
	var latest:Dictionary=works.snapshot()
	works.restore(broken.construction)
	verify(works.plans.is_empty() and works.next_plan==1,"Empty defaults when migrating existing works")
	works.restore(latest)
	q=works.plan_quote(id)
	if not verify(q.parts.is_empty() and q.routes.size()==2 and q.cost==w.pilot.cargo,"Only cables and belts remain · "+q.error):return
	verify(works.build_plan(q)=="" and not works.plans and not w.pilot.cargo and w.net.links.size()==2,"Finish routes without rebuilding")
	verify(works.undo()=="" and works.undo()=="" and not works.sites,"Undo deferred routes and machines")

func _future_depot()->void:
	at(42.,15.)
	var parts:=[piece("press"),piece("depot",Vector3.RIGHT*24.),piece("depot",Vector3.RIGHT*12.)]
	var run:={"kind":"belt","a":0,"b":1,"filter":"frame","tier":1,"via":[]}
	var saved:Dictionary=works.stage(parts,[run])
	if not verify(not saved.error,"Save a route around the middle depot · "+saved.error):return
	var id:int=saved.id
	w.pilot.cargo=saved.cost.duplicate()
	var full:Dictionary=works.plan_quote(id)
	var pair:Dictionary=works.plan_quote(id,[0,1])
	var obstacle:AABB=works.box(parts[2]).grow(works.Routing.clearance("belt"))
	verify(not full.error and not works.Routing.cuts(obstacle,full.paths[0]),"Full belt bypasses the middle depot")
	if not verify(not pair.error and pair.paths==full.paths and pair.costs==full.costs,"Paying for the ends first keeps the planned bypass"):
		works.discard_plan(id)
		return
	_drawing(works.plans[id],pair,pair.paths[0])
	var first:int=w.next_id
	if not verify(works.build_plan(pair)=="" and works.sites.size()==2 and w.net.machines.size()==2,"Only selected terminals installed"):return
	verify(not works.Routing.cuts(obstacle,w.net.links[first+2].path),"Paid belt avoids deferred machine")
	_reload()
	var rest:Dictionary=works.plan_quote(id)
	_drawing(works.plans[id],rest,w.net.links[first+2].path)
	if not verify(rest.error=="" and rest.indices==[2] and rest.routes.is_empty(),"Finish the open slot without rebuying its neighbours · "+rest.error):return
	verify(works.build_plan(rest)=="" and w.pilot.cargo.is_empty(),"Exact original bill for both sections")
	verify(works.salvage([first,first+1,first+3])=="" and w.net.links.is_empty(),"Clear staged bypass")

func _committed_wire()->void:
	at(42.,15.)
	var pair:=[piece("depot"),piece("assembler",Vector3.RIGHT*12.)]
	var run:={"kind":"belt","a":0,"b":1,"filter":"wire","tier":1,"via":[]}
	var depot:int=w.next_id
	w.pilot.cargo=works.proposal(pair,0,[run]).cost.duplicate()
	if not verify(not works.place(pair,0,[run]),"Install the wire supply line"):return
	var store:Dictionary=w.net.machines[depot]
	store.enabled=false
	store.stock={"wire":4}
	w.pilot.cargo={"frame":1,"glass":1}
	var saved:Dictionary=works.stage([piece("solar",Vector3.FORWARD*12.)])
	if not verify(not saved.error and not saved.missing,"Solar frame and glass in pack, wire at the depot"):return
	if not verify(not w.net.enqueue(depot+1,"coil",1,w.era(),true),"Queue one field coil"):return
	var prior:Dictionary=works.plan_quote(saved.id)
	store.stock.wire=2
	var b=w.book
	b.open("outlines",{"mode":"plan","plan":saved.id,"selected":[],"remote":0,"connect":true})
	var offer:Dictionary=b.context.quote
	verify(prior.receipt==offer.receipt and prior.revisions==offer.revisions,"Only the surplus left for the queue has changed")
	verify(not prior.shared_parts and offer.shared_parts==w.work._budget.inspect(w.net,offer.receipt),"Use the same queue forecast as direct placement")
	b.invoke("bill",false)
	verify(b.page=="change" and str(b.context.summary).contains("Queued") and str(b.context.summary).contains("2 ×"),"The materials review warns about the two committed wires")
	b.back()
	b.invoke("build",false)
	verify(b.message.contains("Queued") and b.message.contains("2 ×"),"Warn again before confirming the diversion")
	b.close()
	var before:=current()
	if not verify(works.build_plan(prior)!="" and before==current(),"An old clean quote cannot silently spend newly committed stock"):
		works.salvage(works.sites.keys())
		return
	verify(not works.build_plan(offer) and not store.stock and not w.pilot.cargo,"The informed player can choose to spend the shared wire")
	verify(w.net.machines[depot+1].jobs.size()==1,"Keep the original job queued")
	verify(not works.salvage(works.sites.keys()),"Clear the wire fixture")

func _named_bypass()->void:
	at(42.,15.)
	var far:=piece("depot",Vector3.RIGHT*24.)
	w.pilot.cargo=works.cards.depot.cost.duplicate()
	var target:int=w.next_id
	if not verify(works.place([far])=="","External depot before the plan"):return
	var press:=piece("press")
	press.services=[{"name":"Frame store","kind":"belt","tier":1,"out":true,"filter":"frame","priority":2}]
	var middle:=piece("depot",Vector3.RIGHT*12.)
	var saved:Dictionary=works.stage([press,middle])
	if not verify(not saved.error,"Plan a named outlet and a deferred store"):return
	w.pilot.cargo=saved.cost.duplicate()
	Supply.add(w.pilot.cargo,{"plate":1})
	var first:int=w.next_id
	if not verify(works.build_plan(works.plan_quote(saved.id,[0]))=="","Install just the press"):return
	var ordinary:={"kind":"belt","a":first,"b":target,"filter":"frame","tier":1,"via":[]}
	verify(works.validate_wire(ordinary)=="" and ordinary.via.is_empty(),"Unbuilt pieces do not obstruct ordinary world construction")
	var q:Dictionary=Service.connect_quote(w,[first],{"%d/0"%first:target})
	var bounds:AABB=works.box(middle).grow(works.Routing.clearance("belt"))
	if not verify(not q.error and not works.Routing.cuts(bounds,q.routes[0].path),"The plan's named outlet clears its unpaid store"):return
	verify(Service.connect_selected(w,q)=="","Accept named bypass")
	verify(works.build_plan(works.plan_quote(saved.id))=="" and not w.pilot.cargo,"Connect first, then finish the remaining store")
	verify(works.salvage(works.sites.keys())=="" and not w.net.links,"Clear named bypass")

func _shallow_ice()->void:
	for deposit in w.geo.deposits:
		if deposit.kind!="frost":continue
		w.actor.position=deposit.pos+Vector3.BACK*6.
		var site:Dictionary=works.snap("oxy_station",deposit.pos,0,false,0)
		var direct:Dictionary=works.proposal([site])
		if direct.error:continue
		w.pilot.cargo={}
		var saved:Dictionary=works.stage([site])
		if not verify(saved.error=="","Save a valid shallow-ice outline · "+saved.error):return
		verify(saved.missing==direct.cost and works.proposal([site]).error=="","Unbuilt station neither funds nor occupies its deposit")
		_reload()
		var malformed:Dictionary=w.snapshot().duplicate(true)
		malformed.construction.plans[saved.id].parts[0].ore="ice"
		verify(not Manifest.valid(malformed),"Reject an industrial ore on an oxygen probe")
		var moved:Dictionary=site.duplicate()
		moved.pos+=Vector3.RIGHT
		verify(works.stage([moved]).error!="","A stored probe still needs its original patch")
		w.pilot.cargo=saved.cost.duplicate()
		var order:Dictionary=works.plan_quote(saved.id)
		verify(not order.error and works.build_plan(order)=="" and w.pilot.cargo.is_empty(),"Build and pay for the station once")
		verify(works.proposal([site]).error.contains("already"),"Built probe owns its patch")
		verify(works.undo()=="","Remove the staged station")
		var previous:int=w.career.era
		w.sandbox=false
		w.career.era=1
		var cabin:Dictionary=works.snap("hearth",site.pos+Vector3.RIGHT*24.,0,false,0)
		var water:={"kind":"pipe","a":0,"b":1,"tier":1,"via":[],"filter":"water"}
		var pair:Dictionary=works.stage([site,cabin],[water])
		if verify(not pair.error,"Plan the water hose before the cabin is built · "+pair.error):
			w.pilot.cargo=pair.cost.duplicate()
			var q:Dictionary=works.plan_quote(pair.id)
			verify(not q.error and q.routes[0].filter=="water" and q.costs[0].has("cable"),"First-tier connection quotes a water hose")
			var station:int=w.next_id
			var issue:String=works.build_plan(q)
			if verify(not issue,"Install the paired field utilities · "+issue):
				var hose:Dictionary=w.net.links.get(station+2,{})
				verify(hose.get("kind")=="pipe" and hose.a==station and hose.b==station+1 and hose.filter=="water","The paid hose joins the two real water ports")
				verify(w.pilot.cargo.is_empty() and not pair.id in works.plans,"Utility bill consumed once")
				_reject(q,"Cannot repurchase the installed water hose")
				verify(works.undo()=="" and not w.net.links.has(station+2),"Recover the utility group with the paid hose")
		w.career.era=previous
		w.sandbox=true
		return
	verify(false,"Find an accessible frost patch")

func _record_plant()->bool:
	at(42.,15.)
	var parts:=[piece("smelter"),piece("tank",Vector3.LEFT*9.),piece("heat_exchanger",Vector3.RIGHT*9.),
		piece("depot",Vector3(9.,0.,9.)),piece("battery",Vector3(-9.,0.,9.))]
	var start:int=w.next_id
	var ids:=range(start,start+parts.size())
	var q:Dictionary=works.proposal(parts)
	if not verify(q.error=="","Plant fixture · "+q.error):return false
	w.pilot.cargo=q.cost.duplicate()
	if not verify(works.place(parts)=="" and not w.pilot.cargo,"Buy plain plant"):return false
	var m:Dictionary=w.net.machines[start]
	verify(not m.has("jacket") and not m.has("sieve"),"Plain equipment remains unfitted")
	if not verify(w.net.set_jacket(start,true,8) and w.net.set_sieve(start,true,8),"Install both fittings"):return false
	w.pilot.cargo={"tube":10,"wire":10,"plate":10,"cable":10}
	for route in [["pipe",1,0,"water"],["pipe",0,2,"warm_water"],["belt",0,3,"mineral_fines"]]:
		var issue:String=works.connect_line({"kind":route[0],"a":ids[route[1]],"b":ids[route[2]],
			"tier":1,"filter":route[3],"priority":3,"via":[]})
		if not verify(issue=="","Paid "+route[3]+" route · "+issue):return false
	w.net.machines[start+4].charge=.75
	verify(w.net.enqueue(start,m.recipe,2,8,true)=="","Queue real cycles on the source only")
	m.stock={"water":1,"warm_water":1,"mineral_fines":1}
	m.water_kj=11.
	m.batch=w.net.recipes[m.recipe].inputs.duplicate()
	m.progress=.4
	m.heat=65.
	m.fines=.4
	m.jacket.merge({"seconds":4.,"heat":10.,"total":30.,"returned":1,"flow":2.},true)
	var review:={}
	if not verify(works.copy_preview(ids,review)=="" and works.record(ids,review)=="","Record live fittings"):return false
	verify(w.net.set_jacket(start,false,8) and w.net.set_sieve(start,false,8),"Stop both fitted drives")
	verify(works.record(ids,review)!="","Switch edits invalidate the reviewed design")
	if not verify(works.record(ids)=="" and works.record([start],{},{0:"Feed",1:"Return",2:"Fines"})=="","Record stopped plant and named services"):return false
	return verify(works.salvage(ids)=="" and not w.net.links,"Clear the original plant")

func _old_fittings(index:int)->void:
	var saved:Dictionary=w.snapshot().duplicate(true)
	var library:Array=saved.construction.templates
	library[index].parts[0].jacket_enabled={"enabled":true,"total":200.}
	verify(not Manifest.valid(saved),"Reject live thermal state in library settings")
	for i in [index,index+2]:
		library[i].parts[0].erase("jacket_enabled")
		library[i].parts[0].erase("sieve_enabled")
	verify(Manifest.valid(saved),"Earlier library without fitting switches still loads")
	var current_store:Dictionary=works.snapshot().duplicate(true)
	works.restore(saved.construction)
	for i in [index,index+2]:
		var recovered:Dictionary=works.stamp(i,foundation,0).parts[0]
		verify(is_same(recovered.get("jacket_enabled"),false) and is_same(recovered.get("sieve_enabled"),false),
			"Recover only stopped fittings from older filtered routes or service ports")
		verify(not library[i].parts[0].has("jacket_enabled"),"Stamp cannot alter old records")
	library[index].links[0].a=500
	var stale:Dictionary=works.stamp(index,foundation,0)
	reject(stale.parts,stale.links,"terminals")
	var single:Dictionary=library[index+2]
	single.outside.resize(1)
	verify(is_same(works.stamp(index+2,foundation,0).parts[0].get("jacket_enabled"),false),"Recover a jacket from a dedicated inlet")
	single.parts[0].kind="electrolyser"
	single.parts[0].recipe="electrolyser"
	verify(not works.stamp(index+2,foundation,0).parts[0].has("jacket_enabled"),"A native water inlet implies no jacket")
	works.restore(current_store)

func _patch_plant(index:int,base:int)->void:
	var kit:Dictionary=works.stamp(index,foundation,0)
	var plan:Dictionary=works.stage(kit.parts)
	if not verify(plan.error=="" and plan.cost==works.cards.smelter.cost,"Unconnected services cost no pipe · "+plan.error):return
	_reload()
	var old:Dictionary=works.snapshot().duplicate(true)
	old.plans[plan.id].parts[0].erase("jacket_enabled")
	old.plans[plan.id].parts[0].erase("sieve_enabled")
	works.restore(old)
	w.pilot.cargo=plan.cost.duplicate()
	var id:int=w.next_id
	if not verify(works.build_plan(works.plan_quote(plan.id))=="" and not w.net.links,"Install only the furnace"):return
	var ids:=[id]
	var ports:=Service.ports(w,ids)
	if not verify(ports.size()==3,"Reload all three service descriptors"):return
	var choices:={}
	for i in 3:
		var key:="%d/%d"%[id,i]
		var socket:Dictionary=ports[key]
		var target:=base+i+1
		verify(socket.name==["Feed","Return","Fines"][i] and Service.candidates(w,ids,socket,0).any(
			func(candidate):return candidate.target==target),"Select an external terminal for "+socket.name)
		choices[key]=target
	var q:=Service.connect_quote(w,ids,choices)
	if not verify(q.error=="" and q.routes.size()==3 and q.cost,"Requote stopped connections · "+q.error):return
	w.pilot.cargo=q.cost.duplicate()
	q=Service.connect_quote(w,ids,choices)
	w.pilot.cargo={}
	var before:=current()
	verify(Service.connect_selected(w,q)!="" and current()==before,"Rejected service payment leaves the plant untouched")
	w.pilot.cargo=q.cost.duplicate()
	verify(Service.connect_selected(w,q)=="" and w.net.links.size()==3 and not w.pilot.cargo,"Connect and pay only once")
	before=current()
	verify(Service.connect_selected(w,q)!="" and current()==before,"No repeated service charge")
	verify(w.net.available_space(id,"water")==0,"Fitted but stopped pump cannot receive water")
	verify(works.salvage([id,base+1,base+2,base+3,base+4])=="","Clear connected plant")

func _fittings()->void:
	var index:int=works.templates.size()
	if not _record_plant():return
	_reload()
	_old_fittings(index)
	var active:Dictionary=works.stamp(index,foundation,0)
	var stopped:Dictionary=works.stamp(index+1,foundation,0)
	var cost:Dictionary=works.template_bill(index)
	verify(cost==works.template_bill(index+1) and works.drawing(index).paths.size()==3,"Price every route in either switch position")
	var bad:Dictionary=active.parts[0].duplicate(true)
	bad.jacket_enabled={"heat":48.}
	reject([bad],[],"jacket")
	verify(works.stage([bad]).error!="","Reject stored heat in place of a switch")
	var wrong:=piece("depot")
	wrong.sieve_enabled=true
	reject([wrong],[],"tray")
	var previous:int=w.career.era
	w.sandbox=false
	w.career.era=2
	reject([active.parts[0]],[],"jacket")
	var tray:Dictionary=stopped.parts[0].duplicate()
	tray.erase("jacket_enabled")
	reject([tray],[],"tray")
	w.career.era=5
	var locked:Dictionary=active.parts[0].duplicate()
	locked.recipe="fluxed_nickel"
	reject([locked],[],"Research")
	w.career.era=previous
	w.sandbox=true
	w.pilot.cargo=cost.duplicate()
	var first:int=w.next_id
	var error:String=works.place(active.parts,0,active.links)
	if not verify(error=="" and not w.pilot.cargo and w.net.links.size()==3,"Rebuild three paid routes · "+error):return
	var m:Dictionary=w.net.machines[first]
	if not verify(m.has("jacket") and m.jacket.enabled and m.get("sieve",false),"Restore active fittings"):return
	verify(not m.jobs and not m.limited and w.net.machines[first+4].charge==0.,"No production orders or battery charge copied")
	verify(m.jacket=={"enabled":true,"seconds":0.,"heat":0.,"total":0.,"flow":0.,"returned":0} and not m.has("water_kj")
		and not m.has("fines") and not m.stock and not m.batch and m.heat==20. and m.progress==0.,"No heat, water, output or progress copied")
	w.net.set_jacket(first,false,8)
	var recopy:={}
	verify(works.copy_preview([first],recopy)=="" and not recopy.parts[0].jacket_enabled and recopy.parts[0].sieve_enabled
		and works.stamp(index,foundation,0).parts[0].jacket_enabled,"Recopy reads live switches without editing the template")
	if not verify(works.salvage([first])=="" and not w.net.links,"Free the centre and its services"):return
	_patch_plant(index+2,first)
	var plan:Dictionary=works.stage(stopped.parts,stopped.links)
	if not verify(plan.error=="" and plan.cost==cost,"Stage stopped plant and deferred connections · "+plan.error):return
	w.pilot.cargo=cost.duplicate()
	var broken:Dictionary=w.snapshot().duplicate(true)
	broken.construction.plans[plan.id].parts[0].sieve_enabled=1
	verify(not Manifest.valid(broken),"Staged switch must be a boolean")
	var q:Dictionary=works.plan_quote(plan.id,[0])
	q.parts[0].jacket_enabled=true
	_reject(q,"Switch changed after review")
	var id:int=w.next_id
	if not verify(works.build_plan(works.plan_quote(plan.id,[0]))=="","Pay for stopped furnace"):return
	_reload()
	verify(w.net.restore(w.net.snapshot(),works.sites),"Reload industrial settings at mid-build")
	m=w.net.machines[id]
	verify(m.has("jacket") and not m.jacket.enabled and m.has("sieve") and not m.sieve,"Both stopped fittings survive reload")
	q=works.plan_quote(plan.id)
	verify(q.routes.size()==3 and works.build_plan(q)=="" and not w.pilot.cargo and w.net.links.size()==3,"Defer all three physical connections and settle the balance")
	verify(works.salvage(range(id,id+5))=="" and w.pilot.cargo==cost,"Refund exactly the installed parts and lines")
	var repeat:Dictionary=works.stamp(index,foundation,2)
	id=w.next_id
	error=works.place(repeat.parts,0,repeat.links)
	if not verify(error=="" and not w.pilot.cargo,"Spend the refund on a rotated repeat · "+error):return
	m=w.net.machines[id]
	verify(m.jacket.enabled and m.sieve and not m.stock and not m.progress,"Repeat restores independent active controls")
	verify(works.undo()=="" and w.pilot.cargo==cost and not w.net.links,"One undo returns one repeat")

func _remote()->void:
	at(22.,-25.)
	var id:int=w.next_id
	w.unlimited=true
	var issue:String=works.place([piece("mast"),piece("depot",Vector3.RIGHT*9),piece("depot",Vector3.RIGHT*27)])
	w.unlimited=false
	if not verify(issue=="","Relay · "+issue):return
	for uid in range(id,id+3):w.net.machines[uid].powered=true
	var near:Dictionary=w.net.machines[id+1]
	var far:Dictionary=w.net.machines[id+2]
	var kit:=[piece("deck",Vector3.RIGHT*17.)]
	w.actor.comfortable=true
	var cost:Dictionary=works.cards.deck.cost.duplicate()
	w.pilot.cargo=cost.duplicate()
	far.stock=cost.duplicate()
	w.actor.position=foundation+Vector3.LEFT*200.
	verify(works.stage(kit,[],id).error.contains("visited"),"Unvisited mast")
	w.pilot.visited[id]=true
	verify(works.stage([piece("deck",Vector3.RIGHT*42.)],[],id).error!="","Remote boundary")
	var plan:Dictionary=works.stage(kit,[],id)
	if not verify(plan.error=="" and plan.missing==cost,"Remote blueprint ignores pack and unlinked depot · "+plan.error):return
	_reject(works.plan_quote(plan.id),"Cannot spend carried frames from home")
	near.stock=cost.duplicate()
	var q:Dictionary=works.plan_quote(plan.id,[],id)
	near.powered=false
	_reject(q,"Depot offline")
	near.powered=true
	w.net.machines[id].powered=false
	_reject(q,"Mast offline")
	w.net.machines[id].powered=true
	w.actor.comfortable=false
	_reject(q,"Post no longer breathable")
	w.actor.comfortable=true
	if not verify(works.build_plan(q)=="","Remote section · "+q.error):return
	verify(near.stock.is_empty() and far.stock==cost and w.pilot.cargo==cost,"Only linked local depot paid")

func exercise():
	await cold()
	seed(48211)
	if not await fresh(1):finish();return
	w=shell.world
	works=w.works
	_overlapping_stores()
	if not await _ordinary_floor():finish();return
	w.pilot.load_limit=1500.
	_floor()
	_mixed()
	_support()
	_routes()
	_future_depot()
	_committed_wire()
	_named_bypass()
	_shallow_ice()
	_fittings()
	_remote()
	finish()
