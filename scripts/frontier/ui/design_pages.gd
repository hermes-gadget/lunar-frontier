extends RefCounted
const CivicPlans:=preload("res://scripts/frontier/hab/civic_plans.gd")
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const Operator:=preload("res://scripts/frontier/dig/operator.gd")
const LINK:={
	"power":["Power lead","Start at either terminal. For routes over 185 m, use a pair of substations."],
	"belt":["Conveyor","Start at a machine’s output and finish at an input. A splitter can feed several lines."],
	"lift":["Vertical conveyor","Start at the output. Choose an input on another level to route the belt up or down."],
	"pipe":["Pipe","Run one fluid per pipe. A pump raises the line’s reach from 12 m to 84 m above its outlet."],
}
const BRUSH:={"dig":"Freehand cutter","fill":"Place spoil","grade":"Grade pad","tunnel":"Tunnel profile"}
const MODES:=["single","line","rectangle","perimeter"]
const COLOURS:=["Orange","Marine","Ice","Amber","Lilac","Ivory","Graphite"]
const NAMES:={"style":"Build pattern","paint":"Paint trim","isolate":"Section cut","grade":"Tunnel grade",
	"east":"East offset","north":"North offset","elevation":"Vertical offset","tier":"Line tier",
	"filter":"Product filter","width":"Width","height":"Height","length":"Length"}
const VERBS:={"width":"Widen 1 m","length":"Extend 1 m","height":"Add 1 m","grade":"Raise grade",
	"east":"East 25 cm","north":"North 25 cm","elevation":"Raise 25 cm","filter":"Choose product",
	"tier":"Next tier","style":"Next pattern","paint":"Next colour","isolate":"Raise cut"}
const PASS_COMMANDS:={"count":["Add stroke","Remove stroke"],"grade":["Raise grade","Lower grade"],
	"lift":["Raise 25 cm","Lower 25 cm"],"width":["Widen 1 m","Narrow 1 m"],"height":["Raise 1 m","Lower 1 m"]}
const ACTIONS:={
	"links":["Connect","Power and transport","Start a power lead at either end. For cargo or water, start at the output. Add supports along the route."],
	"earth":["Earthworks","Cut, fill and grade","Dig into rock, level a building site or drive a tunnel. The preview shows excavation volume and any clearance issues."],
	"blueprints":["Design library","Save or place a plan","Record a group of installed pieces or project a saved design. Use the planner to check the parts available here."],
	"dismantle":["Dismantle","Recover one piece","Aim at a machine, building piece or line. Review the returned materials and disconnected lines before removing it."],
	"relocate":["Move equipment","Adjust position or orientation","Select a machine. Rotate in place or release the aim lock to move it. Review changed connections and costs before confirming."],
	"sample":["Sample","Copy one installation","Aim at an installed piece to copy its design. If its recipe is available, the new projection starts with that recipe."],
	"settings":["Tool options","Offsets and shortcuts","Configure the active tool, assign shortcuts or isolate a floor for interior work."],
	"undo":["Undo last build","Recover installed parts","Recover the last construction if it is still safe to remove. This can include a whole floor or design."],
	"selection":["Select pieces","Record or salvage a group","Select the anchor first. Add installed pieces, then review the group before saving a design or recovering materials."],
	"mast":["Survey mast","Elevated construction","Use a nearby survey mast to look down on the site while building."]
}

func _action(b,key:String)->void:
	var item:Array=ACTIONS[key]
	if key=="undo":
		# Work backwards exactly as Works.undo does, without consuming empty
		# entries merely because the player opened the inspector.
		var works=b.w.works
		var ids:=[]
		for i in range(works.history.size()-1,-1,-1):
			var pending:Dictionary=works.history_item(i)
			if pending.has("refit"):
				var n:int=pending.ids.size()
				var caption:="Pressure refit   /   %d panel%s"%[n,"" if n==1 else "s"]
				b.row(key,"Undo pressure refit",caption,"Restore the original pieces on site.","Undo refit","","",b.TEXT,pending)
				return
			ids=pending.ids
			if ids:break
		var note:String="No recent construction"
		if ids:
			var id:int=ids.front()
			if id in works.sites:note=works.cards[works.sites[id].kind].name
			elif id in b.w.net.links:note=LINK[b.w.net.links[id].kind][0]
			if ids.size()>1:note+="    + %d"%(ids.size()-1)
		b.row(key,item[0],note,item[2],"Undo build" if ids else "","","",b.TEXT,{"ids":ids})
		return
	var action:="Equip" if key in ["selection","sample","dismantle","relocate"] else "Use" if key=="mast" else "Open"
	b.row(key,item[0],item[1],item[2],action)

