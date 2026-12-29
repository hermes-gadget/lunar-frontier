extends RefCounted
## Quotes are the live construction ledger's exact additional cost.
## Reading the line never accelerates parcels or spends player stock.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Route:=preload("res://scripts/frontier/ui/route_sheet.gd")
const F:=preload("res://scripts/frontier/ui/folio.gd")

static func _total(w:Node,bill:Dictionary)->String:
	if not bill:return "No charge"
	if bill.size()==1:
		var key:String=bill.keys()[0]
		return "%d × %s"%[bill[key],w.item(key)]
	return "%d parts"%w.net.total(bill)

static func _badge(w:Node,q:Dictionary)->String:
	if q.access:return "BLOCKED"
	if q.error:return "ERA %02d"%(q.era+1)
	if q.receipt.missing:return "%d SHORT"%w.net.total(q.receipt.missing)
	return "READY"

static func row(b,line:Dictionary)->void:
	var w:Node=b.w
	if line.tier>=w.net.RATES.size():
		b.row("upgrade","Line capacity","Tier %d    /    %d per min"%[line.tier,line.limit],"Maximum rated throughput.","","","MAX",b.OKAY)
		return
	var q:Dictionary=w.works.upgrade_quote(line.id)
	if not q.has("target"):return
	var note:="%d → %d per min    /    "%[line.limit,q.target.limit]+_total(w,q.cost)
	b.row("upgrade","Increase throughput",note,"Compare available tiers.","Review tiers","",_badge(w,q),b.WARN if q.error or q.receipt.missing else b.OKAY,{"offer":q})

static func tiers(b,id:int)->void:
	var w:Node=b.w
	var line:Dictionary=w.net.links.get(id,{})
	if line.is_empty():return
	b.heading("Line capacity","%s %03d    /    Tier %d"%[line.kind.capitalize(),id,line.tier],[],false)
	for tier in range(line.tier+1,w.net.RATES.size()+1):
		var q:Dictionary=w.works.upgrade_quote(id,tier)
		if not q.has("target"):continue
		var needed:bool=not q.receipt.missing.is_empty()
		var action:="Fit tier %d"%tier
		if q.access:action="Check access"
		elif q.error:action="See unlock"
		elif needed:action="Plan parts"
		elif q.cost:
			var qty:int=w.net.total(q.cost)
			action="Fit for %d part%s"%[qty,"" if qty==1 else "s"]
		var title:="Tier %d    /    %d per min"%[tier,q.target.limit]
		var extra:=""
		if not q.error and q.cost:
			if not needed:extra="Plan parts"
			elif q.receipt.missing.size()==1:extra="Find stock"
		b.row("grade/"+str(tier),title,q.error if q.error else _total(w,q.cost),"",action,
			extra,_badge(w,q),b.WARN if q.error or needed else b.OKAY,{"offer":q})

static func invoke(b,id:int,aux:bool)->void:
	var w:Node=b.w
	var q:Dictionary=b.current().details.offer
	if q.access:
		b.tip(q.access)
		return
	if q.error:
		b.child("orders")
		b.change_tab(2)
		for i in b.rows.size():
			if b.rows[i].id==str(q.era):
				b.selected=i
				b._reveal()
				break
		return
	if aux and q.receipt.missing.size()==1:
		b.child("sources",{"item":q.receipt.missing.keys()[0],"exclude":0})
		return
	if aux or q.receipt.missing:
		b.child("plan",{"link_tier":id,"grade":q.tier})
		return
	var result:String=w.works.upgrade(id,q.tier,q)
	if result:
		b.tip(result)
		return
	b.back()
	b.tip("Tier %d fitted    /    %d per min    /    %s"%[q.tier,q.target.limit,_total(w,q.cost)])

static func _shortage(w:Node,gaps:Dictionary)->String:
	var closest:=22.
	var source:=""
	for m:Dictionary in w.net.machines.values():
		if m.kind in ["depot","consumer"]:continue
		var distance:float=m.pos.distance_to(w.actor.position)
		if distance>closest:continue
		for key in gaps:
			if not m.stock.get(key,0):continue
			source="%s   /   %03d    ·    %.0f m    ·    %d × %s. Open Cargo access to collect."%[w.works.site_name(m.id),m.id,distance,m.stock[key],w.item(key)]
			closest=distance
			break
	return source if source else "Bring the parts in your pack, a parked Kestrel or a depot within 22 m."

