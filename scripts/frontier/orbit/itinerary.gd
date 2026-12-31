extends RefCounted
## A service edits its standing order while parked. The two directions
## never share quantities, sourcing, delays or fluid choices.
const Service:=preload("res://scripts/frontier/orbit/services.gd")
const M:=Service.M
const H:=M.Holds
const ACTIVE:=Color("4dc6b2")
const LOCKED:="Stop service and let the shuttle land before editing"
const STEPS:=[0,15,30,60,90,120,180,240,300,480,600,900,1200,1800]

static func _list(keys:Array,key:Variant,delta:int)->Variant:
	return keys[posmod(keys.find(key)+delta,keys.size())]

static func timing(rule:Dictionary)->String:
	var due:=str(rule.minimum)+" minimum" if rule.minimum else "Any load"
	var clock:="   /   full or %ds"%rule.wait if rule.wait else "   /   depart now"
	return due+clock

static func _choice(b,r:Dictionary)->void:
	var o=b.w.orbit
	var s=o.routes
	var near:Array=s.connections(r,"cargo_bay")
	var crates:Array=s.connections(r,"cradle")
	b.row("stand","Lunar hold",("Pad" if r.stand==r.pad else "Cargo bay")+" %03d"%r.stand,
		"Connect a 32-stack hold within 110 m. Belts and ground vehicles can keep filling it between launches. %d holds in reach."%near.size(),"Next hold","Previous")
	b.row("cradle","Sealed container","Cradle %03d"%r.cradle if r.cradle else "No box",
		"An entire detachable box uses the upper 16 slots. Its contents travel together, ahead of loose freight. The same box comes home. %d cradles in reach."%crates.size(),"Next","Previous")
	if o.docks()>1:b.row("dock","Orbital berth","Dock %02d"%(r.dock+1),"Only one shuttle can approach or occupy this collar.","Next","Previous")
	b.row("priority","Range priority",["Standby","Normal","Expedite","Urgent"][r.priority],
		"Only one launch is cleared per window. Passengers go first, followed by higher priority and then longest wait.","Increase","Reduce")
	b.row("empty","Empty departure","Reposition empty" if r.empty else "Wait for cargo",
		"Allow an empty ascent to collect a return shipment. Set the outward minimum to zero. Fuel is still charged.","Wait for cargo" if r.empty else "Allow empty")

static func show(b,r:Dictionary)->void:
	var edit:bool=r.phase=="stand" and r.mode=="off"
	var home:String=b.w.sector() if not b.w.orbit.away() else "Moon"
	b.row("edit/up",home+"   →   Cairn",timing(r.up),_detail(b,r.up,true),"Edit" if edit else "Inspect")
	b.row("edit/back","Cairn   →   "+home,timing(r.back),_detail(b,r.back,false),"Edit" if edit else "Inspect")
	_choice(b,r)
	if not edit:
		for entry:Dictionary in b.rows:
			if not entry.id.begins_with("edit/"):
				entry.description=LOCKED+".\n\n"+entry.description
				entry.verb=""
				entry.aux=""

static func _detail(b,x:Dictionary,up:bool)->String:
	var summary:String=b.w.goods(x.filter) if x.filter else "No specific parts"
	if x.fluid:summary+="\n%d %s"%( [x.amount,b.w.item(x.fluid)] )
	if x.fill:summary+="\nFill spare slots, leaving returned goods for local use."
	elif not x.filter and not x.fluid:summary+="\nEmpty return." if not up else "\nSelect at least one part."
	else:summary+="\nLeave unused slots open."
	return summary

static func _article(b,rule:Dictionary,key:String,n:int,edit:bool,rank:=0)->void:
	var item:Dictionary=b.w.net.items[key]
	var limit:int=rule.filter.get(key,0)
	var title:String=("%02d   "%rank if rank else "")+b.w.item(key)
	var note:="%d here   ·   %.1f kg each"%[n,item.kg]
	var terms:="Add or subtract the quantity below from the maximum per flight. Reducing the maximum to zero removes this line." if edit else LOCKED
	b.row("part/"+key,title,note,terms,"Add" if edit else "","Reduce" if edit else "",str(limit) if limit else "—",ACTIVE if limit else b.SUB,{"amount":edit,"part":key})

