extends RefCounted
## The pad's belt-fed hold belongs to the network. Rocket parts and cryogens
## are charged separately. A flight keeps its exact bill through save and
## resume. Only an acknowledged, non-replay docking may exchange cargo.
const Holds:=preload("res://scripts/frontier/industry/holds.gd")
const Bill:=preload("res://scripts/frontier/industry/waybill.gd")
const Catalog:=preload("res://scripts/frontier/industry/catalog.gd")
const CELLS:=96
const LIMIT:=7200.
var stock:={}
var racks:=0
var reserve:Callable
static var _items:={}

static func _fits(items:Dictionary,bay:Variant,additional:=0)->bool:
	return Holds.fits(items,bay,CELLS+32*additional,LIMIT+2400.*additional)

static func _remove(target:Dictionary,cargo:Dictionary)->bool:
	for key in cargo:
		if target.get(key,0)<cargo[key]:return false
		target[key]-=cargo[key]
		if target[key]==0:target.erase(key)
	return true

static func _add(target:Dictionary,cargo:Dictionary)->void:
	for key in cargo:target[key]=int(target.get(key,0))+cargo[key]

static func _exchange(items:Dictionary,hold:Dictionary,orbit:Dictionary,flight:Dictionary,additional:=0,pending:={})->String:
	if not _remove(hold,flight.send) or not _remove(orbit,flight.collect):return "Freight changed · review manifest"
	_add(hold,flight.collect)
	_add(orbit,flight.send)
	if not Holds.valid_stock(items,"cargo_bay",hold):return "Leave room on the pad for the return shipment"
	var allocated:=orbit.duplicate()
	_add(allocated,pending)
	if not _fits(items,allocated,additional):return "Orbital stores full · arrange a return load"
	return ""

func quote(net,id:int,plan:Dictionary)->Dictionary:
	var m:Dictionary=net.machines[id]
	var send:Dictionary=m.stock.duplicate() if plan.get("ship",true) else {}
	var collect:Dictionary=plan.get("collect",{}).duplicate()
	var freight:={"send":send,"collect":collect}
	var reason:=_exchange(net.items,m.stock.duplicate(),stock.duplicate(),freight,racks,reserve.call() if reserve.is_valid() else {})
	if not collect.is_empty() and reason=="":
		var reserved:Dictionary=net.incoming(id)
		net.merge(reserved,net.freight_reserved(id))
		var after:Dictionary=m.stock.duplicate()
		_remove(after,send)
		_add(after,reserved)
		_add(after,collect)
		if not Holds.valid_stock(net.items,"cargo_bay",after):reason="Inbound parcels have reserved the landing bay"
	freight.issue=reason
	return freight

func seal(net,id:int,plan:Dictionary,voyage:Dictionary)->String:
	var review:=quote(net,id,plan)
	if review.issue!="":return review.issue
	review.erase("issue")
	voyage.freight=review
	net.machines[id].lashed=true
	return ""

func receive(net,id:int,freight:Dictionary)->bool:
	if freight.is_empty():return true
	var hold:Dictionary=net.machines[id].stock.duplicate()
	var orbit:=stock.duplicate()
	if _exchange(net.items,hold,orbit,freight,racks,reserve.call() if reserve.is_valid() else {})!="":return false
	net.machines[id].stock=hold
	if not freight.send.is_empty():net.machines[id].dispatch={}
	if freight.collect: _add(net.machines[id].dispatch,freight.collect)
	stock=orbit
	return true

static func valid(industry:Dictionary,state:Dictionary,additional:=0,pending:={})->bool:
	if not state.has("orbital_store"):return true
	if _items.is_empty():_items=Catalog.new().items
	if not _fits(_items,state.orbital_store,additional):return false
	if not state.get("loads") is Dictionary or not state.get("voyage") is Dictionary:return false
	var flight:Dictionary=state.voyage
	var active:bool=flight.has("freight")
	if active and (flight.get("replay",false) or not flight.get("id") in state.loads):return false
	for id in state.loads:
		var plan=state.loads[id]
		if not plan is Dictionary or not plan.get("ship",true) is bool:return false
		if not Holds.valid_stock(_items,"cargo_bay",plan.get("collect",{})):return false
		var pad:Dictionary=industry.get("machines",{}).get(id,{})
		var locked:bool=active and flight.id==id
		if pad.get("lashed",false)!=locked:return false
		if not locked:continue
		var ticket=flight.freight
		if not ticket is Dictionary or not Holds.valid_stock(_items,"cargo_bay",ticket.get("send")) or not Holds.valid_stock(_items,"cargo_bay",ticket.get("collect")):return false
		if not pad.get("stock") is Dictionary or _exchange(_items,pad.stock.duplicate(),state.orbital_store.duplicate(),ticket,additional,pending)!="":return false
	for e in state.history:
		for key in ["sent","received"]:
			if not Holds.valid_stock(_items,"cargo_bay",e.get(key,{})):return false
	return true

