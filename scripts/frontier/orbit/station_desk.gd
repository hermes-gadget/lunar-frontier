extends RefCounted
## The launch ledger owns navigation and the action strip. The room owns
## every attachment decision, including the final quote and crane motion.
const P:=preload("res://scripts/frontier/orbit/plans.gd")
const Life:=preload("res://scripts/frontier/orbit/housekeeping.gd")
const M:=Life.M
const Resupply:=preload("res://scripts/frontier/orbit/resupply.gd")
const TradePanel:=preload("res://scripts/frontier/orbit/trade_panel.gd")
const Trade:=TradePanel.Trade
const Chart:=preload("res://scripts/frontier/orbit/deck_chart.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const ICE:=Color("9bdaec")
const GOLD:=Color("ffbb76")

static func handles(mode:String)->bool:
	return mode in ["construction","utilities","exchange"]

static func _short(o,bill:Dictionary)->Dictionary:
	var missing:={}
	for key:String in bill:
		var n:int=bill[key]-o.dry().get(key,0)
		if n>0:missing[key]=n
	return missing

static func _power(kind:String)->String:
	return "%.2f kW load   /   %.2f kW heat"%P.DEMAND[kind]

static func _plans(b)->void:
	var o=b.w.orbit
	var s=o.station
	var here:bool=o.where=="orbit"
	b.heading("Station construction","Cairn    /    %d of %d modules"%[s.modules.size(),P.CAP],[],false)
	var sockets:Array=s.sockets()
	var method:="Place on EVA" if o.room.eva else "Aim crane"
	for kind:String in P.PROJECTS:
		var bill:Dictionary=P.COST[kind]
		var short:=_short(o,bill)
		var reason:String=s.technology(kind) if o.online() else "Deploy Cairn first"
		if s.project:reason="Finish the current lift first"
		var note:=_power(kind)
		var status:="Ready"
		var preview:={}
		# Illustrate one physical option. Nothing here reserves this face.
		for socket in sockets:
			var q:Dictionary=s.quote(kind,socket.id,socket.face,"crane",false)
			if not preview or not q.fit:preview=q
			if not q.fit:break
		if not reason:
			if not preview:reason="No open pressure ports"
			elif preview.fit:reason=preview.fit
		if reason:status="Hold"
		elif short:status="Short"
		elif not here:status="Aboard"
		var text:String=P.NOTE[kind]
		if reason:text+="\n"+reason
		elif not here:text+="\nBoard Cairn to choose the attachment."
		elif o.room.eva:text+="\nUse an open port within 7.5 m. Stand clear of the lift."
		else:text+="\nChoose an open port from a cabin or use the exterior airlock for EVA."
		if short:text+="\nDeliver   "+b.w.goods(short)
		var detail:={"bill":bill,"plan":kind,"preview":preview}
		b.row("plan/"+kind,P.TITLE[kind],note,text,method if here and not reason else "Supply plan",
			"Supply plan" if here and not reason else "",status,GOLD if short or reason else ICE,detail)

static func _services(b)->void:
	var s=b.w.orbit.station
	var g=s.life
	var transition:="Eclipse" if g.sunlit else "Sunrise"
	b.row("grid","Power and storage","%s in %d s"%[transition,ceili(g.until)],
		"Each solar wing adds 22 kW in sunlight and a 1.4 kWh battery. Charge before the 180 s eclipse. The core keeps an emergency supply.",
		"Modules","Projects","%d held"%g.fault.size() if g.fault else "Live",GOLD if g.fault else ICE)
	b.row("heat","Heat rejection","%.1f kW free"%(g.rejected-g.heat),
		"Each live thermal wing removes up to 18 kW. If the heat limit stops a module, switch off a less urgent load or add cooling.","Modules","Projects")
	b.row("spin","Wheel drive","%.2f rpm"%[g.speed*60./TAU],
		"Power the wheel to reach 1.92 rpm in 18 s. The drive needs 2 kW extra while starting. Allow up to 135 s to coast to rest.","Modules","Projects")
	b.row("watch","Crew reserves","%d of 12 residents"%g.crew,
		"Each watch consumes one meal or two fresh portions per 450 s. Supply air, oxygen or water for recycling. An oxygen cartridge can also refill the reserve.","Crew","Exchange")

static func _modules(b)->void:
	var o=b.w.orbit
	var s=o.station
	var ids:Array=s.modules.keys()
	ids.sort()
	for id:int in ids:
		var module:Dictionary=s.modules[id]
		var key:String=module.kind
		var reason:String=s.life.fault.get(id,"Online")
		var permanent:bool=id==1
		var action:="Services" if permanent else "Switch off" if module.enabled else "Switch on"
		var note:=_power(key)
		var text:String=P.NOTE[key]
		if not permanent:
			text+="\nAttached to "+s.node_name(module.parent)+"   /   "+P.LABEL[module.face]
			if not s.online(id):text+="\n"+reason
			if o.trade.jobs.has(id):text+="\n"+o.trade.status(id)
		b.row("unit/"+str(id),s.node_name(id),note,text,action,"" if permanent else "Removal",
			"On" if s.online(id) else "Off" if not module.enabled else "Held",ICE if s.online(id) else GOLD,
			{"unit":id,"enabled":module.enabled,"module":key})

static func _release(b,id:int)->void:
	var s=b.w.orbit.station
	b.heading("Recover module","Cairn    /    Structural review",[],false)
	if id<=1 or id not in s.modules:
		b.row("back","Module unavailable","Check the structure","Return to the module list.","Back")
		return
	var reason:String=s.release_reason(id)
	var key:String=s.modules[id].kind
	var text:="Recover all listed parts into station storage. Removing the module ends its services."
	if reason:text=reason+".\n"+text
	b.row("release",s.node_name(id),_power(key),text,"Back" if reason else "Confirm removal","" if reason else "Keep",
		"Held" if reason else "Recover",GOLD,{"unit":id,"module":key,"bill":P.COST[key],"blocked":reason!=""})

static func _crew(b)->void:
	var o=b.w.orbit
	var g=o.station.life
	var current:=floori(g.crew/3.)
	for n in Life.TEAMS.size():
		var team:Array=Life.TEAMS[n]
		var title:String=team[0]+" watch"
		var roster:String="   ·   ".join(team[1])
		var text:String=team[2]
		var action:="Reserves"
		var status:="On station" if n<current else "Later"
		if n==current:
			var reason:String=g.need()
			var short:=_short(o,Life.TRANSFER)
			if g.onboard():
				status="In flight"
				text+="\nAboard Oriole from pad %03d."%g.onboard()
			elif g.call:
				action="Cancel call"
				status="Booked"
				text+="\nThree meals and one life-support kit reserved. Send Oriole without booking a pilot seat. At zero minimum the crew may fly without freight."
				if reason:text+="\n"+reason
			elif reason:
				status="Held"
				text+="\n"+reason
			elif short:
				status="Short"
				text+="\nDeliver   "+b.w.goods(short)
			else:
				action="Invite three"
				status="Ready"
				text+="\nReserve three meals and one life-support kit. Send Oriole without a pilot. Set the cargo minimum to zero for a crew-only flight."
		elif n>current:text+="\nWelcome the previous watch first."
		b.row("watch/"+str(n),title,roster,text,action,"Exchange",status,ICE if n<current else GOLD,{"crew":g.crew,"call":g.call})

static func _exchange(b)->void:
	b.heading("Orbital exchange","Cairn    /    Industry and trade",["Orders","In progress","Lunar use"],false)
	TradePanel.rows(b)
	var prefix:String=["trade/order/","trade/live/","trade/return/"][b.tab]
	b.rows=b.rows.filter(func(row):return row.id.begins_with(prefix) or row.id=="trade/locked")
	if not b.rows:b.row("idle","No active orders","Station workshops","Select an order to review materials and the receiving module.","Orders")

static func populate(b)->void:
	var mode:String=b.context.mode
	if mode=="construction":_plans(b)
	elif mode=="exchange":_exchange(b)
	elif b.context.has("release"):_release(b,b.context.release)
	else:
		b.heading("Station utilities","Cairn    /    Operations",["Services","Modules","Crew"],b.tab==1)
		if not b.w.orbit.online():
			b.row("projects","Deploy Cairn","Station offline","Review the costs before launching the core.","Projects")
		elif b.tab==1:_modules(b)
		elif b.tab==2:_crew(b)
		else:_services(b)

static func _open(b,mode:String,id:=0)->void:
	var next:={"mode":mode,"id":b.subject()}
	if id:next.release=id
	b.child("orbit",next)

static func _invite(o,d:Dictionary)->String:
	var g=o.station.life
	if d.call!=g.call or d.crew!=g.crew:return "Watch changed. Review the roster."
	if g.call:
		if g.onboard():return "Transfer already in flight"
		var room:Dictionary=o.dry().duplicate()
		M.add(room,o.routes.inbound().stock)
		# inbound already reserves the pending watch provisions.
		if not M.Holds.fits(o.w.net.items,room,o.cells(),o.limit()):return "Clear space for the returned provisions"
	return g.invite()

static func invoke(b,id:String,aux:bool)->void:
	var row:Dictionary=b.current()
	if row.get("id")!=id:return
	var action:String=row.aux if aux else row.verb
	if not action:return
	var o=b.w.orbit
	var s=o.station
	var d:Dictionary=row.details
	var err:=""
	match id.get_slice("/",0):
		"back":b.back();return
		"plan":
			if aux or action=="Supply plan":
				b.child("orbit",{"mode":"resupply","id":b.subject(),"design":d.plan})
				return
			if o.where!="orbit":b.tip("Board Cairn first");return
			err=o.room.plan(d.plan)
			if not err:b.close();return
		"unit":
			if d.unit not in s.modules or s.modules[d.unit].kind!=d.module:err="Module changed. Review again."
			elif aux:_open(b,"utilities",d.unit);return
			elif d.unit==1:b.change_tab(-b.tab);return
			elif s.modules[d.unit].enabled!=d.enabled:err="Breaker changed. Review again."
			else:err=s.switch_module(d.unit)
		"release":
			if aux or d.blocked:b.back();return
			if d.unit not in s.modules or s.modules[d.unit].kind!=d.module:err="Module changed. Review again."
			else:
				err=s.remove(d.unit)
				if not err:b.back();b.tip("Parts recovered");return
		"watch":
			if aux:_open(b,"exchange");return
			if id=="watch":b.change_tab(2-b.tab);return
			if action=="Reserves":b.change_tab(-b.tab);return
			err=_invite(o,d)
		"grid","heat","spin","projects":
			if aux or id=="projects":_open(b,"construction")
			else:b.change_tab(1-b.tab)
			return
		"idle":b.change_tab(-b.tab);return
		"trade":
			err=TradePanel.act(b,id,aux)
			if not err and id.begins_with("trade/order/"):
				b.change_tab(1-b.tab)
				var live:=id.replace("trade/order/","trade/live/")
				for i in b.rows.size():
					if b.rows[i].id==live:b.choose(i);b._reveal();break
				return
	b.rebuild()
	if err:b.tip(err)

# A slow-burn recipe and rotating floor read live state on each draw.
# The bill and the command stay tied to the row the operator selected.
static func _metrics(b,r:Rect2,rows:Array)->void:
	b.draw_rect(r,D.DARK)
	var step:=r.size.x/rows.size()
	for i in rows.size():
		var row:Array=rows[i]
		var p:=r.position+Vector2(i*step+14.,0)
		var width:=step-28.
		if i:b.draw_line(p+Vector2(-14.,13.),p+Vector2(-14.,r.size.y-13.),D.STEEL,1.5)
		D.fit(b,p+Vector2.DOWN*24.,row[0],20,width,D.SILVER,b.strong)
		D.fit(b,p+Vector2.DOWN*(r.size.y*.59),row[1],29,width,GOLD if row[2]>1. else D.MINT,D.TITLE)
		var rule:=Rect2(p+Vector2.DOWN*(r.size.y-15.),Vector2(width,5.))
		b.draw_rect(rule,D.STEEL)
		rule.size.x*=clampf(row[2],0.,1.)
		b.draw_rect(rule,GOLD if row[2]>1. else ICE)

static func _ratio(label:String,value:float,limit:float,unit:String)->Array:
	return [label,"%.1f / %.1f %s"%[value,limit,unit],value/maxf(.01,limit)]

static func _vitals(o,id:String)->Array:
	var g=o.station.life
	if id.begins_with("watch"):
		var watches:=maxf(1.,g.crew/3.)
		return [["Residents","%d / 12"%g.crew,g.crew/12.],
			["Food reserve","%.1f min"%(g.food/watches/60.),g.food/g.pantry],
			["Air reserve","%.1f min"%(g.water/watches/60.),g.water/g.air_cap]]
	if id=="spin":
		return [["Wheel / 1.92 rpm","%.2f rpm"%(g.speed*60./TAU),minf(1.,g.speed*60./(Life.RPM*TAU))],["Online","%d of %d"%[g.ok.size(),o.station.modules.size()],float(g.ok.size())/maxi(1,o.station.modules.size())],["Stable service","%.1f min"%(g.supplied/60.),minf(1.,g.supplied/3600.)]]
	return [_ratio("Served / demand",g.load_kw,g.demand,"kW"),
		_ratio("Heat / capacity",g.heat,g.rejected,"kW"),_ratio("Charge",g.charge,g.capacity,"kWh")]

static func _bill(b,r:Rect2,e:Dictionary)->void:
	var parts:Dictionary=e.details.bill
	var recover:bool=e.id=="release"
	var width:=r.size.x*.5
	var spacing:=r.size.y/ceili(parts.size()*.5)
	for i in parts.size():
		var k:String=parts.keys()[i]
		var amount:int=b.w.orbit.dry().get(k,0)
		var line:=Rect2(r.position+Vector2(width*(i%2),floori(i*.5)*spacing),Vector2(width-9.,spacing))
		var ink:=D.GREEN if recover or amount>=parts[k] else D.RED
		D.rule(b,line.position,line.size.x)
		var side:=minf(spacing-6.,44.)
		D.Parts.draw(b,k,Rect2(line.position+Vector2(0,(spacing-side)*.5),Vector2.ONE*side))
		var y:=line.get_center().y
		var caption:="+%d"%parts[k] if recover else "%d / %d"%[amount,parts[k]]
		var number:=minf(width*.33,99.)
		D.fit(b,Vector2(line.position.x+side+6.,y),b.w.item(k),22,line.size.x-side-number-10.,D.INK,b.strong)
		D.fit(b,Vector2(line.end.x,y),caption,23,number,ink,b.strong,1.)

static func draw(b,r:Rect2,e:Dictionary)->void:
	if not e:return
	var o=b.w.orbit
	var d:Dictionary=e.details
	D.heading(b,r,e.note,e.name,e.readout,D.GREEN if e.tint==ICE else D.NOTE)
	var area:=r.grow_individual(0.,-132.,0.,0.)
	var text:String=e.description
	var height:=area.size.y
	if d.has("bill") or d.has("unit"):
		var bill_height:=0.
		if d.has("bill"):
			bill_height=ceili(d.bill.size()*.5)*48.+31.
			if height<bill_height+112.:
				text=("Recover   " if e.id=="release" else "Required   ")+b.w.goods(d.bill)+"\n"+text
				bill_height=0.
		var chart_height:=minf(415.,height-bill_height-124.)
		if chart_height>=105.:
			var preview:Dictionary=d.get("preview",{})
			var target:Vector3i=preview.piece.cell if preview else Vector3i.ZERO
			var kind:String=d.plan if preview else ""
			var selected:int=preview.parent if preview else d.get("unit",0)
			var pos:Vector3=o.room.at if o.where=="orbit" else Vector3.ZERO
			Chart.draw(b,Rect2(area.position,Vector2(area.size.x,chart_height)),o.station.modules,selected,pos,target,kind,preview.get("fit",""))
			area=area.grow_individual(0.,-chart_height-14.,0.,0.)
		if bill_height>0.:
			var header:="Recovered parts" if e.id=="release" else "In Cairn storage    /    Required"
			D.fit(b,area.position+Vector2.DOWN*14.,header,21,area.size.x,D.NOTE,b.strong)
			_bill(b,Rect2(area.position+Vector2.DOWN*31.,Vector2(area.size.x,bill_height-31.)),e)
			area=area.grow_individual(0.,-bill_height-9.,0.,0.)
	elif e.id.begins_with("trade/"):
		var key:String=e.id.get_slice("/",3)
		if key in Trade.LINES:
			var job_id:int=e.id.get_slice("/",2).to_int()
			var recipe:Dictionary=Trade.LINES[key]
			var job:Dictionary=o.trade.jobs.get(job_id,{})
			if job.get("key")==key and height>212.:
				var elapsed:float=recipe.seconds-job.remaining if job.stage!="waiting" else 0.
				_metrics(b,Rect2(area.position,Vector2(area.size.x,113.)),[_ratio("Processing",elapsed,recipe.seconds,"s"),["Collected",str(o.trade.completed.get(key,0)),0.]])
				text=o.trade.status(job_id)+"\n"+text
				area=area.grow_individual(0.,-128.,0.,0.)
			elif height>275.:
				var cost:Dictionary=recipe.stock.duplicate()
				M.add(cost,recipe.bulk)
				var gap:Dictionary=o.trade.shortage(key)
				var supplied:int=M.sum(cost)-M.sum(gap)
				_metrics(b,Rect2(area.position,Vector2(area.size.x,106.)),[
					["Inputs on hand","%d / %d"%[supplied,M.sum(cost)],float(supplied)/maxi(1,M.sum(cost))],
					["Process","%.0f s"%recipe.seconds,0.],["Collected",str(o.trade.completed.get(key,0)),0.]])
				area=area.grow_individual(0.,-122.,0.,0.)
	elif o.online() and height>214.:
		_metrics(b,Rect2(area.position,Vector2(area.size.x,114.)),_vitals(o,e.id))
		area=area.grow_individual(0.,-134.,0.,0.)
		if e.id in ["heat","grid"]:
			text="Generating %.2f kW   ·   %s in %d s\n"%[o.station.life.produced,"Eclipse" if o.station.life.sunlit else "Sunrise",ceili(o.station.life.until)]+text
		elif e.id.begins_with("watch") and o.station.life.shortage():text=o.station.life.shortage()+"\n"+text
	D.note(b,area,text,23,D.INK)
