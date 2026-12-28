extends RefCounted
## One review, one immutable estimate. The field continues to run while
## it is displayed. If stock or the affected equipment changes, re-quote.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Sheet:=preload("res://scripts/frontier/ui/work_order.gd")

static func needs_review(q:Dictionary)->bool:
	return q.parts.size()>1 or not q.links.is_empty() or not q.stock.is_empty() or q.hearth_vent>.001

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
		if q.links:rows.append(["Disconnect","%d line%s"%[q.links.size(),"" if q.links.size()==1 else "s"]])
		if q.hearth_vent>.001:rows.append(["Vent air",w.commission.vent_note(q.hearth_vent)])
		if q.stock:rows.append(["Contents",w.goods(q.stock)])
		rows.append(["Recover",w.goods(q.cost) if q.cost else "No paid parts"])
		rows.append(["Overflow","Sealed cases at the original site"])
	b.heading("Move equipment" if move else "Dismantle",name,[],false)
	c.summary=rows
	b.capacity=3
	b.row("confirm","Confirm move" if move else "Confirm removal","","","Confirm")
	b.row("cancel","Back to field","","","Cancel")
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
	if c.operation=="move":
		error=w.works.relocate(q)
		if error=="":
			w._clear_pads([q.id])
			w.net_view.refresh(w.camera.position)
	elif q!=w.works.salvage_plan(c.ids):error="Contents or connections changed. Check the site again."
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
	var page:=r.grow_individual(-30.,-110.,-30.,-134.)
	b.draw_rect(page,Sheet.PAPER)
	var sheet:int=c.get("sheet",0)
	var y:=page.position.y+page.size.y/12.
	for record in c.summary.slice(sheet*6,sheet*6+6):
		var risk:bool=record[0].begins_with("Disconnect") or record[0] in ["Life support","Vent air"]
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
