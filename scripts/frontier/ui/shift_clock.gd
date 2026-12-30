extends RefCounted
## Time runs left to right. Picture the selected array or the nearest one. The watch
## checks whole electrical islands against dispatch, losses and temperature.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Grid:=preload("res://scripts/frontier/industry/grid.gd")
const Sun:=preload("res://scripts/frontier/industry/daylight.gd")
const ReturnWalk:=preload("res://scripts/frontier/sim/return_walk.gd")
const LIT:=Color("f2b850")
const STORM:=Color("98361d")
const BLUE:=Color("335c76")
const WATCH:="A shade warning ends a shift. Grid watch continues if power looks safe for six minutes. Solar alerts, outages and low air bring you back to 1×."

static func air_readout(w:Node)->String:
	if w.actor.comfortable:return "Inside   ·   Breathable"
	if w.unlimited:return "EVA   ·   Unlimited air"
	return "EVA   ·   "+Sun.time_text(ReturnWalk.reserve_seconds(w))+"   ·   Air keeps draining at 1× after a shift"

static func low_air(w:Node)->bool:
	return not w.actor.comfortable and not w.unlimited and w.pilot.oxygen_fraction()<=.30

# The clock stays live while a row is selected. Test the suit again when
# confirming, including a Grid watch or a service watch at a distant pad.
static func air_ready(b)->bool:
	if not low_air(b.w):return true
	b.tip("Low air. Refill your suit or enter a breathable room.")
	return false

static func next_alert(w:Node)->Dictionary:
	# A solar warning fires once. Resuming during the warning or event can
	# still reach the following orbit's warning on a long shift.
	var warning:=Grid.EVENT_AT-120.-fposmod(w.net.clock,Grid.CYCLE)
	if warning<=0.:
		warning=0. if w.net.event_in()<=120. and not w._solar_alert else warning+Grid.CYCLE
	var reason:="Solar alert"
	if not w.actor.comfortable and not w.unlimited:
		if low_air(w):return {"seconds":0.,"reason":"Low air"}
		var oxygen:float=(w.pilot.reserve-w.pilot.capacity()*.30)/w.pilot.air_rate(w.career.has("life"),w.freight.riding,true)
		if oxygen<warning:
			reason="Low air"
			warning=oxygen
		if w.return_walk.safe and not w.return_walk.urgent:
			var margin:=maxf(0.,ReturnWalk.walking_seconds(w)-w.return_walk.seconds-ReturnWalk.MARGIN)
			if margin<warning:
				reason="Low return margin"
				warning=margin
	return {"seconds":warning,"reason":reason}

static func populate(b)->void:
	var w:Node=b.w
	var faults:String=w.shift_warnings()
	b.heading("Shift clock","Operations" if faults.is_empty() else "Recent power loss   /   "+faults,[],false)
	var panel:int=b.context.get("array",0)
	if not panel:panel=w.daylight.nearby(w)
	var span:Dictionary=w.daylight.forecast(w,panel)
	if not w.works.target_items(w.pilot.checklist).is_empty():
		b.row("ready","Until tracked order is ready",w.works.target_name(w.pilot.checklist),"Wait up to 30 minutes for parts in your pack, a parked rover or a depot within 22 m. Stops after 35 s without progress.","Watch order","Grid watch")
	if not span.is_empty() and span.lit*2<span.panels and span.stable>0.:
		var label:="Grid %03d"%w.net.machines[panel].bus
		b.row("sunrise","Until steady sunlight",Sun.time_text(span.stable)+"   /   "+label,"Wait for at least half this grid’s arrays to see 48 seconds of continuous Sun.","Start shift","Grid watch")
	for m in [1,5,15,30,60]:
		var end:int=int(w.elapsed)+60*m
		var stamp:="Until %02d:%02d   ·   mission time"%[end/3600,end/60%60]
		b.row(str(m),"%d minute%s"%[m,"" if m==1 else "s"],stamp,"Production and freight continue. Use Interact to stop early.","Start shift","Grid watch")
	var alert:=next_alert(w)
	var short:String={"Solar alert":"Solar","Low air":"Low air","Low return margin":"Return"}[alert.reason]
	var readout:=short+(" +"+ReturnWalk.duration(ceili(alert.seconds)) if alert.seconds>0. else " now")
	for e in b.rows:
		var seconds:=1800 if e.id=="ready" else ceili(span.stable)+1 if e.id=="sunrise" else int(e.id)*60
		e.details={"seconds":seconds,"panel":panel,"sun":null,"alert":alert}
		if alert.seconds<=seconds:
			e.readout=readout
			e.tint=b.WARN
			if alert.reason=="Low air" and alert.seconds==0.:
				e.verb="Check air"
				e.aux=""
		e.description+="\n\n"+WATCH
		if not faults.is_empty():e.description+="\n\nRemote power loss   /   "+faults+"\nRepeat alerts resume after 2 min of steady supply."
	if not faults.is_empty():
		b.row("alerts","Remote power alerts",faults,"The first power loss stops your shift. Further cuts at these sites are grouped until supply is steady for two minutes or you return within 120 m.\n\nChoose Alert again to catch the next cut at any of these sites.","Alert again")

static func invoke(b,id:String,guarded:bool)->void:
	if id=="alerts":
		b.w.reset_warnings()
		b.tip("Repeat alerts restored")
		return
	if not air_ready(b):return
	var seconds:int=b.current().details.seconds
	if id=="sunrise":
		var f:Dictionary=b.w.daylight.forecast(b.w,b.current().details.panel)
		if f.is_empty() or f.stable<=0. or f.lit*2>=f.panels:
			b.tip("Sunlight has changed. Check the forecast.")
			return
		seconds=ceili(f.stable)+1
	b.close()
	b.w.advance(seconds,id=="ready",guarded)