func _summary(plan:Dictionary)->String:
	return "%d piece%s   ·   %d internal link%s"%[plan.parts.size(),"" if plan.parts.size()==1 else "s",plan.links.size(),"" if plan.links.size()==1 else "s"]

# Stock lookup leaves the active design and recipe alone. Only a deliberate
# recipe request changes the part selected in the field fabricator.
func open_part(b,part:String)->void:
	var w:Node=b.w
	if not b.current().get("details",{}).get("bill",{}).has(part):return
	var key:String=w.Job.recipe(w,part)
	if key=="":
		b.child("catalog",{"output":part})
		return
	var design:String=b.current().id
	if w.Job.opening(w) and design in w.Job.PROJECTS:w.survival.select_project(design)
	else:w.job_design=design
	w.job_part=part
	w.resume_recipe=""
	w.open_recipe(key,true)

func populate(b)->void:
	var w:Node=b.w
	var kit=w.work
	match b.page:
		"build":
			var groups:=["Available","Home","Structure","Production","Power","Logistics","Favourites","Recent"]
			for card in w.works.cards.values():
				if card.category not in groups:groups.append(card.category)
			var starter:bool=not w.sandbox and w.career.era==1 and not b.context.has("assign_slot") and not b.context.has("ingredient")
			if starter:groups.push_front("First line")
			var assign:bool=b.context.has("assign_slot")
			if not assign:groups.append("Utilities")
			var title:="Construction"
			if assign:
				# The ordinary catalogue can remember Utilities, a category
				# which has no assignable designs and is absent in a picker.
				if b.tab>=groups.size():b.tab=0
				title="Slot %d   /   %s"%[b.context.assign_slot,w.pilot.bars.names[w.pilot.bars.active]]
			b.heading(title,"Field kit    /    "+w.career.name_for(),groups)
			var group:String=groups[b.tab] if b.query=="" else "Results"
			if group=="Utilities":
				for op in ["links","earth","blueprints","dismantle","relocate","sample","settings"]:
					_action(b,op)
				return
			var stock:Dictionary=w.works.available(w.actor.position)
			var offers:Dictionary={} if w.unlimited else b.Locator.offers(w,b.Locator.inventory(w,{},"build"))
			var keys:Array=w.works.cards.keys()
			if group=="Available" and w.Job.opening(w):
				# Keep both opening designs together, with the selected one first.
				var first:String=w.Job.project(w)
				for design in w.Job.PROJECTS:
					keys.erase(design)
					keys.push_front(design)
				keys.erase(first)
				keys.push_front(first)
			elif group=="First line":keys=["digger","press","depot","solar","battery","pylon","junction"]
			elif group=="Results":
				# An exact part code takes precedence over partial matches, e.g.
				# "press" should reach the press before a pressure corridor.
				var code:String=b.query.strip_edges().to_lower()
				if code in keys:
					keys.erase(code)
					keys.push_front(code)
			elif group=="Favourites":keys=w.pilot.favourites
			elif group=="Recent":
				keys=[]
				for site in w.works.sites.values():
					keys.erase(site.kind)
					keys.push_front(site.kind)
			for k in keys:
				var card:Dictionary=w.works.cards[k]
				if group not in ["First line","Available","Results","Recent","Favourites"] and card.category!=group:continue
				var allowed:bool=card.era<=w.era()
				if group=="Available" and not allowed:continue
				var bill:Dictionary=w.Job.hearth(w) if k=="hearth" and not w.home_site.is_empty() else card.cost
				var missing:=Supply.shortfall(bill,stock)
				var fit:bool=missing.is_empty() or w.unlimited
				var tag:="READY" if fit else "PLAN"
				if not allowed:tag="ERA %02d"%(card.era+1)
				var size:Vector3=card.size
				var note:="%s    /    %.1f × %.1f m"%[card.category,size.x,size.z]
				if card.get("kw",0.)>0.:note+="    /    %.2f kW"%card.kw
				if not allowed:note="Unlocks in "+w.career.ERAS[card.era]
				var verb:="Assign" if b.context.get("return_to_bar",false) else "Assign & equip" if assign else "Place" if fit else "Preview"
				b.row(k,("★   " if k in w.pilot.favourites else "")+card.name,note,card.description,verb if allowed else "View era","Unstar" if k in w.pilot.favourites else "Favourite",tag,b.OKAY if allowed and fit else b.WARN,{"stock":stock,"bill":bill,"missing":{} if w.unlimited else missing,"offers":offers if allowed else {}})
		"links":
			b.heading("Connect","Power and transport",[],false)
			var source:int=b.context.get("source",0)
			for k in LINK:
				if k in ["belt","lift"] and w.era()<1:continue
				var quote:=line_quote(w,k,source)
				var cost:String=w.goods(quote.rate) if quote.rate.size()==1 else "%d parts"%w.net.total(quote.rate)
				var note:="First %d m   ·   "%quote.range+cost
				var name:String=LINK[k][0]
				var advice:String=LINK[k][1]
				if quote.hose:
					name="Water hose"
					advice="Start at the oxygen station outlet. Run water to the Hearth inlet. Keep the rise within 12 m."
					if w.era()>=3:advice="Run water from the station to a water inlet. Keep the rise within 12 m."
				elif k=="power" and w.era()<w.works.cards.pylon.era:
					advice="Start at either end. Walk to the other terminal. Link an array to power both."
				b.row(k,name,note,advice,"Start link","","",b.TEXT,quote)
		"earth":
			b.heading("Earthworks","Grade and excavate",[],false)
			var purpose:={"dig":"Recover loose spoil","fill":"Raise ground with spoil","grade":"Level a building site","tunnel":"Cut an underground passage"}
			for k in BRUSH:
				b.row(k,BRUSH[k],purpose[k],"Aim at bare terrain. Adjust width, height, length and profile under tool options. Cutting consumes charge. The preview protects people and structures. Larger profiles unlock with heavy industry.","Equip")
			if w.era()>=5:
				var card:Dictionary=w.works.cards.roadheader
				var stock:Dictionary=w.works.available(w.actor.position)
				b.row("roadheader",card.name,"Powered excavation",card.description,"Build","","",b.TEXT,{"stock":stock})
		"blueprints":
			if kit.remote and not b.context.has("relay"):b.context.relay=kit.remote
			b.heading("Design library","Relay %03d"%kit.remote if kit.remote else "Construction",[])
			if b.context.get("relay",0)!=kit.remote:
				b.row("disconnect","Link lost","Back to the operator","Reopen Settlements to check power and atmosphere before projecting a design.","Close")
				return
			if w.era()<1:
				b.row("lock","Site survey pending","Commission Hearth","Unlock this tool in Foundations.","")
				return
			if not kit.remote:
				b.row("new","Record a design","Select installed pieces","The first selection sets the anchor. Include machines, decks and fixtures to duplicate their layout, recipes and internal links. Materials come from the local site.","Select pieces")
			elif not w.works.templates:
				b.row("blueprints","No saved designs","Remote survey","Leave the mast and open the Design library on foot. Record installed pieces, then return here to project the design.","Back to view")
			for p in w.works.plans.values():
				var n:int=p.parts.size()-p.built.size()
				b.row("draft/"+str(p.id),p.name,"%d unfinished    /    %d routes"%[n,p.links.size()-p.wired.size()],"Choose a section to supply. Outlines provide no support, power or pressure.","Review")
			for i in w.works.templates.size():
				var plan:Dictionary=w.works.templates[i]
				var cost:Dictionary=w.works.template_bill(i)
				b.row(str(i),plan.name,_summary(plan),w.goods(cost),"Project design","Manage")
			if not kit.remote:CivicPlans.offer(b)
		"template":
			var index:int=b.context.index
			if index<0 or index>=w.works.templates.size():return
			var plan:Dictionary=w.works.templates[index]
			b.heading(plan.name,"Design library",[],false)
			b.row("rename","Design name",plan.name,"Give this layout a name. All installed copies keep their existing labels.","Rename")
			b.row("place","Project design",_summary(plan),"The first recorded piece is the placement handle. On the drawing, gold shows power, green shows conveyors and blue shows pipes. Empty circles take input. Filled circles supply output or power.","Project")
			b.row("materials","Materials","Structure, equipment and internal runs",w.goods(w.works.template_bill(index)),"Open planner")
			for i in plan.outside.size():
				var cut:Dictionary=plan.outside[i]
				var part:Dictionary=plan.parts[cut.part]
				var type:String=LINK[cut.kind][0]
				var direction:="Connect supply" if not cut.out else "Connect destination"
				if cut.kind=="power":direction="Connect to grid"
				var label:String=part.get("label",w.works.cards[part.kind].name)
				var product:String=w.item(cut.filter) if cut.get("filter","")!="" else "All compatible products"
				var desc:=direction+" at "+label+". This connection crosses the edge of the selection. Reconnect it after placing the design."
				if cut.kind!="power":desc+="\n\n"+product+"    ·    Tier "+str(cut.get("tier",1))
				b.row("edge/"+str(i),w.works.Service.name_for(w,cut,i),type+"   /   "+direction,desc,"Rename port")
			b.row("erase","Remove from library","Keep all installed structures","Only the saved design will be removed. Other designs and built equipment stay in place.","Confirm removal" if b.context.get("erase",false) else "Review removal")
		"selection":
			var n:int=kit.selection.size()
			b.heading("Edit selection","%d installed piece%s"%[n,"" if n==1 else "s"],[],false)
			b.row("save","Save blueprint","Review connections first","The first selection is the anchor. Store recipes and internal links. Cargo and unique discoveries stay on site.","Review")
			if w.works.Service.tracks(w,kit.selection):
				b.row("upgrades","Upgrade section","Belts, lifts and pipes","Choose the lines to improve by one tier. Review a single bill for the stage. Cargo stays in transit.","Choose lines")
			if w.works.Service.ports(w,kit.selection):
				b.row("services","Connect services","Named blueprint ports","Choose external machines for the selected installations. Only the reviewed routes are added.","Choose ports")
			var plan:Dictionary=w.works.salvage_plan(kit.selection)
			var summary:String=plan.error
			var vent:String=b.Change.air_note(w,plan)
			var details:="The full selection must be safe to remove. Check occupied rooms, cargo and connected equipment."
			if summary.is_empty():
				var count:int=plan.parts.size()
				var lines:int=plan.links.size()
				summary="%d piece%s"%[count,"" if count==1 else "s"]
				if lines:summary+="    /    Disconnect %d line%s"%[lines,"" if lines==1 else "s"]
				details="Materials    "+w.goods(plan.cost)
				if plan.stock:details+="\nStored and in transit    "+w.goods(plan.stock)
				details+="\nSurplus goes into cargo cases at the site."
				if vent:details=vent+"\n"+details
			else:details=plan.error+"\n\n"+details
			var armed:bool=b.context.get("reviewed")==plan
			var action:="Confirm venting" if vent else "Confirm salvage"
			b.row("delete","Salvage selection",summary,details,action if armed else "Review removal","","AIR LOSS" if vent else "",b.WARN if vent else b.TEXT)
		"tools":_tools(b)
		"first_recipe":
			b.heading("Starting recipe",w.works.cards[kit.kind].name+"    /    Before placement",[])
			for key:String in kit.recipes:
				var rule:Dictionary=w.net.recipes[key]
				var inputs:String=w.goods(rule.inputs)
				var note:="%.1f s per cycle    /    %.2f kW"%[rule.seconds,rule.kw]
				var instructions:String="Requires    "+inputs+"\nMakes    "+w.goods(rule.outputs)+"\n\nStarts when power and materials arrive. Change the recipe at the machine after placement."
				b.row(key,rule.name,note,instructions,"Use recipe","","SELECTED" if key==kit.first_recipe else "",b.OKAY if key==kit.first_recipe else b.TEXT)
		"hotbar":b.Shortcuts.rows(b)
		"filter":
			b.heading("Line filter","Throughput",[])
			b.row("any","All compatible items","Automatic","Send all products accepted by this route.","Set filter")
			for key in w.net.items:
				var i:Dictionary=w.net.items[key]
				if i.fluid==(b.context.kind=="pipe"):
					b.row(key,i.name,i.group,"Restrict the line to this product.","Set filter")

