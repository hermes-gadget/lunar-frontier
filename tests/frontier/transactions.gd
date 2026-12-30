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

func local_reach(depot_id:int)->void:
	# Build quotes parts at your feet. An anchor can leave that radius
	# even when you have not moved. Do not count a neighbouring press.
	var depot:Dictionary=w.net.machines[depot_id]
	var saved:Dictionary=depot.stock
	var bag:Dictionary=w.pilot.cargo
	depot.stock={"frame":18}
	w.pilot.cargo=works.cards.smelter.cost.duplicate()
	w.pilot.cargo.erase("frame")
	var inside:=[piece("smelter",Vector3.LEFT*12.)]
	var outside:=[piece("smelter",Vector3.LEFT*12.5)]
	verify(works.available(w.actor.position).get("frame")==18,"Build counts all local frames")
	var before:=current()
	var near:Dictionary=works.proposal(inside)
	var far:Dictionary=works.proposal(outside)
	if verify(not near.error and not far.error,"Either anchor fits · "+near.error+far.error):
		verify(near.receipt.missing.is_empty() and not near.has("supply_label"),"At 22 m use the depot without a warning")
		verify(far.receipt.missing=={"frame":3},"At 22.5 m exclude the depot")
		var source:="Depot %03d"%depot_id
		verify(far.get("supply_label","")==source+" beyond 22 m","Identify the source that just left reach")
		var failure:String=works.place(outside)
		verify(source in failure and "22 m" in failure and "3" in failure,"Keep item count, range and source on failed placement")
		verify(before==current(),"A range hint cannot spend or reserve cargo")
	depot.stock={"frame":1}
	w.pilot.cargo.frame=1
	var partial:Dictionary=works.proposal(outside)
	verify(partial.receipt.missing=={"frame":2} and partial.supply_label in partial.shortage,"A distant partial supplier does not promise to cover the deficit")
	verify(works.proposal(inside).receipt.missing=={"frame":1},"One nearby part plus one carried part leave one frame due")
	w.pilot.cargo.erase("frame")
	depot.stock={"wire":6}
	var unrelated:Dictionary=works.proposal(outside)
	verify(not unrelated.has("supply_label"),"Do not point to a depot without the missing part")
	depot.stock=saved
	w.pilot.cargo=bag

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
	local_reach(start+1)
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

