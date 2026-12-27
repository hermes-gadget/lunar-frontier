extends RefCounted
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const LINK:={"power":["Power lead","Join any two power terminals. Add substations for long runs."],"belt":["Conveyor","Feed the output of a machine to another input. Use splitters for multiple lines."],"lift":["Vertical conveyor","Bridge two elevations. Both ports retain their direction."],"pipe":["Pipe","Run liquids or gases uphill through pumps. Route excess product to storage."]}
const BRUSH:={"dig":"Freehand cutter","fill":"Place spoil","grade":"Grade pad","tunnel":"Tunnel profile"}
const MODES:=["single","line","rectangle","perimeter"]

func populate(b)->void:
	var w:Node=b.w
	var kit=w.work
	match b.page:
		"build":
			var groups:=["Home","Favourites","Recent"]
			for card in w.works.cards.values():
				if card.category not in groups:groups.append(card.category)
			groups.append("Utilities")
			b.heading("Construction","Field kit    /    "+w.career.name_for(),groups)
			var group:String=groups[b.tab]
			if group=="Utilities":
				for op in ["links","earth","blueprints","dismantle","sample","settings"]:
					b.row(op,op.capitalize(),"Field tools","Select a tool, or hold the tool wheel in the field.","Open")
				return
			var stock:Dictionary=w.works.available(w.actor.position)
			var keys:Array=w.works.cards.keys()
			if group=="Favourites":keys=w.pilot.favourites
			elif group=="Recent":
				keys=[]
				for site in w.works.sites.values():
					keys.erase(site.kind)
					keys.push_front(site.kind)
			for k in keys:
				var card:Dictionary=w.works.cards[k]
				if group not in ["Recent","Favourites"] and card.category!=group:continue
				var allowed:bool=card.era<=w.era()
				var missing:=Supply.shortfall(card.cost,stock)
				var fit:bool=missing.is_empty() or w.unlimited
				var tag:="READY" if fit else "PLAN"
				if not allowed:tag="ERA %02d"%(card.era+1)
				var note:String=w.goods(card.cost)
				var summary:String=card.description+"\n\n"+note
				if not allowed:summary+="\nUnlocks in "+w.career.ERAS[card.era]
				elif not fit:summary+="\n\nMissing here   /   "+w.goods(missing)
				b.row(k,("★   " if k in w.pilot.favourites else "")+card.name,note,summary,"Place" if allowed else "View era","Unstar" if k in w.pilot.favourites else "Favourite",tag,b.OKAY if allowed and fit else b.WARN)
		"links":
			b.heading("Connect","Directional networks",[],false)
			for k in LINK:
				if k=="pipe" and w.era()<3:continue
				if k in ["belt","lift"] and w.era()<1:continue
				b.row(k,LINK[k][0],"Source   →   Destination",LINK[k][1]+"\n\nSelect two terminals in the world. Add intermediate supports with the survey key or by placing on the ground. Open tool options to select a filter or tier.","Start link")
		"earth":
			b.heading("Earthworks","Grade and excavate",[],false)
			for k in BRUSH:
				b.row(k,BRUSH[k],"%.1f m³ loose spoil"%w.ops.spoil,"Aim at bare terrain. Adjust width, height, length and profile under tool options. Cutting consumes charge. The preview protects people and structures. Larger profiles unlock with heavy industry.","Equip")
		"blueprints":
			b.heading("Design library","Construction",[])
			if w.era()<1:
				b.row("lock","Site survey pending","Commission Hearth","Unlock this tool in Foundations.","")
				return
			b.row("new","Record a design","Select installed pieces","The first selection sets the anchor. Include machines, decks and fixtures to duplicate their layout, recipes and internal links. Materials come from the local site.","Select pieces")
			for i in w.works.templates.size():
				var plan:Dictionary=w.works.templates[i]
				var cost:={}
				for p in plan.parts:Supply.add(cost,w.works.cards[p.kind].cost)
				b.row(str(i),plan.name,"%d pieces  ·  %d internal links"%[plan.parts.size(),plan.links.size()],w.goods(cost)+"\n\nExternal terminals to reconnect   /   %d\nInternal wiring is costed at the new site."%plan.outside.size(),"Project design")
		"selection":
			b.heading("Edit selection","%d installed pieces"%kit.selection.size(),[],false)
			b.row("save","Save blueprint","Stored in this colony","Select foundations before upper decks and attachments. Unique discoveries remain on the original machine.","Record")
			b.row("delete","Salvage selection","Recover parts and connected cargo","Remove in reverse order. Occupied rooms or structures with dependent equipment are protected.","Review removal" if not b.context.get("confirm",false) else "Confirm salvage")
		"tools":_tools(b)
		"hotbar":
			b.heading("Quick access","Assign a slot",[],false)
			for key in range(1,11):
				var prior:String=w.pilot.hotbar.get(key%10,"")
				b.row(str(key%10),"Slot %d"%(key%10),w.works.cards[prior].name if prior!="" else "Empty","Assign the selected design. Press its number key from the field or open Quick access on a controller.","Assign")
		"filter":
			b.heading("Line filter","Throughput",[])
			b.row("any","All compatible items","Automatic","Send all products accepted by this route.","Set filter")
			for key in w.net.items:
				var i:Dictionary=w.net.items[key]
				if i.fluid==(b.context.kind=="pipe"):
					b.row(key,i.name,i.group,"Restrict the line to this product.","Set filter")