static func water_hose(w,source:int)->bool:
	return w.era()<3 or w.net.machines.get(source,{}).get("kind")=="oxy_station"

static func line_quote(w,kind:String,source:int)->Dictionary:
	# A station still uses harnesses after industrial pipes unlock. Only
	# the early hose has a fixed tier. Other freight keeps the kit setting.
	var hose:=kind=="pipe" and water_hose(w,source)
	var tier:int=1 if kind=="power" or (hose and w.era()<3) else w.work.tier
	var span:=60 if kind=="power" else 24
	var rate:Dictionary=w.net.material_cost(kind,span,tier,hose)
	var twice:Dictionary=w.net.material_cost(kind,span*2,tier,hose)
	var thrice:Dictionary=w.net.material_cost(kind,span*3,tier,hose)
	var intervals:={}
	for key in rate:
		# A lift motor may need wire only once. Tier parts repeat every 48 m.
		if twice[key]>rate[key]:intervals[key]="%d / %d m"%[rate[key],span]
		elif thrice[key]>twice[key]:intervals[key]="%d / %d m"%[rate[key],span*2]
		else:intervals[key]="%d per lift"%rate[key]
	return {"rate":rate,"range":span,"tier":tier,"hose":hose,"intervals":intervals}

static func uses_offset(tool:String)->bool:
	return tool in ["place","stamp","earth"]

