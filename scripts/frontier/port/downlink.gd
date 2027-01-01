extends RefCounted
## Readouts on the two flight rails. The transfer counts, crew captions,
## camera and progress line all describe the same sampled frame.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Programme:=preload("res://scripts/frontier/ui/programme_view.gd")
const Space:=preload("res://scripts/world/rendezvous.gd")
const INK:=Color("101a20f5")
const COPPER:=Color("ff8950")
const TEXT:=Color("d8e2e1")
var _mission:=""
var _apron:=""
var _hearth:=""
var _replay:=false
var _receipt_time:=-1.

static func _district(geo:Node,place:Vector3)->String:
	var distance:=INF
	var district:=""
	for i in geo.survey.landings.size():
		var gap:float=place.distance_squared_to(geo.survey.landings[i])
		if gap<distance:
			distance=gap
			district=geo.SPAWNS[i]
	return district

func setup(flight:Node,replay:bool,home:Vector3,house:String)->void:
	var w:Node=flight.w
	var pad:int=w.port._voyage.id
	_mission=w.port._title(flight.number)
	if flight.ticket:
		_mission="Halcyon   /   Fill %02d"%flight.ticket
	elif flight.modern and flight.number==3:_mission="Tanker service"
	_apron="Pad  %03d"%pad
	_replay=replay
	if replay and flight.number<=w.port.history.size():
		_receipt_time=w.port.history[flight.number-1].get("elapsed",-1.)
	if not w.works.has_method("site_name"):return
	_apron=w.works.sites.get(pad,{}).get("label",_apron)
	_apron=_district(w.geo,flight.site.global_position)+"    /    "+_apron
	if not house.is_empty():_hearth=_district(w.geo,home)+"    /    "+house

func _header(b,flight:Node,leg:String,detail:String,margin:float)->void:
	var number:int=flight.number
	b.draw_rect(Rect2(0.,0.,b.span.x,71.),INK)
	Programme.patch(b,Rect2(margin-6.,3.,65.,65.),7 if number<3 else (8 if number==3 else 9),false)
	var point:=Vector2(margin+72.,35.)
	var name:="Flight %02d"%number
	if _replay:name="Replay    /    "+name
	b.copy(point,name,32,D.LIGHT,D.TITLE)
	point.x+=b.measure(name,32,D.TITLE)+24.
	b.copy(point,_mission,25,TEXT,b.strong)
	point.x+=b.measure(_mission,25,b.strong)+28.
	b.draw_rect(Rect2(point.x,21.,2.,29.),D.STEEL)
	point.x+=25.
	var right:float=b.span.x-margin
	var width:float=minf(b.measure(detail,25,b.strong),b.span.x*.39)
	D.fit(b,Vector2(right,point.y),detail,25,width,D.LIGHT,b.strong,1.)
	D.fit(b,point,leg,25,right-width-point.x-22.,COPPER,D.TITLE)

static func _control(b,p:Vector2,key:String,verb:String)->float:
	p.x-=b.measure(verb,23,b.strong)
	b.copy(p,verb,23,TEXT,b.strong)
	p.x-=maxf(29.,b.measure(key,18 if key.length()>3 else 20,b.strong)+14.)+11.
	D.key(b,p,key,true)
	return p.x

func _orbital_source(flight:Node)->String:
	if flight.number>3 and not flight.ticket:return "Polar orbit    /    Supply contract"
	match flight.orbit._shot:
		"alignment":return "Harrier    /    Alignment camera"
		"window":return "Halcyon    /    Observation port"
		"boom":return "Halcyon    /    Docking boom"
	if flight.ticket:return "Cairn    /    Halcyon berth    ·    %d of 3"%flight.ticket
	var service:="Mars transfer" if flight.legacy_departure() else "Tanker service"
	return "Halcyon    /    "+service

func _source(flight:Node,insert:bool,t:float)->String:
	if t<Space.INSERT:return "Harrier    /    "+_apron
	if insert:
		if t<Space.APPROACH:return "Harrier    /    Orbital ascent"
		return _orbital_source(flight)
	if (t>=Space.HOME and flight.views._key=="hearth"
			and flight.views._last_mode!=flight.Views.GROUND and not _hearth.is_empty()):
		var elapsed:=floori(flight.w.elapsed if _receipt_time<0. else _receipt_time)
		var prefix:="Recorded at" if _receipt_time>=0. else "Colony clock"
		return _hearth+"    /    %s   %02d:%02d:%02d"%[prefix,elapsed/3600,(elapsed/60)%60,elapsed%60]
	return _apron

func _progress(b,flight:Node,y:float,t:float)->void:
	var duration:float=flight.duration()
	var width:float=b.span.x
	var current:=width*clampf(t/duration,0.,1.)
	D.rule(b,Vector2(0.,y),width,D.STEEL,3.)
	if current>0.:D.rule(b,Vector2(0.,y),current,D.ORANGE,3.)
	for cue:float in [flight.IGNITION,Space.INSERT,Space.CONTACT,Space.RELEASE,Space.BURN,Space.HOME]:
		if cue<duration:
			b.draw_rect(Rect2(width*cue/duration-1.5,y-4.,3.,10.),D.PAPER if cue<=t else D.SILVER)

func draw(b,flight:Node,view:String,leg:String,detail:String,t:float,insert:bool)->void:
	var w:Node=flight.w
	var margin:float=clampf(b.span.x*.024,33.,63.)
	_header(b,flight,leg,detail,margin)
	# Reserve enough room for remapped keys and larger spoken captions.
	var width:float=b.span.x-margin*2.
	var change:="Change view    /    "+view
	for verb in ["Skip flight",change]:width-=b.measure(verb,23,b.strong)+11.
	for op in ["camera","use"]:
		var key:String=w.controls.hint(op)
		width-=maxf(29.,b.measure(key,18 if key.length()>3 else 20,b.strong)+14.)
	width-=82.
	var voice:String=w.channel.current
	var speaking:bool=voice!="" and b.subtitles
	var text:=_source(flight,insert,t)
	var size:=22
	if speaking:
		text=w.channel.title()+"    ·    "+w.channel.LINES[voice]
		size=roundi(23.*b.caption_scale)
	var lines:PackedStringArray=b.wrap_text(text,size,width)
	var height:=maxf(78.,lines.size()*size*1.16+23.)
	var bottom:float=b.span.y-height
	b.draw_rect(Rect2(0.,bottom,b.span.x,height),INK)
	_progress(b,flight,bottom,t)
	var y:=bottom+height*.5+1.
	var edge:=_control(b,Vector2(b.span.x-margin,y),w.controls.hint("use"),"Skip flight")
	_control(b,Vector2(edge-39.,y),w.controls.hint("camera"),change)
	var first:=y-(lines.size()-1)*size*.58
	for i in lines.size():
		b.copy(Vector2(margin,first+i*size*1.16),lines[i],size,D.LIGHT if speaking else TEXT)
