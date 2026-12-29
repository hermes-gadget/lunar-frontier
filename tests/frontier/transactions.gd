extends "res://tests/frontier/first_light.gd"
## Controlled accountancy and safety fixtures. The separate campaign replays
## build and deliver through normal controls without these stock grants.
var w:Node
var works:RefCounted
var foundation:Vector3
const Supply=preload("res://scripts/frontier/sim/supply.gd")

func capture(label:String):
	var loop:=RenderingServer.render_loop_enabled
	if images:RenderingServer.render_loop_enabled=true
	await super.capture(label)
	RenderingServer.render_loop_enabled=loop

func piece(kind:String,delta:=Vector3.ZERO,turn:=0)->Dictionary:
	return {"kind":kind,"pos":foundation+delta,"yaw":turn,"color":0}

func at(x:float,z:float)->void:
	var probe:=Vector3(x,0.,z)
	foundation=w.works.snap("deck",probe+Vector3.UP*w.geo.floor_at(probe+Vector3.UP*4.),0,false,0).pos
	w.actor.position=foundation+Vector3.BACK*13.

func current()->Array:
	return [w.next_id,works.snapshot().duplicate(true),w.net.snapshot(),w.pilot.cargo.duplicate(),
		w.caches.duplicate(true),works.history.duplicate(true),w.hab.vented,w.hab.revision]

func reject(parts:Array,links:Array,problem:String,remote:=0)->void:
	var before:=current()
	var err:String=works.place(parts,remote,links)
	verify(err.to_lower().contains(problem.to_lower()),"Reject %s · %s"%[problem,err])
	verify(before==current(),"No partial transaction · "+problem)

