extends RefCounted
## Read only the estimates that populated the row. Never recompute a parts
## plan in the draw pass or use a nearby count to approve a transaction.
const S:=preload("res://scripts/frontier/ui/field_style.gd")

static func draw(b,r:Rect2,e:Dictionary,pager:Callable)->bool:
	if b.page!="plan":return false
	if e.id=="bill":
		_bill(b,r,e,pager)
		return true
	if b.tab==1 or b.tab==4:
		if not e.details.has("local"):return false
		_stock(b,r,e)
		return true
	return false

static func _bill(b,r:Rect2,e:Dictionary,pager:Callable)->void:
	var w:Node=b.w
	var plan:Dictionary=e.details.plan
	var used:Dictionary=plan.used
	var missing:Dictionary=plan.missing
	var size:=clampf(r.size.y*.262,108.,150.)
	var box:=Rect2(r.position,Vector2.ONE*size)
	S.window(b,box)
	S.reticle(b,box)
	var info:Dictionary=b.context
	if "design" in info:S.Prints.draw(b,info.design,box.grow(-6.))
	elif "item" in info:S.Parts.draw(b,info.item,box.grow(-8.))
	else:S.Marks.draw(b,"packing" if "packing" in info else "plan",box.grow(-21.),S.TEXT)
	var origin:=r.position+Vector2(size+22.,0)
	var width:=r.end.x-origin.x
	var need:int=w.net.total(e.details.goals)
	var make:int=w.net.total(plan.required)
	var load:="%.2f kWh"%(plan.kw_seconds/3600.)
	S.fit(b,origin+Vector2(0,size*.14),e.name,27,width-153.,S.TEXT,b.strong)
	S.fit(b,origin+Vector2(width,size*.15),load,20,147.,S.SECOND,b.strong,1.)
	S.fit(b,origin+Vector2(0,size*.462),e.note,21,width,S.TEXT)
	S.band(b,Rect2(origin+Vector2(0,size*.645),Vector2(width,9.)),1.-float(make)/maxi(1,need),S.READY,24)
	var summary:="%d production steps    /    %d runs"%[plan.runs.size(),w.net.total(plan.runs)]
	if plan.unavailable:summary="Some ingredients need a discovery or a later era."
	elif not make:summary="All components located"
	S.fit(b,origin+Vector2(0,size*.89),summary,19,width,S.LACK if plan.unavailable else S.SECOND)
	var list:=r.grow_individual(0,-size-26.,0,0)
	var parts:=missing.keys()
	for item in used:
		if item not in missing:parts.append(item)
	if not parts:
		var center:=list.get_center()
		S.Marks.draw(b,"checkmark",Rect2(center-Vector2(26,61),Vector2.ONE*52.),S.READY)
		b.copy(center+Vector2(0,20),"No additional inputs",23,S.TEXT,b.strong,.5)
		return
	var p:=list.position+Vector2(0,11)
	var distance:=[list.size.x*.58,list.size.x*.79,list.size.x]
	b.copy(p,"Materials",20,S.TEXT,b.strong)
	for i in 3:
		var head:String=["From stock","Missing","Mass"][i]
		b.copy(p+Vector2(distance[i],0),head,19,S.SECOND,b.strong,1.)
	p.y+=23.
	S.rule(b,p,list.size.x)
	var rows:=maxi(1,floori((list.end.y-p.y)/51.))
	var more:=parts.size()>rows
	if more:
		rows=maxi(1,floori((list.end.y-p.y-53.)/51.))
		pager.call(b,list,ceili(float(parts.size())/rows))
	var first:int=b.note_index*rows if more else 0
	var height:=minf(66.,(list.end.y-p.y-(55. if more else 0.))/mini(parts.size(),rows))
	for i in range(first,mini(first+rows,parts.size())):
		var k:String=parts[i]
		var got:int=used.get(k,0)
		var lack:int=missing.get(k,0)
		var kg:float=w.net.items[k].kg*(got+lack)
		var at:=p+Vector2(0,height*.5)
		S.Parts.draw(b,k,Rect2(p.x,p.y+3.,height-6.,height-6.))
		S.fit(b,at+Vector2(height+9.,0),w.item(k),21,distance[0]-height-98.,S.TEXT)
		b.copy(at+Vector2(distance[0],0),str(got) if got else "–",21,S.READY if got else S.SECOND,b.strong,1.)
		b.copy(at+Vector2(distance[1],0),str(lack) if lack else "–",21,S.LACK if lack else S.SECOND,b.strong,1.)
		S.fit(b,at+Vector2(distance[2],0),"%.1f kg"%kg,19,list.size.x*.2,S.TEXT,b.typeface,1.)
		p.y+=height
		S.rule(b,p,list.size.x,Color(S.RIM,.61))

static func _stock(b,r:Rect2,e:Dictionary)->void:
	var item:String=e.id.trim_prefix("part/")
	var nearby:Dictionary=e.details.local
	var collected:int=nearby.total.get(item,0)
	var need:int=e.details.get("goals",{}).get(item,e.details.get("used",0))
	var side:=clampf(r.size.y*.279,128.,181.)
	var image:=Rect2(r.position,Vector2.ONE*side)
	S.window(b,image)
	S.reticle(b,image)
	S.Parts.draw(b,item,image.grow(-9.))
	var left:=r.position+Vector2(side+21.,0)
	var width:=r.end.x-left.x
	S.fit(b,left+Vector2(0,19),e.name,28,width,S.TEXT,b.strong)
	S.fit(b,left+Vector2(0,side*.445),e.note,21,width,S.SECOND)
	S.fit(b,left+Vector2(0,side*.716),e.readout,20,width,S.lamps(b,e,false),b.strong)
	S.band(b,Rect2(left.x,left.y+side-11.,width,10.),float(collected)/maxi(1,need),S.READY if collected>=need else S.LACK,20)
	var p:=r.position+Vector2(0,side+39.)
	var labels:=["Pack, parked rovers and depots","Machines and inbound cargo","Cases within 9 m"]
	var marks:=["pack","production","inventory"]
	var values:=[nearby.stores.get(item,0),nearby.buffers.get(item,0),nearby.cases.get(item,0)]
	var row:=minf(65.,(r.end.y-p.y-114.)/3.)
	for i in 3:
		var color:=S.TEXT if values[i] else S.MUTED
		S.Marks.draw(b,marks[i],Rect2(p-Vector2(0,18),Vector2.ONE*36),color)
		S.fit(b,p+Vector2(50,0),labels[i],21,r.size.x-136.,color)
		b.copy(p+Vector2(r.size.x,0),str(values[i]),23,color,b.strong,1.)
		S.rule(b,p+Vector2(0,row*.5),r.size.x,S.RIM)
		p.y+=row
	var note:="Within 22 m    /    Collect parts in storage before building."
	if b.tab==4:note="%d for this plan    /    %d left over    /    within 22 m"%[need,collected-need]
	if nearby.cases.get(item,0):note+="\nCollect cases in Inventory → Nearby."
	elif b.tab!=4:note+="\nWait for incoming parcels to arrive."
	for line in note.split("\n"):
		S.fit(b,p,line,21,r.size.x,S.SECOND)
		p.y+=32.
