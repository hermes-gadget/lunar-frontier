extends "res://tests/frontier/transactions.gd"
## Controlled construction transactions. Use real terrain, machinery,
## receipts and stable world IDs, with only the test stock supplied by hand.
const Manifest=preload("res://scripts/frontier/sim/manifest.gd")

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
	w.pilot.load_limit=1500.
	_floor()
	_mixed()
	_support()
	_routes()
	_remote()
	finish()