func lines()->void:
	at(42,15)
	var parts:=[piece("press"),piece("depot",Vector3.RIGHT*10.)]
	var belt:={"kind":"belt","a":0,"b":1,"tier":1,"filter":"frame","via":[]}
	var cable:={"kind":"power","a":1,"b":0,"tier":1,"filter":"","via":[]}
	var before:=current()
	var preview:Dictionary=works.proposal(parts,0,[belt,cable])
	if not verify(preview.error=="","Quote layout · "+preview.error):return
	verify(preview.paths.size()==2 and preview.costs==[{"plate":1},{"wire":1}],"Both runs priced before placing")
	verify(before==current(),"Quote has no simulation side effects")
	var bad:Dictionary=cable.duplicate()
	bad.a=5
	reject(parts,[bad],"terminals")
	reject(parts,[belt,belt],"already present")
	var broken:Dictionary=belt.duplicate()
	broken.via=[foundation+Vector3.DOWN*8.]
	reject(parts,[broken],"steep")
	w.pilot.cargo=preview.cost.duplicate()
	w.pilot.take("plate",1)
	reject(parts,[belt,cable],"Need")
	w.pilot.cargo=preview.cost.duplicate()
	var start:int=w.next_id
	if not verify(works.place(parts,0,[belt,cable])=="","Place complete layout"):return
	verify(w.pilot.cargo.is_empty(),"Exact debit")
	verify(w.net.links[start+2].path==preview.paths[0],"Installed path matches the projected path")
	var press:Dictionary=w.net.machines[start]
	verify(w.net.set_limit(start+1,"ore",60),"Set blueprint receiving limit")
	press.stock={"frame":3}
	press.batch={"ore":2}
	press.heat=68.
	press.priority=0
	verify(w.net.set_pace(start,75) and w.net.Rules.set_rule(press,50,true),"Protect the original press")
	press.hold_reason="heat"
	var line:Dictionary=w.net.links[start+2]
	line.priority=3
	line.packets=[{"item":"frame","sent":0.,"duration":4.}]
	var receiving:int=start+1
	var capped:Dictionary=w.net.machines[receiving]
	w.net.set_limit(receiving,"frame",1)
	var held:Dictionary=w.ops.depot_room(receiving,"frame",7)
	verify(held.free==239 and held.room==0 and held.arriving==1 and held.raise_to==8,"Reserve a travelling frame when proposing the new limit")
	verify(held.reason.contains("intake limit") and held.room==w.net.manual_space(receiving,"frame"),"Intake limit is distinct from a full building")
	w.net.set_limit(receiving,"frame",4)
	var partial:Dictionary=w.ops.depot_room(receiving,"frame",7)
	verify(partial.room==3 and partial.raise_to==0,"Offer a partial handover before editing the cap")
	capped.stock.ice=239
	var full:Dictionary=w.ops.depot_room(receiving,"frame",7)
	verify(full.room==0 and full.reason.contains("Depot full") and full.raise_to==0,"No limit change can overfill a depot")
	capped.stock.erase("ice")
	w.net.set_limit(receiving,"frame",-1)
	var initial:Dictionary=works.available(foundation)
	var planning:Dictionary=works.workshop_stock(foundation)
	verify(planning.buffers=={"frame":4} and planning.total.get("frame",0)==initial.get("frame",0)+4,"Count local machine outputs and incoming parcels once, exclude committed inputs")
	verify(planning.stores==initial and works.available(foundation)==initial,"Planning credit cannot fund a building")
	line.enabled=false
	verify(works.workshop_stock(foundation).buffers=={"frame":3},"A paused delivery is not incoming")
	line.enabled=true
	verify(works.workshop_stock(foundation+Vector3.BACK*80.).buffers.is_empty(),"Exclude remote buffers")
	var salvage:Dictionary=works.salvage_plan([start,start+1])
	verify(salvage.links.size()==2 and salvage.cost==preview.cost,"Shared links counted once")
	verify(salvage.stock=={"frame":4,"ore":2},"Stock, batch and in-flight cargo counted")
	verify(works.record([start,start+1])=="","Record design")
	verify(works.template_bill(0)==preview.cost and works.drawing(0).paths.size()==2,"Diagram and planner include every span")
	var twice:Dictionary=preview.cost.duplicate()
	Supply.add(twice,preview.cost)
	verify(works.target_items({"template":0,"n":2})==twice and works.template_bill(0)==preview.cost,"Count two copies without changing the cached estimate")
	var design:Dictionary=works.stamp(0,foundation,1)
	verify(design.parts[1].pos.is_equal_approx(foundation+Vector3.FORWARD*10.),"Rotate relative to anchor")
	verify(design.parts[1].limits=={"ore":60},"Blueprint preserves depot limits")
	w.net.set_limit(start+1,"ore",-1)
	verify(design.parts[1].limits=={"ore":60},"Live edits do not change the blueprint")
	verify(design.parts[0].recipe==press.recipe and not design.parts[0].has("stock"),"Only settings copied")
	verify(design.parts[0].power_floor==50 and design.parts[0].heat_watch and design.parts[0].pace==75,"Copy breaker settings and speed")
	verify(not design.parts[0].has("hold_reason") and not design.parts[0].has("heat"),"Leave transient thermal state behind")
	verify(design.links[0].priority==3,"Copy overflow priority")
	verify(design.links[0].filter=="frame" and not design.links[0].has("packets"),"Line filter retained without cargo")
	var mineral:Dictionary=w.geo.deposits.front().duplicate()
	w.pilot.pin=mineral
	verify(works.undo()=="" and works.sites.is_empty() and w.net.links.is_empty(),"Complete group undo")
	verify(w.pilot.pin==mineral,"Mineral pin survives an unrelated salvage")
	w.pilot.pin={}
	var expected:Dictionary=preview.cost.duplicate()
	Supply.add(expected,salvage.stock)
	verify(w.pilot.cargo==expected,"Exact group refund · "+str(w.pilot.cargo))
	verify(works.undo()!="" and w.pilot.cargo==expected,"Cannot refund twice")
	verify(works.record([start])!="","Stale selection handled")
	var broken_parts:Array=design.parts.duplicate(true)
	broken_parts[0].power_floor=44
	reject(broken_parts,design.links,"automatic load")
	broken_parts[0].power_floor=50
	broken_parts[0].pace=68
	reject(broken_parts,design.links,"drive speed")
	var broken_lines:Array=design.links.duplicate(true)
	broken_lines[0].priority=5
	reject(design.parts,broken_lines,"output priority")
	if not verify(works.place(design.parts,0,design.links)=="","Rebuild rotated blueprint"):return
	var repeated:Dictionary=w.net.machines[start+4]
	verify(repeated.heat_watch and repeated.power_floor==50 and repeated.pace==75 and repeated.hold_reason=="","Restore settings without copying the trip")
	verify(w.net.links[start+6].priority==3 and repeated.priority==0,"Restore grid and output priorities")
	w.net.Rules.set_rule(repeated,0,false)
	w.net.set_pace(start+4,100)
	verify(works.record([start+4])=="","Record a reconfigured copy")
	var clean:Dictionary=works.templates.back().parts[0]
	verify(not clean.has("power_floor") and not clean.has("pace"),"Never resurrect a removed controller when recopying")
	works.discard_template(works.templates.size()-1)
	verify(w.net.machines[start+4].stock.is_empty() and w.net.links[start+6].packets.is_empty(),"No stock duplication")
	verify(w.net.machines[start+4].priority==0,"Preserve load priority")
	verify(works.undo()=="","Undo rotated copy")

