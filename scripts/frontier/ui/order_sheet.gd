extends RefCounted
## The planner is a quote. Read the same frozen stock snapshot as the index
## and never approve a build or reserve a machine in the draw pass.
const Branches:=preload("res://scripts/frontier/ui/order_tree.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const F:=preload("res://scripts/frontier/ui/folio.gd")
const Art:=preload("res://scripts/frontier/ui/studies.gd")

static func draw(b,r:Rect2,e:Dictionary)->bool:
	if b.page!="plan":return false
	if e.id.begins_with("chain/"):Branches.draw(b,r,e)
	elif e.id=="bill":_bill(b,r,e)
	elif b.tab in [1,4] and e.details.has("local"):_stock(b,r,e)
	elif b.tab==3 and e.details.has("plan"):_capacity(b,r,e)
	else:return false
	return true

static func _bill(b,r:Rect2,e:Dictionary)->void:
	var w:Node=b.w
	var plan:Dictionary=e.details.plan
	var used:Dictionary=plan.used
	var missing:Dictionary=plan.missing
	var info:Dictionary=b.context
	var need:int=w.net.total(e.details.goals)
	var make:int=w.net.total(plan.required)
	var colour:=D.RED if plan.unavailable else D.GREEN
	D.heading(b,r,e.name,b.title,"%.2f kWh"%(plan.kw_seconds/3600.))
	var p:=r.position+Vector2(0,137.)
	var size:=clampf(r.size.y*.207,114.,155.)
	var box:=Rect2(p,Vector2.ONE*size)
	if "design" in info:D.Prints.draw(b,info.design,box)
	elif "item" in info:Art.study(b,box,info.item)
	else:D.Marks.draw(b,"packing" if "packing" in info else "plan",box.grow(-17.),D.NOTE)
	var at:=p+Vector2(size+30.,0)
	var width:=r.end.x-at.x
	D.fit(b,at+Vector2(0,size*.2),e.note,27,width,D.INK,D.TITLE)
	F.band(b,Rect2(at+Vector2(0,size*.446),Vector2(width,11.)),1.-float(make)/maxi(1,need),D.GREEN,mini(need,24))
	var summary:="%d processes    /    %d runs"%[plan.runs.size(),w.net.total(plan.runs)]
	if plan.unavailable:summary="A discovery or a later era unlocks the missing parts."
	elif not make:summary="Covered by stock or funded work"
	D.fit(b,at+Vector2(0,size*.768),summary,22,width,colour if not make or plan.unavailable else D.NOTE)
	var list:=r.grow_individual(0,-size-169.,0,0)
	if make and not plan.unavailable and not info.get("portable",false):
		for recipe in plan.runs:
			if w.net.recipes[recipe].maker=="field":continue
			var cue:="At each machine, open Tracked and queue the listed steps."
			if w.pilot.checklist!=info:cue="Track this plan, then open Tracked at each machine to queue its steps."
			D.fit(b,list.position+Vector2.DOWN*9.,cue,21,list.size.x,D.GREEN,b.strong)
			list=list.grow_individual(0,-43.,0,0)
			break
	var parts:=missing.keys()
	for item in used:
		if item not in missing:parts.append(item)
	if not parts:
		var center:=list.get_center()
		D.Marks.draw(b,"checkmark",Rect2(center-Vector2(26,61),Vector2.ONE*52.),D.GREEN)
		b.copy(center+Vector2(0,20),"No additional inputs",26,D.INK,b.strong,.5)
		return
	p=list.position+Vector2(0,11)
	var distance:=[list.size.x*.57,list.size.x*.772,list.size.x]
	b.copy(p,"Materials",21,D.INK,b.strong)
	for i in 3:
		var head:String=["Covered","Missing","Mass"][i]
		b.copy(p+Vector2(distance[i],0),head,20,D.NOTE,b.strong,1.)
	p.y+=23.
	D.rule(b,p,list.size.x)
	var rows:=maxi(1,floori((list.end.y-p.y)/53.))
	var more:=parts.size()>rows
	if more:
		rows=maxi(1,floori((list.end.y-p.y-57.)/53.))
		F.pager(b,list,ceili(float(parts.size())/rows))
	var first:int=b.note_index*rows if more else 0
	var height:=minf(72.,(list.end.y-p.y-(57. if more else 0.))/mini(parts.size(),rows))
	for i in range(first,mini(first+rows,parts.size())):
		var k:String=parts[i]
		var got:int=used.get(k,0)
		var lack:int=missing.get(k,0)
		var kg:float=w.net.items[k].kg*(got+lack)
		at=p+Vector2(0,height*.5)
		# The summary itself is actionable, including when the matching
		# keyboard row is on another page of a long production order.
		var span:float=distance[0]-height-121.
		if lack and k in w.net.book.RAW:
			var id:="bill_scan/"+k
			var button:=Rect2(p.x+distance[0]-168.,p.y+4.,92.,height-8.)
			b.area(Rect2(p.x,p.y+2.,list.size.x,height-4.),id)
			if b.hovered==id:b.draw_rect(Rect2(p.x,p.y+1.,list.size.x,height-2.),Color("cbded9"))
			b.draw_rect(button,D.INK if b.hovered==id else D.GREEN)
			D.fit(b,button.get_center(),"Scan",21,button.size.x-8.,D.LIGHT,b.strong,.5)
			span=distance[0]-height-189.
		Art.specimen(b,k,at+Vector2.RIGHT*height*.5,height-5.)
		D.fit(b,at+Vector2(height+11.,0),w.item(k),22,span,D.INK)
		b.copy(at+Vector2(distance[0],0),str(got) if got else "–",25,D.GREEN if got else D.NOTE,D.TITLE,1.)
		b.copy(at+Vector2(distance[1],0),str(lack) if lack else "–",25,D.RED if lack else D.NOTE,D.TITLE,1.)
		D.fit(b,at+Vector2(distance[2],0),"%.1f kg"%kg,21,list.size.x*.213,D.INK,b.typeface,1.)
		p.y+=height
		D.rule(b,p,list.size.x,D.FAINT)

static func _stock(b,r:Rect2,e:Dictionary)->void:
	var item:String=e.id.trim_prefix("part/")
	var nearby:Dictionary=e.details.local
	var collected:int=nearby.forecast.get(item,0)
	var need:int=e.details.get("goals",{}).get(item,e.details.get("used",0))
	var stores:int=nearby.immediate.get(item,0)
	var ready:=stores>=need
	var ink:=D.GREEN if ready else D.RED
	D.heading(b,r,"Within 22 m",e.name,e.readout,ink)
	var side:=clampf((r.size.y-330.)*.53,151.,244.)
	var image:=Rect2(r.position+Vector2.DOWN*140.,Vector2.ONE*side)
	Art.study(b,image,item)
	var at:=image.position+Vector2(side+34.,0)
	var width:=r.end.x-at.x
	var status:="Ready to use" if ready else "%d short"%(need-collected) if collected<need else "In progress" if nearby.free.get(item,0)<need else "Collect %d"%(need-stores)
	if b.tab==4:status="%d left over"%(collected-need)
	D.fit(b,at+Vector2(0,side*.272),status,46,width,ink if b.tab==1 else D.INK,D.TITLE)
	D.fit(b,at+Vector2(0,side*.55),e.note,24,width,D.NOTE)
	var bar:=Rect2(at+Vector2(0,side*.742),Vector2(width,12.))
	if need:
		F.band(b,bar,float(collected)/need,D.ORANGE)
		b.draw_rect(Rect2(bar.position,Vector2(width*minf(1.,float(stores)/need),bar.size.y)),D.GREEN)
	var p:=Vector2(r.position.x,image.end.y+51.)
	var labels:=["Free on site","Committed to orders","In transit, unallocated","Funded work in progress"]
	var marks:=["pack","orders","links","production"]
	var values:=[nearby.free.get(item,0),nearby.committed.get(item,0),nearby.arriving.get(item,0),nearby.pending.get(item,0)]
	var step:=minf(69.,(r.end.y-p.y-75.)/4.)
	D.rule(b,p-Vector2(0,step*.5),r.size.x)
	for i in 4:
		var color:=D.INK if values[i] else D.NOTE
		D.Marks.draw(b,marks[i],Rect2(p-Vector2(0,18),Vector2.ONE*36),color)
		D.fit(b,p+Vector2(53,0),labels[i],23,r.size.x-152.,color)
		b.copy(p+Vector2(r.size.x,0),str(values[i]),31,color,D.TITLE,1.)
		D.rule(b,p+Vector2(0,step*.5),r.size.x,D.RULE)
		p.y+=step
	var note:="Construction draws directly from your pack, parked rovers and nearby depots."
	if nearby.committed.get(item,0):note="Using committed stock can starve another job. Check its source before diverting it."
	elif not ready and nearby.cases.get(item,0):note="Collect cases from Inventory → Nearby. Transfer parts out of machines before building."
	elif not ready and (values[2] or values[3]):note="Wait for completion or arrival, then move stock out of the machine before building."
	elif not ready:note="Bring the missing parts into range before building."
	D.note(b,Rect2(p,Vector2(r.size.x,r.end.y-p.y)),note,22)

static func _capacity(b,r:Rect2,e:Dictionary)->void:
	var plan:Dictionary=e.details.plan
	var k:String=e.id
	var seconds:float=plan.seconds[k]
	var seats:int=e.details.nearby
	var count:int=plan.machines[k]
	var hand:=k=="field"
	var label:="Field production" if hand else "One order per minute"
	D.heading(b,r,label,e.name,"Hand tool" if hand else "%d nearby"%seats)
	var side:=minf(248.,r.size.y*.295)
	var box:=Rect2(r.position+Vector2.DOWN*143.,Vector2.ONE*side)
	if hand:D.Marks.draw(b,"craft",box.grow(-42.),D.NOTE)
	else:D.Prints.draw(b,k,box)
	var p:=box.position+Vector2(side+28.,0)
	var width:=r.end.x-p.x
	var goal:="%.1f s"%seconds if hand else "%d machine%s"%[count,"" if count==1 else "s"]
	D.fit(b,p+Vector2(0,side*.29),goal,52,width,D.INK,D.TITLE)
	D.fit(b,p+Vector2(0,side*.562),"%.1f s of work at nominal speed"%seconds,23,width,D.NOTE)
	var sub:="Only one job at a time" if hand else "Within 22 m    /    %d installed"%seats
	D.fit(b,p+Vector2(0,side*.754),sub,22,width,D.GREEN if hand or seats>=count else D.RED,b.strong)
	var line:=box.end.y+42.
	b.copy(Vector2(r.position.x,line),"Process",21,D.INK,b.strong)
	b.copy(Vector2(r.end.x-r.size.x*.204,line),"Runs",21,D.NOTE,b.strong,1.)
	b.copy(Vector2(r.end.x,line),"Work",21,D.NOTE,b.strong,1.)
	D.rule(b,Vector2(r.position.x,line+23.),r.size.x)
	var rows:Array=plan.runs.keys().filter(func(id):return b.w.net.recipes[id].maker==k)
	var body:=r.grow_individual(0,r.position.y-line-25.,0,-82.)
	var n:=maxi(1,floori(body.size.y/56.))
	var pages:=rows.size()>n
	if pages:
		n=maxi(1,floori((body.size.y-54.)/56.))
		F.pager(b,body,ceili(float(rows.size())/n))
	var start:int=b.note_index*n if pages else 0
	for i in range(start,mini(rows.size(),start+n)):
		var id:String=rows[i]
		var recipe:Dictionary=b.w.net.recipes[id]
		var runs:int=plan.runs[id]
		var at:=body.position+Vector2(0,28.+(i-start)*56.)
		Art.specimen(b,F.S.product(b.w,id),at+Vector2(25.,0.),50.)
		D.fit(b,at+Vector2(61,0),recipe.name,22,body.size.x*.624-62.,D.INK)
		b.copy(Vector2(r.end.x-r.size.x*.204,at.y),str(runs),24,D.INK,D.TITLE,1.)
		b.copy(Vector2(r.end.x,at.y),"%.1f s"%(recipe.seconds*runs),24,D.INK,D.TITLE,1.)
		D.rule(b,at+Vector2(0,28.),r.size.x,D.FAINT)
	var foot:="This assumes continuous work at full speed. Allow for other orders, transport, power and recipe changes."
	if hand:foot="The field fabricator uses the contents of your pack. Switch to factory recipes on the bill to distribute work."
	D.note(b,r.grow_individual(0,66.-r.size.y,0,0),foot,22)
