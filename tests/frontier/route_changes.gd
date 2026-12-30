extends "res://tests/frontier/transactions.gd"
## A full-width array sits between two depots just below a billing threshold.
## The test also imports a legacy route to exercise packet-safe rework.
const Routing=preload("res://scripts/frontier/sim/routing.gd")

func fixture()->Array:
	at(42,15)
	var spacing:float=(w.net.cards.depot.size.x+23.85)*.5
	var parts:=[piece("depot",Vector3.LEFT*spacing),piece("depot",Vector3.RIGHT*spacing),piece("solar",Vector3.ZERO,1)]
	for p in parts:p.pos.y=w.geo.floor_at(p.pos+Vector3.UP*3.)
	return parts

func grouped()->void:
	var parts:=fixture()
	var belt:={"a":0,"b":1,"kind":"belt","via":[],"filter":"ore","tier":1}
	var quote:Dictionary=works.proposal(parts,0,[belt])
	if not verify(quote.error=="","Grouped crossing · "+quote.error):return
	var path:PackedVector3Array=quote.paths[0]
	print("ROUTE ",path," length ",w.net.distance(path)," total ",quote.cost)
	verify(not Routing.cuts(works.box(parts[2]).grow(.60),path),"Autofit clears the rail width")
	verify(belt.via.is_empty() and quote.routes[0].via.size()>=4,"Proposal only mutates its own copy")
	verify(quote.costs==[{"plate":2}],"Charge for the extra length")
	var manual:Dictionary=belt.duplicate()
	manual.via=[parts[2].pos+Vector3.UP]
	reject(parts,[manual],"adjust supports")
	manual.via=[foundation+Vector3(0,1,6)]
	var exact:Dictionary=works.proposal(parts,0,[manual])
	if verify(exact.error=="","Valid support · "+exact.error):
		verify(exact.routes[0].via==manual.via and exact.paths[0][1]==manual.via[0],"Keep the engineer's bend exactly")
	w.pilot.cargo=quote.cost.duplicate()
	var id:int=w.next_id
	if not verify(works.place(parts,0,[belt])=="","Install a quoted bypass"):return
	var line:Dictionary=w.net.links[id+3]
	verify(w.pilot.cargo.is_empty() and works.bills[line.id]==line.cost,"Exact debit for installed length")
	verify(line.automatic and line.path==path and line.filter=="ore","Preview matches installed route")
	verify(not works.route_quote(line.id).changed,"No drift on repeated fit")
	var under:Dictionary=piece("battery",Vector3.LEFT*8.)
	under.pos.z=path[2].z
	reject([under],[],"Crosses belt")
	verify(works.record([id,id+1,id+2])=="","Record bypass")
	var saved:Dictionary=works.stamp(0,parts[0].pos,0)
	verify(saved.links[0].via.size()==line.via.size() and saved.links[0].automatic,"Template keeps installed bends")
	for i in saved.links[0].via.size():
		verify(saved.links[0].via[i].distance_to(line.via[i])<.0001,"Stamp support %d within drawing precision"%i)
	verify(works.undo()=="" and w.pilot.cargo==quote.cost,"Recover exact stock for whole layout")

