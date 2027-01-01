extends RefCounted
## Arrival stamps are evidence, not money. Handover still spends the
## listed solids from the orbital rack. Returning them first blocks it.
const C:=preload("res://scripts/frontier/legacy/charters.gd")
const Record:=preload("res://scripts/frontier/legacy/record.gd")
const Standing:=preload("res://scripts/frontier/legacy/standing.gd")
const H:=preload("res://scripts/frontier/industry/holds.gd")
const Supply:=preload("res://scripts/frontier/sim/supply.gd")

static func admit(order:Dictionary,goods:Dictionary)->void:
	if not order.active:return
	var bill:Dictionary=C.contract(order.number).bill
	for key:String in bill:
		var qty:Variant=goods.get(key,0)
		if not qty is int or qty<=0:continue
		var prior:int=order.landed.get(key,0)
		order.landed[key]=prior+mini(bill[key]-prior,qty)

static func quote(w:Node,state:Dictionary)->Dictionary:
	var order:Dictionary=state.order
	var job:=C.contract(order.number)
	var fees:Dictionary=job.fees.duplicate()
	var services:=[]
	for key:String in C.KEYS:
		var q:Dictionary=state.jobs[key]
		if q.level<3 or not Standing.read(w,key,q,q.site).live:continue
		Supply.add(fees,C.PREMIUM[key])
		services.append(C.NAMES[key])
	var route:={"job":job,"active":order.active,"awaiting":Supply.shortfall(job.bill,order.landed),
		"missing":{},"fees":fees,"services":services,"issue":"","ticket":{}}
	if w.port.live_voyage():
		route.issue="Wait for Harrier to complete its flight."
		return route
	var o=w.orbit
	if not o.online():
		route.issue="Commission the orbital core and its first dock."
		return route
	if not order.active:
		if order.number>=Record.LIMIT:route.issue="All numbered tenders are complete."
		else:route.ticket={"op":"accept","number":order.number}
		return route
	var stock:Dictionary=o.dry()
	route.missing=Supply.shortfall(job.bill,stock)
	if route.awaiting:
		route.issue="Deliver the outstanding parcels on new flights."
		return route
	if route.missing:
		route.issue="Replace the missing goods in the orbital racks."
		return route
	var after:=stock.duplicate()
	Supply.add(after,job.bill,-1)
	Supply.add(after,fees)
	Supply.add(after,o.routes.inbound().stock)
	if not H.fits(w.net.items,after,o.cells(),o.limit()):
		route.issue="Make room for payment and inbound cargo."
		return route
	route.ticket={"op":"exchange","number":order.number,"fees":fees,"bill":job.bill}
	return route

static func confirm(w:Node,state:Dictionary,ticket:Dictionary)->String:
	if not ticket or quote(w,state).ticket!=ticket:return "Tender changed. Review the cargo again."
	var order:Dictionary=state.order
	if ticket.op=="accept":
		order.active=true
		return "Dispatch open. Only new orbital arrivals count."
	var rack:Dictionary=w.orbit.dry()
	Supply.add(rack,ticket.bill,-1)
	Supply.add(rack,ticket.fees)
	order.active=false
	order.landed.clear()
	order.number+=1
	return "Tender complete. Payment is in the orbital racks."