static func fittings(rig:Node3D)->void:
	var t:=preload("res://scripts/frontier/industry/fittings.gd").new()
	for sign_x:float in [-1.,1.]:
		var p:=Vector3(sign_x*12.18,1.05,8.45)
		var finish:="amber" if sign_x>0. else "water"
		t.put("box","dark",p,Vector3(1.62,1.9,1.94))
		t.put("box","shell",p+Vector3.UP*.79,Vector3(1.67,.47,2.03))
		for side:float in [-1.,1.]:
			t.put("box",finish,p+Vector3(.81*sign_x,0,side*.78),Vector3(.06,1.13,.19))
			t.put("box","alloy",p+Vector3(0,0,side*.91),Vector3(1.66,1.87,.19))
		t.put("box","rubber",p+Vector3(sign_x*.82,0,0),Vector3(.03,1.13,1.32))
		t.put("box","glow",p+Vector3(sign_x*.843,.71,0),Vector3(.023,.063,1.02))
		for i in 3:
			var tip:=p+Vector3(.48-i*.43,1.042,0)
			for side:float in [-1.,1.]:t.rod(tip,tip+Vector3(-.21,0,side*.42),.078,finish)
		var base:=t.Solid.fixed(rig,"Freight lock")
		t.Solid.box(base,p,Vector3(1.58,1.93,1.91))
	t.flush(rig,true)

func panel(port,b,id:int)->void:
	var w=port.w
	var m:Dictionary=w.net.machines[id]
	var plan:Dictionary=port.manifests[id]
	var gauge:=Holds.ledger(w.net,id)
	var ticket:=quote(w.net,id,plan)
	b.heading("Pad %03d"%id,"CARGO    /    "+Holds.payload(gauge),["Launch bay","Return","In orbit"])
	if b.tab==0:
		var enabled:bool=plan.get("ship",true)
		var slots:="%d / 32 slots"%gauge.stored
		b.row("ship","Send staged cargo" if enabled else "Keep cargo here",slots,Holds.payload(gauge)+"\n"+w.goods(m.stock)+"\n\nRocket parts and cryogens have separate stores. Only the cargo present at liftoff travels.","Keep here" if enabled else "Send")
		b.row("access","Pad storage","Hand loading, belts and limits","Feed the cyan lock on the left edge of the apron. The orange lock unloads to a belt. Close the output while building up stock.","Open hold")
		b.row("status","Flight manifest",ticket.issue if ticket.issue!="" else "Ready for review","Out   "+w.goods(ticket.send)+"\nBack   "+w.goods(ticket.collect)+"\n\nA return order applies to the next successful landing.","Operations")
	elif b.tab==1:
		var orders:Dictionary=plan.get("collect",{})
		b.row("amount","Change quantity by","× %d"%b.context.get("step",1),"Return shipments share the same 32 slots and 2,400 kg payload rating.","Change","Clear order")
		for k in stock:
			b.row("request/"+k,w.item(k),"%d in orbit   ·   %.2f kg each"%[stock[k],w.net.items[k].kg],"Choose the amount for the next flight back. Allow room on the ground for goods already travelling.","Add","Reduce",str(orders.get(k,0)))
	else:
		b.row("status","Orbital storage","%d / %d slots   ·   %.0f / %.0f kg"%[Holds.used(w.net.items,stock),CELLS+racks*32,Holds.mass(w.net.items,stock),LIMIT+racks*2400.],"Cargo remains here until used in orbit or called back. Use Return to prepare a down shipment.","Operations")
		for key in stock:b.row("orb/"+key,w.item(key),"%d stored"%stock[key],"Request parts for this pad on the Return tab.","Return order")

func invoke(port,b,id:int,action:String,aux:bool)->void:
	if not port.manifests.has(id) or port.in_flight():return
	var plan:Dictionary=port.manifests[id]
	match action.get_slice("/",0):
		"ship":plan.ship=not plan.get("ship",true)
		"access":
			b.child("station",{"id":id})
			return
		"amount":
			if aux:plan.erase("collect")
			else:
				var steps:=[1,5,10,50]
				b.context.step=steps[(steps.find(b.context.get("step",1))+1)%steps.size()]
		"request":
			var k:=action.get_slice("/",1)
			var draft:Dictionary=plan.get("collect",{}).duplicate()
			var amount:=clampi(draft.get(k,0)+b.context.get("step",1)*(-1 if aux else 1),0,stock.get(k,0))
			if amount:draft[k]=amount
			else:draft.erase(k)
			if Holds.valid_stock(port.w.net.items,"cargo_bay",draft):plan.collect=draft
			else:b.tip("Return payload full")
		"orb":b.change_tab(-1)
		"status":
			b.back()
			return
	b.rebuild()
