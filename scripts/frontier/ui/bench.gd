extends RefCounted
## Parts, processes and machine servicing. A process always quotes its own
## machine. Only the handheld fabricator can spend the contents of the pack.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const F:=preload("res://scripts/frontier/ui/folio.gd")
const Art:=preload("res://scripts/frontier/ui/studies.gd")
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const Links:=preload("res://scripts/frontier/ui/inspection_links.gd")
const Process:=preload("res://scripts/frontier/ui/process_view.gd")
const RoomSheet:=preload("res://scripts/frontier/ui/room_sheet.gd")

static func controls(b,r:Rect2,e:Dictionary)->Rect2:
	if (e.verb!="" or e.aux!="") and not (b.page=="orders" and b.tab==0):
		# Orders objectives carry their verbs in the NEXT STEP lane; no generic
		# footer duplicates them or steals the plate's height.
		var buttons:=Rect2(r.position.x,r.end.y-66.,r.size.x,66.)
		if not Links.controls(b,buttons,e):F.actions(b,r,e)
		r=r.grow_individual(0,0,0,-85.)
	if b.has_amount():
		var name:="Runs" if b.page in ["craft","configure","first_recipe"] else "Limit" if b.page=="intake" else "Quantity"
		F.counter(b,Rect2(r.position.x,r.end.y-58.,r.size.x,58.),name)
		r=r.grow_individual(0,0,0,-76.)
	return r

static func draw(b,r:Rect2,e:Dictionary)->bool:
	if e.is_empty():return false
	if b.page=="craft":
		if e.id in b.w.net.recipes:
			_fabricate(b,r,e,e.id)
			return true
		var current:String=b.w.ops.forge.get("key","")
		if e.id=="cancel" and current!="":
			_fabricate(b,r,e,current)
			return true
	if b.page=="station" and e.details.has("room_op"):
		RoomSheet.draw(b,r,e)
		return true
	if b.page=="station" and e.id=="pace":
		_speed(b,r,e)
		return true
	return Process.draw(b,r,e,D.note)

static func _fabricate(b,r:Rect2,e:Dictionary,id:String)->void:
	var w:Node=b.w
	var recipe:Dictionary=w.net.recipes[id]
	var key:=F.S.product(w,id)
	var forge:Dictionary=w.ops.forge
	var active:bool=forge.get("key")==id
	var count:int=forge.get("total",forge.remaining) if active else b.quantity()
	var output:int=recipe.outputs[key]*count
	var cost:={}
	Supply.add(cost,recipe.inputs,count)
	var bag:Dictionary=w.pilot.cargo
	var missing:=Supply.shortfall(cost,bag)
	var wanted:int=w.works.cards.hearth.cost.get(key,0) if not w.works.count("hearth") else 0
	var rate:float=w.ops.craft_rate()
	var timing:float=count*recipe.seconds/rate
	var status:="Ready" if missing.is_empty() else "%d short"%w.net.total(missing)
	var colour:=D.GREEN if missing.is_empty() or active else D.RED
	var note:="%d run%s    /    %.1f seconds"%[count,"s" if count!=1 else "",timing]
	var progress:=0.
	if active:
		var left:float=forge.remaining-forge.time/recipe.seconds
		progress=1.-left/count
		note="%d of %d complete    /    %d s left"%[count-forge.remaining,count,ceili(timing*left/count)]
		status="In production"
	elif not forge.is_empty():
		status="Tool busy"
		colour=D.NOTE
	var caption:="Portable fabricator"
	if rate>1.:
		var station:="Work bench"
		if w.career.has("processing"):station="Work bench + parallel dies" if rate>2. else "Parallel dies"
		caption=station+"    /    ×%.1f speed"%rate
	D.heading(b,r,caption,w.item(key),status,colour)
	var h:=clampf(r.size.y*.365,218.,333.)
	var pic:=Rect2(r.position+Vector2.DOWN*131.,Vector2(r.size.x*.435,h))
	Art.study(b,pic,key)
	var at:=Vector2(pic.end.x+24.,pic.get_center().y)
	var span:=r.end.x-at.x
	D.fit(b,at-Vector2.DOWN*64.,"× "+str(output),74,span,D.INK,D.TITLE)
	D.rule(b,at-Vector2.DOWN*10.,span)
	D.fit(b,at+Vector2.DOWN*24.,note,24,span,D.INK,b.strong)
	var mass:float=output*w.net.items[key].kg
	D.fit(b,at+Vector2.DOWN*66.,"%.2f kg to pack"%mass if not active else "Pack space reserved",23,span,D.NOTE)
	if active:F.band(b,Rect2(at+Vector2.DOWN*97.,Vector2(span,10.)),progress,D.GREEN,count if count<=25 else 0)
	var table:=r.grow_individual(0,-h-152.,0,-73. if wanted else 0.)
	_ingredients(b,table,cost,forge.escrow if active else bag,active)
	if wanted:
		var amount:int=bag.get(key,0)
		var ink:=D.GREEN if amount>=wanted else D.INK
		var start:=Vector2(r.position.x,r.end.y-41.)
		D.Marks.draw(b,"home",Rect2(start-Vector2.DOWN*20.,Vector2.ONE*40.),ink)
		D.fit(b,start+Vector2.RIGHT*50.,"First Hearth",25,r.size.x-285.,D.INK,D.TITLE)
		b.copy(Vector2(r.end.x,start.y),"%d / %d carried"%[amount,wanted],22,ink,b.strong,1.)
		F.band(b,Rect2(r.position.x,r.end.y-10.,r.size.x,10.),float(amount)/wanted,D.GREEN if amount>=wanted else D.ORANGE,mini(wanted,30))