func storey()->void:
	at(-26.,-30.)
	var parts:=[piece("deck",Vector3.UP*4.),piece("wall",Vector3.FORWARD*4.),piece("deck")]
	var preview:Dictionary=works.proposal(parts)
	if not verify(preview.error=="","Upper deck is a valid first anchor · "+preview.error):return
	var start:int=w.next_id
	w.pilot.cargo=preview.cost.duplicate()
	if not verify(works.place(parts)=="","Install from top anchor"):return
	verify(works.record([start,start+1,start+2])=="","Top first recording")
	var at_grade:Vector3=works.anchor_at(1,foundation+Vector3.LEFT*16.,0,false)
	var base:Dictionary=works.stamp(1,at_grade,0).parts[2]
	verify(base.pos.y<at_grade.y-3.99 and w.hab.rooted(base),"Rest bottom deck on the Moon when the anchor is upstairs")
	w.pilot.checklist={"template":1,"n":2}
	verify(works.discard_template(0)=="" and w.pilot.checklist.template==0 and works.template_bill(0)==preview.cost,"Update tracked index and quote after deletion")
	verify(works.discard_template(0)=="" and w.pilot.checklist.is_empty(),"Untrack deleted plan")
	var before:=current()
	verify(works.salvage([start+1,start+2])!="" and before==current(),"Never leave an unsupported deck")
	w.actor.position=foundation+Vector3.UP*4.
	verify(works.undo().contains("occupants"),"Reject occupied structure")
	verify(before==current(),"Blocked undo leaves the first pieces and history intact")
	w.actor.position=foundation+Vector3.BACK*14.
	verify(works.undo()=="" and w.pilot.cargo==preview.cost,"Clear the site, retry the same undo")
	verify(w.works.sites.is_empty(),"Complete removal")

func remote_site()->void:
	at(22.,-25.)
	var stations:=[piece("mast"),piece("depot",Vector3.RIGHT*9),piece("depot",Vector3.RIGHT*27)]
	var first:int=w.next_id
	w.unlimited=true
	var error:String=works.place(stations)
	w.unlimited=false
	if not verify(error=="","Install mast and stores · "+error):return
	for id in range(first,first+3):w.net.machines[id].powered=true
	var kit:=[piece("deck",Vector3.RIGHT*17.)]
	w.actor.comfortable=true
	var charge:Dictionary=works.cards.deck.cost.duplicate()
	w.pilot.cargo=charge.duplicate()
	var far:Dictionary=w.net.machines[first+2]
	far.stock=charge.duplicate()
	reject(kit,[],"visited",first)
	w.pilot.visited[first]=true
	reject(kit,[],"Need",first)
	reject(kit+[piece("deck",Vector3.RIGHT*42)],[],"entire design",first)
	var depot:Dictionary=w.net.machines[first+1]
	depot.stock=charge.duplicate()
	depot.powered=false
	reject(kit,[],"powered",first)
	depot.powered=true
	verify(works.place(kit,first)=="","Remote placement with powered local stock")
	verify(depot.stock.is_empty() and w.pilot.cargo==charge and far.stock==charge,"Remote build uses only eligible stores")
	receipts(depot,far)

