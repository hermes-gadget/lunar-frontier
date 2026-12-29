extends RefCounted
## One review, one immutable estimate. The field continues to run while
## it is displayed. If stock or the affected equipment changes, re-quote.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Sheet:=preload("res://scripts/frontier/ui/work_order.gd")
const AIR_CHANGED:="Air level changed. Let it settle, then review again."

static func air_changed(previous:Dictionary,q:Dictionary)->bool:
	return not previous.is_empty() and (previous.pressure!=q.pressure or previous.hearth_vent!=q.hearth_vent)

static func air_loss(q:Dictionary)->bool:
	return q.hearth_vent>.001 or not q.get("pressure",{}).is_empty()

static func air_note(w:Node,q:Dictionary,brief:=false)->String:
	var p:Dictionary=q.pressure
	# The field title and undo strip have one line. Keep the immediate
	# loss and the amount exposed to a leak visible even on a partial roof.
	if brief and (p.size()>1 or (p and q.hearth_vent>.001)):
		var now:float=q.hearth_vent+p.get("room",0.)+p.get("chamber",0.)+p.get("reserve",0.)
		if p.has("breach"):return "Vent %s units now · Breach risks %s"%[String.num(now,3),String.num(p.breach,3)]
		return "Vent %s units of air"%String.num(now,3)
	var notes:=[]
	if p.has("breach"):notes.append("Hull breach · %s units of air at risk"%String.num(p.breach,3))
	if p.has("room"):notes.append("Vent %s units of room air"%String.num(p.room,3))
	if p.has("chamber"):notes.append("Vent %s units from the airlock"%String.num(p.chamber,3))
	if p.has("reserve"):notes.append("Vent %s units from the air reserve"%String.num(p.reserve,3))
	if q.hearth_vent>.001:
		notes.append("Vent %.1f units of air"%q.hearth_vent if brief else w.commission.vent_note(q.hearth_vent))
	return "    /    ".join(notes)

static func needs_review(q:Dictionary)->bool:
	return q.parts.size()>1 or not q.links.is_empty() or not q.stock.is_empty() or air_loss(q)

static func recovery_rows(w:Node,q:Dictionary)->Array:
	var rows:=[]
	if air_loss(q):rows.append(["Air loss",air_note(w,q)])
	if q.contents:rows.append(["Contents",w.goods(q.contents)])
	rows.append(["Recover",w.goods(q.cost) if q.cost else "No paid parts"])
	for line in q.connections:
		rows.append(["Disconnect %03d"%line.id,"%s    %03d → %03d"%[line.kind.capitalize(),line.a,line.b]])
		if line.cargo:rows.append(["In transit",w.goods(line.cargo)+"    /    Return at %03d"%line.a])
	rows.append(["Overflow","Sealed cases at the original site"])
	return rows

static func open_remove(w:Node,ids:Array,undo:=false)->bool:
	var q:Dictionary=w.works.salvage_plan(ids)
	if q.error!="" or not needs_review(q):return false
	w.book.open("change",{"operation":"undo" if undo else "remove","ids":ids.duplicate(),"quote":q.duplicate(true)},w.book.visible)
	return true

static func populate(b)->void:
	var w:Node=b.w
	var c:Dictionary=b.context
	if c.operation=="summary":
		b.heading(c.name,"",[],false)
		b.capacity=3
		b.row("cancel","Back","","","Back")
		if c.summary.size()>6:b.row("next","More details","","","Next page")
		return
	var q:Dictionary=c.quote
	var move:bool=c.operation=="move"
	var name:String=w.works.site_name(q.id) if move else "Selected group"
	var rows:=[]
	if move:
		rows.append(["Moving",name])
		if q.pressure:rows.append(["Life support","A supply line will disconnect. Check backup power."])
		rows.append(["New heading","%03d°    /    %.1f m"%[q.piece.yaw*90,q.source.pos.distance_to(q.piece.pos)]])
		rows.append(["Keep","Inventory, calibration, recipe and current jobs"])
		rows.append(["Reroute","%d line%s    ·    %d items in transit"%[q.rerouted.size(),"" if q.rerouted.size()==1 else "s",q.cargo]])
		if q.cost:rows.append(["Parts needed",w.goods(q.cost)])
		if q.refund:rows.append(["Recovered",w.goods(q.refund)])
		if q.returned:rows.append(["Returned cargo",w.goods(q.returned)])
		for id in q.disconnected:rows.append(["Disconnect %03d"%id,str(q.reasons.get(id,"Route no longer fits"))])
	else:
		if q.parts.size()==1:name=w.works.site_name(q.parts[0])
		elif q.parts.is_empty():name="Network connection"
		rows.append(["Remove",name])
		if q.parts.size()>1:rows.append(["Pieces",str(q.parts.size())])
		rows.append_array(recovery_rows(w,q))
	b.heading("Move equipment" if move else "Dismantle",name,[],false)
	c.summary=rows
	b.capacity=3
	var action:="Confirm move" if move else "Confirm removal"
	if not move and air_loss(q):action="Confirm venting"
	# The same confirm key often opened this sheet. Never let a repeated
	# press spend a crew's air, discard cargo or tear down a circuit.
	var risk:bool=not move or not q.pressure.is_empty() or not q.disconnected.is_empty()
	var back:="Back" if not b.history.is_empty() else "Back to field"
	if risk:b.row("cancel",back,"","","Cancel")
	b.row("confirm",action,"","","Confirm")
	if not risk:b.row("cancel",back,"","","Cancel")
	if rows.size()>6:b.row("next","More details","","","Next page")