func _tools(b)->void:
	var w:Node=b.w
	var kit=w.work
	b.heading("Tool options","Field kit",["Projection","Hotbars","Actions"],false)
	if b.tab==1:
		b.Shortcuts.rows(b)
		return
	if b.tab==2:
		for action in ["undo","dismantle","relocate","sample","selection","blueprints","earth","links","mast"]:
			_action(b,action)
		return
	if kit.tool=="drive":
		Operator.options(b)
		for row in b.rows:
			if row.id in PASS_COMMANDS:
				row.verb=PASS_COMMANDS[row.id][0]
				row.aux=PASS_COMMANDS[row.id][1]
		return
	# Floor isolation is useful during box selection. Keep the shared
	# section cut below the mode controls instead of leaving this page.
	var props:={}
	if kit.tool=="selection":
		b.row("piece","Individual pieces","Add or remove items","Select a piece to toggle its membership.","Use")
		b.row("floor","One storey","Select two corners","The first point sets the floor level. Includes pivots up to 3.8 m above that floor.","Use")
		b.row("box","Box selection","Include multiple levels","Set two opposite corners in the world. All equipment anchors inside the box are added to your selection.","Use")
	elif kit.tool=="link":
		if kit.kind!="power" and (kit.kind!="pipe" or w.era()>=3):
			props["tier"]="Tier %d"%kit.tier
			props["filter"]="Any product" if kit.filter=="" else w.item(kit.filter)
	elif kit.tool=="earth":
		props={"width":"%.1f m"%kit.size_m.x}
		if kit.kind not in ["dig","fill"]:
			props.height="%.1f m"%kit.size_m.y
			props.length="%.1f m"%kit.size_m.z
		if kit.kind in ["grade","tunnel"]:props.grade="%+.0f%%"%(kit.slope*100.)
	elif kit.tool not in ["sample","dismantle","relocate"]:
		props={"style":kit.style.capitalize(),"paint":COLOURS[kit.paint]}
		if kit.tool=="place" and kit.recipes.size()>1:
			b.row("first_recipe","Starting recipe",w.net.recipes[kit.first_recipe].name,
				"Choose the process before connecting the supply. Applies to each machine placed with this projection. Sample a machine to copy its recipe.","Choose recipe","Default")
		if kit.tool=="place" and kit.first_recipe!="":
			var times:int=kit.first_runs
			var rate:String="Continuous" if not times else ("%d cycle"%times if times==1 else "%d cycles"%times)
			var info:="Use left or right to set the first order. Continuous production keeps drawing materials from incoming lines."
			if times:
				var rule:Dictionary=w.net.recipes[kit.first_recipe]
				var bill:Dictionary=rule.inputs.duplicate()
				var made:Dictionary=rule.outputs.duplicate()
				for key in bill:bill[key]*=times
				for key in made:made[key]*=times
				info="Each machine stops after this order.\n\nNeeds    "+w.goods(bill)+"\nMakes    "+w.goods(made)
			b.row("first_runs","Production limit",rate,info,"Add cycle","Continuous" if times else "")
	if kit.repeat_option():
		b.row("repeat","Repeat placement","On" if kit.repeat_build else "Off","Keep this item on the projector after placing it. Otherwise return to interaction.","Switch off" if kit.repeat_build else "Switch on")
	if kit.tool=="link":
		props.elevation="%.2f m"%kit.waypoint_height()
	elif uses_offset(kit.tool):
		props.merge({"east":"%+.2f m"%kit.nudge.x,"north":"%+.2f m"%(0.-kit.nudge.z),"elevation":"%+.2f m"%kit._offset})
	props["isolate"]="All floors" if is_inf(w.hab_view._cut) else "Below %.1f m"%w.hab_view._cut
	for k in props:
		var label:String="Support height" if kit.tool=="link" and k=="elevation" else NAMES[k]
		if k=="grade" and kit.kind=="grade":label="Pad grade"
		var action:String=VERBS.get(k,"Change")
		if kit.tool=="link" and k=="elevation":action="Raise support"
		if k=="isolate" and is_inf(w.hab_view._cut):action="Isolate floor"
		b.row(k,label,props[k],"",action,"Clear" if k=="filter" else "Reset")
	if kit.tool in ["place","stamp"] and not kit.moving and not w.marking_home and w.era()>=1 and (kit.tool=="stamp" or kit.kind in w.hab.catalog or kit.kind in w.net.cards):
		for p in kit._active:
			if p.kind not in w.hab.catalog:continue
			if w.hab.shape(p)=="floor":
				b.row("supports","Footings","Check supports and grading","Price jacks for unsupported deck panels. Preview cut and fill as a separate operation.","Survey")
			b.row("air","Seal analysis","Vacuum by default","Show gaps and compare life support loads without replacing any panels.","Inspect")
			break
		b.row("trace","Save outline","Build later in sections","Save this position without spending materials. Add pieces or routes and build from the Design library.","Review")
	b.row("reset","Reset tool","Restore defaults","Clear offsets and the section cut. Restore default pattern, paint, line and excavation settings. Installed pieces are unaffected.","Reset tool")