static func _ingredients(b,r:Rect2,cost:Dictionary,stock:Dictionary,active:bool)->void:
	var p:=r.position+Vector2.DOWN*17.
	b.copy(p,"In tool" if active else "Ingredients",29,D.INK,D.TITLE)
	b.copy(Vector2(r.end.x,p.y),"Held  /  Started" if active else "Pack  /  Required",20,D.NOTE,b.strong,1.)
	D.rule(b,p+Vector2.DOWN*28.,r.size.x,D.INK,2.)
	var step:=minf((r.size.y-49.)/maxi(cost.size(),1),83.)
	p.y+=28.+step*.5
	for k in cost:
		var have:int=stock.get(k,0)
		var n:int=cost[k]
		var ink:=D.GREEN if have>=n else D.NOTE if active else D.RED
		var side:=clampf(step-7.,25.,75.)
		Art.specimen(b,k,p+Vector2.RIGHT*side*.5,side)
		D.fit(b,p+Vector2.RIGHT*(side+17.),b.w.item(k),24,r.size.x-side-217.,D.INK,b.strong)
		b.copy(Vector2(r.end.x,p.y),"%d   /   %d"%[have,n],25,ink,D.TITLE,1.)
		D.rule(b,p+Vector2.DOWN*step*.5,r.size.x)
		p.y+=step

static func _speed(b,r:Rect2,e:Dictionary)->void:
	var m:Dictionary=b.w.net.machines.get(b.subject(),{})
	if m.is_empty():return
	var estimate:Dictionary=b.w.net.drive_estimate(m)
	D.heading(b,r,b.title,e.name,"%d%%"%m.pace)
	var pict:=Rect2(r.position+Vector2.DOWN*143.,Vector2(r.size.x*.374,clampf(r.size.y*.285,182.,247.)))
	D.Prints.draw(b,m.kind,pict)
	var at:=Vector2(pict.end.x+26.,pict.get_center().y)
	var span:=r.end.x-at.x
	D.fit(b,at-Vector2.DOWN*56.,"%.1f °C"%m.heat,63,span,D.RED if m.heat>=80. else D.INK,D.TITLE)
	D.rule(b,at-Vector2.DOWN*9.,span)
	D.fit(b,at+Vector2.DOWN*29.,"%.1f s per run    /    %.3f kWh"%[estimate.seconds,estimate.kwh],25,span,D.INK,b.strong)
	D.fit(b,at+Vector2.DOWN*70.,"Trips at 90 °C under continuous load",22,span,D.NOTE)
	var box:=r.grow_individual(0,-pict.size.y-173.,0,-94.)
	var point:=box.position+Vector2.DOWN*18.
	var labels:=["Speed","Cycle","Power","Steady heat"]
	var cols:=[.0,.393,.655,.979]
	for j in labels.size():
		var x:float=box.size.x*cols[j]
		b.copy(point+Vector2.RIGHT*x,labels[j],22,D.NOTE,b.strong,0. if not j else 1.)
	D.rule(b,point+Vector2.DOWN*30.,r.size.x,D.INK,2.)
	var step:=minf(82.,(box.size.y-51.)/b.w.net.SPEEDS.size())
	point.y+=31.+step*.5
	for pct in b.w.net.SPEEDS:
		var row:Dictionary=b.w.net.drive_estimate(m,"",pct)
		var ink:=D.RED if row.trip else D.GREEN
		if pct==m.pace:
			b.draw_rect(Rect2(point.x,point.y-step*.5,r.size.x,step),D.LIGHT)
			b.draw_rect(Rect2(point.x,point.y-step*.5,6.,step),D.ORANGE)
		var values:=["%d%%"%pct,"%.1f s"%row.seconds,"%.2f kW"%row.kw,("Trip   " if row.trip else "")+"%.1f °C"%row.heat]
		for j in 4:
			var x:float=box.size.x*cols[j]+(18. if not j else 0.)
			D.fit(b,point+Vector2.RIGHT*x,values[j],25,box.size.x*(.157 if j==0 else .28),ink if j==3 else D.INK,D.TITLE,0. if not j else 1.)
		D.rule(b,point+Vector2.DOWN*step*.5,r.size.x)
		point.y+=step
	D.note(b,Rect2(r.position.x,r.end.y-81.,r.size.x,81.),"Estimates include current radiators and assume no coolant. Slowing the drive lowers peak power and uses more energy per run. Work already done is kept.",22)
