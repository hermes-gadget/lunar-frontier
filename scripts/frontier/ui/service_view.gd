extends RefCounted
## Read the exploded elevation and the loading sheet from the same sample.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Plate:=preload("res://scripts/frontier/ui/harrier_plate.gd")
const Watch:=preload("res://scripts/frontier/port/service_watch.gd")
const Art:=preload("res://scripts/frontier/ui/studies.gd")
const Clock:=preload("res://scripts/frontier/ui/shift_clock.gd")
const KEYS:=["tanker","oxygen_liquid","hydrogen_liquid"]

static func clock(b,room:Rect2)->void:
	if room.size.y<116.:return
	var w:Node=b.w
	var left:=room.position.x+14.
	var width:=room.size.x-25.
	var eta:float=w.net.event_in()
	var label:="Solar event in "+Clock.Sun.time_text(eta) if eta>0. else "Solar event in progress"
	var hue:=Clock.LIT if eta<Watch.INTERVAL else D.LIGHT
	var y:=room.end.y-(151. if room.size.y>=175. else 93.)
	D.Marks.draw(b,"sun",Rect2(left,y-18.,36.,36.),hue)
	D.fit(b,Vector2(left+49.,y),label,26,width-50.,hue,D.TITLE)
	var strip:=Rect2(left,y+29.,width,16.)
	b.draw_rect(strip,D.STEEL)
	for period in Clock.events(w.net.clock,Watch.INTERVAL):
		var x:=strip.position.x+period.x*width/Watch.INTERVAL
		b.draw_rect(Rect2(x,strip.position.y,(period.y-period.x)*width/Watch.INTERVAL,strip.size.y),Clock.LIT)
	for i in 4:
		var x:=left+(width-2.)*i/3.
		D.rule(b,Vector2(x,y+29.),2.,D.LIGHT,21.)
		b.copy(Vector2(x,y+69.),"Now" if not i else "+%d min"%(10*i),20,D.SILVER,b.strong,i/3. if not i or i==3 else .5)
	if room.size.y>=175.:
		var air:="Inside    /    Breathable" if w.actor.comfortable else "EVA reserve    /    "+Clock.Sun.time_text(Clock.ReturnWalk.reserve_seconds(w))
		if w.unlimited and not w.actor.comfortable:air="EVA    /    Unlimited air"
		D.fit(b,Vector2(left,y+119.),air,23,width,D.LIGHT,b.strong)

static func _numbers(b,r:Rect2,data:Dictionary,selected:String)->void:
	var height:=(r.size.y-43.)/3.
	var p:=r.position
	var width:=r.size.x
	var columns:=[.595,.804,.983]
	var headers:=["On pad","Local","Short"]
	D.rule(b,p,width)
	p.y+=22.
	b.copy(p+Vector2.RIGHT*8.,"Cargo",22,D.NOTE,b.strong)
	for i in 3:
		b.copy(p+Vector2.RIGHT*(width*columns[i]),headers[i],22,D.NOTE,b.strong,1.)
	p.y+=21.
	for key in KEYS:
		var item:Dictionary=data[key]
		var panel:=Rect2(p,Vector2(width,height))
		if selected=="stock_"+key:
			b.draw_rect(panel,D.LIGHT)
			b.draw_rect(Rect2(p,Vector2(5.,height)),D.ORANGE)
		D.rule(b,p,width,D.RULE)
		var at:=p+Vector2.DOWN*height*.5
		var side:=minf(height-5.,66.)
		Art.specimen(b,key,at+Vector2.RIGHT*(side*.5+9.),side)
		D.fit(b,at+Vector2.RIGHT*(side+15.),Watch.LABEL[key],24,width*.44-side-24.,D.INK,b.strong)
		var ready:bool=item.installed==item.required
		var count:="%d / %d"%[item.installed,item.required]
		var local:="∞" if b.w.port.free_load() else str(item.ready)
		b.copy(at+Vector2.RIGHT*(width*columns[0]),count,27,D.GREEN if ready else D.INK,D.TITLE,1.)
		b.copy(at+Vector2.RIGHT*(width*columns[1]),local,27,D.INK,D.TITLE,1.)
		b.copy(at+Vector2.RIGHT*(width*columns[2]),str(item.missing) if item.missing else "—",27,D.RED if item.missing else D.NOTE,D.TITLE,1.)
		p.y+=height
	D.rule(b,p,width)

static func _fill(board:Dictionary)->String:
	var oxygen:Dictionary=board.oxygen_liquid
	var hydrogen:Dictionary=board.hydrogen_liquid
	return "To fill   /   Oxygen %d    ·    Hydrogen %d"%[oxygen.required-oxygen.installed,hydrogen.required-hydrogen.installed]

static func draw(b,r:Rect2,e:Dictionary)->void:
	if e.id=="back":
		D.heading(b,r,"Spaceport",e.name)
		D.note(b,r.grow_individual(0,-150.,0,0),e.description)
		return
	var sample:Dictionary=b.rows[0].details
	var watch:bool=Watch.watchable(sample.goal)
	var tag:="Flight %02d    /    Pad %03d"%[sample.number,sample.pad]
	var title:String=e.name
	var state:="Automatic" if sample.automatic else "Manual"
	if not watch and sample.goal!="ready":state="On hold"
	D.heading(b,r,tag,title,state,D.GREEN if sample.goal=="ready" else D.RED if not watch else D.NOTE)
	var y:=r.position.y+129.
	var room:=r.end.y-y
	var art:=Rect2(r.position.x,y,r.size.x,minf(room*.425,r.size.x/3.))
	var stock:={}
	for key in KEYS:stock[key]=sample.board[key].installed
	Plate.draw(b,art,stock,b.w.port.PARTS)
	var table:=Rect2(r.position.x,art.end.y+10.,r.size.x,minf(room*.36,269.))
	_numbers(b,table,sample.board,e.id)
	var point:=Vector2(r.position.x,table.end.y+22.)
	var summary:="Powered stores within 110 m"
	if e.id=="watch":
		summary="Flight clearance" if sample.goal=="ready" else "Service instructions"
		if watch:summary="Stops at handover or a safety alert"
		if sample.goal=="tanker":summary="Stops at handover, an alert or 90 s without progress"
		if sample.goal=="fuel":summary=_fill(sample.board)+"   /   90 s stall limit"
	elif e.id=="crew":summary=e.note
	D.fit(b,point,summary,21,r.size.x,D.NOTE,b.strong)
	point.y+=19.
	D.note(b,Rect2(point,Vector2(r.size.x,r.end.y-point.y)),e.description,24,D.INK)
