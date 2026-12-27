extends RefCounted
## Long section on the same distance axis as the train. This is a preview.
## Dispatch resamples terrain and spends local stock only on confirmation.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const S:=preload("res://scripts/frontier/ui/field_style.gd")
const Sounding:=preload("res://scripts/frontier/geo/sounding.gd")

static func _plot(b,box:Rect2,line:Dictionary,q:Dictionary)->void:
	b.draw_rect(box,S.DEEP)
	var r:=box.grow_individual(-80.,-17.,-19.,-21.)
	for i in 5:
		var x:=r.position.x+r.size.x*i*.25
		b.draw_line(Vector2(x,r.position.y),Vector2(x,r.end.y),S.KEY,1.5)
	for i in 3:
		var y:=r.position.y+r.size.y*i*.5
		S.rule(b,Vector2(r.position.x,y),r.size.x,S.KEY)
		var n:=lerpf(q.high,q.low,i*.5)
		S.fit(b,Vector2(r.position.x-10.,y),"%.0f m"%n,18,63.,S.SECOND,b.SMALL,1.)
	var profile:=Transform2D(Vector2(r.size.x,0),Vector2(0,r.size.y),r.position)
	var surface:PackedVector2Array=profile*q.surface
	var track:PackedVector2Array=profile*q.track
	# Fill down to the datum with narrow columns. Cliffs or a crossing in
	# plan should never produce a self-intersecting polygon.
	var j:=1
	for i in range(0,ceili(r.size.x),4):
		var x:=r.position.x+i
		while j<surface.size()-1 and surface[j].x<x:j+=1
		var left:=surface[j-1]
		var right:=surface[j]
		var h:=lerpf(left.y,right.y,clampf((x-left.x)/maxf(.01,right.x-left.x),0.,1.))
		b.draw_rect(Rect2(x,h,4.,maxf(.1,r.end.y-h)),Color("3a4c53"))
	b.draw_polyline(surface,S.MUTED,1.5,true)
	b.draw_polyline(track,S.READY,3.5,true)
	for location:float in line.get("signals",{}).values():
		var x:float=r.position.x+r.size.x*location/q.length
		b.draw_dashed_line(Vector2(x,r.position.y),Vector2(x,r.end.y),S.LACK,2.,6.,true)
	for pt in [track[0],track[-1]]:
		b.draw_circle(pt,7.,S.SHELL)
		b.draw_circle(pt,3.,S.DEEP)
	if line.has("fault_index"):
		var p:=track[line.fault_index]
		b.draw_line(Vector2(p.x,r.position.y),Vector2(p.x,r.end.y),S.FAULT,3.)
		b.draw_circle(p,12.,S.DEEP)
		b.draw_circle(p,11.,S.FAULT,false,3.,true)
		b.draw_line(p-Vector2.ONE*5.,p+Vector2.ONE*5.,S.FAULT,3.)
		b.draw_line(p-Vector2(5,-5),p+Vector2(5,-5),S.FAULT,3.)

static func _stats(b,r:Rect2,q:Dictionary,line:Dictionary)->void:
	var values:=["%.1f%%"%q.grade,"%.1f m"%q.height,str(line.get("blocks",[]).size()-1) if line.has("blocks") else "—"]
	var width:=r.size.x/3.
	for i in 3:
		var p:=r.position+Vector2(width*(.5+i),0.)
		S.fit(b,p+Vector2(0,15.),["Steepest grade","Tallest support","Blocks"][i],20,width-10.,D.NOTE,b.strong,.5)
		var bad:bool=(i==0 and q.grade>14.01) or (i==1 and q.height>29.)
		S.fit(b,p+Vector2(0,46.),values[i],25,width-10.,D.RED if bad else D.INK,D.TITLE,.5)
		if i>0:b.draw_rect(Rect2(p.x-width*.5,p.y+8.,1.6,44.),D.RULE)

static func draw(b,r:Rect2,e:Dictionary,notes:Callable)->void:
	var c:Dictionary=b.context
	var q:Dictionary=c.survey
	var line:Dictionary=c.proposal
	var failed:bool=line.has("obstruction")
	var label:="Switchback %03d   →   %03d"%[c.id,c.b]
	var fault:=D.RED if failed else D.GREEN
	var receipt:Dictionary=e.details.get("receipt",{})
	var title:="Track clearance" if failed else "Service survey"
	D.heading(b,r,label,title,Sounding.distance(q.length),fault)
	var plot:=Rect2(r.position+Vector2.DOWN*137.,Vector2(r.size.x,clampf(r.size.y*.262,148.,227.)))
	_plot(b,plot,line,q)
	var y:=plot.end.y+11.
	_stats(b,Rect2(r.position.x,y,r.size.x,64.),q,line)
	y+=73.
	D.rule(b,Vector2(r.position.x,y),r.size.x)
	if failed:
		S.fit(b,Vector2(r.position.x,y+26.),line.fault+"   /   "+e.note,24,r.size.x,fault,b.strong)
		y+=53.
		notes.call(b,Rect2(r.position.x,y,r.size.x,r.end.y-y),line.error)
		return
	var dispatch=b.w.freight.transit
	var quote:Dictionary=dispatch.preparation(c.id,line.cost)
	var subtitle:="Materials ready" if quote.ready else "Materials missing"
	if b.w.unlimited:subtitle="Unlimited materials"
	if not quote.near:subtitle="Return to origin   /   "+Sounding.distance(quote.distance)
	var timing:="~%d s"%roundi(q.seconds)
	S.fit(b,Vector2(r.position.x,y+23.),subtitle,22,r.size.x-142.,D.GREEN if quote.near and quote.ready else D.RED,b.strong)
	S.fit(b,Vector2(r.end.x,y+23.),timing+" one way",20,141.,D.NOTE,b.strong,1.)
	y+=44.
	var width:float=r.size.x/line.cost.size()
	var i:=0
	for key:String in line.cost:
		var at:=Vector2(r.position.x+width*i,y)
		var n:int=line.cost[key]
		var need:int=quote.ticket.missing.get(key,0)
		S.Parts.draw(b,key,Rect2(at,Vector2.ONE*49.))
		var part:String="Harness" if key=="cable" else b.w.net.items[key].name
		S.fit(b,at+Vector2(55,12),part,18,width-60.,D.NOTE,b.strong)
		S.fit(b,at+Vector2(55,38),"%d / %d"%[n-need,n],22,width-60.,D.RED if need else D.INK,b.strong)
		i+=1
	y+=64.
	var info:=PackedStringArray()
	if not receipt.is_empty():
		y+=6.
		var tint:=D.GREEN if receipt.ready else D.RED
		D.fit(b,Vector2(r.position.x,y+16.),receipt.label,26,r.size.x,tint,D.TITLE)
		y+=49.
		info.append(receipt.detail)
	if not quote.near:info.append("Stand within 22 m of the origin to commission this route.")
	if not quote.ready:info.append("Still needed   /   "+b.w.goods(quote.ticket.missing))
	elif not quote.ticket.lines.is_empty():
		var stores:=PackedStringArray()
		for row in quote.ticket.lines:stores.append(b.w.works.source_names[row.id])
		info.append("From   /   "+" + ".join(stores))
	info.append(q.draw)
	info.append("Set traction limits in Schedule. Slower trains draw less power.")
	notes.call(b,Rect2(r.position.x,y,r.size.x,r.end.y-y),"\n".join(info))