static func line_tiers(w)->int:
	return mini(w.net.RATES.size(),1+w.era()/2)

func adjust(b,by:int)->void:
	if b.current().is_empty():return
	var k:String=b.current().id
	var kit=b.w.work
	if kit.tool=="drive" and b.tab==0:
		if k in Operator.OPTIONS:Operator.adjust(b,k,by)
		else:b.change_tab(by)
		return
	var w:Node=b.w
	var max_dim:=32. if w.era()>=5 else (12. if w.era()>=2 else 8.)
	match k:
		"first_recipe":
			var index:int=kit.recipes.find(kit.first_recipe)
			kit.first_recipe=kit.recipes[posmod(index+by,kit.recipes.size())]
		"first_runs":kit.first_runs=clampi(kit.first_runs+by,0,9999)
		"style":
			kit.style=MODES[posmod(MODES.find(kit.style)+by,MODES.size())]
			if kit.style=="single":kit.anchor.clear()
		"paint":kit.paint=posmod(kit.paint+by,7)
		"east":kit.nudge.x+=by*.25
		"north":kit.nudge.z-=by*.25
		"elevation":
			if kit.tool=="link" and kit.waypoint_height()<=.6:
				# The field wheel may have gone below the physical stop. Resume
				# at the closest available quarter metre above it.
				if by<0:return
				kit._offset=0.
				kit._offset=floorf((.6-kit.waypoint_height())*4.)*.25
			kit._offset+=by*.25
		"tier":kit.tier=clampi(kit.tier+by,1,line_tiers(w))
		"filter":
			var keys:=[""]
			for key in w.net.items:
				if w.net.items[key].fluid==(kit.kind=="pipe"):keys.append(key)
			kit.filter=keys[posmod(keys.find(kit.filter)+by,keys.size())]
		"width":
			kit.size_m.x=clampf(kit.size_m.x+by,1,max_dim)
			if kit.kind in ["dig","fill"]:kit.size_m=Vector3.ONE*kit.size_m.x
		"height":kit.size_m.y=clampf(kit.size_m.y+by,1,max_dim)
		"length":kit.size_m.z=clampf(kit.size_m.z+by,1,max_dim*2.)
		"grade":kit.slope=clampf(kit.slope+by*.05,-.5,.5)
		"isolate":
			var top:float=w.hab_view._cut
			w.hab_view.isolate((w.actor.position.y+3.9) if is_inf(top) else top+by*4.)
		_:b.change_tab(by)
	b.rebuild()

