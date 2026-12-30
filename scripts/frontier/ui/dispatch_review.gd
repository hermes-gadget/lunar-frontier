extends RefCounted
## Reviewed quantities stay fixed while the rest of the colony advances.
const Sheet:=preload("res://scripts/frontier/ui/work_order.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")

static func _short(w:Node,job:Dictionary)->String:
	return "%d × %s for %s"%[job.units,w.item(job.item),w.net.recipes[job.recipe].name]

# Stock in a remote depot explains an empty desk without promising a
# long-distance transfer. Only the local receipt can pay this shipment.
static func availability(w:Node,q:Dictionary,item:String)->String:
	var here:int=q.available.get(item,0)
	var note:="%d here"%here
	if not q.near or here>=q.due[item] or not w.works.sites.has(q.id):return note
	var origin:Vector3=w.works.sites[q.id].pos
	var nearest:=INF
	for p:Dictionary in w.works.sites.values():
		if p.kind!="depot" or p.id in q.exclude or not w.net.machines.has(p.id):continue
		if origin.distance_to(p.pos)<=w.works.Supply.RADIUS:continue
		var count:int=w.net.machines[p.id].stock.get(item,0)
		var distance:float=w.actor.position.distance_to(p.pos)
		if count<=0 or distance>=nearest:continue
		nearest=distance
		note="%d here   ·   %d at Depot %03d   ·   %d m"%[here,count,p.id,roundi(distance)]
	return note

static func populate(b)->void:
	var q:Dictionary=b.context.offer
	var deciding:bool=b.context.get("divert",false)
	b.heading("Queued supplies" if deciding else "Review shipment",b.w.career.name_for(),[],false)
	b.capacity=6
	if deciding:
		b.row("keep","Keep parts for the queue","Change quantities or exclude a source","","Back")
		b.row("divert","Deliver anyway","The jobs below will be short of parts","","Divert")
		for i in q.diversions.size():
			var job:Dictionary=q.diversions[i]
			var site:String=b.w.works.site_name(job.destination)
			b.row("job/"+str(i),_short(b.w,job),"%s %03d   ·   Order %d"%[site,job.destination,job.order],"","")
		return
	if q.diversions:
		var note:=_short(b.w,q.diversions[0])
		if q.diversions.size()>1:note+="   +%d more"%(q.diversions.size()-1)
		b.row("send","Would divert queued parts",note,"","Review")
	else:b.row("send","Deliver goods",b.w.goods(q.receipt.paid),"","Confirm")
	for k in q.due:
		b.row("units/"+k,b.w.item(k),availability(b.w,q,k),"","Set maximum","","%d / %d"%[q.receipt.paid.get(k,0),q.due[k]])
	for source in q.all:
		var delta:Dictionary={}
		for line in q.receipt.lines:
			if line.id==source.id:delta=line.parts
		var name:String=source.name
		if source.id!=1 and not name.begins_with("Depot"):name+=" %03d"%source.id
		var note:String="Nothing taken" if delta.is_empty() else b.w.goods(delta)
		b.row("use/"+str(source.id),name,note,"","Include" if source.id in q.exclude else "Exclude")
	b.row("refresh","Refresh stock","Recheck nearby sources and all amounts","","Refresh")

static func adjust(b,key:String,direction:int)->void:
	if b.context.get("divert",false):return
	var q:Dictionary=b.context.offer
	var limits:Dictionary=q.limits.duplicate()
	var k:=key.trim_prefix("units/")
	if not q.due.has(k):return
	if direction==0:limits.erase(k)
	else:limits[k]=clampi(q.receipt.paid.get(k,0)+direction,0,mini(q.due[k],q.available.get(k,0)))
	b.context.offer=b.w.career.shipment(b.w,q.id,q.exclude,limits)
	b.rebuild()

static func _changed(b,q:Dictionary,live:Dictionary)->void:
	if b.context.get("divert",false):b.back()
	# Allow a new warning to appear, but never silently change the price,
	# quantities or paying sources beneath a confirmation.
	if live.receipt==q.receipt and live.near and live.diversions!=q.diversions:
		b.context.offer=live
		b.rebuild()
		b.tip("Queued work changed · Check the shipment again")
	else:b.tip("Stock changed · Refresh stock to review new amounts" if live.near else "Move closer to the handover desk")

static func run(b,key:String)->void:
	var w:Node=b.w
	var q:Dictionary=b.context.offer
	var deciding:bool=b.context.get("divert",false)
	if q.era!=w.career.era or q.contract!=w.career.contract:
		if deciding:b.back()
		b.back()
		b.tip("Order changed. Open the new shipment.")
		return
	if deciding and key!="divert":
		if key=="keep":b.back()
		return
	if key=="divert" and not deciding:return
	if key in ["send","divert"]:
		if q.receipt.paid.is_empty():
			b.tip("Select goods to deliver")
			return
		if not deciding and q.diversions:
			var live:Dictionary=w.career.shipment(w,q.id,q.exclude,q.limits)
			if not w.career.same_shipment(q,live):_changed(b,q,live)
			else:b.child("handover",{"offer":q,"divert":true})
			return
		var result:String=w.career.deliver(w,q.id,q,deciding)
		if result.begins_with("Stock changed") or result.begins_with("Move closer"):
			_changed(b,q,w.career.shipment(w,q.id,q.exclude,q.limits))
			return
		if deciding:b.back()
		b.back()
		if b.page=="orders" and q.era!=w.career.era:b.change_tab(-b.tab)
		# Back restores by row ID. Every era calls the shipment row
		# "handover", even when the next job starts at a mine.
		if Sheet.active(b) and (q.era!=w.career.era or w.career.outstanding().is_empty()):
			Sheet.focus_job(b)
		b.tip(result)
		return
	if key.begins_with("units/"):
		adjust(b,key,0)
		return
	var exclude:Array=q.exclude.duplicate()
	if key.begins_with("use/"):
		var id:=int(key.get_slice("/",1))
		if id in exclude:exclude.erase(id)
		else:exclude.append(id)
	elif key!="refresh":return
	b.context.offer=w.career.shipment(w,q.id,exclude,q.limits if key!="refresh" else {})
	b.rebuild()

