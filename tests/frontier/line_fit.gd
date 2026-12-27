extends "res://tests/frontier/route_changes.gd"
## Controlled ledger fixtures. The separate belt_price replay drives the
## ordering screens from an unmodified pilot save.

func install_belt(free:bool)->int:
	w.unlimited=free
	var placements:=fixture()
	placements.resize(2)
	var belt:={"a":0,"b":1,"kind":"belt","via":[],"filter":"ore","tier":1}
	var power:={"a":0,"b":1,"kind":"power","via":[],"filter":"","tier":1}
	var quote:Dictionary=works.proposal(placements,0,[belt,power])
	if not verify(quote.error=="","Quote paired lines · "+quote.error):return 0
	w.pilot.cargo={} if free else quote.cost.duplicate()
	var id:int=w.next_id
	if not verify(works.place(placements,0,[belt,power])=="","Install paired lines"):return 0
	return id+2

func fit_paid(lid:int)->void:
	var line:Dictionary=w.net.links[lid]
	var depot:Dictionary=w.net.machines[line.b]
	var path:PackedVector3Array=line.path.duplicate()
	var order:={"link_tier":lid,"grade":5}
	var budget:={"wire":1,"gear":1,"circuit":1,"superalloy":1}
	var before:=current()
	var q:Dictionary=works.upgrade_quote(lid,5)
	verify(q.cost==budget and q.receipt.missing==budget and q.target.limit==240,"Quote exact difference to maximum")
	verify(works.target_items(order)==budget,"Track the same net cost")
	verify(works.upgrade(lid,5).begins_with("Need"),"No stock, no upgrade")
	verify(works.upgrade(lid+1).contains("fixed") and works.upgrade(-5)!="","No power or unknown line")
	verify(works.upgrade(lid,1)!="" and works.upgrade(lid,6)!="","No downgrade or invalid tier")
	verify(before==current(),"Reading and failed upgrades make no changes")
	w.sandbox=false
	w.career.era=2
	verify(works.upgrade_quote(lid,2).error=="" and works.upgrade(lid,3).contains("Connected Settlements"),"Progression gates apply")
	w.sandbox=true
	depot.stock=budget.duplicate()
	var pos:Vector3=w.actor.position
	w.actor.position=depot.pos+Vector3.RIGHT*32.
	verify(works.upgrade_quote(lid).receipt.missing=={"wire":1},"No theft at a distant receiver")
	w.actor.position=depot.pos+Vector3.RIGHT*4.
	q=works.upgrade_quote(lid,5)
	verify(q.receipt.lines==[{"id":line.b,"parts":budget}],"Quoted local depot stock")
	depot.stock.erase("wire")
	w.pilot.cargo={"wire":1}
	before=current()
	verify(works.upgrade(lid,5,q).contains("review") and before==current(),"Switch of source forces review")
	line.packets=[]
	for f in [.86,.37]:
		line.packets.append({"item":"ore","duration":line.transit,"sent":w.net.clock-line.transit*f})
	line.enabled=false
	line.priority=3
	line.history=[w.net.clock-1.]
	line.delivered=3
	w.pilot.checklist=order.duplicate()
	q=works.upgrade_quote(lid,5)
	if not verify(works.upgrade(lid,5,q)=="","Pay for four tiers at once"):return
	verify(w.pilot.cargo.is_empty() and depot.stock.is_empty(),"Pack and local depot debited once")
	verify(works.bills[lid]==line.cost and w.pilot.checklist.is_empty(),"Recovery and tracking match payment")
	verify(line.limit==240 and line.speed==q.target.speed and line.transit==q.target.transit and line.slots==q.target.slots,"Preview equals installed profile")
	verify(line.path==path and not line.enabled and line.priority==3 and line.delivered==3 and line.history.size()==1,"No route or policy changes")
	for i in 2:
		var p:Dictionary=line.packets[i]
		verify(p.duration==line.transit and is_equal_approx((w.net.clock-p.sent)/p.duration,[.86,.37][i]),"Cargo stays at its installed distance %d"%i)
	verify(works.upgrade(lid,5,q)!="" and works.target_items(order)=={},"Spent quote cannot be applied again")
	var expected:Dictionary=line.cost.duplicate()
	expected.ore=2
	w.actor.position=pos
	if not verify(works.dismantle(lid)=="","Disconnect upgrade"):return
	verify(w.pilot.cargo==expected,"Paid parts and both parcels recovered once")
	verify(works.dismantle(line.a)=="" and works.dismantle(line.b)=="","Clear test layout")

func free_start(lid:int)->void:
	var line:Dictionary=w.net.links[lid]
	verify(works.bills[lid]=={} and works.upgrade_quote(lid).cost=={},"Unlimited stock shows no charge")
	if not verify(works.upgrade(lid)=="","Complimentary upgrade"):return
	w.unlimited=false
	w.pilot.cargo={"gear":1}
	verify(works.upgrade_quote(lid).cost=={"gear":1} and works.upgrade(lid)=="","Subsequent purchase only pays for tier 3")
	verify(works.bills[lid]=={"gear":1} and works.dismantle(lid)=="" and w.pilot.cargo=={"gear":1},"Only paid material refunded")
	verify(w.net.material_cost("lift",12.,1).wire==1 and w.net.material_cost("lift",12.,2).wire==2,"Lift motor wire and tier wire")
	verify(w.net.material_cost("lift",49.,5).wire==3,"Long lift charges both lengths")
	var pipe:Dictionary=w.net.performance("pipe",30.,1)
	verify(pipe.speed==3. and pipe.transit==10. and pipe.limit==15,"Pipe ratings calculated independently")

func exercise():
	await cold()
	seed(48211)
	if not await fresh(1):finish();return
	w=shell.world
	works=w.works
	w.pilot.load_limit=600.
	var lid:=install_belt(false)
	if lid:fit_paid(lid)
	if works.sites.is_empty():
		lid=install_belt(true)
		if lid:free_start(lid)
	finish()
