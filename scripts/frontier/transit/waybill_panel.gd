extends RefCounted
const Mixed:=preload("res://scripts/frontier/transit/consignment.gd")
const Policy:=preload("res://scripts/frontier/transit/policy.gd")
const Bill:=Mixed.Bill
const Holds:=Bill.Holds

static func start(d,b,line:Dictionary,first:=false)->void:
	var job:Dictionary=line.get("mixed",{"a":0,"b":0,"outgoing":{},"returns":{}}).duplicate(true)
	for side in ["a","b"]:
		if job[side]:continue
		var matches:=Mixed.candidates(d,line[side])
		if matches:job[side]=matches[0]
	b.open("dispatch",{"line":line.id,"stage":"waybill","job":job,"first":first},not first)

static func _label(d,id:int)->String:
	var net=d.w.net
	if not net.machines.has(id):return "Choose a hold"
	if net.machines[id].get("site_kind")=="pad":return "Launch pad %03d"%id
	return net.cards[net.machines[id].kind].name+" %03d"%id

static func overview(d,b,line:Dictionary)->void:
	var job:Dictionary=line.get("mixed",{})
	var summary:="One material" if line.item!="" else "Passenger only"
	var info:="Fit a store, warehouse or loading bay within 22 m of each platform. Use two cradles to exchange whole containers."
	if job:
		summary="%03d → %03d"%[job.a,job.b]
		if job.box:summary+="    /    Box exchange"
		info=_label(d,job.a)+"   →   "+_label(d,job.b)
		info+="\n"+("Lift the complete container and return its empty replacement." if job.box else _summary(d,job))
	b.row("waybill","Mixed freight",summary,info,"Edit" if job else "Set up","Detach" if job else "")
	if job:
		var fill:="occupied slots" if job.box else "parcels"
		var amount:int=Policy.required(line,16 if job.box else 192)
		b.row("minimum","Minimum load","%d %s"%[amount,fill if amount>1 else fill.trim_suffix("s")],"Wait for this amount at the origin. A passenger may set out earlier.","Raise","Lower")
		var secs:int=line.get("max_wait",0)
		b.row("mixed_wait","Wait for minimum","%d seconds"%secs if secs else "Until supplied","When some freight is ready, start a countdown. At zero, take the smaller load.","Longer","Shorter")

static func _summary(d,job:Dictionary)->String:
	return "Out    "+(d.w.goods(job.outgoing) if job.outgoing else "Any except returns")+"\nBack    "+(d.w.goods(job.returns) if job.returns else "Empty")

