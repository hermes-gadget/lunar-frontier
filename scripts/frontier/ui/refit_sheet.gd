extends RefCounted
## Pressure survey, section estimate and final itemised receipt. The small
## plan is drawn from the actual perimeter on the same grid as the player.
const Refit:=preload("res://scripts/frontier/hab/retrofit.gd")
const Recovery:=preload("res://scripts/frontier/hab/reclamation.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const TITLE:={"room":"Whole enclosure","door":"Docking wall","feed":"Sealed feed-through","piece":"This panel"}
const LINE:=Color("1a6277")
const WALL:=Color("2b3b3f")
const AMBER:=Color("ae501d")
const BLUE:=Color("b7d5d3")

static func station(b,p:Dictionary)->void:
	var w:Node=b.w
	var kind:String=p.kind
	if Refit.eligible(kind):
		var locked:bool=w.era()<w.works.cards.pressure_floor.era
		var note:="Pressure upgrade in Era %02d"%(w.works.cards.pressure_floor.era+1) if locked else "Survey this factory"
		var caption:="Seal a working industrial bay without moving its machinery. Review the gas, power and stock estimate before changing any panels."
		if kind=="gate":
			caption="A shutter cannot hold an atmosphere. Lower it, clear the vehicle path and convert it to a personnel docking wall before sealing this hall."
		elif w.hab.catalog[kind].rated:
			if w.hab.inspect(p.id).air>.001:return
			caption="Change a dry panel into a sealed cable crossing or an airlock connection."
		b.row("retrofit","Pressure refit",note,caption,"Survey" if not locked else "","","EVA" if not w.hab.catalog[kind].rated else "",b.TEXT)
	if kind in Refit.Kit.DOCKS:
		w.hab.tick(0.)
		if not w.hab.links.get(p.id,{}):
			b.row("fit_lock","Auxiliary lock","Personnel entry","Fit the rear collar against the outside of this wall. Use the hand crank for EVA access when both sides are empty.","Equip")
		if w.hab.owners.get(p.id,0)<0 and not w.hab._source(p.id):
			b.row("fit_plant","Air plant","Install inside the hall","Bring power through a sealed feed-through. You can connect breathing air and a backup cell from the outside at a docking wall.","Equip")

static func equip(b,key:String)->void:
	b.close()
	b.w.work.select("place","airlock" if key=="fit_lock" else "air_plant")

static func recovery_row(b,id:int)->bool:
	var info:=Recovery.report(b.w.hab,id,b.w.occupants())
	if info.is_empty():return false
	var name:="Factory circulation" if info.held else "Recover atmosphere"
	var confirm:bool=b.context.get("recovering")==id
	var verb:="Resume filling" if info.held else "" if info.issue else "Start recovery" if confirm else "Isolate hall"
	var note:="Check this bay is clear. Start recovery to pump the atmosphere into storage. The hall stays in vacuum until you resume filling." if confirm else "Clear the hall. Recover the gas before changing its walls or returning to EVA operation."
	if info.held:note="The plant holds the recovered air. Resume filling when the shell is complete. You can work in a fully evacuated hall wearing a suit."
	b.row("reclaim",name,info.status,note,verb,"","EVA" if info.held else "",b.WARN if info.issue else b.TEXT,{"gas":info})
	return info.held

static func reclaim(b,id:int)->void:
	var h=b.w.hab
	var info:=Recovery.report(h,id,b.w.occupants())
	if not info:return
	if not info.held and b.context.get("recovering")!=id:
		b.context.recovering=id
		b.tip("Confirm recovery   /   hall will stay in vacuum")
		return
	b.context.erase("recovering")
	var reason:=Recovery.set_hold(h,id,not info.held,b.w.occupants())
	if reason:b.tip(reason)
	else:b.tip("Normal circulation" if info.held else "Recovery selected")

static func projection(w:Node,id:int,cache:Dictionary)->Dictionary:
	# The field desk refreshes twice a second. The geometry and all
	# crossing tests only need repeating after a topology change. Stock,
	# people and atmosphere still change while the player reads the bill.
	var stamp:=[id,w.hab.revision,w.net.revision]
	if cache.get("stamp")!=stamp:
		cache.stamp=stamp
		cache.shell=Refit.survey(w,id)
	var scan:Dictionary=cache.shell
	if scan.volume:
		scan.air=0.
		for uid in scan.plants_at:scan.air+=w.hab.state[uid].reserve
		scan.gap=maxf(0.,scan.fill+scan.reserve-scan.air)
	return scan

static func populate(b,id:int)->void:
	var w:Node=b.w
	if id not in w.hab.pieces:return
	var p:Dictionary=w.hab.pieces[id]
	var scan:=projection(w,id,b.context)
	var label:String=w.works.site_name(id)+"    /    %03d"%id
	if b.page=="reline":
		b.heading("Installation bill",label,[],false)
		var mode:String=b.context.mode
		var q:=Refit.quote(w,id,mode,scan)
		var changed:bool=q.order!=b.context.order
		var blocked:bool=q.error!="" or not q.missing.is_empty()
		var verb:="Review again" if changed else "" if blocked else "Fit panels" if mode=="room" else "Fit panel"
		var note:="Local stock has changed" if changed else "Clear the site" if q.error else "Supply parts first" if blocked else "Ready to install"
		b.row("reline",TITLE[mode],note,q.error,verb,"","",b.TEXT,{"scan":scan,"plan":q,"changed":changed})
		if q.order and q.order.cost:
			b.row("estimate","Plan materials","Review inputs and processes","Open the parts planner for this refit. Credits for reused components are included.","Open plan")
		return
	b.heading("Pressure refit",label,[],false)
	var modes:=Refit.options(p.kind)
	if p.kind!="gate":modes.push_front("room")
	for mode in modes:
		var q:=Refit.quote(w,id,mode,scan)
		var text:String=q.error
		var title:String=TITLE[mode]
		var note:=""
		if mode=="room":
			note="%d panels   /   %.0f m³"%[scan.targets.size(),scan.volume] if scan.volume else "Open shell"
			if not text:
				text="A docking wall takes an auxiliary lock. Fit an air plant inside and supply air to remove the suit."
				if scan.ports:text="Lines keep their routes through sealed ports. Attach an auxiliary lock at the amber mark."
		else:
			if q.targets:title=w.works.cards[q.targets[id]].name
			note="One piece    /    in place"
			if not text:
				match mode:
					"piece":text="Reinforce this panel in place. A partial shell stays in vacuum until every face is rated and the air plant runs."
					"feed":text="Route conveyors, cables or pipes through this wall while keeping the room sealed."
					"door":text="Attach an auxiliary lock to this wall for personnel access."
				if p.kind=="gate":text="This removes vehicle access. The shutter becomes a personnel doorway for a separate airlock."
		var badge:="CHECK" if q.error else "SHORT" if q.missing else "READY"
		var action:="Review bill" if not q.error else ""
		if mode=="room" and scan.leak!=null:action="Mark opening"
		b.row(mode,title,note,text,action,"",badge,b.WARN if q.error or q.missing else b.OKAY,{"scan":scan,"plan":q})
	if scan.volume and scan.dock:
		var name:="Docking wall   /   %03d"%scan.dock
		b.row("seam",name,"Mark the personnel entrance","Inspect another ground-level wall to change the proposed doorway before conversion.","Mark wall","","",b.TEXT,{"scan":scan})

static func invoke(b,id:int,key:String)->void:
	var w:Node=b.w
	var detail:Dictionary=b.current().details
	if key=="estimate":
		b.child("plan",{"refit":id,"mode":b.context.mode})
		return
	if key=="seam":
		var dock:int=detail.scan.dock
		if dock in w.works.sites:
			w.pilot.pin={"name":"Personnel entrance","pos":w.works.sites[dock].pos,"id":dock}
			b.close()
		return
	if key=="reline":
		if detail.changed:
			b.context.order=detail.plan.order.duplicate(true)
			b.tip("Review the updated materials")
			return
		var reason:=Refit.fit(w,detail.plan)
		if reason:b.tip(reason)
		else:
			var count:int=detail.plan.targets.size()
			var summary:="%d rated panel%s installed"%[count,"" if count==1 else "s"]
			if b.context.mode=="room":summary+="    /    %.0f m³"%detail.scan.volume
			b.finish(summary)
		return
	if key=="room" and detail.scan.leak!=null:
		w.pilot.pin={"name":"Open pressure seam","pos":detail.scan.leak}
		b.close()
	elif key in TITLE and not detail.plan.error:
		b.child("reline",{"id":id,"mode":key,"order":detail.plan.order.duplicate(true)})

static func _metric(b,r:Rect2,name:String,value:String,tint:=D.INK)->void:
	D.fit(b,r.position+Vector2.DOWN*16.,name,20,r.size.x,D.NOTE,b.strong)
	D.fit(b,r.position+Vector2.DOWN*55.,value,32,r.size.x,tint,D.TITLE)

static func _outline(b,r:Rect2,scan:Dictionary,id:int)->void:
	var w:Node=b.w
	var extents:=Rect2()
	var tiles:=[]
	var walls:=[]
	for uid in scan.members:
		if not w.hab.pieces.has(uid):continue
		var p:Dictionary=w.hab.pieces[uid]
		var family:String=w.hab.shape(p)
		if family=="roof":continue
		var box:AABB=w.hab.bounds(p)
		var area:=Rect2(box.position.x,box.position.z,box.size.x,box.size.z)
		var face:={"rect":area,"id":uid,"kind":scan.targets.get(uid,p.kind)}
		if family=="floor":
			extents=extents.merge(area) if extents.has_area() else area
			tiles.append(face)
		else:walls.append(face)
	if not extents.has_area():return
	var scale:=minf((r.size.x-82.)/extents.size.x,(r.size.y-68.)/extents.size.y)
	var origin:=r.get_center()-extents.get_center()*scale
	var start:=origin+extents.position*scale
	var size:=extents.size*scale
	var edge:=start-Vector2.DOWN*15.
	b.line(edge,edge+Vector2.RIGHT*size.x,D.NOTE,1.5)
	for x:float in [0.,size.x]:
		b.line(edge+Vector2(x,-5.),edge+Vector2(x,5.),D.NOTE,1.5)
	var caption:=edge+Vector2.RIGHT*size.x*.5
	b.draw_rect(Rect2(caption-Vector2(31.,14.),Vector2(62.,28.)),D.PAPER)
	D.fit(b,caption,"%.0f m"%extents.size.x,20,56.,D.NOTE,b.strong,.5)
	edge=start-Vector2.RIGHT*14.
	b.line(edge,edge+Vector2.DOWN*size.y,D.NOTE,1.5)
	for y:float in [0.,size.y]:
		b.line(edge+Vector2(-5.,y),edge+Vector2(5.,y),D.NOTE,1.5)
	caption=edge+Vector2(-7.,size.y*.5)
	b.draw_rect(Rect2(caption-Vector2(24.,14.),Vector2(44.,28.)),D.PAPER)
	D.fit(b,caption,"%.0f m"%extents.size.y,20,44.,D.NOTE,b.strong,.5)
	for tile in tiles:
		var plan:=Rect2(origin+tile.rect.position*scale,tile.rect.size*scale)
		b.draw_rect(plan.grow(-1.),BLUE if tile.id==id else Color("c9dbd6"))
		b.draw_rect(plan.grow(-1.),D.SILVER,false,1.)
	# Upper walls share an edge with the ground floor on this drawing.
	# Draw ports and collars last so they remain legible in tall bays.
	for layer in 2:
		for wall in walls:
			var key:String=wall.kind
			var dock:bool=scan.dock==wall.id
			var port:bool=key in Refit.Kit.FEEDS
			if (port or dock)!=(layer==1):continue
			var pos:Vector2=origin+wall.rect.get_center()*scale
			var offset:=Vector2.RIGHT if wall.rect.size.x>wall.rect.size.y else Vector2.DOWN
			var half:=offset*maxf(wall.rect.size.x,wall.rect.size.y)*scale*.5
			b.line(pos-half,pos+half,WALL,4.)
			if dock or port:
				b.draw_circle(pos,13.,D.PAPER,true,-1.,true)
				b.draw_circle(pos,10.,AMBER if dock else LINE,true,-1.,true)
				if dock:b.draw_rect(Rect2(pos-Vector2.ONE*4.,Vector2.ONE*8.),D.LIGHT)
				else:b.draw_circle(pos,4.,D.LIGHT,true,-1.,true)
	if scan.leak is Vector3:
		var focus:Vector2=origin+Vector2(scan.leak.x,scan.leak.z)*scale
		b.draw_circle(focus,11.,D.RED,true,-1.,true)
		for d in [-1.,1.]:
			var mark:=Vector2(5.,d*5.)
			b.line(focus-mark,focus+mark,D.LIGHT,2.)
	for at:Vector3 in scan.plants_at.values():
		var point:=origin+Vector2(at.x,at.z)*scale
		var side:=clampf(scale*2.,14.,48.)
		var plant:=Rect2(point-Vector2.ONE*side*.5,Vector2.ONE*side)
		b.draw_rect(plant,D.LIGHT)
		b.draw_rect(plant,D.GREEN,false,2.)
		D.Marks.draw(b,"oxygen",plant.grow(-2.),D.GREEN)
	if size.x>=100. and size.y>=75. and not scan.plants:
		D.fit(b,r.get_center(),"%.0f m³"%scan.volume,22,size.x-24.,D.INK,b.strong,.5)

static func _survey(b,r:Rect2,e:Dictionary,scan:Dictionary)->void:
	var top:=Rect2(r.position,Vector2(r.size.x,clampf(r.size.y*.48,170.,306.)))
	var left:=Rect2(top.position,Vector2(top.size.x*.56,top.size.y))
	_outline(b,left,scan,b.subject())
	var side:=Rect2(left.end.x+20.,top.position.y,top.size.x-left.size.x-20.,72.)
	_metric(b,side,"Circulation","%.2f kW"%scan.load)
	side.position.y+=top.size.y*.34
	_metric(b,side,"During fill","%.2f kW"%scan.peak)
	side.position.y+=top.size.y*.34
	_metric(b,side,"Fill   /   %d plant%s"%[maxi(1,scan.plants),"" if scan.plants<=1 else "s"],"%.1f s"%scan.seconds)
	var y:=top.end.y+17.
	D.rule(b,Vector2(r.position.x,y),r.size.x,D.INK,2.)
	var col:=Rect2(r.position.x,y+19.,r.size.x*.33-10.,75.)
	_metric(b,col,"Air to fill","%.0f u"%scan.fill)
	col.position.x+=r.size.x*.333
	_metric(b,col,"Reserve","%.0f u"%scan.reserve)
	col.position.x+=r.size.x*.333
	_metric(b,col,"Shortfall","%.0f u"%scan.gap,D.RED if scan.gap else D.GREEN)
	y+=111.
	var key:="Dock   /   %03d"%scan.dock if scan.dock else "No entrance"
	D.fit(b,Vector2(r.position.x,y),key,21,r.size.x*.37,AMBER,b.strong)
	D.fit(b,Vector2(r.position.x+r.size.x*.39,y),"%d feed-through%s"%[scan.ports,"" if scan.ports==1 else "s"],21,r.size.x*.33,LINE,b.strong)
	D.fit(b,Vector2(r.end.x,y),"%d plant%s fitted"%[scan.plants,"" if scan.plants==1 else "s"],21,r.size.x*.26,D.NOTE,null,1.)
	y+=36.
	D.note(b,Rect2(r.position.x,y,r.size.x,r.end.y-y),e.description,23,D.INK)

static func _bill(b,r:Rect2,e:Dictionary)->void:
	var q:Dictionary=e.details.plan
	if q.order.is_empty():
		D.note(b,r,q.error,25,D.RED)
		return
	var w:Node=b.w
	var order:Dictionary=q.order
	var p:=r.position+Vector2.DOWN*13.
	var width:=r.size.x
	D.fit(b,p,"Material",22,width*.56,D.INK,b.strong)
	for i in 2:
		D.fit(b,p+Vector2.RIGHT*width*(.78+.22*i),["To use","Short"][i],21,width*.22,D.NOTE,b.strong,1.)
	p.y+=25.
	D.rule(b,p,width,D.INK,2.)
	var height:=clampf((r.size.y-238.)/maxi(1,order.cost.size()),43.,70.)
	for key in order.cost:
		var at:=p+Vector2.DOWN*height*.5
		D.Parts.draw(b,key,Rect2(at+Vector2(0.,-height*.44),Vector2.ONE*height*.88))
		D.fit(b,at+Vector2.RIGHT*(height+6.),w.item(key),22,width*.59-height,D.INK)
		D.fit(b,at+Vector2.RIGHT*width*.78,str(order.cost[key]),26,width*.17,D.INK,D.TITLE,1.)
		var gap:int=q.missing.get(key,0)
		D.fit(b,at+Vector2.RIGHT*width,str(gap) if gap else "–",26,width*.19,D.RED if gap else D.NOTE,D.TITLE,1.)
		p.y+=height
		D.rule(b,p,width,D.RULE)
	p.y+=35.
	var n:int=order.ids.size()
	var count:int=w.net.total(order.reused)
	D.fit(b,p,"%d panel%s   /   %d parts reused"%[n,"" if n==1 else "s",count],24,width,D.GREEN,b.strong)
	p.y+=34.
	var lines:=[]
	if order.returning:lines.append("Recover    "+w.goods(order.returning))
	if q.error:lines.append(q.error)
	elif e.details.changed:lines.append("The local quote changed. Review it before fitting.")
	elif q.missing:lines.append("Use Plan materials for production steps. Supply the pack, a parked Kestrel or a construction depot within 22 m.")
	elif not order.cost:lines.append("No additional materials needed.")
	else:lines.append("Pack first, then parked Kestrels and local depots. Machines, freight and installed connections stay in place.")
	D.note(b,Rect2(p,Vector2(width,r.end.y-p.y)),"\n".join(lines),23,D.INK)

static func draw(b,r:Rect2,e:Dictionary)->bool:
	if b.page=="station" and e.id=="reclaim":
		_reserve(b,r,e)
		return true
	if b.page not in ["retrofit","reline"] or not e.details.has("scan"):return false
	var scan:Dictionary=e.details.scan
	var label:String=b.w.works.site_name(b.subject())
	D.heading(b,r,label,e.name,e.readout,D.RED if e.readout in ["SHORT","CHECK"] else D.GREEN)
	var area:=r.grow_individual(0,-145.,0,0)
	if b.page=="reline":_bill(b,area,e)
	elif e.id in ["room","seam"] and scan.volume:_survey(b,area,e,scan)
	else:
		var kind:String=e.details.plan.targets.get(b.subject(),b.w.works.sites[b.subject()].kind)
		var photo:=Rect2(area.position,Vector2(area.size.x,area.size.y*.58))
		D.Prints.draw(b,kind,photo)
		D.note(b,area.grow_individual(0,-photo.size.y-31.,0,0),e.description,24,D.INK)
	return true

static func _reserve(b,r:Rect2,e:Dictionary)->void:
	var info:Dictionary=e.details.gas
	D.heading(b,r,b.w.works.site_name(b.subject()),e.name,"%.0f m³"%info.volume)
	var x:=r.position.x
	var y:=r.position.y+151.
	var step:=clampf((r.size.y-345.)*.28,91.,138.)
	for i in 2:
		var current:float=info.air if i==0 else info.reserve
		var full:float=info.volume if i==0 else info.capacity
		D.fit(b,Vector2(x,y),"Inside hall" if i==0 else "Plant reserve",24,r.size.x*.5,D.INK,b.strong)
		D.fit(b,Vector2(r.end.x,y),"%.1f  /  %.0f u"%[current,full],25,r.size.x*.5,D.INK,D.TITLE,1.)
		var bar:=Rect2(x,y+25.,r.size.x,28.)
		b.draw_rect(bar,D.FAINT)
		bar.size.x*=minf(1.,current/maxf(1.,full))
		if bar.size.x>0.:b.draw_rect(bar,LINE if i==0 else D.GREEN)
		for mark in 9:
			b.draw_rect(Rect2(x+r.size.x*(mark+1)*.1,bar.position.y,2.,bar.size.y),D.PAPER)
		y+=step
	var col:=Rect2(x,y,r.size.x*.31,75.)
	_metric(b,col,"Pump rate","%.0f u/s"%info.rate)
	col.position.x+=r.size.x*.345
	var standby:bool=info.held and info.air<=.001
	_metric(b,col,"Holding load" if standby else "Recovery load","%.2f kW"%(info.standby if standby else info.kw))
	col.position.x+=r.size.x*.345
	_metric(b,col,"To vacuum","%.1f s"%info.seconds)
	y+=104.
	D.rule(b,Vector2(x,y),r.size.x,D.INK,2.)
	D.fit(b,Vector2(x,y+34.),info.status,23,r.size.x,D.RED if info.issue else D.GREEN,b.strong)
	y+=68.
	D.note(b,Rect2(x,y,r.size.x,r.end.y-y),e.description,23,D.INK)