func _parcel_removal(name:String,arrive:bool)->void:
	var first:int=w.next_id
	var receiver:=first+1
	var belt:=first+3
	var station:=name!="Network line"
	var field:=name=="Field"
	var target:=receiver if station else belt
	var parts:=[piece("depot"),piece("depot",Vector3.RIGHT*15.),piece("battery",Vector3.LEFT*10.)]
	var routes:=[{"kind":"belt","a":0,"b":1,"tier":1,"filter":"frame","via":[]},
		{"kind":"power","a":2,"b":0,"tier":1,"filter":"","via":[]}]
	var price:Dictionary=works.proposal(parts,0,routes)
	w.pilot.cargo=price.cost.duplicate()
	if not verify(not works.place(parts,0,routes),"Build the running belt · "+price.error):return
	w.net.machines[first+2].charge=w.net.Grid.STORAGE.battery[3]
	w.net.machines[first].stock={"frame":1}
	var line:Dictionary=w.net.links[belt]
	for i in 12:
		w.net.step(.5,0.)
		if line.packets:break
	if not verify(line.packets.size()==1,"Dispatch a real frame · "+line.status):return
	var b=w.book
	var quote:Dictionary=works.salvage_plan([target])
	var before:=current()
	if field:
		if not verify(b.Change.open_remove(w,[target]) and b.current().id=="cancel","Field review starts on Cancel"):return
		b.move_focus(Vector2i.RIGHT)
	else:
		w.inspect(receiver)
		b.change_tab(2 if station else 1)
		if not station:
			b.choose(b.rows.find_custom(func(row):return row.id=="line/"+str(belt)))
			b.accept()
			if not verify(b.page=="line" and b.subject()==belt,"Network opens the receiving line"):return
		b.choose(b.rows.find_custom(func(row):return row.id=="remove"))
		b.accept()
	verify(b.visible and current()==before,name+" · review leaves the equipment and parcel alone")
	var text:String=str(b.context.summary) if field else b.current().get("description","")
	verify(text.contains("In transit") and text.contains(w.goods({"frame":1})) and text.contains(w.goods(quote.cost)),name+" · itemise the frame and the paid parts")
	var sent:float=line.packets[0].sent
	w.net.step(line.transit+1. if arrive else 1.,0.)
	print("SALVAGE ",name,"  elapsed ",w.net.clock-sent," / ",line.transit," s   in transit ",line.packets.size(),"   received ",line.delivered)
	var fresh_quote:Dictionary=works.salvage_plan([target])
	if arrive:
		verify(line.delivered==1 and not line.packets and w.net.machines[receiver].stock=={"frame":1},"The parcel arrived while reading")
		if station:verify(fresh_quote.stock==quote.stock and fresh_quote!=quote,"Depot now owns the same single frame")
		before=current()
		b.accept()
		if not verify(current()==before and b.visible and b.message.contains("changed"),name+" · an arrival needs a fresh review"):return
		text=str(b.context.summary) if field else b.current().description
		verify(not text.contains("In transit") and text.contains(w.goods({"frame":1}))==station,name+" · only the receiving depot can now refund this frame")
		if field:
			verify(b.current().id=="cancel","Changed field returns default to Cancel")
			b.move_focus(Vector2i.RIGHT)
	else:
		verify(w.net.clock>sent and line.packets.size()==1 and not line.delivered and fresh_quote==quote,name+" · parcel still moving")
	var expected:Dictionary=quote.cost.duplicate()
	if station or not arrive:Supply.add(expected,{"frame":1})
	b.accept()
	verify(not b.visible and belt not in w.net.links and (receiver in works.sites)!=station,name+" · confirm the current review")
	verify(w.pilot.cargo==expected,name+" · recover each item exactly once")

