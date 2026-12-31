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
	if h.radio_t>0. and h.subtitles and not h.caption.is_empty():
		var font_px:=roundi(22.*h.caption_scale)
		var width:=minf(915.,h.span.x-128.)
		var lines:PackedStringArray=h.wrap_text(h.caption,font_px,width)
		var height:=lines.size()*font_px*1.28+22.
		var box:=Rect2(mid-width*.5-17.,122.,width+34.,height)
		h._plaque(box)
		for i in lines.size():
			h.copy(Vector2(mid,box.position.y+11.+(i+.5)*font_px*1.28),lines[i],font_px,LABEL,h.strong,.5)
	if not h.minimal:
		h._plaque(Rect2(32.,26.,316.,75.))
		h.draw_rect(Rect2(32.,26.,5.,75.),h.ok)
		h.copy(Vector2(54.,48.),"CAIRN    /    CORE   01",21,LABEL,h.strong)
		h.copy(Vector2(54.,79.),"%.2f m/s   ·   %s"%[cabin.velocity.length(),"Damped" if cabin.assisted else "Coasting"],21,h.ok,h.strong)
		_plate(h,right-353.,27.,353.,"%s   Assist     %s   Flight desk"%[c.hint("camera"),c.hint("log")],LABEL,21,.5)
		_plate(h,32.,y,426.,"%s   Up      %s   Down      %s   Brake"%[c.hint("jump"),c.hint("slow"),c.hint("action")],LABEL,21,.5)
		h.draw_circle(h.center,3.,h.NOTCH,true,-1.,true)
		h.draw_circle(h.center,1.9,LABEL,true,-1.,true)
		if not o.waiting():_plate(h,right-398.,y,398.,c.hint("use")+"     "+cabin.prompt(),h.warn,23,.5)
	if o._time>0.:
		var width:=minf(850.,h.span.x-80.)
		h._plaque(Rect2(mid-width*.5,y-90.,width,69.))
		h.copy(Vector2(mid,y-70.),o._notice.left(50),23,h.ok,h.strong,.5)
		h.copy(Vector2(mid,y-39.),o._detail.left(68),20,LABEL,h.strong,.5)
	if o.waiting():_plate(h,right-480.,y,480.,"%s   End watch    ·    %ds"%[c.hint("use"),ceili(o._advance)],h.warn,23,.5)