func option(b,id:String)->void:
	if b.page in ["earth","links"] and id.begins_with("tool/browse/") and b.rows.size()>1:
		b.choose(posmod(b.selected+int(id.get_slice("/",2)),b.rows.size()))
		b._reveal()
		return
	if b.page!="tools" or b.tab!=0:return
	var target:=id.get_slice("/",1)
	var key:String=b.current().get("id","")
	if target==key and id.get_slice("/",2) in ["less","more"]:
		adjust(b,1 if id.ends_with("/more") else -1)
		return
	if target=="filter" and key==target:
		invoke(b,key,false)
		return
	if target=="tier" and b.w.work.tool=="link" and id.get_slice_count("/")>2:
		for i in b.rows.size():
			if b.rows[i].id=="tier":
				b.choose(i)
				adjust(b,int(id.get_slice("/",2))-b.w.work.tier)
				return
	if target in ["style","paint"] and target==key:
		var now:int=b.w.work.paint if target=="paint" else MODES.find(b.w.work.style)
		adjust(b,int(id.get_slice("/",2))-now)
		return
	for i in b.rows.size():
		if b.rows[i].id==target:
			b.choose(i)
			b._reveal()
			return

func _reset(b,key:String)->void:
	var kit=b.w.work
	var all:bool=key=="reset"
	if all or key=="east":kit.nudge.x=0.
	if all or key=="north":kit.nudge.z=0.
	if all or key=="elevation":kit._offset=-.5 if kit.kind=="tunnel" else 0.
	if all or key=="paint":kit.paint=0
	if all or key=="style":
		kit.style="single"
		kit.anchor.clear()
	if all or key=="filter":kit.filter=""
	if all or key=="tier":kit.tier=1
	if all or key=="isolate":b.w.hab_view.isolate()
	if kit.tool=="earth":
		if all or key=="grade":kit.slope=0.
		if all or key=="width":
			if kit.kind in ["dig","fill"]:kit.size_m=Vector3.ONE*2.
			else:kit.size_m.x=6.
		if all or key=="height":kit.size_m.y=5.
		if all or key=="length":kit.size_m.z=8.
		if kit.kind in ["dig","fill"]:kit.size_m=Vector3.ONE*kit.size_m.x

