extends RefCounted
## The same telemetry follows every seat. Look changes never alter the
## simulation clock, courier manifest or actual docking instant.
const LABEL:=Color("d7e4de")
const NEEDLE:=Color("ff8951")
const TRACK:=Color("42555c")

static func _plate(h,x:float,y:float,w:float,text:String,tint:Color,sz:=23,align:=0.)->void:
	h._plaque(Rect2(x,y,w,51.))
	h.copy(Vector2(x+17.+(w-34.)*align,y+25.),text,sz,tint,h.strong,align)

static func _journey(h,o)->void:
	var c=o.w.controls
	var p:float=o.progress()
	var left:=32.
	var y:float=h.span.y-93.
	var up:bool=o.where=="up"
	var film=o.rig.film
	var dest:="Cairn" if up else "Lunar surface"
	var leg:="Oriole   /   "+dest if o.where!="escape" else "Rescue capsule   /   Moon"
	var clock:=ceili((1.-p)*(26. if up else 22.))
	var metric:="T − %02d s"%clock
	if film:
		if is_finite(film.gap):metric="Collar   %.1f m"%maxf(film.gap,0.)
		elif film.altitude>1250.:metric="Height   %.1f km"%(film.altitude*.001)
		else:metric="Height   %d m"%maxi(0,roundi(film.altitude))
	h._plaque(Rect2(left,y,574.,66.))
	h.copy(Vector2(left+20.,y+26.),leg,23,LABEL,h.strong)
	h.copy(Vector2(left+551.,y+26.),metric,22,h.ok,h.strong,1.)
	h.draw_rect(Rect2(left+20.,y+50.,531.,4.),TRACK)
	h.draw_rect(Rect2(left+20.,y+50.,531.*p,4.),NEEDLE)
	var control:String=("%s   View       %s   Skip   ·   %ds"%[c.hint("camera"),c.hint("use"),clock]) if not o._skip else "Finishing transit"
	_plate(h,h.span.x-462.,y+8.,430.,control,LABEL,22,.5)

static func _rig(h,cabin,right:float,mid:float,y:float)->void:
	var hand=cabin.hand
	var o=cabin.o
	var s=o.station
	var b=o.w.controls
	var piece:Dictionary=hand.mount
	if not piece:return
	var shot:String="EVA" if cabin.eva else "YARD CRANE"
	var name:String=s.P.TITLE[hand.kind]
	var port:String=s.node_name(piece.parent)+"   /   "+s.P.LABEL[piece.face]
	_plate(h,32.,27.,475.,shot+"    /    "+name,LABEL,21)
	_plate(h,right-440.,27.,440.,port,NEEDLE,22,.5)
	var move:="%s  %s    Socket     %s   View"%( [b.hint("left"),b.hint("right"),b.hint("camera")])
	if cabin.eva:
		move="%s  %s    Socket     %s   Brake"%[b.hint("left"),b.hint("right"),b.hint("action")]
		var here:Vector3=hand.marker(cabin)
		var distance:float=cabin.at.distance_to(here)
		var point:Vector3=cabin.scene.global_transform*here
		if not cabin.eye.is_position_behind(point):
			var uv:Vector2=cabin.eye.unproject_position(point)*h.span/cabin.eye.get_viewport().get_visible_rect().size
			uv=uv.clamp(Vector2(95.,180.),Vector2(right-60.,y-182.))
			h.draw_arc(uv,21.,0.,TAU,32,NEEDLE,2.5,true)
			h.copy(uv+Vector2.DOWN*41.,"%.1f m"%distance,21,LABEL,h.strong,.5)
		_plate(h,32.,87.,325.,"%.1f m    /    Air  %ds"%[distance,cabin.air_seconds()],h.ok,22)
	_plate(h,32.,y,469.,move,LABEL,21,.5)
	var label:="%s    Attach       %s    Cancel"%[b.hint("use"),b.hint("back")]
	var text:=""
	var tint:Color=h.ok
	if hand.lift and s.project:
		var f:float=clampf(float(s.project.elapsed)/s.project.duration,0.,1.)
		text="Bringing %s into place    /    %d%%"%[name,roundi(f*100.)] if f<1. else "Move clear of the incoming hull"
		label=b.hint("back")+"    Recall lift and refund"
		h.draw_rect(Rect2(mid-284.,y-32.,568.,5.),TRACK)
		h.draw_rect(Rect2(mid-284.,y-32.,f*568.,5.),NEEDLE)
	elif hand.price:
		text=hand.price.issue
		if text:tint=h.warn
		else:text=o.w.goods(hand.price.cost)
	_plate(h,right-430.,y,430.,label,LABEL,22,.5)
	var width:=minf(1060.,h.span.x-110.)
	var words:PackedStringArray=h.wrap_text(text,22,width-44.)
	var bottom:=y-45.
	var top:=bottom-18.-words.size()*29.
	h._plaque(Rect2(mid-width*.5,top,width,bottom-top))
	for i in words.size():h.copy(Vector2(mid,top+23.+i*29.),words[i],22,tint,h.strong,.5)

