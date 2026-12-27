extends RefCounted
## The paid portion of a panel follows its ID. A liner never makes a
## free sandbox panel redeemable. Spare material from a new doorway
## goes into the deck first, then back to the player or a local crate.
const Supply:=preload("res://scripts/frontier/sim/supply.gd")

static func quote(w:Node,anchor:int,targets:Dictionary)->Dictionary:
	var ledger=w.works
	var order:={"ids":targets.keys(),"anchor":anchor,"targets":targets,"old":{},"paid":{},"new":{},
		"cost":{},"returning":{},"reused":{},"at":ledger.sites[anchor].pos,"receipt":{}}
	var payable:={}
	for id in targets:
		var before:String=ledger.sites[id].kind
		var after:String=targets[id]
		order.old[id]=before
		var paid:Dictionary=ledger.bills[id].duplicate()
		order.paid[id]=paid
		var full:Dictionary=ledger.cards[after].cost
		var add:Dictionary=Supply.shortfall(full,ledger.cards[before].cost)
		var keep:Dictionary=paid.duplicate()
		var excess:Dictionary=Supply.shortfall(keep,full)
		Supply.add(order.returning,excess)
		Supply.add(keep,excess,-1)
		order.new[id]=keep
		Supply.add(order.reused,keep)
		if not w.unlimited:
			payable[id]=add
			Supply.add(order.new[id],add)
	for id in payable:
		var add:Dictionary=payable[id]
		var due:Dictionary=Supply.shortfall(add,order.returning)
		Supply.add(order.cost,due)
		Supply.add(add,due,-1)
		Supply.add(order.returning,add,-1)
		Supply.add(order.reused,add)
	order.receipt=ledger.bill(order.at,order.cost)
	return order

static func valid(w:Node,order:Dictionary)->bool:
	for id in order.ids:
		if w.works.sites.get(id,{}).get("kind")!=order.targets[id]:return false
		if w.works.bills.get(id)!=order.new[id]:return false
	return true

static func _exchange(w:Node,order:Dictionary,reverse:bool)->String:
	var parts:Dictionary=order.old if reverse else order.targets
	var paid:Dictionary=order.paid if reverse else order.new
	var rebate:Dictionary=order.cost if reverse else order.returning
	var local:Array=w.works.sources(order.at)
	# Undo requires the original credit even if the player has since
	# enabled unlimited stock. There is no second redemption on undo.
	var ticket:Dictionary=Supply.preview(order.returning,local) if reverse else order.receipt
	if ticket.missing:return "Need "+w.goods(ticket.missing)
	if not Supply.commit(ticket,local):return "Stock changed · review the estimate"
	for id in order.ids:
		# The old and new structural parts have identical bounds and
		# support. Resolve gas topology only once, after the last swap.
		var panel:Dictionary=w.works.sites[id]
		w.hab.remove(id)
		panel.kind=parts[id]
		w.hab.place(panel)
		w.works.bills[id]=paid[id].duplicate()
		if w.pilot.pin.get("site")==id:w.pilot.pin.name=w.works.site_name(id)
	w.hab.tick(0.)
	w.works.revision+=1
	if rebate:w.refund(rebate,order.at)
	return ""

static func install(w:Node,order:Dictionary)->String:
	var problem:=_exchange(w,order,false)
	if problem:return problem
	var history:Array=w.works.history
	history.append(order)
	if history.size()>32:history.pop_front()
	return ""

static func undo(w:Node,order:Dictionary)->String:
	return _exchange(w,order,true)
