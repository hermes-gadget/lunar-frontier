extends RefCounted
## Kestrel's survey strip and the six wheel stations, read from the
## same samples and suspension contacts that guide the actual vehicle.
const Trace:=preload("res://scripts/frontier/play/track_log.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const S:=preload("res://scripts/frontier/ui/field_style.gd")
const COPPER:=Color("ffb576")

static func draw(b,r:Rect2,e:Dictionary)->bool:
	var f=b.w.freight
	if not f.rover:return false
	var jack:bool=e.id in ["jacks","keel","jack_cycle"]
	var review:bool=b.context.has("drive_review") and e.id!="review_back"
	if not jack and not review and (e.id not in ["record","resume","follow","inspect_drive"] or f.trail.is_empty()):return false
	var status:String=e.readout
	var ink:=D.NOTE
	if e.id=="record":
		status="REC" if f.recording else "REPLACE?" if e.verb=="Replace" else "DRIVE %02d"%f.trail_id
		ink=D.RED if f.recording or e.verb=="Replace" else D.NOTE
	if e.id=="resume":ink=D.GREEN if e.verb!="" else D.RED
	if e.id=="jacks" and f.tipped():status="TIPPED"
	if status in ["TIPPED","BLOCKED","CHECK","ON HOLD"]:ink=D.RED
	D.heading(b,r,e.note,e.name,status,ink)
	var h:=clampf(r.size.y*.39,245.,342.)
	var area:=Rect2(r.position+Vector2.DOWN*141.,Vector2(r.size.x,h))
	b.draw_rect(area,D.DARK)
	var plot:=Rect2(area.position+Vector2.ONE*12.,Vector2(area.size.x*.58-24.,h-24.))
	var side:=area.grow_individual(-area.size.x*.59,-18.,-28.,-18.)
	var foot:=Rect2(r.position.x,area.end.y+19.,r.size.x,clampf(r.size.y*.125,78.,102.))
	S.reticle(b,plot,38.)
	if jack:_support(b,f,plot,side,foot)
	else:
		var span:=Vector2i(-1,-1)
		if review:span=e.details.get("span",b.context.span)
		elif f.stretch.active():span=Vector2i(f.stretch.first,f.stretch.last)
		_survey(b,f,plot,side,foot,span)
	var top:=foot.end.y+22.
	D.note(b,Rect2(r.position.x,top,r.size.x,r.end.y-top),e.description,24,D.INK)
	return true

static func _marker(b,p:Vector2,end:bool)->void:
	if end:
		b.draw_circle(p,13.,S.DEEP,true,-1.,true)
		b.draw_circle(p,12.,COPPER,false,4.,true)
	else:
		b.draw_rect(Rect2(p-Vector2.ONE*10.,Vector2.ONE*20.),D.MINT)
		b.draw_rect(Rect2(p-Vector2.ONE*5.,Vector2.ONE*10.),D.DARK)

static func _waypoint(b,f,p:Vector3,area:Rect2,end:bool,join:=false)->void:
	var w=b.w
	var id:int=0 if join else w.works.nearest("terminal",p,40.)
	var x:=area.position.x+37.
	var y:=area.get_center().y
	var span:=area.end.x-x
	var header:="LAST SAMPLE" if end else "START"
	if join:header="REJOIN" if end else "LEAVE"
	var coord:="E %+.0f    N %+.0f"%[p.x,-p.z]
	_marker(b,Vector2(area.position.x+10.,y-24.),end)
	D.fit(b,Vector2(x,y-24.),header,21,span,COPPER if end else D.MINT,b.strong)
	D.fit(b,Vector2(x,y+16.),f.transit.label(id) if id else coord,33,span,D.PAPER,D.TITLE)

static func _survey(b,f,plot:Rect2,side:Rect2,foot:Rect2,span:Vector2i)->void:
	var trace:Trace=f.trace
	var join:=span.x>=0
	var draft:Trace=f.stretch.trace
	if join:
		trace=Trace.new()
		trace.load_path(f.trail.slice(span.x,span.y+1))
	var points:Array=trace.points
	var origin:Vector3=points.front()
	var last:Vector3=points.back()
	var bounds:=trace.bounds
	if join and draft.points:bounds=bounds.merge(draft.bounds)
	var size:=bounds.size.max(Vector2.ONE*8.)
	var scale:=minf((plot.size.x-98.)/size.x,(plot.size.y-78.)/size.y)
	var center:=plot.get_center()
	var offset:=center-bounds.get_center()*scale
	var line:=PackedVector2Array()
	var profile:=PackedVector2Array()
	var stride:=maxi(1,ceili(points.size()/360.))
	var low:=origin.y
	var high:=origin.y
	# Use measured distance, not the sample number. Final intervals can
	# be short, especially when a pilot got out to clear a boulder.
	for step in range(0,points.size()+stride-1,stride):
		var i:=mini(step,points.size()-1)
		var p:Vector3=points[i]
		line.append(offset+Vector2(p.x,p.z)*scale)
		profile.append(Vector2(trace.offsets[i],p.y))
		low=minf(low,p.y)
		high=maxf(high,p.y)
	var north:=plot.position+Vector2(27.,37.)
	b.chevron(north-Vector2.DOWN*11.,Vector2.UP,8.,D.PAPER,2.5)
	b.copy(north+Vector2.DOWN*11.,"N",18,D.PAPER,b.SMALL,.5)
	if line.size()>1:
		b.draw_polyline(line,S.DEEP,10.,true)
		b.draw_polyline(line,D.MINT,4.,true)
		for i in range(0,line.size(),maxi(1,ceili(line.size()/15.))):
			b.draw_circle(line[i],3.8,D.PAPER,true,-1.,true)
	if join and draft.points.size()>1:
		var revised:=PackedVector2Array()
		for p in draft.points:revised.append(offset+Vector2(p.x,p.z)*scale)
		b.draw_polyline(revised,S.DEEP,8.,true)
		b.draw_polyline(revised,COPPER,4.,true)
	var fault_at:float=b.context.get("fault_at",-1.)
	if join and fault_at>=f.trace.offsets[span.x] and fault_at<=f.trace.offsets[span.y]:
		var p:Vector3=b.context.point
		var mark:=offset+Vector2(p.x,p.z)*scale
		if plot.grow(-15.).has_point(mark):b.draw_circle(mark,12.,D.RED,false,4.,true)
	_marker(b,line[0],false)
	_marker(b,line[-1],true)
	var rig=f.rover
	var here:Vector2=offset+Vector2(rig.position.x,rig.position.z)*scale
	if plot.grow(-17.).has_point(here):
		var dir:Vector2=-Vector2(rig.basis.z.x,rig.basis.z.z).normalized()
		b.chevron(here,dir,7.,S.DEEP,7.)
		b.chevron(here,dir,7.,D.LIGHT,3.)
	var half:=Rect2(side.position,Vector2(side.size.x,side.size.y*.5))
	_waypoint(b,f,origin,half,false,join)
	half.position.y=half.end.y
	D.rule(b,half.position,half.size.x,D.STEEL)
	_waypoint(b,f,last,half,true,join)
	var title:="Elevation    /    %+.1f m"%[last.y-origin.y]
	if join:title="%.1f – %.1f m"%[f.trace.offsets[span.x],f.trace.offsets[span.y]]
	D.fit(b,foot.position+Vector2.DOWN*16.,title,22,foot.size.x*.5,D.NOTE,b.strong)
	D.fit(b,Vector2(foot.end.x,foot.position.y+16.),("Stretch   /   " if join else "Drive %02d    /    "%f.trail_id)+trace.measure(),24,foot.size.x*.48,D.INK,D.TITLE,1.)
	D.rule(b,foot.end-Vector2.RIGHT*foot.size.x,foot.size.x,D.RULE)
	if profile.size()<2:return
	for i in profile.size():
		var h:float=(profile[i].y-low)/maxf(.01,high-low)
		profile[i]=Vector2(foot.position.x+profile[i].x*foot.size.x/maxf(.01,trace.length),foot.end.y-8.-h*(foot.size.y-50.))
	b.draw_polyline(profile,D.GREEN,3.,true)
	b.draw_circle(profile[-1],5.,D.ORANGE,true,-1.,true)

static func _chassis(b,mid:Vector2,span:float,height:float)->void:
	# Plan view, nose to the left. Cut corners follow the pressure cab.
	var frame:=PackedVector2Array([Vector2(-1.,-.62),Vector2(-.85,-1.),Vector2(.87,-1.),
		Vector2(1.,-.79),Vector2(1.,.79),Vector2(.87,1.),Vector2(-.85,1.),Vector2(-1.,.62),Vector2(-1.,-.62)])
	for i in frame.size():frame[i]=mid+frame[i]*Vector2(span,height)
	b.draw_colored_polygon(frame,S.KEY)
	b.draw_polyline(frame,D.SILVER,2.8,true)
	for x:float in [-.77,-.69,.10,.2,.79]:
		var p:=mid+Vector2.RIGHT*span*x
		b.line(p-Vector2.DOWN*height,p+Vector2.DOWN*height,D.SILVER,2.)
	b.draw_rect(Rect2(mid+Vector2(-span*.57,-height*.7),Vector2(span*.55,height*1.4)),D.STEEL)
	for y:float in [-.5,0.,.5]:
		var p:=mid+Vector2(span*.32,y*height)
		b.line(p,p+Vector2.RIGHT*span*.38,D.STEEL,3.)
	b.chevron(mid-Vector2.RIGHT*(span+24.),Vector2.LEFT,10.,D.PAPER,3.)

static func _support(b,f,plot:Rect2,side:Rect2,foot:Rect2)->void:
	var rig=f.rover
	var mid:=plot.get_center()
	var span:=minf(plot.size.x*.275,plot.size.y*.54)
	var height:=plot.size.y*.144
	_chassis(b,mid,span*1.24,height)
	var force:=0.
	for i in 6:
		var n:float=rig.wheel_pressure[i]
		force+=n
		var side_y:=1. if i%2 else -1.
		var x:float=span*(floori(i*.5)-1)
		var p:=mid+Vector2(x,side_y*(height+23.))
		var on:bool=rig.wheel_grounded[i]
		var tint:=D.MINT if on else COPPER
		var tyre:=Rect2(p-Vector2(35.,14.),Vector2(70.,28.))
		b.draw_rect(tyre,D.DARK)
		b.draw_rect(tyre,tint,false,2.6)
		for v in range(-2,3):
			var tread:=p+Vector2.RIGHT*v*12.
			b.line(tread-Vector2.DOWN*10.,tread+Vector2.DOWN*10.,tint if on else D.STEEL,6.)
		var label:="Free"
		if on:label="Touch" if f.swing.active else "%d N"%roundi(n)
		D.fit(b,p+Vector2.DOWN*(34.*side_y),label,21,span-5.,tint,b.strong,.5)
	var tilt:=rad_to_deg(acos(clampf(rig.basis.y.y,-1.,1.)))
	var top:=side.position+Vector2.DOWN*side.size.y*.25
	D.fit(b,top-Vector2.DOWN*28.,"CHASSIS TILT",21,side.size.x,D.SILVER,b.strong)
	D.fit(b,top+Vector2.DOWN*19.,"%.1f°"%tilt,53,side.size.x,COPPER if f.tipped() else D.PAPER,D.TITLE)
	D.rule(b,side.position+Vector2.DOWN*side.size.y*.5,side.size.x,D.STEEL)
	var lower:=top+Vector2.DOWN*side.size.y*.5
	D.fit(b,lower-Vector2.DOWN*23.,"TYRES TOUCHING",21,side.size.x,D.SILVER,b.strong)
	D.fit(b,lower+Vector2.DOWN*21.,"%d of 6"%rig.grounded_wheels,42,side.size.x,D.PAPER,D.TITLE)
	var label:="Tyre load   /   Vehicle weight"
	var amount:="%.0f%%"%(100.*force/(rig.mass*rig.LUNAR_G))
	var fraction:float=clampf(force/(rig.mass*rig.LUNAR_G),0.,1.)
	if f.swing.active:
		label="Lift   /   Front axle" if f.swing.axle<0 else "Lift   /   Rear axle"
		fraction=f.swing.phase
		amount="%d%%"%roundi(100.*fraction)
	var at:=foot.position+Vector2.DOWN*19.
	D.fit(b,at,label,24,foot.size.x*.5,D.INK,b.strong)
	D.fit(b,at+Vector2.RIGHT*foot.size.x,amount,32,foot.size.x*.4,D.INK,D.TITLE,1.)
	var y:=foot.position.y+foot.size.y*.68
	D.rule(b,Vector2(foot.position.x,y),foot.size.x,D.FAINT,13.)
	D.rule(b,Vector2(foot.position.x,y),foot.size.x*fraction,D.GREEN,13.)
	for i in range(1,10):
		var p:=Vector2(foot.position.x+i*.1*foot.size.x,y)
		b.line(p,p+Vector2.DOWN*13.,D.PAPER,2.)