func _service_removal()->void:
	at(42.,15.)
	var id:int=w.next_id
	var paid:Dictionary=works.cards.depot.cost
	w.pilot.cargo=paid.duplicate()
	if not verify(not works.place([piece("depot")]),"Build an empty depot"):return
	var b=w.book
	verify(not b.Change.open_remove(w,[id]),"No field confirmation for an empty isolated depot")
	w.inspect(id)
	b.change_tab(2)
	b.choose(b.rows.find_custom(func(row):return row.id=="remove"))
	b.accept()
	verify(not b.visible and id not in works.sites and w.pilot.cargo==paid,"Service also dismantles an empty isolated depot immediately")
	if b.visible:b.close()
	if id in works.sites:works.dismantle(id)
	for path in ["Receiving depot","Network line","Field"]:
		for arrive in [true,false]:
			_parcel_removal(path,arrive)
			if b.visible:b.close()
			if works.sites:verify(not works.salvage(works.sites.keys()),"Clear the running belt")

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
	var target:Dictionary=w.career.handover_target(w)
	var saved:Dictionary=w.pilot.pin.duplicate(true)
	verify(target.id==desk.id and not target.near and stock.desk=="Depot %03d · 13.1 m"%desk.id and "within 13 m" in stock.advice,"Never round an unreachable desk down to the handover radius")
	w.book.review_delivery()
	verify(w.pilot.pin.site==target.id and stock.desk in w.book.message and "Review within 13 m" in w.book.message,"The pin and footer identify the desk that was offered")
	verify(desk.stock=={"frame":12} and w.pilot.cargo=={"tiles":8} and w.career.deliveries.is_empty(),"Marking the desk spends nothing")
	w.pilot.pin=saved
	w.actor.position=desk.pos+Vector3.BACK*13.
	stock=sheet.foundations_stock(w)
	verify(stock.ready and stock.verb=="Review" and stock.desk=="Depot %03d · 13 m"%desk.id and "Review goods here" in stock.advice,"Review starts at exactly thirteen metres")
	w.actor.position=desk.pos+Vector3.BACK*13.01
	stock=sheet.foundations_stock(w)
	verify(stock.verb=="Mark" and "13.1 m" in stock.desk,"Keep the last centimetre outside the handover")
	w.actor.position=desk.pos
	stock=sheet.foundations_stock(w)
	verify(stock.tiles=="8 / 8 here" and stock.verb=="Review" and stock.ready and w.career.deliveries.is_empty(),"Loaded at the desk does not mean shipped")
	w.career.deliveries={"tiles":4}
	w.pilot.cargo={"tiles":2}
	stock=sheet.foundations_stock(w)
	verify(stock.tiles=="2 / 4 here" and stock.status=="Partial" and not stock.done,"Only outstanding tiles count at the desk")
	w.career.deliveries.clear()
	var desk_site:Dictionary=w.works.sites[desk.id]
	var second_site:Dictionary=w.works.sites[second.id]
	var position:Vector3=second_site.pos
	var saved_stock:Dictionary=second.stock
	second_site.pos=desk_site.pos+Vector3.RIGHT*168.
	desk.stock={}
	second.stock={"frame":35}
	w.pilot.cargo={}
	var local:Dictionary=w.career.shipment(w,desk.id)
	var ui=preload("res://scripts/frontier/ui/dispatch_review.gd")
	var note:String=ui.availability(w,local,"frame")
	verify(note=="0 here   ·   35 at Depot %03d   ·   168 m"%second.id and local.receipt.paid.is_empty(),
		"Explain where the frames are without granting access at this desk")
	second_site.pos=position
	second.stock=saved_stock
	desk.stock={"frame":35}
	var twelve:Dictionary=w.career.shipment(w,desk.id)
	desk.stock.frame+=1
	verify(w.career.same_shipment(twelve,w.career.shipment(w,desk.id)),"Surplus on a running belt leaves the quote valid")
	verify(w.career.deliver(w,desk.id,twelve).begins_with("Received") and desk.stock.frame==24 and w.career.deliveries=={"frame":12},
		"Debit exactly the twelve approved frames on the first click")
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
	var book=w.book
	book.open("desk")
	var row:int=book.rows.find_custom(func(e):return e.id=="handover")
	if not verify(row>=0,"Start on the active shipment"):return
	book.choose(row)
	book.review_delivery(desk.id)
	if not verify(book.page=="handover" and book.context.offer==quoted,"Same exact partial receipt in review"):return
	ui.run(book,"send")
	verify(book.page=="desk" and book.current().id=="handover" and book.message.begins_with("Received"),"Partial stock keeps the same shipment selected")
	before=current()
	verify(w.career.deliver(w,desk.id,quoted).contains("Stock changed") and current()==before,"The same confirmation cannot charge twice")
	verify(w.pilot.cargo.is_empty() and desk.stock=={"controller":1} and second.stock=={"ore":5},"Take pack first and cap by outstanding")
	verify(w.career.handover(w).giving.is_empty() and w.career.outstanding()=={"shield":1},"Receipt cannot be charged twice")
	second.stock.shield=2
	verify(w.career.handover(w).giving=={"shield":1},"Second eligible depot can finish delivery")
	book.review_delivery(desk.id)
	ui.run(book,"send")
	verify(book.page=="desk" and book.current().id=="current","A paid shipment with unfinished work returns to the active objective")
	book.close()
	verify(w.career.outstanding().is_empty() and second.stock.shield==1 and w.career.deliveries==w.career.demand(),"Exactly one finished order")

func _delivery_target(b,id:String)->Dictionary:
	b.queue_redraw()
	await process_frame
	await process_frame
	var screen:=Rect2(Vector2.ZERO,b.span).grow(1.)
	var clipped:bool=b.cap_texts.any(func(t):return t.x<0. or t.x+t.w>screen.end.x or t.y>screen.end.y or t.s.ends_with("…"))
	verify(not clipped and b.cap_texts.any(func(t):return t.s.contains("Life-support kit")),"Draw the warning uncut · "+id)
	var target:Dictionary={}
	for area in b.areas:
		if area.id==id:target=area
		if not screen.encloses(area.rect):verify(false,"Offscreen shipment control · "+area.id)
	verify(not target.is_empty() and b.hit(target.rect.get_center()).id==id,"Visible, reachable shipment action · "+id)
	return target

