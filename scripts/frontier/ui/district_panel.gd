extends RefCounted
## The rack faces the crew, the operator sees each bay and its remaining
## life. Actions use the displayed station, person and quoted roster size.
const Sounding:=preload("res://scripts/frontier/geo/sounding.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const F:=preload("res://scripts/frontier/ui/folio.gd")
const Residents:=preload("res://scripts/frontier/ui/residents_panel.gd")
const COPPER:=Color("ffc487")
const ASSIGN:="Use this home’s watch to run the selected equipment. Only that district’s work stops when its kits run out. Water, power and inbound freight stay available."
const RELIEF:="Set a local Precision cell to Life-support kit. Here at Hearth, select Relief and enable its line. Deliver kits to the rack, then restart the watch."
const RACK:="One kit supports one specialist for 30 minutes. Belt kits into Hearth or use Transfer. Return spent cases to a purifier. A full recovery drawer discards excess cases."

# A machine held by its district ignores automatic load settings. Keep
# the actual duty address with the note, including manual assignments.
static func site_pause(w:Node,site:int)->Dictionary:
	if site not in w.net.held or not w.get("districts"):return {}
	var d=w.districts
	var home:int=d.owner(site)
	if not d.hearth(home):return {}
	var text:String=d.name(home)+"   /   "
	if d.refuge(home):
		text+="Crew in shelter. "
		if w.net.machines[site].kind=="assembler":
			text+="Choose Life-support kit under Recipes and orders → Repeat. Confirming Repeat replaces queued orders. Return to Hearth → Relief to enable this line."
		else:text+="Use Relief at Hearth to run a kit line. Deliver one kit per resident and restart the watch."
	elif d.air_stop(home):text+="Oxygen empty. Restore water and power at Hearth. The watch resumes when oxygen recovers."
	else:return {}
	return {"home":home,"text":text}

static func visit_pause(b,site:int,home:int)->void:
	if site_pause(b.w,site).get("home",0)!=home:
		b.tip("Crew assignment changed. Review the site.")
		return
	b.child("district",{"id":home})

static func watch_status(d,id:int,stock:Dictionary={})->String:
	if not d.refuge(id) or d.members(id).is_empty():return d.note(id)
	var missing:int=d.members(id).size()-d.sealed(id)
	if missing>0:
		var instruction:String=d.kit_instruction(d.kit_balance(id) if stock.is_empty() else stock)
		if instruction!="":return instruction
		var state:="Relief active" if d.homes.get(id,{}).get("chain",0) else "Refuge"
		return "%s   ·   Short %d kit%s"%[state,missing,"" if missing==1 else "s"]
	if d.restart_shortage(id)!="":return "Refuge   ·   Restore life support"
	return "Ready to restart   ·   %d sealed"%d.sealed(id)

static func group_row(b,id:int)->void:
	var d=b.w.districts
	b.row("ward/"+str(id),d.name(id),watch_status(d,id),RACK,"Open district","Mark entrance","",b.WARN if d.paused(id) else b.TEXT)

static func invitation_row(b,key:String,title:String,offer:Dictionary)->void:
	var who:String=b.w.crew.NAMES[offer.slot]
	if offer.has("route"):
		var air:bool=offer.route=="life"
		var verb:="Life support" if air else "Review restart"
		var reason:String=offer.note+". "
		reason+="Check water, grid power and reserve power before "+who+" arrives." if air else "Review supplies at the home console before "+who+" arrives."
		b.row(key,title,offer.note,reason,verb,"","OPEN",b.WARN,{"invitation":offer,"reading":offer.note,"primary":{"verb":verb}})
		return
	var text:String=who+" needs a sealed life-support kit. Open kits cover the current watch. Belt supplies into Hearth or use Transfer at its rack."
	if not offer.slot:
		text="Inez needs a sealed kit from a precision cell. Allow 1 sterile water beyond the 6 for delivery. Belt the kit to Hearth or use Transfer at its rack."
	var details:={"invitation":offer,"reading":offer.note,"primary":{"verb":"Plan kit"},"secondary":{"verb":"Supply rack"}}
	b.row(key,title,offer.note,text,"Plan kit","Supply rack","OPEN",b.WARN,details)

static func visit_invitation(b,aux:bool)->void:
	var offer:Dictionary=b.current().details.invitation
	var local:bool=b.page=="district"
	var now:Dictionary=b.w.districts.invitation(b.subject() if local else b.w.career.housing.home,local)
	if now!=offer:
		b.tip("Arrival changed   ·   Review requirements")
		return
	if offer.get("route")=="life":
		b.child("life",{"id":offer.home})
		return
	if not offer.has("route") and not aux:
		b.child("plan",{"item":"life_kit","n":offer.kits})
		return
	if not local:b.child("district",{"id":offer.home})
	var target:="restart" if offer.get("route")=="restart" else "rack"
	for i in b.rows.size():
		if b.rows[i].id==target:
			b.choose(i)
			b._reveal()
			break

static func _posting(b,id:int,i:int)->void:
	var d=b.w.districts
	var who:String=b.w.crew.NAMES[i]
	var present:int=d.roster.get(i,0)
	var assigned:bool=present==id
	var note:String=d.name(present)
	var verb:="Post here"
	var text:="Accept the transfer from inside the new Hearth. The specialist will report to their current airlock, take a shuttle here and resume work after arrival."
	if assigned:
		verb=""
		text="Resident here. Open another furnished Hearth’s district console to change this posting."
		note="Waiting in refuge" if d.refuge(id) else "Oxygen empty" if d.air_stop(id) else "On watch"
	var reason:String=d.requirements(i,id,not assigned)
	if d.transit.has(i):
		var leg:Dictionary=d.transit[i]
		verb=""
		note="To "+d.name(leg.to)
		text="Reporting to airlock" if not leg.departed else "Shuttle   ·   %d s remaining"%ceili(leg.left) if leg.left>0. else "Waiting for a working cabin at the destination"
	elif not reason.is_empty() and not d.refuge(id):
		text=reason+". "+text
		note=reason
	elif not assigned and not d.console(id):verb="Mark entrance"
	b.row("post/"+str(i),who,note,text,verb,"","",b.OKAY if assigned and reason.is_empty() else b.TEXT,{"from":present})

# Only cargo already on an enabled route counts as inbound. A running job
# or a sealed kit at a cell never contributes to the restart quote.
static func _line(w:Node,m:Dictionary)->Dictionary:
	var local:int=m.stock.get("life_kit",0)
	var percent:=clampi(floori(m.progress*100.),0,99)
	var note:String=m.status
	var detail:="Mark the cell to inspect its ingredients and power. Isolate stops its relief circuit."
	if m.running:
		note="Making kit   ·   %d%%"%percent
		detail="Move finished kits from the cell to the Hearth rack by hand or belt."
	elif m.status.begins_with("Power deficit"):
		note="Power shortfall   ·   %d%%"%percent
		detail="This job needs %.2f kW. Check the grid forecast or lower the drive speed at the cell."%w.net.process_kw(m)
	elif m.status.begins_with("Needs "):
		var parts:Dictionary=w.net.incoming(m.id)
		for item in w.net.recipes.life_kit.inputs:
			if m.stock.get(item,0)>0 or parts.get(item,0)<=0:continue
			note="%s   ·   %d on the way"%[w.item(item),parts[item]]
			detail="Incoming supplies are still on the line. Production needs sterile water, a filter and a pressure seal."
			break
	if local:
		detail="Collect at this cell, then transfer to the Hearth rack. "+("Next kit   ·   %d%%"%percent if m.running else note)
		note="%d kit%s ready here"%[local,"" if local==1 else "s"]
	return {"note":note,"detail":detail}

static func _live_cell(w:Node,id:int)->Dictionary:
	var d=w.districts
	var line:int=d.homes.get(id,{}).get("chain",0)
	var m:Dictionary=w.net.machines.get(line,{})
	if not line or m.get("recipe","")!="life_kit" or d.owner(line)!=id:return {}
	return m

static func _wait_row(b,id:int)->void:
	var quote:Dictionary=b.w.districts.kit_watch(id)
	if quote.is_empty():return
	var name:="Cell %03d   ·   10 min limit"%quote.site
	var detail:="Return to normal time when a kit finishes or reaches the rack. Power loss, shade and solar alerts can stop the shift early. The crew stays in shelter until you restart the watch."
	b.row("wait_kit","Wait for next kit",name,detail,"Start shift","","",b.TEXT,quote)

static func _candidate(w:Node,home:int,m:Dictionary)->bool:
	if m.get("kind")!="assembler" or m.recipe=="life_kit":return false
	if not w.districts.refuge(home) or w.districts.owner(m.id)!=home:return false
	return "life_kit" in w.net.options(m.id,w.era(),w.sandbox)

static func _standby(b,home:int)->void:
	var w:Node=b.w
	var choices:=[]
	for m in w.net.machines.values():
		if not _candidate(w,home,m):continue
		choices.append({"site":m.id,"jobs":m.jobs.size(),"distance":w.actor.position.distance_to(m.pos)})
	choices.sort_custom(func(a,c):
		if a.jobs!=c.jobs:return a.jobs<c.jobs
		if a.distance!=c.distance:return a.distance<c.distance
		return a.site<c.site)
	for option:Dictionary in choices:
		var note:String="Precision cell   ·   "+Sounding.distance(option.distance)
		if option.jobs:note+="   ·   %d queued"%option.jobs
		var help:="Visit this cell. Choose Recipes and orders → Repeat → Life-support kit. Return to Hearth → Relief and enable the line."
		if option.jobs:help="Repeat replaces queued orders if confirmed. Prefer a free cell.\n"+help
		b.row("retask/"+str(option.site),w.works.site_name(option.site),note,help,"Mark site","Kit plan","%03d"%option.site,b.WARN if option.jobs else b.TEXT)
	var title:="Build a separate cell" if choices else "No local Precision cell"
	b.row("relief_build",title,"Life-support kit","Build a Precision cell in this district and choose Life-support kit. You can also carry sealed kits from a depot or receive a freight delivery.","Plan cell")

static func populate(b)->void:
	var w:Node=b.w
	var d=w.districts
	var id:int=b.subject()
	if b.page=="jurisdiction":
		b.heading("District assignment",w.works.site_name(id),[],false)
		if not d.can_assign(id):return
		var current:int=d.owner(id)
		var near:int=w.works.nearest("hearth",w.works.sites[id].pos)
		b.row("assign/0","Nearest Hearth",d.name(near),ASSIGN,"Use nearest","","AUTO" if not d.assignments.has(id) else "",b.TEXT,{"current":current})
		for p in w.hab.pieces.values():
			if p.kind!="hearth":continue
			b.row("assign/"+str(p.id),d.name(p.id),d.note(p.id),ASSIGN,"Assign","Inspect","HERE" if p.id==current else "",b.WARN if d.paused(p.id) else b.TEXT,{"current":current})
		return
	if not d.hearth(id):return
	var pages:=["Watch","Sites","Relief"]
	if w.era()>=3 or b.context.has("speaker"):pages.append("Residents")
	b.heading(d.name(id),"District service",pages,b.tab==1)
	if b.tab==3:
		Residents.rows(b,id)
		return
	if b.tab==1:
		for site in w.works.sites.values():
			if not d.can_assign(site.id) or d.owner(site.id)!=id:continue
			var closed:bool=site.id in w.net.held
			var status:String=w.works.site_state(site.id)
			var advice:=ASSIGN
			if closed:
				advice="Deliver kits to Hearth and restart the watch inside. Relief can run one supply line while the crew shelters." if d.refuge(id) else "Restore water and power to Hearth to replenish the oxygen supply. This equipment resumes when the air returns."
			elif status=="Output blocked":
				advice="Collect the output or clear the route to storage. Check the receiving machine for a full input. Assign changes which district operates this site."
			b.row("move/"+str(site.id),w.works.site_name(site.id),"Refuge" if closed and d.refuge(id) else "Low oxygen" if closed else status,advice,"Assign","Mark site","%03d"%site.id,b.WARN if closed or status=="Output blocked" else b.TEXT)
		if not b.rows and b.query=="":b.row("none","No local equipment","Automatic boundaries",ASSIGN,"")
		return
	if b.tab==2:
		var live:int=d.homes.get(id,{}).get("chain",0)
		if not d.refuge(id):
			b.row("none","Relief circuit","No emergency",RELIEF,"")
			return
		for m in w.net.machines.values():
			if m.recipe!="life_kit" or d.owner(m.id)!=id:continue
			var active:bool=live==m.id
			var line:=_line(w,m) if active else {"note":m.status,"detail":RELIEF}
			b.row("relief/"+str(m.id),w.works.site_name(m.id),line.note,line.detail,
				"Mark site" if active else "Enable line","Isolate" if active else "Mark site","%03d"%m.id,b.OKAY if active else b.TEXT,{"old":live})
		if live:_wait_row(b,id)
		if not b.rows:_standby(b,id)
		return
	var n:int=d.members(id).size()
	var local:bool=d.console(id)
	if d.refuge(id):
		var supply:Dictionary=d.kit_balance(id)
		var sealed:int=supply.rack
		var needed:int=supply.gap
		var reason:String=d.restart_shortage(id)
		var text:="%d sealed   ·   Cost %d"%[sealed,n]
		var help:="Spend one sealed kit per resident. Each resident gets 30 minutes."
		var title:="Resume the watch"
		var action:="Restart · spend %d kit%s"%[n,"" if n==1 else "s"]
		var route:="restart"
		var source:=0
		if needed:
			title="Supply the rack"
			text="Rack   ·   %d of %d sealed"%[sealed,n]
			help=reason+". Transfer kits from your pack, supply the rack by belt or run one line on Relief."
			var transfer:bool=w.ops.within_reach(id) and w.pilot.cargo.get("life_kit",0)>0
			action="Transfer" if transfer else "Relief"
			route="transfer" if transfer else "relief"
			var cell:=_live_cell(w,id)
			if supply.inbound and not supply.take and not supply.stow:
				text="%d on the way   ·   %d of %d sealed"%[supply.inbound,sealed,n]
				help="Only kits that have reached the rack can pay for the next watch. Confirm the restart once they arrive."
				if supply.inbound>=needed:
					title="Check incoming kits"
					action="Supply rack"
					route="transfer"
			elif transfer:
				title="Unload your pack"
				text="%d in pack   ·   %d of %d sealed"%[supply.carried,sealed,n]
				help="Move the kits from your pack to the Hearth rack. Confirm the restart separately."
			elif not cell.is_empty() and not supply.stow:
				var line:=_line(w,cell)
				help="Cell %03d   ·   %s. "%[cell.id,line.note]+line.detail
				if supply.take>0 and not supply.stow:
					title="Collect finished kits"
					var delta:Vector3=cell.pos-w.actor.position
					var nearby:bool=not local and w.ops.within_reach(cell.id)
					source=cell.id
					text="Output tray   ·   %s   ·   %03d°"%[Sounding.distance(delta.length()),Sounding.bearing(delta)]
					help="Use Take at the cell to move the finished kits to your pack. Return to "+d.name(id)+" and choose Unload your pack."
					if supply.take<needed:
						help+="\n\nYou can also wait for another kit here." if not d.kit_watch(id).is_empty() else "\n\nCheck the emergency circuit for the remaining kits."
					action="Open tray" if nearby else "Mark cell"
					route="tray" if nearby else "collect"
		elif reason!="":
			title="Restore life support"
			action="Life support"
			route="life"
			help=reason+". Open Life support for details. Your kits stay sealed."
		elif n==0:
			title="No residents"
			action=""
			route="idle"
			text="No residents   ·   %d sealed"%sealed
			help="No residents are assigned to this watch."
		if not local and route not in ["collect","tray"]:
			title="Return to Hearth"
			action="Mark entrance"
			route="mark"
			help="Return to the console inside Hearth. "+help
		b.row("restart",title,text,help,
			action,"Kit plan" if needed else "","",b.OKAY if route=="restart" else b.WARN,{"n":n,"at":local,"route":route,"source":source})
	var stock:Dictionary=w.net.machines[id].stock
	var text:=RACK
	if d.migration_cover(id):
		text="Deliver kits before you prove your first home or protection runs out. "+text
	var losses:int=d.homes.get(id,{}).get("discarded",0)
	if losses:text+="\nDiscarded   %d"%losses
	b.row("rack","Supply rack","%d sealed   ·   %d spent"%[d.sealed(id),stock.get("spent_kit",0)],text,
		"Transfer" if w.ops.within_reach(id) else "Mark entrance","Plan kits")
	if d.refuge(id):
		var cell:=_live_cell(w,id)
		var state:="Single supply line"
		if not cell.is_empty():
			state="Cell %03d   ·   "%cell.id
			if cell.stock.get("life_kit",0)>0:
				state+="Next kit   ·   %d%%"%clampi(floori(cell.progress*100.),0,99) if cell.running else cell.status
			else:state+=_line(w,cell).note
		b.row("relief","Emergency circuit",state,RELIEF,"Choose line")
		_wait_row(b,id)
	if not n and d.homes.get(id,{}).get("credit",0.)>0.:
		b.row("close","Retire open kits","No residents","Send the opened kits to the recovery drawer before dismantling this home. Remaining service time is lost.","Discard time","","",b.WARN)
	for i in w.crew.staff.size():_posting(b,id,i)
	var offer:Dictionary=d.invitation(id,true)
	if not offer.is_empty() and (offer.slot==0 or w.era()>=offer.slot+3):
		var title:String=w.crew.NAMES[offer.slot]+"   /   "+["Engineering","Biosystems","Flight"][offer.slot]
		if offer.kits or offer.has("route"):invitation_row(b,"invite",title,offer)
		else:
			var detail:="Connect a berth and galley to a working home. Check the crew list for room plans."
			if offer.slot==1:detail="Connect an analysis bench and cultivation rack to a home with a berth and galley."
			if offer.slot==2:detail="Connect a recovery cot to a home with a berth and galley. Power two masts at least 120 m apart."
			if not w.unlimited:detail+=" Keep a sealed kit ready for arrival."
			b.row("invite",title,offer.note,detail,"Room plans")
	var air_status:String=w.survival.home_status(id)
	var short_status:String="Proof pending" if not w.survival.proven(id) else "Operating" if w.survival.usable(id) else "Service required"
	b.row("life","Air and water",short_status,air_status+". Open the gauges to inspect water flow, oxygen and power.","Life support")
	b.row("name","District name",d.name(id),"The name on this Hearth also identifies its district in the watch log.","Rename" if local else "Mark entrance")

static func invoke(b,key:String,aux:bool)->void:
	var w:Node=b.w
	var d=w.districts
	var id:int=b.subject()
	var n:=key.get_slice("/",1).to_int()
	var row:Dictionary=b.current()
	if row.get("id")!=key:return
	if key.begins_with("ward/"):
		if aux:_mark(b,n)
		elif d.hearth(n):b.child("district",{"id":n})
		return
	if key.begins_with("assign/"):
		if aux and n:b.child("district",{"id":n})
		elif d.owner(id)!=row.details.current:b.tip("Assignment changed   ·   Review")
		else:b.tip(d.assign(id,n))
		return
	if not d.hearth(id):return
	if row.verb=="Mark entrance" and not aux:
		_mark(b,id)
		return
	match key.get_slice("/",0):
		"team":Residents.invoke(b,id,row,aux)
		"name":
			if d.console(id):b.lettering.begin(b,"District name",w.works.site_name(id),24,w.works.rename.bind(id))
		"rack":
			if aux:b.child("plan",{"item":"life_kit","n":maxi(1,d.members(id).size())})
			elif w.ops.within_reach(id):b.stores.supply_rack(b,id)
		"life":b.child("life",{"id":id})
		"invite":
			if row.details.has("invitation"):
				visit_invitation(b,aux)
				return
			b.child("orders")
			b.change_tab(4-b.tab)
		"wait_kit":
			if d.kit_watch(id)!=row.details:
				b.tip("Supply changed   ·   Review the circuit")
				return
			b.close()
			w.wait_for_kit(row.details)
		"restart":
			if aux:
				var need:int=d.members(id).size()-d.sealed(id)
				if need>0:b.child("plan",{"item":"life_kit","n":need})
				else:b.tip("Kits already delivered")
			elif row.details.route in ["collect","tray"]:
				var supply:Dictionary=d.kit_balance(id)
				if not d.refuge(id) or supply.site!=row.details.source or not supply.take or supply.stow:
					b.tip("Kit supply changed   ·   Check the rack")
				elif row.details.route=="tray":
					if not w.ops.within_reach(supply.site):
						b.tip("Return to the cell to collect kits")
						return
					b.child("transfer",{"id":supply.site})
					for i in b.rows.size():
						if b.rows[i].id=="stack/life_kit":
							b.choose(i)
							b._reveal()
							break
				else:_mark(b,supply.site)
			elif not d.console(id) or not d.refuge(id):
				b.tip("Watch changed   ·   Check the home console")
			elif row.details.route=="transfer":
				if w.ops.within_reach(id):b.stores.supply_rack(b,id)
				else:b.tip("Stand at the supply rack to transfer kits")
			elif row.details.route=="relief":_select_relief(b,id)
			elif row.details.route=="life":b.child("life",{"id":id})
			elif row.details.route=="restart":b.tip(d.restart(id,row.details.n))
		"close":b.tip(d.close_kit(id))
		"post":
			if d.roster.get(n)!=row.details.from:b.tip("Posting changed   ·   Review")
			elif row.verb!="":b.tip(d.move_person(n,id))
		"move":
			if aux:_mark(b,n)
			elif d.owner(n)==id:b.child("jurisdiction",{"id":n})
		"retask":
			if not _candidate(w,id,w.net.machines.get(n,{})):b.tip("Cell changed. Check Relief again.")
			elif aux:b.child("plan",{"item":"life_kit","n":maxi(1,d.members(id).size()-d.sealed(id))})
			else:_mark(b,n)
		"relief_build":b.child("plan",{"design":"assembler","n":1})
		"relief":
			if not n:_select_relief(b,id)
			elif d.homes[id].chain!=row.details.old:b.tip("Relief circuit changed   ·   Review")
			elif (row.aux if aux else row.verb)=="Mark site":_mark(b,n)
			else:b.tip(d.relief(id,0 if row.details.old==n else n))

static func _select_relief(b,id:int)->void:
	b.change_tab(2-b.tab)
	var cell:=_live_cell(b.w,id)
	if cell.is_empty():return
	var target:="relief/"+str(cell.id)
	for i in b.rows.size():
		if b.rows[i].id==target:
			b.choose(i)
			b._reveal()
			break

static func _mark(b,id:int)->void:
	if id not in b.w.works.sites:return
	b.w.pilot.pin=b.w.works.site_pin(id)
	b.close()

static func _gauge(b,margin:Rect2,d,id:int)->void:
	var width:float=(margin.size.x-11.*7.)/12.
	var amount:float=d.homes.get(id,{}).get("credit",0.)/d.KIT
	for i in 12:
		var cell:=Rect2(margin.position+Vector2(i*(width+7.),92.),Vector2(width,margin.size.y-92.))
		b.draw_rect(cell,D.STEEL)
		if i<d.sealed(id):
			# A solid seal band stays readable without relying on colour.
			b.draw_rect(cell.grow(-3.),D.MINT)
			D.rule(b,cell.position+Vector2(3.,13.),width-6.,D.DARK,4.)
		elif amount>0.:
			var fill:=cell.grow(-3.)
			fill.position.y+=fill.size.y*(1.-minf(1.,amount))
			fill.size.y*=minf(1.,amount)
			b.draw_rect(fill,COPPER)
			# The open neck is visible even with a nearly empty cartridge.
			var mark:=Vector2(cell.get_center().x,cell.position.y+8.)
			b.line(mark+Vector2(-6.,0.),mark+Vector2(0.,7.),D.LIGHT,3.)
			b.line(mark+Vector2(0.,7.),mark+Vector2(6.,0.),D.LIGHT,3.)
			amount-=1.

# In refuge the fuel gauge would be entirely empty. Keep each quantity at
# its physical location so a finished batch cannot read like paid service.
static func _kit_stores(b,r:Rect2,s:Dictionary)->void:
	var art:=minf(r.size.y,r.size.x*.18)
	var compact:=r.size.y<84.
	if compact:art=0.
	if art:
		D.Parts.draw(b,"life_kit",Rect2(r.position+Vector2.DOWN*(r.size.y-art)*.5,Vector2.ONE*art))
		r=r.grow_individual(-art-20.,0.,0.,0.)
	var width:=r.size.x*.25
	var labels:=["CELL %03d"%s.site if s.site else "CELL","ON BELT","PACK","RACK"]
	var counts:=[str(s.ready) if s.site else "—",str(s.inbound),str(s.carried),"%d / %d"%[s.rack,s.crew]]
	var focus:=3
	if s.stow:focus=2
	elif s.take:focus=0
	elif s.inbound and s.gap:focus=1
	for i in 4:
		var p:=r.position+Vector2.RIGHT*width*i
		var tint:=D.MINT if s.gap==0 and i==3 else (COPPER if focus==i else D.SILVER)
		if i:b.draw_rect(Rect2(p,Vector2(2.,r.size.y)),D.STEEL)
		p.x+=width*.5
		if compact:
			D.fit(b,p+Vector2.DOWN*r.size.y*.73,labels[i]+"  "+counts[i],22,width-12.,tint,b.strong,.5,16)
		else:
			D.fit(b,p+Vector2.DOWN*r.size.y*.25,labels[i],22,width-18.,tint,b.strong,.5)
			D.fit(b,p+Vector2.DOWN*r.size.y*.81,counts[i],mini(58,roundi(r.size.y*.52)),width-16.,tint if i==focus else D.LIGHT,D.TITLE,.5)

static func draw(b,r:Rect2,e:Dictionary)->void:
	var w:Node=b.w
	var d=w.districts
	var id:int=b.subject()
	if b.page=="jurisdiction":
		var choice:int=e.id.get_slice("/",1).to_int()
		id=choice if choice else w.works.nearest("hearth",w.works.sites[b.subject()].pos)
	D.heading(b,r,"District watch",e.name)
	F.actions(b,r,e)
	if not d.hearth(id):return
	var area:=r.grow_individual(0,-126.,0,-100.)
	if e.id.begins_with("team/"):
		Residents.draw(b,area,id,e)
		return
	var box:=Rect2(area.position,Vector2(area.size.x,clampf(area.size.y*.48,185.,296.)))
	b.draw_rect(box,D.DARK)
	var accent:=COPPER if d.paused(id) or d.migration_cover(id) or (not d.members(id).is_empty() and d.duration(id)<=1800.) else D.MINT
	b.draw_rect(Rect2(box.position,Vector2(6.,box.size.y)),accent)
	var margin:=box.grow(-26.)
	D.fit(b,margin.position+Vector2.DOWN*12.,d.name(id).to_upper(),21,margin.size.x*.64,D.SILVER,b.strong)
	D.fit(b,margin.position+Vector2(margin.size.x,12.),"%d ON SITE"%d.members(id).size(),22,margin.size.x*.36,accent,b.strong,1.)
	var supply:Dictionary=d.kit_balance(id) if d.refuge(id) and not d.members(id).is_empty() else {}
	D.fit(b,margin.position+Vector2.DOWN*64.,watch_status(d,id,supply),35,margin.size.x,accent,D.TITLE)
	if supply.is_empty():_gauge(b,margin,d,id)
	else:_kit_stores(b,margin.grow_individual(0.,-92.,0.,0.),supply)
	var body:=area.grow_individual(0,-box.size.y-22.,0,0)
	D.fit(b,body.position+Vector2.DOWN*19.,e.note,26,body.size.x,D.INK,b.strong)
	D.note(b,body.grow_individual(0,-55.,0,0),e.description,23)