func invoke(b,k:String,aux:bool)->void:
	var w:Node=b.w
	var kit=w.work
	match b.page:
		"build":
			if not w.works.cards.has(k):
				b.close()
				w.tool_command(k)
			elif aux:
				if k in w.pilot.favourites:w.pilot.favourites.erase(k)
				else:w.pilot.favourites.append(k)
			elif w.works.cards[k].era>w.era():
				b.child("orders")
				b.change_tab(2)
			elif b.context.has("assign_slot"):b.Shortcuts.pick(b,k)
			else:
				if w.Job.opening(w) and k in w.Job.PROJECTS and k!=w.Job.project(w):w.survival.select_project(k)
				b.close()
				kit.select("place",k)
		"links","earth":
			b.close()
			if k=="roadheader":
				kit.select("place",k)
				return
			kit.select("link" if b.page=="links" else "earth",k)
			if b.context.has("source"):kit.start=b.context.source
		"blueprints":
			if k in ["disconnect","blueprints"]:
				b.close()
				return
			if b.context.get("relay",0)!=kit.remote:
				b.tip("Relay disconnected. Check Settlements.")
				return
			if k=="lock":
				b.tip("Commission Hearth first")
				return
			if k.begins_with("kit/"):
				CivicPlans.open(b,k.get_slice("/",1).to_int())
				return
			if k.begins_with("draft/"):
				b.SitePlans.open(b,k.get_slice("/",1).to_int())
				return
			if aux and k!="new":
				b.child("template",{"index":int(k),"relay":kit.remote})
				return
			b.close()
			if k=="new":kit.select("selection")
			else:kit.select("stamp","",int(k))
		"template":
			var index:int=b.context.index
			if k!="erase":b.context.erase("erase")
			if k.begins_with("edge/"):
				var i:=k.get_slice("/",1).to_int()
				var port:Dictionary=w.works.templates[index].outside[i]
				b.lettering.begin(b,"Service port",w.works.Service.name_for(w,port,i),24,w.works.rename_service.bind(index,i))
				return
			match k:
				"rename":b.lettering.begin(b,"Design name",w.works.templates[index].name,24,w.works.rename_template.bind(index))
				"materials":b.child("plan",{"template":index,"n":1})
				"place":
					if b.context.get("relay",0)!=kit.remote:
						b.tip("Relay disconnected. Check Settlements.")
						return
					b.close()
					kit.select("stamp","",index)
				"erase":
					if not b.context.get("erase",false):
						b.context["erase"]=true
						b.tip("Confirm to remove the design")
					else:
						var error:String=w.works.discard_template(index)
						if error!="":b.tip(error)
						else:b.back()
		"selection":
			if k in ["upgrades","services"]:
				b.SitePlans.Service.begin(b,kit.selection,k)
			elif k=="save":
				var plan:={}
				var err:String=w.works.copy_preview(kit.selection,plan)
				if err!="":b.tip(err)
				else:b.child("outlines",{"mode":"copy","plan_data":plan,"ids":kit.selection.duplicate(),"remote":kit.remote})
			else:
				var quote:Dictionary=w.works.salvage_plan(kit.selection)
				var error:String=quote.error
				if error!="":
					b.context.erase("reviewed")
					b.tip(error)
				elif b.Change.needs_review(quote):
					b.context.erase("reviewed")
					b.Change.open_remove(w,kit.selection)
				elif b.context.get("reviewed")!=quote:
					var changed:bool=b.Change.air_changed(b.context.get("reviewed",{}),quote)
					b.context.reviewed=quote.duplicate(true)
					if changed:b.tip(b.Change.AIR_CHANGED)
					else:b.tip("Confirm to dismantle the selected pieces")
				else:
					error=w.works.salvage(kit.selection)
					if error!="":b.tip(error)
					else:
						kit.cancel(false)
						b.finish("Selection salvaged")
		"first_recipe":
			if k in kit.recipes:kit.first_recipe=k
			b.back()
		"filter":
			var value:="" if k=="any" else k
			if b.subject() in w.net.links:w.net.links[b.subject()].filter=value
			else:kit.filter=value
			b.back()
		"hotbar":b.Shortcuts.invoke(b,aux)
		"tools":
			if kit.tool=="selection" and b.tab==0 and k in kit.CopyArea.MODES:
				kit.selection_mode=k
				kit.anchor.clear()
				b.close()
			elif kit.tool=="drive" and b.tab==0:Operator.adjust(b,k,-1 if aux else 1)
			elif k=="first_recipe":
				if aux:kit.first_recipe=kit.recipes.front()
				else:b.child("first_recipe")
			elif k=="first_runs":
				kit.first_runs=0 if aux else mini(kit.first_runs+1,9999)
			elif k=="filter" and not aux:b.child("filter",{"kind":kit.kind})
			elif k in ["air","supports"]:
				if kit._active:b.SitePlans.Survey.study(b,k,kit._active,kit._wires,kit.remote)
				else:b.tip("Aim at a structure first")
			elif k=="trace":b.SitePlans.begin(b)
			elif k=="repeat":
				kit.repeat_build=not kit.repeat_build
				b.rebuild()
			elif k=="undo":
				var details:Dictionary=b.current().details
				if details.has("ids") and not details.has("refit") and b.Change.open_remove(w,details.ids,true):return
				var error:String=w.works.undo()
				b.tip("Recovered last build" if error=="" else error)
			elif k.begins_with("quick/"):b.Shortcuts.invoke(b,aux)
			elif b.tab==2:
				b.close()
				w.tool_command(k)
			elif k=="reset" or aux:_reset(b,k)
			else:adjust(b,1)