func _check_notice(b,title:String,detail:String)->void:
	var back:Rect2
	var row:Rect2
	for area in b.areas:
		if area.id=="back":back=area.rect
		elif area.id.begins_with("row/") and not row.has_area():row=area.rect
	verify(row.has_area() and back.has_area(),"Review contains rows and a Back control")
	for s in [title,detail]:
		var lines:Array=b.cap_texts.filter(func(t):return t.s==s)
		if not verify(lines.size()==1,"Show once in the header: "+s):continue
		var line:Dictionary=lines.front()
		verify(line.x+line.w<back.position.x and line.y+line.px*.35<row.position.y,"Keep the controls clear: "+s)

func _delivery_input(b)->void:
	var loop:=RenderingServer.render_loop_enabled
	var scale:float=b.interface_scale
	var rendering:=root.disable_3d
	var window:=root.size
	var canvas:=root.content_scale_size
	var mode:=root.content_scale_mode
	var ticks:bool=w.is_physics_processing()
	w.set_physics_process(false)
	root.disable_3d=true
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	RenderingServer.render_loop_enabled=true
	b.capturing=true
	var enter:=InputEventKey.new()
	enter.keycode=KEY_ENTER
	enter.pressed=true
	var gamepad:=InputEventJoypadButton.new()
	gamepad.button_index=JOY_BUTTON_A
	gamepad.pressed=true
	for size in [Vector2i(960,540),Vector2i(1920,1080)]:
		root.content_scale_size=size
		root.size=size
		for zoom in [1.,1.25]:
			b.interface_scale=zoom
			var saved:="Quick save    /    Landing Bench"
			w.visor.archive_note("Colony saved",saved,4.)
			var review:=await _delivery_target(b,"row/send")
			if not review:break
			_check_notice(b,"Colony saved",saved)
			var click:=InputEventMouseButton.new()
			click.pressed=true
			click.button_index=MOUSE_BUTTON_LEFT
			click.position=review.rect.get_center()*b.units
			b.feed(click if zoom==1. else enter if size.x==960 else gamepad)
			verify(b.current().get("id")=="keep" and not w.career.deliveries,"Mouse, keyboard or pad always opens on Keep")
			var warning:="Press F9 again to replace the current session."
			w.visor.archive_note("Load quick save?",warning,3.5)
			var confirm:=await _delivery_target(b,"row/divert")
			_check_notice(b,"Load quick save?",warning)
			w.visor.cancel_load_warning()
			await process_frame
			await process_frame
			verify(not b.cap_texts.any(func(t):return t.s==warning),"Remove a cancelled warning promptly")
			w.visor.archive_note("Save failed","Read back the previous slot.",.01)
			verify(w.visor.shipment_notice().is_empty(),"Save errors retain their full message")
			verify(b.cap_texts.any(func(t):return t.s.contains("Precision cell") and t.s.contains("Order 1")),"Identify the threatened cell and job")
			if not confirm:break
			print("HANDOVER ",b.size," × ",zoom," · ",b.cap_texts.size()," labels · ",b.areas.size()," controls")
			b.feed(gamepad if zoom>1. else enter)
			verify(b.current().get("id")=="send" and not w.career.deliveries,"Repeated confirmation keeps the parts")
	b.capturing=false
	b.interface_scale=scale
	root.size=window
	root.content_scale_mode=mode
	root.content_scale_size=canvas
	root.disable_3d=rendering
	RenderingServer.render_loop_enabled=loop
	w.set_physics_process(ticks)