static func windows(w:Node,id:int,seconds:int)->Array[Vector2]:
	# Sample the same absolute slots as production, including partial
	# intervals at either edge of the requested shift.
	var periods:Array[Vector2]=[]
	if not w.net.machines.has(id):return periods
	var m:Dictionary=w.net.machines[id]
	var point:Vector3=m.pos+Vector3.UP*m.size.y*.7
	var slot:=floori(w.elapsed/Sun.SLOT)
	var start:=0.
	while start<seconds:
		var edge:=minf(seconds,(slot+1)*Sun.SLOT-w.elapsed)
		if w.daylight._visible(w,point,slot):
			if periods and periods[-1].y==start:periods[-1].y=edge
			else:periods.append(Vector2(start,edge))
		start=edge
		slot+=1
	return periods

static func events(stamp:float,seconds:int)->Array[Vector2]:
	var periods:Array[Vector2]=[]
	var start:=Grid.EVENT_AT-fposmod(stamp,Grid.CYCLE)
	while start<seconds:
		if start+Grid.EVENT_DURATION>0.:
			periods.append(Vector2(maxf(0.,start),minf(seconds,start+Grid.EVENT_DURATION)))
		start+=Grid.CYCLE
	return periods

static func _track(b,r:Rect2,label:String,periods:Array[Vector2],total:int,fill:Color,ground:Color)->void:
	D.fit(b,Vector2(r.position.x,r.get_center().y),label,23,153.,D.INK,b.strong)
	var strip:=r.grow_individual(-167.,0,0,0)
	b.draw_rect(strip,ground)
	for period in periods:
		var left:=floorf(period.x*strip.size.x/total)
		var right:=ceilf(period.y*strip.size.x/total)
		b.draw_rect(Rect2(strip.position+Vector2.RIGHT*left,Vector2(right-left,strip.size.y)),fill)
	for tick in range(1,4):
		D.rule(b,Vector2(strip.position.x+strip.size.x*tick*.25,strip.position.y),2.,D.PAPER,strip.size.y)

static func draw(b,r:Rect2,e:Dictionary)->void:
	var w:Node=b.w
	var seconds:int=e.details.seconds
	var panel:int=e.details.panel
	var present:bool=w.net.machines.has(panel)
	var until:="Up to 30 min" if e.id=="ready" else Sun.time_text(seconds) if e.id=="sunrise" else "×60"
	D.heading(b,r,e.note,e.name,until)
	var p:=r.position+Vector2.DOWN*140.
	var side:=clampf(r.size.y*.233,118.,192.)
	var art:String=w.net.machines[panel].kind if present else "hearth"
	D.Prints.draw(b,art,Rect2(p,Vector2.ONE*side))
	var q:=p+Vector2(side+29.,side*.5)
	var width:=r.end.x-q.x
	var eta:float=w.net.event_in()
	var hazard:="Solar event in "+Sun.time_text(eta) if eta>0. else "Solar event in progress"
	D.fit(b,q-Vector2.DOWN*side*.268,hazard,36,width,D.RED if eta<=seconds else D.INK,D.TITLE)
	var local:="No solar array in service"
	if present:
		var m:Dictionary=w.net.machines[panel]
		local="Grid %03d    /    Array %03d    ·    %.2f kW"%[m.bus,panel,m.generation]
	D.fit(b,q,local,24,width,D.NOTE,b.strong)
	D.fit(b,q+Vector2.DOWN*side*.246,air_readout(w),24,width,D.GREEN if w.actor.comfortable else D.NOTE,b.strong)
	p.y+=side+15.
	D.rule(b,p,r.size.x)
	var track:=Rect2(p+Vector2.DOWN*23.,Vector2(r.size.x,27.))
	if present:
		if e.details.sun==null:e.details.sun=windows(w,panel,seconds)
		_track(b,track,"Sun / shade",e.details.sun,seconds,LIT,BLUE)
		track.position.y+=40.
	_track(b,track,"Solar event",events(w.net.clock,seconds),seconds,STORM,D.FAINT)
	var base:=track.end.y+23.
	var x:=p.x+167.
	var scale:=r.end.x-x
	for i in 5:
		var tick:="Now" if not i else Sun.time_text(seconds*i*.25)
		D.fit(b,Vector2(x+scale*i*.25,base),tick,20,scale*.24,D.NOTE,b.strong,0. if i==0 else 1. if i==4 else .5,16)
	var notes:=base+29.
	var warning:float=e.details.alert.seconds
	var reason:String=e.details.alert.reason
	if warning<=seconds:
		var label:=reason+"   ·   "+("Expected in "+Sun.time_text(warning) if warning>0. else "Refill before starting" if reason=="Low air" else "Now")
		var alarm:=x+scale*warning/seconds
		D.rule(b,Vector2(alarm-1.5,track.position.y-6.),3.,D.INK,track.size.y+12.)
		D.Marks.draw(b,"shift" if reason=="Solar alert" else "oxygen",Rect2(p.x,notes,29.,29.),D.RED)
		D.fit(b,Vector2(p.x+41.,notes+15.),label,24,r.size.x-41.,D.RED,b.strong)
		notes+=44.
	D.note(b,Rect2(p.x,notes,r.size.x,r.end.y-notes),e.description,23,D.INK)