func diagram(b,rect:Rect2,entry:Dictionary)->void:
	var w:Node=b.w
	var card:Dictionary=w.works.cards[entry.id]
	var stock:Dictionary=w.works.available(w.actor.position)
	var size:Vector3=card.size
	var width:=rect.size.x-60.
	var origin:=rect.position+Vector2(30,35)
	b.clipped(origin,entry.name,30,width-142,b.PAPER,b.strong)
	b.copy(origin+Vector2(width,0),entry.readout,20,entry.tint,b.SMALL,1.)
	b.clipped(origin+Vector2(0,41),entry.note+"    /    %.1f m high"%size.y,20,width,b.SUB)
	b.line(origin+Vector2(0,69),origin+Vector2(width,69),b.BORDER,1.5)
	var px:=21 if width>620 else 19
	var dy:float=b.paragraph(origin+Vector2(0,101),entry.description,px,width,b.TEXT)
	var lower:=rect.end.y-121
	var split:=width*.47
	var height:=lower-dy-10.
	var preview:=Rect2(origin.x,dy+8,split-20,height-54)
	var mid:=preview.get_center()
	b.draw_rect(preview,Color("0b1a24"))
	var art:Texture2D=b.thumbnail(entry.id)
	if art:
		var fit:=minf(preview.size.x/art.get_width(),preview.size.y/art.get_height())
		var scaled:=art.get_size()*fit
		b.draw_texture_rect(art,Rect2(mid-scaled*.5,scaled),false)
	b.action_button(Rect2(preview.position.x,lower-44,51,46),"‹","turn_left")
	b.action_button(Rect2(preview.end.x-51,lower-44,51,46),"›","turn_right")
	b.copy(Vector2(mid.x,lower-21),"LT / RT" if w.controls.pad else "Z / R",18,b.SUB,b.SMALL,.5)
	var start:=origin.x+split
	var rhs:=origin.x+width
	b.copy(Vector2(start,dy+23),"MATERIALS",17,b.SUB,b.SMALL)
	b.copy(Vector2(rhs,dy+23),"OWN / NEED",16,b.SUB,b.SMALL,1.)
	var line_h:=minf(44.,(height-54.)/maxi(1,card.cost.size()))
	var at:=dy+53.+line_h*.5
	for k in card.cost:
		var need:int=card.cost[k]
		var have:int=stock.get(k,0)
		var color:Color=b.OKAY if w.unlimited or have>=need else b.WARN
		var avail:="∞" if w.unlimited else str(have)
		var value:=avail+" / "+str(need)
		var field:float=b.measure(value,19,b.SMALL)+20
		b.line(Vector2(start,at-line_h*.5),Vector2(rhs,at-line_h*.5),Color(b.BORDER,.43))
		b.clipped(Vector2(start,at),w.item(k),20,rhs-start-field,b.PAPER)
		b.copy(Vector2(rhs,at),value,19,color,b.SMALL,1.)
		at+=line_h
	var bw:=(width-24.)/3.
	b.action_button(Rect2(origin.x,rect.end.y-83,bw,56),entry.verb,"apply",true)
	b.action_button(Rect2(origin.x+bw+12.,rect.end.y-83,bw,56),"RS  Plan" if w.controls.pad else "P   Plan","design_plan")
	b.action_button(Rect2(origin.x+bw*2.+24.,rect.end.y-83,bw,56),entry.aux,"aux")