func _tools(b)->void:
	var w:Node=b.w
	var kit=w.work
	b.heading("Tool options","Field kit",["Projection","Quick access","Actions"],false)
	if b.tab==1:
		for i in range(1,11):
			var key:String=w.pilot.hotbar.get(i%10,"")
			b.row("quick/"+str(i%10),"Slot %d"%(i%10),w.works.cards[key].name if key!="" else "Empty","Assign the current projection or recall the saved piece.","Equip" if key!="" else "Assign","Reassign")
		return
	if b.tab==2:
		for action in ["undo","dismantle","sample","selection","blueprints","earth","links","mast"]:
			b.row(action,action.capitalize(),"Construction","Use the selected field tool.","Use")
		return
	var props:={}
	if kit.tool=="link":
		if kit.kind!="power":
			props["tier"]="Tier %d"%kit.tier
			props["filter"]="Any product" if kit.filter=="" else w.item(kit.filter)
	elif kit.tool=="earth":
		props={"width":"%.1f m"%kit.size_m.x}
		if kit.kind not in ["dig","fill"]:
			props.height="%.1f m"%kit.size_m.y
			props.length="%.1f m"%kit.size_m.z
		if kit.kind=="tunnel":props.grade="%+.0f%%"%(kit.slope*100.)
	else:
		props={"style":kit.style.capitalize(),"paint":["Orange","Marine","Ice","Amber","Lilac","Ivory","Graphite"][kit.paint]}
	if kit.tool!="":
		props.merge({"east":"%+.2f m"%kit.nudge.x,"north":"%+.2f m"%-kit.nudge.z,"elevation":"%+.2f m"%kit._offset})
	props["isolate"]="All floors" if is_inf(w.hab_view._cut) else "Below %.1f m"%w.hab_view._cut
	for k in props:
		b.row(k,k.capitalize(),props[k],"Use left or right to adjust. Changes apply to the live projection. Elevation adjusts the vertical datum. Isolate cuts away higher levels for interior work.","Change","Reset")
	b.row("reset","Show all floors","Default view","Clear height and position adjustments.","Reset")

func adjust(b,by:int)->void:
	if b.current().is_empty():return
	var k:String=b.current().id
	var kit=b.w.work
	var w:Node=b.w
	var max_dim:=32. if w.era()>=5 else (12. if w.era()>=2 else 8.)
	match k:
		"style":kit.style=MODES[posmod(MODES.find(kit.style)+by,MODES.size())]
		"paint":kit.paint=posmod(kit.paint+by,7)
		"east":kit.nudge.x+=by*.25
		"north":kit.nudge.z-=by*.25
		"elevation":kit._offset+=by*.25
		"tier":kit.tier=clampi(kit.tier+by,1,mini(5,1+w.era()/2))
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
			else:
				b.close()
				kit.select("place",k)
		"links","earth":
			b.close()
			kit.select("link" if b.page=="links" else "earth",k)
			if b.context.has("source"):kit.start=b.context.source
		"blueprints":
			b.close()
			if k=="new":kit.select("selection")
			else:kit.select("stamp","",int(k))
		"selection":
			if k=="save":
				var err:String=w.works.record(kit.selection)
				if err!="":b.tip(err)
				else:
					kit.cancel(false)
					b.finish("Saved to design library")
			elif not b.context.get("confirm",false):
				b.context.confirm=true
				b.tip("Confirm to dismantle the selected pieces")
			else:
				while not kit.selection.is_empty():
					var error:String=w.works.dismantle(kit.selection.back())
					if error!="":
						b.tip(error)
						return
					kit.selection.pop_back()
				b.finish("Selection salvaged")
		"filter":
			var value:="" if k=="any" else k
			if b.subject() in w.net.links:w.net.links[b.subject()].filter=value
			else:kit.filter=value
			b.back()
		"hotbar":
			w.pilot.hotbar[int(k)]=b.context.kind
			b.back()
		"tools":
			if k=="filter":b.child("filter",{"kind":kit.kind})
			elif k=="undo":
				var error:String=w.works.undo()
				b.tip("Recovered last build" if error=="" else error)
			elif k.begins_with("quick/"):
				var i:=int(k.substr(6))
				if aux or not w.pilot.hotbar.has(i):
					if kit.tool!="place":b.tip("Choose a projection first")
					else:w.pilot.hotbar[i]=kit.kind
				else:
					b.close()
					kit.select("place",w.pilot.hotbar[i])
			elif b.tab==2:
				b.close()
				w.tool_command(k)
			elif k=="reset" or aux:
				kit.nudge=Vector3.ZERO
				kit._offset=0.
				kit.paint=0
				kit.style="single"
				kit.filter=""
				kit.tier=1
				w.hab_view.isolate()
			else:adjust(b,1)

func diagram(b,rect:Rect2,card:Dictionary)->void:
	var dims:Vector3=card.size
	var scale:=minf((rect.size.y-46)/maxf(1.,dims.y+(dims.x+dims.z)*.36),rect.size.x*.58/(dims.x+dims.z))
	var origin:=rect.get_center()+Vector2(0,dims.y*scale*.5-12.)
	var points:=[]
	for i in 8:
		var x:=dims.x*(float(i&1)-.5)
		var z:=dims.z*(float((i>>1)&1)-.5)
		points.append(origin+Vector2((x-z)*.8,(x+z)*.36-dims.y*(i>>2))*scale)
	for face in [[0,1,5,4],[1,3,7,5],[3,2,6,7],[4,5,7,6]]:
		var q:=PackedVector2Array()
		for i in face:q.append(points[i])
		b.draw_colored_polygon(q,Color(b.OKAY,.07))
		q.append(q[0])
		b.draw_polyline(q,Color(b.OKAY,.72),1.5,true)
	b.copy(Vector2(origin.x,rect.end.y-10),"%.1f × %.1f m   /   %.1f m high"%[dims.x,dims.z,dims.y],17,b.SUB,b.SMALL,.5)