static func _rating(b,r:Rect2,name:String,profile:Dictionary,scale:int,tint:Color)->void:
	var p:=r.position
	D.fit(b,p+Vector2.DOWN*14.,name,21,r.size.x*.6,D.NOTE,b.strong)
	D.fit(b,Vector2(r.end.x,p.y+14.),"%d / min"%profile.limit,26,r.size.x*.4,tint,D.TITLE,1.)
	F.band(b,Rect2(p.x,p.y+42.,r.size.x,16.),float(profile.limit)/scale,tint,8)
	D.fit(b,p+Vector2.DOWN*89.,"%.1f s trip    /    %.2f m/s"%[profile.transit,profile.speed],22,r.size.x,D.INK)

static func draw(b,r:Rect2,e:Dictionary)->bool:
	if b.page not in ["line","capacity"] or not e.details.has("offer"):return false
	var w:Node=b.w
	var q:Dictionary=e.details.offer
	var line:Dictionary=w.net.links.get(q.id,{})
	if not line:return false
	var charge:Dictionary=q.cost
	var shortage:Dictionary=q.receipt.missing
	var caption:="%.1f m    /    %s %03d"%[line.length,line.kind.capitalize(),line.id]
	D.heading(b,r,caption,"Tier %d  →  %d"%[q.before,q.tier],"%.1f / min delivered"%line.rate)
	var area:=r.grow_individual(0,-138.,0,0)
	var art_h:=minf(238.,area.size.y-256.-charge.size()*50.)
	if art_h>=145.:
		Route.diagram(b,Rect2(area.position,Vector2(area.size.x,art_h)),line.kind,line.a,line.filter,line.b)
		area=area.grow_individual(0,-art_h-8.,0,0)
	var x:=area.position.x
	var y:=area.position.y
	var width:=area.size.x
	var rail:=Rect2(x,y,width*.463,103.)
	_rating(b,rail,"Installed",line,q.target.limit,D.NOTE)
	rail.position.x=area.end.x-rail.size.x
	_rating(b,rail,"After fitting",q.target,q.target.limit,D.GREEN)
	y+=125.
	D.rule(b,Vector2(x,y),width,D.INK,2.)
	var price:="Additional parts" if charge else "No materials needed"
	D.fit(b,Vector2(x,y+33.),price,24,width*.6,D.INK,b.strong)
	if charge:
		D.fit(b,Vector2(x+width*.79,y+33.),"Cost",21,width*.2,D.NOTE,b.strong,1.)
		D.fit(b,Vector2(r.end.x,y+33.),"Short",21,width*.2,D.NOTE,b.strong,1.)
	y+=60.
	for key in charge:
		var pos:=Vector2(x,y+23.)
		D.Parts.draw(b,key,Rect2(pos-Vector2.DOWN*22.,Vector2.ONE*44.))
		D.fit(b,pos+Vector2.RIGHT*56.,w.item(key),22,width*.62-56.,D.INK)
		D.fit(b,pos+Vector2.RIGHT*width*.79,str(charge[key]),25,width*.16,D.INK,D.TITLE,1.)
		var gap:int=shortage.get(key,0)
		D.fit(b,pos+Vector2.RIGHT*width,str(gap) if gap else "–",25,width*.15,D.RED if gap else D.NOTE,D.TITLE,1.)
		y+=48.
		D.rule(b,Vector2(x,y),width,D.FAINT)
	y+=15.
	var text:String="In transit    %d    /    "%line.packets.size()+line.status
	if q.error:text=q.error+"."
	elif line.kind=="pipe" and line.head<0:text="Pressure head is short by %.1f m. A faster pipe still needs a booster."%absf(line.head)
	elif q.remote:
		var names:=PackedStringArray()
		for source in q.receipt.lines:names.append(w.works.source_names[source.id])
		text="Supply a powered depot within 22 m of both mast and receiver." if shortage else "Paid from "+" + ".join(names) if names else "No charge"
	elif shortage:text=_shortage(w,shortage)
	elif b.page=="capacity":text="Cargo keeps its place. A faster line still needs enough input and clear output space."
	if not q.error and r.end.y-y>=90.:text="Current flow    /    "+line.status+"\n"+text
	D.note(b,Rect2(x,y,width,r.end.y-y),text,22,D.RED if q.error or shortage else D.NOTE)
	return true
