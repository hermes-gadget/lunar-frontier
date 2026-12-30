extends "res://scripts/ui/drawing.gd"
## Only this canvas sees the finder markings. The lens renders in a
## different viewport, including on a 4:3 monitor or an ultrawide.
const TITLES:=["FOCAL LENGTH","EXPOSURE","FOCUS","DEPTH BLUR","PNG OUTPUT"]
var preview:Texture2D
var mode:=0
var pad:=false
var simulation:=""
var surface:=false
var transit:=false
var mint:=OKAY
var accent:=COPPER
var motion:=PackedStringArray()
var shortcuts:=PackedStringArray()
var values:Array=[]
var selected:=0
var _notice:=""
var _remaining:=0.


static func gate(window:Vector2)->Rect2:
	var extent:=Vector2(16,9)*minf(window.x/16.,window.y/9.)
	return Rect2((window-extent)*.5,extent)


func note(message:String)->void:
	_notice=message
	_remaining=4.
	queue_redraw()


func _process(dt:float)->void:
	if _remaining<=0.:return
	_remaining-=dt
	if _remaining<=0.:
		_notice=""
		queue_redraw()


func _draw()->void:
	layout(Vector2(1440,810),1.16)
	draw_rect(Rect2(Vector2.ZERO,span),Color.BLACK)
	draw_texture_rect(preview,gate(span),false)
	if mode==1:
		var frame:=gate(span)
		for i:int in [1,2]:
			var x:=frame.position.x+frame.size.x*i/3.
			var y:=frame.position.y+frame.size.y*i/3.
			for ink:Color in [Color(0.,0.,0.,.38),Color(1.,1.,1.,.55)]:
				var weight:=3. if ink.r<.5 else 1.
				line(Vector2(x,frame.position.y),Vector2(x,frame.end.y),ink,weight)
				line(Vector2(frame.position.x,y),Vector2(frame.end.x,y),ink,weight)
	if mode==0:_instruments()
	if _notice!="":
		var width:=minf(span.x-60.,measure(_notice,24,SMALL)+52.)
		var at:=Vector2(center.x-width*.5,102.)
		draw_rect(Rect2(at,Vector2(width,54)),DARK)
		clipped(at+Vector2(26,27),_notice,24,width-46.,mint,SMALL)


func _instruments()->void:
	var top:=Vector2(32,28)
	var live:=simulation.is_empty()
	draw_rect(Rect2(top,Vector2(282 if live else 537,52)),DARK)
	draw_rect(Rect2(top,Vector2(7,52)),accent)
	copy(top+Vector2(24,26),"PHOTO" if live else "SIMULATOR",25,PAPER,strong)
	copy(top+Vector2(132 if live else 207,26),"16:9   /   STILL" if live else simulation,18,mint,SMALL)
	var keys:="%s   %s      %s   HUD      %s   Reset view      Esc   Exit"%[shortcuts[7],
			"Simulator" if live else ("Live view" if transit else "Next view"),shortcuts[0],shortcuts[2]]
	if pad:
		keys="View   %s      Y   HUD      RS click   Reset view      B   Exit"%[
			"Simulator" if live else ("Live view" if transit else "Next view")]
	var width:=measure(keys,22)+48.
	var right:=Vector2(span.x-32.-width,top.y)
	draw_rect(Rect2(right,Vector2(width,52)),DARK)
	copy(right+Vector2(24,26),keys,22,TEXT)
	var at:=Vector2(center.x-690.,span.y-167.)
	draw_rect(Rect2(at,Vector2(1380,139)),DARK)
	for i in TITLES.size():
		var left:=at+Vector2(224*i,0)
		if i==selected:
			draw_rect(Rect2(left,Vector2(224,87)),NAVY)
			draw_rect(Rect2(left,Vector2(224,4)),accent)
		var title:String=TITLES[i]
		if transit and i==2:title="PATH OFFSET"
		elif not live and i==2:title="SUN HEIGHT"
		if transit and i==3:title="MIDPOINT"
		elif not live and i==3:title="DUST" if surface else "SUN AZIMUTH"
		copy(left+Vector2(23,25),title,18,accent if i==selected else SUB,SMALL)
		copy(left+Vector2(23,59),values[i],28,PAPER,strong)
	draw_rect(Rect2(at+Vector2(1120,0),Vector2(260,87)),mint)
	copy(at+Vector2(1250,43),("A" if pad else shortcuts[1])+"   Capture",26,INK,strong,.5)
	line(at+Vector2(0,87),at+Vector2(1380,87),BORDER)
	var flight:="%s   Fly     %s / %s   Up / down     %s / %s   Fast / slow"%[
			" ".join(motion.slice(0,4)),motion[4],motion[5],motion[6],motion[7]]
	if not live:
		flight="%s   %s     %s / %s   Turn Sun     Mouse   Look"%[" ".join(motion.slice(0,4)),
				"Pan" if surface else "Orbit / range",motion[4],motion[5]]
	if transit:flight="%s   Pan     %s / %s   Scrub time     Mouse   Look"%[" ".join(motion.slice(0,4)),motion[4],motion[5]]
	if pad:
		flight="LS   Fly     RS   Look     X / LB   Up / down     LS click / LT   Fast / slow"
		if not live:
			flight="LS   %s     RS   Look     X / LB   %s"%["Pan" if surface or transit else "Orbit / range",
				"Scrub time" if transit else "Turn Sun"]
	clipped(at+Vector2(23,113),flight,21,740.,TEXT)
	var dial:="%s / %s   Select     %s / %s or wheel   Adjust"%Array(shortcuts.slice(3,7))
	if pad:dial="D-pad   Left / right   Select     Up / down   Adjust"
	copy(at+Vector2(1356,113),dial,21,mint,null,1.)