func receipts(desk:Dictionary,second:Dictionary)->void:
	w.sandbox=false
	var sheet=preload("res://scripts/frontier/ui/work_order.gd")
	w.career.era=1
	desk.stock={"frame":12}
	w.pilot.cargo={"tiles":8}
	w.actor.position=desk.pos+Vector3.BACK*13.1
	var stock:Dictionary=sheet.foundations_stock(w)
	verify(stock.tiles=="8 / 8 held" and stock.verb=="Mark" and not stock.ready,"No off-site depot credit")
	w.actor.position=desk.pos
	stock=sheet.foundations_stock(w)
	verify(stock.tiles=="8 / 8 here" and stock.verb=="Review" and stock.ready and w.career.deliveries.is_empty(),"Loaded at the desk does not mean shipped")
	w.career.deliveries={"tiles":4}
	w.pilot.cargo={"tiles":2}
	stock=sheet.foundations_stock(w)
	verify(stock.tiles=="2 / 4 here" and stock.status=="Partial" and not stock.done,"Only outstanding tiles count at the desk")
	w.career.deliveries.clear()
	w.career.era=4
	w.pilot.cargo={"controller":2,"shield":1}
	desk.stock={"controller":3}
	second.stock={"ore":5}
	w.actor.position=desk.pos+Vector3.BACK*13.1
	var offer:Dictionary=w.career.handover(w)
	verify(not offer.near and offer.giving.is_empty() and offer.available==w.pilot.cargo,"Remote manifest shows only carried goods")
	var before:=current()
	verify(w.career.deliver(w,desk.id).contains("closer") and current()==before,"Reject a remote handover")
	w.actor.position=desk.pos+Vector3.BACK*13.
	offer=w.career.handover(w)
	verify(offer.near and offer.giving=={"controller":4,"shield":1} and offer.missing=={"shield":1},"Correct partial receipt exactly at 13 m")
	var quoted:Dictionary=w.career.shipment(w,desk.id,[1],{"controller":1})
	verify(quoted.receipt.paid=={"controller":1} and quoted.receipt.lines==[{"id":desk.id,"parts":{"controller":1}}],"Quantity limit and pack exclusion apply together")
	verify(quoted.missing=={"controller":3,"shield":2} and current()==before,"Remainder accounts for excluded stock without spending")
	desk.stock.controller=0
	before=current()
	verify(w.career.deliver(w,desk.id,quoted).contains("Stock changed") and current()==before and w.career.deliveries.is_empty(),"Never substitute the pack after stock changes")
	desk.stock.controller=3
	quoted=w.career.shipment(w,desk.id)
	verify(w.career.deliver(w,desk.id,quoted).begins_with("Received"),"Accept requested partial stock")
	before=current()
	verify(w.career.deliver(w,desk.id,quoted).contains("Stock changed") and current()==before,"The same confirmation cannot charge twice")
	verify(w.pilot.cargo.is_empty() and desk.stock=={"controller":1} and second.stock=={"ore":5},"Take pack first and cap by outstanding")
	verify(w.career.handover(w).giving.is_empty() and w.career.outstanding()=={"shield":1},"Receipt cannot be charged twice")
	second.stock.shield=2
	verify(w.career.handover(w).giving=={"shield":1},"Second eligible depot can finish delivery")
	w.career.deliver(w,desk.id)
	verify(w.career.outstanding().is_empty() and second.stock.shield==1 and w.career.deliveries==w.career.demand(),"Exactly one finished order")

func exercise():
	await cold()
	seed(48211)
	if not await fresh(1):
		finish()
		return
	w=shell.world
	works=w.works
	w.pilot.load_limit=600.
	lines()
	storey()
	remote_site()
	finish()