static func filter_menu(b,r:Dictionary,up:bool)->void:
	var s=b.w.orbit.routes
	var x:Dictionary=r.up if up else r.back
	var stock:Dictionary=b.w.net.machines[r.stand].stock if up else b.w.orbit.dry()
	var edit:bool=r.phase=="stand" and r.mode=="off"
	b.heading("Outward load" if up else "Return load",timing(x),["Rules","Order","In stock","All parts"],b.tab>=1)
	if b.tab==0:
		b.row("min","Minimum load","%d units"%x.minimum,
			"Below this total, wait even after the timer expires. Counts pieces and tank units. A booked seat takes precedence over waiting.","Add","Reduce",str(x.minimum),ACTIVE,{"amount":true})
		b.row("wait","Maximum wait","%ds"%x.wait if x.wait else "No delay",
			"Depart when full, or after this delay if the minimum is met. A closed window still holds the ship. For four minutes, choose 240 seconds.","Longer","Shorter")
		b.row("fill","Spare slots","Any other goods" if x.fill else "Listed goods only",
			"Fill spare space after the listed items. Returned parts stay available on the ground. List them explicitly to send them back.","Listed only" if x.fill else "Fill spare")
		b.row("fluid","Tank cell",b.w.item(x.fluid) if x.fluid else "Dry freight only",
			"One insulated cell holds 80 units and occupies four slots when filled. The contents go between powered lunar tanks and the station. Propellant reserves are kept separate.","Next fluid","Previous")
		if x.fluid:b.row("units","Liquid or gas limit","Up to %d units"%x.amount,"Choose the maximum per trip. Sending a full tank leaves four fewer stack slots.","Add","Reduce",str(x.amount),ACTIVE,{"amount":true})
		b.row("order","Parts in order","%d of 48 lines"%x.filter.size(),_detail(b,x,up),"Review")
		if not edit:
			for e:Dictionary in b.rows:
				if e.id=="order":continue
				e.description=LOCKED+".\n\n"+e.description
				e.verb=""
				e.aux=""
				e.details={}
		return
	if b.tab==1:
		if edit:b.row("add","Add parts","Select from local stock or All parts","Add the highest-priority parts first. Use Move on any line to change its position.","Choose")
		var n:=0
		for k in x.filter:
			n+=1
			_article(b,x,k,stock.get(k,0),edit,n)
			if edit and x.filter.size()>1:
				b.row("raise/"+k,"Move   /   "+b.w.item(k),"Line %02d"%n,"The shuttle loads the first line before the second. Keep scarce or heavy parts near the top.","Earlier","Later")
	else:
		var keys:Array=(stock if b.tab==2 else b.w.net.items).keys()
		keys.sort_custom(func(a,c):return b.w.item(a).naturalnocasecmp_to(b.w.item(c))<0)
		for key:String in keys:
			if H.valid_solid(b.w.net.items,key):_article(b,x,key,stock.get(key,0),edit)
	if b.rows.is_empty() and b.query.is_empty():b.row("all","No parts listed","Use All parts to order ahead","You can choose any transportable solid here before production begins.","All parts")

static func invoke(b,r:Dictionary,action:String,aux:bool)->void:
	var o=b.w.orbit
	var s=o.routes
	if action.begins_with("edit/"):
		b.child("orbit",{"mode":action.get_slice("/",1),"id":r.pad})
		return
	if action in ["all","add","order"]:
		b.change_tab((3 if action=="all" else 1 if action=="order" else 2)-b.tab)
		return
	if r.phase!="stand" or r.mode!="off":
		b.tip(LOCKED)
		return
	var d:=-1 if aux else 1
	var n:int=b.quantity()*d
	var x:Dictionary=r.up if b.context.get("mode","")=="up" else r.back
	var k:=action.get_slice("/",1)
	match action.get_slice("/",0):
		"stand":r.stand=_list(s.connections(r,"cargo_bay"),r.stand,d)
		"cradle":r.cradle=_list([0]+s.connections(r,"cradle"),r.cradle,d)
		"dock":r.dock=posmod(r.dock+d,o.docks())
		"empty":r.empty=not r.empty
		"priority":r.priority=posmod(r.priority+d,4)
		"fill":x.fill=not x.fill
		"wait":x.wait=_list(STEPS,x.wait,d)
		"min":x.minimum=clampi(x.minimum+n,0,1600)
		"units":x.amount=clampi(x.amount+n,1,M.CELL_UNITS)
		"fluid":
			var choices:=[""]
			for key in M.PERMITTED:
				if key in b.w.net.items and b.w.net.items[key].fluid:choices.append(key)
			x.fluid=_list(choices,x.fluid,d)
		"part":
			if not H.valid_solid(b.w.net.items,k):return
			if not k in x.filter and x.filter.size()>=M.Bill.MAX_ROWS:
				b.tip("48 lines on this leg. Reduce a line to zero to remove it.")
				return
			var value:=clampi(int(x.filter.get(k,0))+n,0,2400)
			if value:x.filter[k]=value
			else:x.filter.erase(k)
		"raise":
			var keys:Array=x.filter.keys()
			if k not in keys:return
			var at:=keys.find(k)
			keys.remove_at(at)
			keys.insert(clampi(at-d,0,keys.size()),k)
			var sorted:={}
			for row:String in keys:sorted[row]=x.filter[row]
			x.filter=sorted
	b.rebuild()
