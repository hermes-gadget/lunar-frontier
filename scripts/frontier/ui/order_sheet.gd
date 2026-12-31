extends RefCounted
## The planner is a quote. Read the same frozen stock snapshot as the index
## and never approve a build or reserve a machine in the draw pass.
const Branches:=preload("res://scripts/frontier/ui/order_tree.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const F:=preload("res://scripts/frontier/ui/folio.gd")
const Art:=preload("res://scripts/frontier/ui/studies.gd")
const ProcessSheet:=preload("res://scripts/frontier/ui/process_sheet.gd")

static func draw(b,r:Rect2,e:Dictionary)->bool:
	if b.page=="method_review":
		b.MethodReview.draw(b,r,e)
		return true
	if b.page!="plan":return false
	if e.id.begins_with("chain/"):Branches.draw(b,r,e)
	elif e.id=="bill":_bill(b,r,e)
	elif b.tab in [1,4] and e.details.has("local"):_stock(b,r,e)
	elif b.tab==2 and e.details.has("staging"):ProcessSheet.draw(b,r,e)
	elif b.tab==3 and e.details.has("plan"):_capacity(b,r,e)
	else:return false
	return true

static func _bill(b,r:Rect2,e:Dictionary)->void:
	var w:Node=b.w
	var plan:Dictionary=e.details.plan
	var used:Dictionary=plan.used
	var missing:Dictionary=plan.missing
	var local:Dictionary=e.details.local
	var info:Dictionary=b.context
	var need:int=w.net.total(e.details.goals)
	var make:int=w.net.total(plan.required)
	D.heading(b,r,e.name,b.title,"%.2f kWh"%(plan.kw_seconds/3600.))
	var p:=r.position+Vector2(0,137.)
	var size:=clampf(r.size.y*.207,114.,155.)
	var box:=Rect2(p,Vector2.ONE*size)
	if "design" in info:D.Prints.draw(b,info.design,box)
	elif "item" in info:Art.study(b,box,info.item)
	else:D.Marks.draw(b,"packing" if "packing" in info else "plan",box.grow(-17.),D.NOTE)
	var at:=p+Vector2(size+30.,0)
	var width:=r.end.x-at.x
	var covered:=need-make
	var forecast:="%d of %d covered by forecast"%[need-make,need] if need else "No materials requested"
	# A kit can be fully produced while the builder still cannot draw
	# its components. Show the builder's count in this case.
	if "design" in info and need and not make and not plan.unavailable:
		covered=0
		for item in e.details.goals:
			covered+=mini(local.immediate.get(item,0),e.details.goals[item])
		forecast="%d of %d ready to build"%[covered,need]
	D.fit(b,at+Vector2(0,size*.2),forecast,27,width,D.INK,D.TITLE)
	if need:F.band(b,Rect2(at+Vector2(0,size*.446),Vector2(width,11.)),float(covered)/need,D.STEEL,mini(need,24))
	var summary:="%d processes    /    %d runs"%[plan.runs.size(),w.net.total(plan.runs)]
	if plan.unavailable:summary="Some materials have no usable method in this plan."
	elif not make and e.details.pickups:summary="Finished parts to collect   ·   %d"%w.net.total(e.details.pickups)
	elif not make:summary="No new runs needed" if need else ""
	elif not plan.runs:summary="%d still needed"%make
	D.fit(b,at+Vector2(0,size*.768),summary,22,width,D.RED if plan.unavailable else D.NOTE)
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
	b.copy(p,"Materials",21,D.INK,b.strong)
	var columns:=[.38,.489,.625,.736,.851,1.]
	var headings:=["Free","Incoming","Funded","Missing","Mass"]
	for i in headings.size():
		var right:float=p.x+list.size.x*columns[i+1]-8.
		var wide:float=list.size.x*(columns[i+1]-columns[i])-12.
		D.fit(b,Vector2(right,p.y),headings[i],20,wide,D.NOTE,b.strong,1.)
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
		var share:=Branches.split(local,k,got)
		at=p+Vector2(0,height*.5)
		# The summary itself is actionable, including when the matching
		# keyboard row is on another page of a long production order.
		var name_end:float=p.x+list.size.x*columns[0]-14.
		var source:Dictionary=e.details.offers.get(k,{})
		var scan:bool=lack>0 and not source and b.Locator.can_scan(w,k)
		var gate:int=b.Locator.survey_gate(w,k) if lack and not source else -1
		if scan or gate>=0 or source or k in e.details.pickups:
			var id:=("bill_era/" if gate>=0 else "bill_scan/" if scan else "bill_find/")+k
			var button:=Rect2(name_end-82.,p.y+4.,82.,height-8.)
			b.area(Rect2(p.x,p.y+2.,list.size.x,height-4.),id)
			if b.hovered==id:b.draw_rect(Rect2(p.x,p.y+1.,list.size.x,height-2.),Color("cbded9"))
			b.draw_rect(button,D.INK if b.hovered==id else D.GREEN)
			if source and button.size.y>=44.:
				D.fit(b,button.get_center()-Vector2(0,10.),"Find",19,button.size.x-6.,D.LIGHT,b.strong,.5)
				D.fit(b,button.get_center()+Vector2(0,10.),b.distance_text(source.distance),18,button.size.x-6.,D.LIGHT,b.strong,.5)
			else:D.fit(b,button.get_center(),"Era %02d"%(gate+1) if gate>=0 else "Scan" if scan else "Find",21,button.size.x-8.,D.LIGHT,b.strong,.5)
			name_end=button.position.x-10.
		var icon:=minf(47.,height-7.)
		Art.specimen(b,k,at+Vector2.RIGHT*icon*.5,icon)
		var name_at:=at+Vector2.RIGHT*(icon+10.)
		var name_width:=name_end-name_at.x
		var name:String=w.item(k)
		var lines:PackedStringArray=b.wrap_text(name,19,name_width)
		if lines.size()==2 and height>=53.:
			for row in 2:D.fit(b,name_at+Vector2.DOWN*(row*24.-12.),lines[row],19,name_width,D.INK)
		else:D.fit(b,name_at,name,22,name_width,D.INK)
		var mass:="%.1f kg"%kg if kg<10000. else "%.2f t"%(kg/1000.)
		var counts:=[share.free,share.arriving,share.pending,lack]
		for j in headings.size():
			var right:float=p.x+list.size.x*columns[j+1]-8.
			var wide:float=list.size.x*(columns[j+1]-columns[j])-12.
			var label:String=mass if j==4 else str(counts[j]) if counts[j] else "–"
			var ink:=D.INK if j==4 else D.NOTE
			if j<4 and counts[j]:ink=D.RED if j==3 else D.GREEN if j==0 else D.INK
			D.fit(b,Vector2(right,at.y),label,24,wide,ink,D.TITLE,1.)
		p.y+=height
		D.rule(b,p,list.size.x,D.FAINT)

static func _stock(b,r:Rect2,e:Dictionary)->void:
	var item:String=e.id.trim_prefix("part/")
	var nearby:Dictionary=e.details.local
	var forecast:int=nearby.forecast.get(item,0)
	var need:int=e.details.get("goals",{}).get(item,e.details.get("used",0))
	var stores:int=nearby.immediate.get(item,0)
	var free:int=nearby.free.get(item,0)
	var ready:=stores>=need
	var onsite:bool=b.tab==4
	var ink:=D.GREEN if ready else D.RED
	var share:=Branches.split(nearby,item,mini(forecast,need))
	D.heading(b,r,"Within 22 m",e.name)
	var side:=clampf(r.size.y*.228,133.,188.)
	var image:=Rect2(r.position+Vector2.DOWN*140.,Vector2.ONE*side)
	Art.study(b,image,item)
	var at:=image.position+Vector2(side+34.,0)
	var width:=r.end.x-at.x
	var status:="Ready to use"
	var detail:="%d build-ready    /    %d needed"%[mini(stores,need),need]
	if onsite:
		status="%d free after plan"%(free-share.free)
		detail="%d incoming   ·   %d funded after plan"%[nearby.arriving.get(item,0)-share.arriving,nearby.pending.get(item,0)-share.pending]
	elif not ready:
		if forecast<need:status="%d short"%(need-forecast)
		elif free<need:status="Await %d"%(need-free)
		else:status="Collect %d"%(need-stores)
	D.fit(b,at+Vector2(0,side*.272),status,43,width,D.INK if onsite else ink,D.TITLE)
	D.fit(b,at+Vector2(0,side*.55),detail,24,width,D.NOTE)
	var bar:=Rect2(at+Vector2(0,side*.742),Vector2(width,12.))
	if need and not onsite:
		F.band(b,bar,float(forecast)/need,D.ORANGE)
		b.draw_rect(Rect2(bar.position,Vector2(width*minf(1.,float(stores)/need),bar.size.y)),D.GREEN)
	var y:=image.end.y+24.
	var table:=Rect2(Vector2(r.position.x,y),Vector2(r.size.x,minf(260.,r.end.y-y-80.)))
	Branches.stock_table(b,table,item,nearby,share,"This plan")
	var note:="Construction draws directly from your pack, parked rovers and nearby depots."
	if nearby.committed.get(item,0):note="Using committed stock can starve another job. Check its source before diverting it."
	elif not onsite and not ready:
		if forecast<need:note="Bring the remaining parts into range before building."
		elif free<need:note="Wait for arrival or production, then collect the results before building."
		elif nearby.cases.get(item,0):note="Collect cases from Inventory → Nearby. Transfer parts out of machines before building."
		else:note="Transfer free parts out of machine buffers before building."
	var p:=Vector2(r.position.x,table.end.y+16.)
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
	var goal:=Branches.duration(seconds) if hand else "%d machine%s"%[count,"" if count==1 else "s"]
	D.fit(b,p+Vector2(0,side*.29),goal,52,width,D.INK,D.TITLE)
	var workload:="Work at nominal speed" if hand else "%s of work at nominal speed"%Branches.duration(seconds)
	D.fit(b,p+Vector2(0,side*.562),workload,23,width,D.NOTE)
	var sub:="Only one job at a time" if hand else "Within 22 m    /    %d installed"%seats
	D.fit(b,p+Vector2(0,side*.754),sub,22,width,D.NOTE if hand or seats>=count else D.RED,b.strong)
	var line:=box.end.y+42.
	b.copy(Vector2(r.position.x,line),"Process",21,D.INK,b.strong)
	var columns:=[.505,.645,.82,1.]
	var headers:=["Runs","Runs/min","Work"] if hand else ["Runs","Rated/min","Actual/min"]
	for i in headers.size():
		D.fit(b,Vector2(r.position.x+r.size.x*columns[i+1],line),headers[i],21,r.size.x*(columns[i+1]-columns[i])-14.,D.NOTE,b.strong,1.)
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
		D.fit(b,at+Vector2(61,0),recipe.name,22,body.size.x*columns[0]-64.,D.INK)
		var values:=[str(runs),"%.2f"%(60./recipe.seconds),Branches.duration(recipe.seconds*runs)]
		if not hand:
			var metrics:Dictionary=e.details.rates[id]
			values[1]="%.2f"%(metrics.rated if metrics.configured else metrics.nominal)
			values[2]="%.2f"%metrics.actual if metrics.meters else "—"
		for j in values.size():
			var right:float=r.position.x+r.size.x*columns[j+1]
			var wide:float=r.size.x*(columns[j+1]-columns[j])-14.
			D.fit(b,Vector2(right,at.y),values[j],24,wide,D.INK,D.TITLE,1.)
		D.rule(b,at+Vector2(0,28.),r.size.x,D.FAINT)
	var foot:="Primary output per minute for nearby machines on this recipe. A dash means no samples. Unassigned recipes show one nominal machine."
	if hand:foot="The field fabricator uses the contents of your pack. Switch to factory recipes on the bill to distribute work."
	D.note(b,r.grow_individual(0,66.-r.size.y,0,0),foot,22)