static func populate(d,b,line:Dictionary)->void:
	var c:Dictionary=b.context
	var job:Dictionary=c.job
	var net=d.w.net
	var a:Dictionary=net.machines.get(job.a,{})
	var z:Dictionary=net.machines.get(job.b,{})
	var box:bool=a.get("kind")=="cradle" or z.get("kind")=="cradle"
	b.heading("Freight manifest","LINE %03d   /   SWITCHBACK"%line.id,["Holds","Outbound","Return"])
	if b.tab==0:
		for side in ["a","b"]:
			var origin:bool=side=="a"
			var stop:int=line[side]
			var ids:=Mixed.candidates(d,stop)
			var which:="Load at " if origin else "Unload at "
			if not ids:
				b.row("missing/"+str(stop),which+d.label(stop),"No hold within 22 m","Build a storage container, warehouse, cargo bay or freight cradle beside this platform. Power the hold and station.","Pin platform")
				continue
			var site:int=job[side]
			var m:Dictionary=net.machines.get(site,{})
			var note:="Choose a powered hold."
			if m:
				var gauge:=Holds.ledger(net,site)
				note=Holds.status(net.items,m)+"\n"+Holds.payload(gauge)+"\n"+d.w.goods(m.stock)
			b.row("cycle/"+side,which+d.label(stop),_label(d,site),note,"Next hold" if ids.size()>1 else "Review load","Previous" if ids.size()>1 else "","%d of %d"%[ids.find(site)+1,ids.size()])
		var description:="Exchange the loaded box for an empty one. Unload the receiving cradle before the next delivery. Both cradles stay in place."
		if not box:description=_summary(d,job)+"\n\nSet limits under Outbound or Return. Every pickup checks actual receiver space, belt traffic, weight and stack sizes."
		var help:="16 slots   /   1,100 kg" if box else "32 slots   /   192 units   /   9,600 kg"
		if not c.first:description+="\n\nRecall trains before changing holds. Applying replaces the old cargo rules and keeps the timetable."
		b.row("agree","Exchange containers" if box else "Mixed loads",help,description,("Apply and start" if c.first else "Apply") if job.a and job.b else "")
		if not c.first:b.row("recall_all","Recall fleet","Finish unloading at home","Pauses service to edit this manifest. Return here when every train is home.","Recall")
		return
	if box:
		b.row("review","Whole containers","Every stack travels","Use intake limits on the cradle to choose what gets packed. A second cradle must supply an empty box.","Review holds")
		return
	var back:bool=b.tab==2
	var limits:Dictionary=job.returns if back else job.outgoing
	var skip:Dictionary=job.outgoing if back else job.returns
	var from:Dictionary=z if back else a
	var stock:Dictionary=from.get("stock",{})
	var step:int=c.get("step",10)
	var rule:="Return empty" if back else "Any available cargo"
	b.row("review","Review holds",rule if limits.is_empty() else "%d selected"%limits.size(),"Choose materials in loading order. Each number limits one trip. No selection means "+rule.to_lower()+".","Review","Clear list")
	b.row("increment","Change quantity by","× %d"%step,"Use Add or Reduce on each material. Reduce to zero to remove the rule.","Change")
	var keys:=limits.keys()
	for k in stock:
		if k not in keys:keys.append(k)
	for k in net.items:
		if k not in keys and Holds.valid_solid(net.items,k):keys.append(k)
	for k in keys:
		if k in skip:continue
		var quantity:int=limits.get(k,0)
		var note:="%d stored · %d per stack"%[stock.get(k,0),Holds.size_for(net.items[k])]
		b.row("cap/"+k,d.w.item(k),note,"Maximum per trip   %d\n\nChoose up to 192 parcels across 32 slots. Earlier selections load first."%quantity,"Add %d"%step,"Reduce" if quantity else "",str(quantity) if quantity else "")

static func invoke(d,b,line:Dictionary,action:String,arg:String,aux:bool)->void:
	var c:Dictionary=b.context
	var job:Dictionary=c.job
	match action:
		"missing":
			var id:=int(arg)
			d._menu._pin(b,d.stops[id].pos,d.label(id),id)
			return
		"cycle":
			var choices:=Mixed.candidates(d,line[arg])
			if choices.size()==1:b.change_tab(1 if arg=="a" else 2)
			elif choices:job[arg]=choices[posmod(choices.find(job[arg])+(-1 if aux else 1),choices.size())]
		"recall_all":d.recall(line.id)
		"review":
			if aux:job["returns" if b.tab==2 else "outgoing"].clear()
			else:b.change_tab(-b.tab)
		"increment":
			var steps:=[1,5,10,20,50,192]
			c.step=steps[(steps.find(c.get("step",10))+1)%steps.size()]
		"cap":
			var limits:Dictionary=job.returns if b.tab==2 else job.outgoing
			var count:=clampi(limits.get(arg,0)+c.get("step",10)*(-1 if aux else 1),0,192)
			if count:limits[arg]=count
			else:limits.erase(arg)
		"agree":
			var box:bool=d.w.net.machines.get(job.a,{}).get("kind")=="cradle"
			var message:=Mixed.configure(d,line,job.a,job.b,{} if box else job.outgoing,{} if box else job.returns)
			if message!="":b.tip(message)
			else:
				if c.first:line.enabled=true
				b.open("dispatch",{"line":line.id})
				return
	b.rebuild()
