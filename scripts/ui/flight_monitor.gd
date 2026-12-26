extends "res://scripts/ui/drawing.gd"
## One readout shared by the three surface cameras and two flight decks.
## Does not capture input. The regular pause and settings menus draw above it.
var mission:Node
var stage:=""
var status:=""
var empty:=0.
var _header:=""
var _detail:=""
var _until:=-1.


func notice(subject:String,detail:String) -> void:
	_header=subject
	_detail=detail
	_until=mission.seconds+3.5


func _caption(visor:Control,voice:Node) -> void:
	if voice.current=="" or not visor.captions:return
	var px:=roundi(27*visor.caption_scale)
	var height:=ceilf(1.33*px)
	var phrase:String=voice.LINES[voice.current]
	var width:=minf(span.x*.76,maxf(measure(phrase,px,strong)+72.,440.))
	var lines:=wrap_text(phrase,px,width-64.,strong)
	var bounds:=Rect2((span.x-width)*.5,span.y-155.-height*lines.size(),width,height*lines.size()+57.)
	draw_rect(bounds,DARK)
	copy(Vector2(center.x,bounds.position.y+21.),voice.title(),20,visor.color_ok,SMALL,.5)
	for i in lines.size():
		copy(Vector2(center.x,bounds.position.y+27.+height*(i+1)),lines[i],px,PAPER,strong,.5)


func _clock(dt:float) -> String:
	var s:=ceilf(-dt) if dt<0. else floorf(dt)
	return "T%s%02d:%02d"%["−" if dt<0. else "+",int(s/60.),int(s)%60]


func _draw() -> void:
	if not is_instance_valid(mission):return
	var field:Node=mission.game
	var visor:Control=field.visor
	interface_scale=visor.interface_scale
	layout()
	var t:float=mission.seconds
	var safe:bool=not mission.ignited
	var tone:Color=visor.color_warn if safe else visor.color_ok
	var home:bool=t>=mission.SPACE.HOME
	var width:=span.x
	var band:=clampf(span.y*.062,54.,82.)
	var y:=span.y-band*.5
	draw_rect(Rect2(0.,0.,width,band),Color("020608"))
	draw_rect(Rect2(0.,span.y-band,width,band),Color("020608"))
	var progress:=clampf(t/mission.END,0.,1.)
	line(Vector2(0.,span.y-band),Vector2(width*progress,span.y-band),tone,2.)
	var title:="HARRIER    /    01"
	if home:title="ROOK    /    HIGHLANDS"
	elif t>=mission.SPACE.BURN:title="HALCYON    /    MARS"
	elif t>=mission.SPACE.APPROACH:title="HALCYON    /    01"
	var x:=margin
	draw_rect(Rect2(x,band*.5-10.,7.,20.),tone)
	copy(Vector2(x+23.,band*.5),title,22,PAPER,SMALL)
	copy(Vector2(center.x,band*.5),stage,23,tone,SMALL,.5)
	var clock_text:=_clock(t-mission.IGNITION)
	if home:clock_text="FIELD CAMERA"
	elif t>=mission.SPACE.APPROACH:clock_text="ORBIT    /    02"
	elif t>=mission.SPACE.INSERT:clock_text="T+02:%02d"%(int(t-mission.SPACE.INSERT)+11)
	copy(Vector2(width-margin,band*.5),clock_text,22,TEXT,SMALL,1.)
	copy(Vector2(margin,y),status,25,PAPER,strong)
	var prompt:String=field.inputs.hint("use")
	var action:="Hold %s   /   "%prompt+("Stand down" if safe else "Skip film")
	var length:=measure(action,23,strong)
	copy(Vector2(width-margin,y),action,23,Color("b4c4cd") if mission.hold<=0. else tone,strong,1.)
	if mission.hold>0.:
		var start:=Vector2(width-margin-length,y+19.)
		line(start,start+Vector2(length,0.),FAINT,2.)
		line(start,start+Vector2(length*mission.hold,0.),tone,4.)
	_caption(visor,field.channel)
	if _until>t:
		var area:=Rect2(center.x-354.,band+26.,708.,91.)
		draw_rect(area,DARK)
		copy(area.get_center()+Vector2(0,-17.),_header,23,visor.color_ok,strong,.5)
		clipped(area.position+Vector2(26.,65.),_detail,23,area.size.x-52.)
	if empty>0.:draw_rect(Rect2(Vector2.ZERO,span),Color(.002,.003,.005,empty))