func _shipment_jobs()->void:
	at(42.,15.)
	w.sandbox=true
	var desk:int=w.next_id
	var cell:=desk+1
	var sites:=[piece("depot"),piece("assembler",Vector3.RIGHT*12.),piece("tracking",Vector3.FORWARD*10.),piece("depot",Vector3.LEFT*12.)]
	var links:=[{"kind":"belt","a":0,"b":1,"tier":1,"filter":"clean_water","via":[]}]
	for i in 2:links.append({"kind":"power","a":2,"b":i,"tier":1,"filter":"","via":[]})
	var setup:Dictionary=works.proposal(sites,0,links)
	if not verify(setup.error=="","Water and Air · "+setup.error):return
	w.pilot.cargo=setup.cost.duplicate()
	if not verify(works.place(sites,0,links)=="","Install the depot, cell and supply"):return
	w.sandbox=false
	w.career.era=3
	w.career.deliveries.clear()
	w.actor.position=works.sites[desk].pos+Vector3.BACK*6.
	var n=w.net
	var source:Dictionary=n.machines[desk]
	var job:Dictionary=n.machines[cell]
	source.enabled=false
	verify(n.enqueue(cell,"life_kit",1,3)=="" and n.deposit(cell,"filter",1)==1 and n.deposit(cell,"seal",1)==1,"Queue the registered life-support recipe")
	verify(n.deposit(desk,"clean_water",1)==1,"Only one unit of clean water")
	n.step(1.)
	verify(job.powered and not source.powered and n.links[desk+4].enabled,"Open breaker leaves the belt connected")
	var b=w.book
	var before:=current()
	b.review_delivery(desk)
	var q:Dictionary=b.context.offer
	print("WATER ",q.receipt," · risks ",q.get("diversions",[]))
	verify(q.receipt.paid=={"clean_water":1} and q.missing=={"clean_water":5,"oxygen_pack":3},"Offer all payable water, keep outstanding totals")
	verify(q.get("diversions",[]).size()==1 and b.current().note.contains("Life-support kit"),"Name the job losing its input before spending")
	await _delivery_input(b)
	b.accept("row/send")
	print("WATER first activation · received ",w.career.deliveries," · held ",source.stock)
	if not verify(b.visible and b.current().get("id")=="keep" and not w.career.deliveries and current()==before,"First activation spends nothing and defaults to keeping queued stock"):return
	b.back()
	verify(b.page=="handover" and b.context.offer==q and current()==before,"Back returns to the same review, unpaid")
	b.close()
	verify(not w.career.deliver(w,desk,q).begins_with("Received") and current()==before,"Ordinary confirmation cannot authorize a diversion")
	verify(not w.career.deliver(w,desk).begins_with("Received") and current()==before,"No unreviewed diversion")
	var excepted:Dictionary=w.career.shipment(w,desk,[desk])
	verify(not excepted.receipt.paid and not excepted.diversions and current()==before,"Excluding the depot removes the risk and spends nothing")
	w.pilot.cargo={"clean_water":2}
	var from_pack:Dictionary=w.career.shipment(w,desk,[desk],{"clean_water":99})
	verify(not from_pack.diversions and from_pack.receipt.lines==[{"id":1,"parts":{"clean_water":2}}],"Never debit the excluded source even with an excessive limit")
	w.pilot.cargo={}
	n.deposit(desk,"clean_water",1)
	var limited:Dictionary=w.career.shipment(w,desk,[],{"clean_water":1})
	verify(not limited.diversions and limited.receipt.paid=={"clean_water":1},"Taking the spare unit leaves the kit funded")
	n.deposit(desk,"clean_water",5)
	var full:Dictionary=w.career.shipment(w,desk)
	verify(not full.diversions and full.receipt.paid=={"clean_water":6},"The default caps at six, leaving one for the kit")
	n.withdraw(desk,"clean_water",6)
	verify(n.cancel_order(cell,0)=="","Remove the job during review")
	b.review_delivery(desk)
	verify(not b.context.offer.diversions,"No diversion for an empty queue")
	verify(n.enqueue(cell,"life_kit",1,3)=="","Same physical stock, new demand")
	before=current()
	b.accept("row/send")
	verify(b.visible and b.current().get("id")=="send" and b.context.offer.diversions and not w.career.deliveries and before==current(),"Stale safe review reveals the new job without spending")
	b.accept("row/send")
	if not verify(b.current().get("id")=="keep","Check the refreshed warning"):return
	n.deposit(desk,"clean_water",1)
	b.move_focus(Vector2i.DOWN)
	b.accept("row/divert")
	verify(source.stock.clean_water==2 and not w.career.deliveries and b.context.offer.receipt.paid=={"clean_water":1},"A late arrival cannot increase the reviewed debit")
	n.withdraw(desk,"clean_water",1)
	b.accept("row/send")
	verify(n.cancel_order(cell,0)=="" and n.enqueue(cell,"life_kit",1,3)=="","Replace the threatened job with an identical new order")
	before=current()
	b.move_focus(Vector2i.DOWN)
	b.accept("row/divert")
	if not verify(b.visible and b.current().get("id")=="send" and before==current(),"A replacement job needs a fresh decision"):return
	b.accept("row/send")
	b.move_focus(Vector2i.DOWN)
	b.accept("row/divert")
	verify(not b.visible and not source.stock and w.career.deliveries=={"clean_water":1},"Explicit diversion spends the single unit exactly once")
	source.enabled=true
	n.step(24.)
	verify(n.queue_missing(cell)=={"clean_water":1} and not job.batch and not job.made,"Power restored, the advised shortage is real")
	print("WATER explicit diversion · received ",w.career.deliveries," · cell needs ",n.queue_missing(cell))
	var other:int=desk+3
	n.deposit(desk,"clean_water",1)
	n.deposit(other,"clean_water",2)
	w.pilot.cargo={"clean_water":1}
	b.review_delivery(desk)
	for id in [desk,1]:
		var key:="use/"+str(id)
		var index:int=b.rows.find_custom(func(row):return row.id==key)
		if not verify(index>=0,"Find the reviewed source · "+key):return
		b.choose(index)
		b.accept("row/"+key)
	b.accept("less/units/clean_water")
	q=b.context.offer
	verify(not q.diversions and q.receipt.lines==[{"id":other,"parts":{"clean_water":1}}],"Keep a unit in each excluded hold and lower the remaining payment")
	b.choose(0)
	b.accept("row/send")
	verify(w.career.deliveries=={"clean_water":2} and n.machines[other].stock=={"clean_water":1} and source.stock==w.pilot.cargo and source.stock=={"clean_water":1},"A safe partial shipment consumes only the reviewed source")
	n.step(45.)
	verify(job.made=={"life_kit":1} and not source.stock,"The protected unit reaches the queue and makes exactly one kit")
	_orbital_order(desk,cell)

