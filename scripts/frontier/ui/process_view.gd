extends RefCounted
## Workbench schematic. Inlet and outlet quantities always refer to the
## number of cycles shown in the header. Machine stock is local, never pack.
const Links:=preload("res://scripts/frontier/ui/inspection_links.gd")
const S:=preload("res://scripts/frontier/ui/field_style.gd")

static func draw(b,r:Rect2,e:Dictionary,notes:Callable)->bool:
	if b.page not in ["station","configure","first_recipe","catalog","plan"]:return false
	if b.page=="plan" and b.tab!=2:return false
	if b.context.has("moving") or r.size.y<353.:return false
	var w:Node=b.w
	var machine:Dictionary=w.net.machines.get(b.subject(),{}) if b.page in ["station","configure"] else {}
	var station:bool=b.page=="station"
	var key:String=e.id
	var n:int=e.details.get("runs",1)
	var running:=false
	if station:
		if key!="config" or machine.is_empty():return false
		key=machine.recipe
		running=machine.progress>0.
	elif b.page=="configure":
		if machine.is_empty():return false
		match b.tab:
			1:n=b.quantity()
			2:n=b.context.get("runs",{}).get(key,1)
			3:
				if not key.begins_with("job/"):return false
				var idx:int=w.net.order_index(machine.id,int(key.get_slice("/",1)))
				if idx<0:return false
				var job:Dictionary=machine.jobs[idx]
				n=job.remaining
				key=job.recipe
				running=idx==0 and machine.progress>0.
	if key not in w.net.recipes:return false
	var recipe:Dictionary=w.net.recipes[key]
	var cat:=machine.is_empty()
	var duty:Dictionary={"seconds":recipe.seconds,"kw":recipe.kw,"kwh":recipe.kw*recipe.seconds/3600.,"trip":false}
	if not cat:duty=w.net.drive_estimate(machine,key)
	var title:String=recipe.name
	var mode:="1 run" if n==1 else "%d runs"%n
	if b.page=="configure" and b.tab==0:mode="Repeat"
	if b.page=="catalog":mode=e.readout
	if station:mode="%d%%"%roundi(machine.progress*100.)
	var p:=r.position
	var wide:=r.size.x
	var caution:bool=e.verb in ["Confirm cancel","Replace queue"]
	var ink:=S.FAULT if caution else S.lamps(b,e,false)
	if (station or b.tab==3) and not machine.is_empty() and not machine.running:ink=S.LACK
	S.fit(b,p+Vector2(0,17),title,30,wide-123.,S.TEXT,b.strong)
	S.fit(b,p+Vector2(wide,18),mode,23,120.,ink,b.strong,1.)
	var note:String=e.note
	if b.page=="configure":
		if b.tab==0:note="%.2f cycles per minute"%[60./duty.seconds]
		elif b.tab<3:note="%.1f s per run"%duty.seconds
		if b.tab==3:note+="    /    "+e.readout+" finished"
		elif e.readout=="SET":note+="    /    Running this recipe"
		elif e.readout.begins_with("×"):note+="    /    "+e.readout.trim_prefix("×")+" already queued"
	if b.page=="catalog" and recipe.alternate:note+="    /    Recovered method"
	S.fit(b,p+Vector2(0,55),note,21,wide,ink,b.strong)
	if station or running:S.band(b,Rect2(p.x,p.y+79,wide,7.),machine.progress,S.READY if machine.running else S.LACK,24)
	else:S.rule(b,p+Vector2(0,80),wide)
	var compact:=r.size.y<520.
	var note_h:=clampf(r.size.y*.215,83.,189.)
	var graph:=r.grow_individual(0,-91. if compact else -104.,0,-note_h-(69. if compact else 97.))
	if cat:
		graph=graph.grow_individual(0,0,0,69.)
	_diagram(b,graph,machine,recipe,n,running)
	var readings:=Rect2(graph.position.x,graph.end.y+(10. if compact else 20.),wide,45. if compact else 57.)
	_duty(b,readings,duty,n,machine)
	var foot:=readings.end.y+(12. if compact else 17.)
	var rest:=Rect2(readings.position.x,foot,wide,r.end.y-foot)
	var body:=""
	if station:
		body=e.description
	elif b.page=="catalog":
		body="%.2f cycles per minute"%[60./duty.seconds]
		if recipe.alternate:body+="    /    Recovered field method"
	elif b.page=="plan":body="%.1f s per run at nominal speed"%duty.seconds
	elif b.page=="first_recipe":
		body="Starts when power and materials arrive. Change the recipe at the machine after placement."
	else:
		body=e.details.get("guidance","")
		if duty.trip:body="Heat trip on sustained runs. Check Service → Drive speed.\n"+body
		if body=="":
			if running:body="In process    /    "+w.goods(machine.batch)
			else:body="Stock counts this machine only. Move parts by hand or connect its inputs."
	var queue:=Links.queue(b,e)
	if not queue.is_empty() and not queue.gap.is_empty():
		# When a paid cycle is already finishing, the next unpaid run can
		# belong to the second order. The relief quote may cover many runs.
		var position:int=w.net.order_index(machine.id,queue.order)
		if position>=0:
			var need:String="Next cycle    /    Order %02d needs "%(position+1)+w.goods(queue.gap)
			if queue.blocked>0:
				need+="    /    %d slot%s short"%[queue.blocked,"" if queue.blocked==1 else "s"]
			body=need+"\n"+body
	notes.call(b,rest,body)
	return true