static func invoke(b,id:String)->void:
	var w:Node=b.w
	var c:Dictionary=b.context
	var q:Dictionary=c.get("quote",{})
	if id=="next":
		c.sheet=posmod(c.get("sheet",0)+1,ceili(c.summary.size()/6.))
		b.queue_redraw()
		return
	if id=="cancel":
		b.back()
		return
	if id!="confirm":return
	var error:=""
	var latest:Dictionary={} if c.operation=="move" else w.works.salvage_plan(c.ids)
	if c.operation=="move":
		error=w.works.relocate(q)
		if error=="":
			w._clear_pads([q.id])
			w.net_view.refresh(w.camera.position)
	elif latest.error:error=latest.error
	elif q!=latest:
		# Keep the review at the site, refresh its *entire* bill and
		# disarm it. A new quote can never approve itself.
		c.quote=latest.duplicate(true)
		c.sheet=0
		b.rebuild(false)
		b.choose(b.rows.find_custom(func(row):return row.id=="cancel"))
		b.tip(AIR_CHANGED if air_changed(q,latest) else "Contents or connections changed. Review again.")
		return
	elif c.operation=="undo":
		var pending:={}
		for i in range(w.works.history.size()-1,-1,-1):
			pending=w.works.history_item(i)
			if not pending.ids.is_empty():break
		if pending.get("ids")!=c.ids or pending.has("refit"):error="Last installation changed"
		else:error=w.works.undo()
	else:error=w.works.salvage(c.ids)
	if error!="":
		b.close()
		w.report("Review changed",error)
		return
	if c.operation=="undo":
		b.back()
		b.tip("Recovered last build")
		return
	w.work.cancel(false)
	b.finish("Equipment moved" if c.operation=="move" else "Materials recovered")

static func draw(b)->void:
	var c:Dictionary=b.context
	var size:=Vector2(minf(1472.,b.span.x-84.),minf(886.,b.span.y-76.))
	var r:=Rect2(b.center-size*.5,size)
	b.draw_rect(Rect2(Vector2.ZERO,b.span),Color(.015,.028,.032,.66))
	b.draw_rect(r,Sheet.DESK)
	b.copy(r.position+Vector2(36,56),b.title,46,Sheet.PAPER,b.strong)
	Sheet.button(b,Rect2(r.end.x-180.,r.position.y+26.,150.,60.),"back","Back")
	if b.message!="":
		D.fit(b,Vector2(r.position.x+461.,r.position.y+56.),b.message,24,r.size.x-662.,Sheet.SIGNAL,b.strong)
	var page:=r.grow_individual(-30.,-110.,-30.,-134.)
	b.draw_rect(page,Sheet.PAPER)
	var sheet:int=c.get("sheet",0)
	var y:=page.position.y+page.size.y/12.
	for record in c.summary.slice(sheet*6,sheet*6+6):
		var risk:bool=record[0].begins_with("Disconnect") or record[0] in ["Life support","Air loss"]
		var ink:=D.RED if risk else D.INK
		b.copy(Vector2(page.position.x+28.,y),record[0],27,ink,b.strong)
		var col:=page.position.x+325.
		var width:=page.size.x-350.
		var text:String=record[1]
		var px:=26
		while px>20 and b.wrap_text(text,px,width).size()>2:px-=1
		var lines:PackedStringArray=b.wrap_text(text,px,width)
		for i in mini(3,lines.size()):b.copy(Vector2(col,y+(i-(lines.size()-1)*.5)*px*1.15),lines[i],px,ink)
		D.rule(b,Vector2(page.position.x+26.,y+page.size.y/12.),page.size.x-52.)
		y+=page.size.y/6.
	var start:=Vector2(r.position.x+30.,r.end.y-102.)
	for i in b.rows.size():
		var action:Dictionary=b.rows[i]
		var id:String="row/"+action.id
		var rect:=Rect2(start+Vector2(i*382.,0.),Vector2(364.,70.))
		b.area(rect,id,i)
		var live:bool=b.selected==i
		var text:String=action.name
		if live:text=("A    " if b.inputs.pad else "Enter    ")+text
		if action.id=="next":text+="    %d / %d"%[sheet+1,ceili(c.summary.size()/6.)]
		b.draw_rect(rect,Sheet.SIGNAL if live else Color("33484f"))
		if b.hovered==id:b.draw_rect(rect.grow(-2.),Sheet.PAPER,false,3.)
		D.fit(b,rect.get_center(),text,25,rect.size.x-18.,Sheet.INK if live else Sheet.PAPER,b.strong,.5)