func _orbital_order(desk:int,cell:int)->void:
	# The third post-Mars contract wants the service module needed to
	# build a tanker. The contract must not consume the module quietly.
	var n=w.net
	w.career.era=9
	w.career.surface_slot=2
	w.career.contract=2
	w.career.deliveries.clear()
	n.links[desk+4].filter="service"
	verify(n.enqueue(cell,"tanker",1,8)=="" and n.deposit(cell,"tank",2)==2 and n.deposit(cell,"launch_core",1)==1,"Queue another flight set")
	verify(n.deposit(desk,"service",1)==1,"One orbital service module")
	var before:=current()
	var local:Dictionary=works.workshop_stock(foundation)
	var needs:Dictionary=works.target_items({"shipment":9})
	var bill:Dictionary=works.Forecast.plan(w,local,{"shipment":9},needs)
	var offer:Dictionary=w.career.shipment(w,desk)
	verify(needs=={"service":1,"guidance":2} and bill.tree.service.required==1 and local.committed.get("service")==1,"Plan a second service module for the contract")
	verify(offer.diversions.size()==1 and offer.diversions[0].recipe=="tanker" and current()==before,"Pricing a post-Mars shipment protects the tanker queue")
	n.deposit(desk,"service",1)
	offer=w.career.shipment(w,desk)
	verify(not offer.diversions and w.career.deliver(w,desk,offer).begins_with("Received"),"A second module permits a safe partial delivery")
	n.step(80.)
	verify(n.machines[cell].made.get("tanker")==1 and not n.machines[desk].stock and w.career.outstanding()=={"guidance":2},"One module shipped, one installed, one completed flight set")
	print("ORBITAL service modules · received ",w.career.deliveries," · tankers made ",n.machines[cell].made.get("tanker",0))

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
	_service_removal()
	remote_site()
	await _shipment_jobs()
	finish()