static func _diagram(b,r:Rect2,m:Dictionary,rule:Dictionary,n:int,running:bool)->void:
	var local:=not m.is_empty()
	var inlet:=floorf(r.size.x*.414)
	var outlet:=floorf(r.size.x*(.303 if rule.outputs.size()==1 else .365))
	var left:=Rect2(r.position,Vector2(inlet-10.,r.size.y))
	var right:=Rect2(r.end.x-outlet+10.,r.position.y,outlet-10.,r.size.y)
	var mid:=r.grow_individual(-inlet,0,-outlet,0)
	var cell:=mid.get_center()
	var dark:=Color(S.DEEP,.59)
	b.draw_rect(left,dark)
	b.draw_rect(right,dark)
	if rule.inputs.is_empty():
		S.Marks.draw(b,"seam",Rect2(left.get_center()-Vector2(50,71),Vector2.ONE*100.),S.SECOND)
		b.copy(left.get_center()+Vector2(0,55),"Geological seam",21,S.TEXT,b.strong,.5)
	else:
		var stock:Dictionary=m.stock.duplicate() if local else {}
		if running:
			for k in m.batch:stock[k]=stock.get(k,0)+m.batch[k]
		_side(b,left,"Inlet",rule.inputs,n,stock,local)
	var side:=minf(mid.size.y-68.,mid.size.x*.82)
	var window:=Rect2(cell-Vector2(side*.5,side*.5+23.),Vector2.ONE*side)
	var name:String="Field tool" if rule.maker=="field" else b.w.net.cards[rule.maker].name
	var y:=window.get_center().y
	for x in [mid.position.x-2.,mid.end.x-22.]:
		S.Marks.draw(b,"forward",Rect2(x,y-15.,26.,30.),S.READY)
	if rule.maker=="field":S.Marks.draw(b,"craft",window.grow(-side*.14),S.TEXT)
	else:S.Prints.draw(b,rule.maker,window)
	S.fit(b,Vector2(cell.x,window.end.y+21),name,21,mid.size.x-4.,S.TEXT,b.strong,.5,16)
	if rule.outputs.size()==1:
		var product:String=rule.outputs.keys().front()
		var h:=minf(right.size.y-91.,right.size.x-31.)
		var img:=Rect2(right.get_center()-Vector2(h*.5,h*.5+18.),Vector2.ONE*h)
		S.Parts.draw(b,product,img)
		var at:=Vector2(right.get_center().x,img.end.y+17.)
		S.fit(b,at,b.w.item(product),21,right.size.x-17.,S.TEXT,b.strong,.5)
		S.fit(b,at+Vector2(0,29),"× %d"%(rule.outputs[product]*n),23,right.size.x-17.,S.READY,b.strong,.5)
	else:_side(b,right,"Outlet",rule.outputs,n,{},false)

static func _side(b,r:Rect2,head:String,parts:Dictionary,n:int,stock:Dictionary,local:bool)->void:
	var inner:=r.grow(-13.)
	var p:=inner.position+Vector2(0,13.)
	var ready:=head=="Outlet"
	var label:="Stock / Need" if local else "Output" if ready else "Required"
	b.copy(p,head,20,S.TEXT,b.strong)
	b.copy(Vector2(inner.end.x,p.y),label,18,S.SECOND,b.typeface,1.)
	S.rule(b,p+Vector2(0,22),inner.size.x,S.KEY)
	var rows:=inner.grow_individual(0,-36,0,0)
	var height:=minf(98.,rows.size.y/parts.size())
	var y:=rows.get_center().y-height*(parts.size()-1)*.5
	for k in parts:
		var need:int=parts[k]*n
		var have:int=stock.get(k,0)
		var qty:="%d / %d"%[have,need] if local else "× %d"%need
		var col:=S.LACK if local and have<need else S.READY if local or ready else S.TEXT
		var side:=minf(69.,height-3.)
		var at:=Vector2(rows.position.x,y)
		S.Parts.draw(b,k,Rect2(at-Vector2(0,side*.5),Vector2.ONE*side))
		at.x+=side+10.
		var room:=rows.end.x-at.x
		var width:float=b.measure(qty,19,b.strong)
		if height>=57.:
			S.fit(b,at-Vector2(0,13),b.w.item(k),21,room,S.TEXT,b.strong,0.,16)
			b.copy(at+Vector2(0,14),qty,20,col,b.strong)
		else:
			S.fit(b,at,b.w.item(k),19,room-width-7.,S.TEXT,b.typeface,0.,16)
			b.copy(Vector2(rows.end.x,y),qty,19,col,b.strong,1.)
		y+=height

static func _duty(b,r:Rect2,duty:Dictionary,n:int,m:Dictionary)->void:
	var values:=["%.1f s"%(duty.seconds*n),"%.2f kW"%duty.kw,"%.3f kWh"%(duty.kwh*n)]
	var keys:=["shift","power","battery"]
	if not m.is_empty():
		values.append("%d%%"%m.pace)
		keys.append("speed")
	var width:=r.size.x/values.size()
	S.rule(b,r.position,r.size.x)
	S.rule(b,Vector2(r.position.x,r.end.y),r.size.x)
	for i in values.size():
		var p:=Vector2(r.position.x+width*i+11.,r.get_center().y)
		S.Marks.draw(b,keys[i],Rect2(p-Vector2(0,16),Vector2(32,32)),S.SECOND)
		S.fit(b,p+Vector2(45,0),values[i],21,width-58.,S.TEXT,b.strong)