func refit()->void:
	var parts:=fixture()
	var id:int=w.next_id
	var quote:Dictionary=works.proposal(parts)
	w.pilot.cargo=quote.cost.duplicate()
	if not verify(works.place(parts)=="","Install bare endpoints and array"):return
	var attempt:={"kind":"belt","a":id,"b":id+1,"via":[parts[2].pos+Vector3.UP],"filter":"","tier":1}
	var blockage:String=works.validate_wire(attempt)
	verify(("Sundial array %03d"%(id+2)) in blockage and "undo" in blockage,"Identify the obstruction and explain how to retry a manual bend")
	var lid:int=w.allocate()
	if not verify(w.net.wire(lid,"belt",id,id+1,"ore")=="","Original direct crossing"):return
	var line:Dictionary=w.net.links[lid]
	works.bills[lid]=line.cost.duplicate()
	line.packets=[{"item":"ore","duration":line.transit,"sent":w.net.clock-line.transit*.34}]
	line.enabled=false
	line.priority=3
	line.delivered=42
	line.history=[w.net.clock-3.]
	var before:=current()
	var proposal:Dictionary=works.route_quote(lid)
	if not verify(proposal.error=="","Old run can be reworked · "+proposal.error):return
	verify(proposal.ticket.missing=={"plate":1},"Pay for one additional length")
	verify(works.change_route(lid).begins_with("Need") and current()==before,"Shortfall keeps the route, stock and parcel")
	w.pilot.cargo={"plate":1}
	w.inspect(lid)
	w.book.invoke("reroute",false)
	verify(w.book.context.has("edit") and w.pilot.cargo=={"plate":1},"Review the paid bypass in the line panel")
	w.pilot.cargo={}
	w.net.machines[line.b].stock={"plate":1}
	before=current()
	w.book.invoke("reroute",false)
	w.book.close()
	if not verify(current()==before,"Changing the source on confirmation leaves the original conveyor and source stock intact"):return
	w.net.machines[line.b].stock={}
	w.pilot.cargo={"plate":1}
	if not verify(works.change_route(lid)=="","Paid retrofit"):return
	verify(works.bills[lid]=={"plate":2} and w.pilot.cargo.is_empty(),"Only net parts charged")
	verify(line.id==lid and not line.enabled and line.priority==3 and line.filter=="ore" and line.delivered==42 and line.history.size()==1,"Keep terminal settings and totals")
	var packet:Dictionary=line.packets[0]
	verify(is_equal_approx((w.net.clock-packet.sent)/packet.duration,.34) and packet.duration==line.transit,"Preserve fractional progress")
	verify(not Routing.cuts(works.box(parts[2]).grow(.6),line.path),"Bypass fitted without intersection")
	var state:=current()
	verify(works.change_route(lid)=="Route already clear" and state==current(),"Rework is idempotent")
	if not verify(works.dismantle(id+2)=="","Remove obstruction"):return
	state=current()
	var shortened:Dictionary=works.route_quote(lid)
	if not verify(shortened.error=="" and shortened.refund=={"plate":1},"Refund extra length"):return
	var short_slots:int=shortened.line.slots
	while line.packets.size()<=short_slots:line.packets.append(packet.duplicate())
	var count:int=line.packets.size()
	verify(works.change_route(lid).contains("Wait for cargo") and line.packets.size()==count,"Never squeeze out an occupied slot")
	line.packets.resize(1)
	verify(current()==state,"Failed change retained the original route")
	var held:int=w.pilot.cargo.get("plate",0)
	if not verify(works.change_route(lid)=="","Reduce length"):return
	verify(w.pilot.cargo.get("plate",0)==held+1 and works.bills[lid]=={"plate":1},"Reclaimed length leaves the ledger")
	w.pilot.cargo.clear()
	verify(works.change_route(lid,true).begins_with("Need"),"Longer reverse requires parts")
	w.pilot.cargo={"plate":4}
	var err:String=works.change_route(lid,true)
	if verify(err=="","Reverse paid crossing · "+err):
		verify(line.a==id+1 and line.b==id and is_equal_approx((w.net.clock-packet.sent)/packet.duration,.66),"Reverse input and fractional position")
		verify(not Routing.cuts(works.box(parts[0]).grow(-.03),line.path) and not Routing.cuts(works.box(parts[1]).grow(-.03),line.path),"Clear both terminal bodies after reversal")
	if not verify(works.change_route(lid)=="Route already clear","Reversed fit stable"):return
	w.unlimited=true
	works.bills[lid]={}
	w.pilot.cargo={}
	verify(works.change_route(lid,true)=="" and w.pilot.cargo.is_empty() and works.bills[lid].is_empty(),"No free refund from an unpaid build")
	w.unlimited=false
	verify(works.dismantle(lid)=="" and w.pilot.cargo=={"ore":1},"Salvage only the real moving parcel")