static func draw(b)->void:
	var q:Dictionary=b.context.offer
	var size:=Vector2(minf(1650.,b.span.x-75.),minf(960.,b.span.y-60.))
	var r:=Rect2(b.center-size*.5,size)
	var p:=r.position+Vector2(36,55)
	var col:=size.x*.65
	b.draw_rect(Rect2(Vector2.ZERO,b.span),Color(.01,.015,.02,.7))
	b.draw_rect(r,Sheet.DESK)
	b.copy(p,b.title,41,Sheet.PAPER,b.strong)
	var notice:Dictionary=b.w.visor.shipment_notice()
	var site_width:=size.x-675.
	if not notice.is_empty():
		var right:=Vector2(r.end.x-235.,p.y)
		var width:=minf(500.,maxf(300.,b.measure(notice.detail,23)))
		site_width-=width+26.
		D.fit(b,right-Vector2(0,15),notice.title,25,width,Sheet.SIGNAL if notice.confirm else Sheet.MINT,b.strong,1.)
		D.fit(b,right+Vector2(0,14),notice.detail,23,width,Sheet.PAPER,null,1.)
	D.fit(b,p+Vector2(410,0),b.w.works.site_name(q.id),26,site_width,Sheet.MINT)
	Sheet.button(b,Rect2(r.end.x-196.,p.y-28.,174.,56.),"back","Back")
	p.y+=58.
	var pitch:=(size.y-215.)/6.
	var rail:float=b.rail_width(26.) if b.rows.size()>6 else 26.
	var width:=col-42.-rail
	for i in range(b.top,mini(b.rows.size(),b.top+6)):
		var e:Dictionary=b.rows[i]
		var target:=Rect2(p.x,p.y+pitch*(i-b.top),width,pitch-6.)
		var y:=target.get_center().y
		var on:bool=i==b.selected
		var id:String="row/"+e.id
		b.draw_rect(target,Color("345057") if on else Color("25373c"))
		if b.hovered==id:b.draw_rect(target,Sheet.PAPER,false,2.)
		if on:b.draw_rect(Rect2(target.position,Vector2(6.,target.size.y)),Sheet.SIGNAL)
		var item:bool=e.id.begins_with("units/")
		var text_w:=width-(340. if item else 246. if e.verb!="" else 50.)
		b.area(Rect2(target.position,Vector2(width-300. if item else width,target.size.y)),id,i)
		var warned:bool=e.id=="divert" or (e.id=="send" and not q.diversions.is_empty())
		D.fit(b,Vector2(p.x+25.,y-17.),e.name,29,text_w,Sheet.SIGNAL if warned else b.PAPER,b.strong)
		D.fit(b,Vector2(p.x+25.,y+20.),e.note,22,text_w,b.TEXT)
		if item:
			for signum in [-1,1]:
				var x:float=target.end.x-151.+signum*110.
				Sheet.button(b,Rect2(x-30.,y-32.,60.,64.),("less/" if signum<0 else "more/")+e.id,"−" if signum<0 else "+")
			b.copy(Vector2(target.end.x-151.,y),e.readout,27,Sheet.PAPER,b.strong,.5)
		elif e.verb!="":
			var tag:=Rect2(target.end.x-202.,y-30.,180.,60.)
			b.draw_rect(tag,Sheet.SIGNAL if on else Color("3c545a"))
			b.copy(tag.get_center(),e.verb,24,Sheet.INK if on else Sheet.PAPER,b.strong,.5)
	if b.rows.size()>6:b.scrollbar(Rect2(p.x+width+3.,p.y,rail,6.*pitch),b.top,6,b.rows.size())
	var paper:=Rect2(r.position.x+col,p.y,size.x-col-25.,6.*pitch-6.)
	b.draw_rect(paper,Sheet.PAPER)
	var at:=paper.position+Vector2(28,42)
	var limit:=paper.size.x-56.
	var next:String="Surface contract" if q.era==9 else b.w.career.ERAS[q.era+1]
	for section in [["DELIVERING",b.w.goods(q.receipt.paid) if q.receipt.paid else "No cargo selected"],["REMAINING",b.w.goods(q.missing) if q.missing else "All goods supplied"],["NEXT",next]]:
		b.copy(at,section[0],23,Sheet.STEEL,b.SMALL)
		b.paragraph(at+Vector2(0,50),section[1],26,limit,Sheet.INK,b.strong,1.25)
		at.y+=paper.size.y/3.
	var help:="↑ ↓   Select      ← →   Quantity      Enter   Use selected action" if not b.inputs.pad else "D-pad   Select / Quantity      A   Use selected action"
	if b.context.get("divert",false):help="Back keeps queued parts. Select Divert to use them for this shipment."
	D.fit(b,Vector2(p.x,r.end.y-49.),b.message if b.message!="" else help,25,size.x-80.,Sheet.MINT)