static func _meter(h,cabin)->void:
	var station=cabin.o.station
	var name:="CORE   01"
	var speed:float=cabin.velocity.length()
	var state:="Damped" if cabin.assisted else "Coasting"
	var ink:Color=h.ok
	if cabin.eva:
		name="EVA   /   %ds O₂"%cabin.air_seconds()
		state="%dm line"%ceili(cabin.SPOOL-cabin.at.distance_to(cabin.ANCHOR))
		if cabin.air_seconds()<90 or cabin.at.distance_to(cabin.ANCHOR)>80.:ink=h.warn
	elif cabin.rim.active:
		var rpm:float=station.life.speed*60./TAU
		name="RIM   /   %.2f rpm"%rpm
		speed=cabin.rim.v.length()
		state="%.2f m/s²"%cabin.rim.weight
	else:
		var cell:=Vector3i((cabin.at/station.P.STEP).round())
		var id:int=station._occupied.get(cell,0)
		if id>1:name=station.node_name(id).to_upper()
	h._plaque(Rect2(32.,26.,365.,75.))
	h.draw_rect(Rect2(32.,26.,5.,75.),ink)
	h.copy(Vector2(54.,48.),"CAIRN   /   "+name.left(23),20,LABEL,h.strong)
	h.copy(Vector2(54.,79.),"%.2f m/s   ·   %s"%[speed,state],21,ink,h.strong)

static func draw(h,o)->void:
	if o.w.book.visible:return
	if o.flying():
		_journey(h,o)
		return
	var c=o.w.controls
	var cabin=o.room
	var right:float=h.span.x-32.
	var mid:float=h.center.x
	var y:float=h.span.y-83.
	captions(h)
	if cabin.survey.active:
		_plate(h,32.,27.,422.,cabin.survey.subject(cabin),LABEL,23)
		_plate(h,32.,y,652.,"%s   %s    Focus      Move   Zoom      Look   Rotate"%[c.hint("left"),c.hint("right")],LABEL,21)
		_plate(h,right-323.,y,323.,c.hint("use")+"    Return to cabin",h.warn,22,.5)
		return
	if cabin.hand.active():
		_rig(h,cabin,right,mid,y)
		return
	if cabin.destination and not o.waiting():
		preload("res://scripts/frontier/orbit/wayboard.gd").visor(h,cabin)
	if not h.minimal or cabin.eva:
		_meter(h,cabin)
		_plate(h,right-470.,27.,470.,"%s   Assist     %s   Build     %s   Flight desk"%[c.hint("camera"),c.hint("build"),c.hint("log")],LABEL,21,.5)
		var lower:="%s   Up      %s   Down      %s   Brake"%[c.hint("jump"),c.hint("slow"),c.hint("action")]
		if cabin.rim.active and cabin.rim.radius>3.:
			lower="%s    Jump      %s    Run     %d m radius"%[c.hint("jump"),c.hint("run"),roundi(cabin.rim.radius)]
		if cabin.rim.active and cabin.rim.radius<2.4 and cabin.rim.prompt() and not cabin.rim.rail:
			lower="%s   %s    Choose spoke     /     %s"%[c.hint("left"),c.hint("right"),cabin.rim.district()]
		_plate(h,32.,y,495.,lower,LABEL,21,.5)
		h.draw_circle(h.center,3.,h.NOTCH,true,-1.,true)
		h.draw_circle(h.center,1.9,LABEL,true,-1.,true)
		if not o.waiting():_plate(h,right-398.,y,398.,c.hint("use")+"     "+cabin.prompt(),h.warn,23,.5)
	if o._time>0.:
		var width:=minf(850.,h.span.x-80.)
		h._plaque(Rect2(mid-width*.5,y-90.,width,69.))
		h.copy(Vector2(mid,y-70.),o._notice.left(50),23,h.ok,h.strong,.5)
		h.copy(Vector2(mid,y-39.),o._detail.left(68),20,LABEL,h.strong,.5)
	if o.waiting():_plate(h,right-480.,y,480.,"%s   End watch    ·    %ds"%[c.hint("use"),ceili(o._advance)],h.warn,23,.5)

static func captions(h)->void:
	var mid:float=h.center.x
	if h.radio_t>0. and h.subtitles and not h.caption.is_empty():
		var font_px:=roundi(22.*h.caption_scale)
		var width:=minf(915.,h.span.x-128.)
		var lines:PackedStringArray=h.wrap_text(h.caption,font_px,width)
		var height:=lines.size()*font_px*1.28+22.
		var box:=Rect2(mid-width*.5-17.,122.,width+34.,height)
		h._plaque(box)
		for i in lines.size():
			h.copy(Vector2(mid,box.position.y+11.+(i+.5)*font_px*1.28),lines[i],font_px,LABEL,h.strong,.5)