func grade()->void:
	var net=w.net
	var base:=Vector3(-220,12,180)
	var a:int=w.allocate()
	var b:int=w.allocate()
	var blocker:int=w.allocate()
	net.add(a,"depot",base,0.)
	net.add(b,"depot",base+Vector3(25,3,0),0.)
	net.add(blocker,"solar",base+Vector3.RIGHT*12.,PI*.5)
	var lift:={"a":a,"b":b,"via":[],"kind":"lift","filter":"","tier":1}
	var err:=Routing.fit(w,net,lift)
	if not verify(err=="" and lift.has("detour"),"Fit an elevated bypass · "+err):return
	var points:PackedVector3Array=net.path("lift",a,b,lift.via)
	var risers:=0
	for i in range(1,points.size()):
		var delta:=points[i]-points[i-1]
		if absf(delta.y)>.001:
			risers+=1
			verify(delta.is_equal_approx(Vector3.UP*3.),"Full vertical lift stroke")
	verify(risers==1,"Keep one riser between landings")
	var above:={"a":a,"b":b,"via":[base+Vector3(4,8,0),base+Vector3(21,8,0)],"kind":"lift"}
	verify(Routing.fit(w,net,above)=="" and not above.has("detour"),"Preserve high crossings above the roof")

func elbow()->void:
	# The outlet points at the long wall of a quarter-turned depot.
	# Use the same clearance and charges as the live route projector.
	var base:=Vector3(0.,60.,-100.)
	var net=w.net
	var a:int=w.allocate()
	var b:int=w.allocate()
	net.add(a,"press",base+Vector3(5.5,-.23,-1.),PI)
	net.add(b,"depot",base,PI*.5)
	var belt:={"a":a,"b":b,"via":[],"kind":"belt","filter":"","tier":1}
	w.unlimited=false
	w.pilot.cargo={"plate":1}
	var before:=current()
	var blocked:String=works.connect_line(belt)
	verify("Rotate" in blocked and "1.3 m" in blocked and before==current(),"A one-metre corner needs more room, not another support · "+blocked)
	net.machines[a].pos=base+Vector3(6.,-.23,-2.)
	var quote:Dictionary=belt.duplicate(true)
	var err:String=works.validate_wire(quote)
	if not verify(err=="" and quote.has("detour"),"A 1.5 m gap clears both elbows · "+err):return
	var path:PackedVector3Array=net.path("belt",a,b,quote.via)
	var press:=AABB(base+Vector3(3.5,-.23,-4.),Vector3(5.,4.82,4.))
	var depot:=AABB(base+Vector3(-2.,0.,-2.5),Vector3(4.,3.34,5.))
	verify(not Routing.cuts(press.grow(.6),path.slice(1)) and not Routing.cuts(depot.grow(.6),path.slice(0,-1)),"Both faces clear the belt and its guard rails")
	verify(works.line_cost(quote)=={"plate":1} and w.pilot.cargo=={"plate":1},"Quoted elbows leave the plate in the backpack")
	var receipt:={}
	if verify(works.connect_line(quote,receipt)=="","Buy the previewed route"):
		var built:Dictionary=net.links[receipt.id]
		verify(built.automatic and built.path==path and works.bills[receipt.id]=={"plate":1} and w.pilot.cargo.is_empty(),"Installed elbows follow the quote for exactly one plate")

func exercise():
	await cold()
	seed(48211)
	if not await fresh(1):finish();return
	w=shell.world
	works=w.works
	w.pilot.load_limit=600.
	grouped()
	if works.sites.is_empty():refit()
	grade()
	elbow()
	finish()
