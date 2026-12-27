extends RefCounted
## The middle drawing is a live index. Both flanking drawings use the
## same practice shortcut, deliberately separate from the pilot's slots.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const A:=preload("res://scripts/frontier/ui/manual/figures.gd")
const Sheet:=preload("res://scripts/frontier/ui/shortcut_sheet.gd")
const Keys:=preload("res://scripts/frontier/ui/shortcuts.gd")
const SAMPLE:={3:"hearth"}

static func _assign(b,r:Rect2)->void:
	var at:=A.at(r,.25,.303)
	var size:=minf(r.size.x*.46,r.size.y*.61)
	A.machine(b,"hearth",at,size)
	var label:=A.at(r,.562,.24)
	A.elbow(b,at+Vector2(size*.28,-size*.09),label+Vector2(-38.,0.),label.x-13.)
	D.fit(b,label,b.w.works.cards.hearth.name,39,r.size.x*.43,D.INK,D.TITLE)
	D.fit(b,A.at(r,.562,.376),"Construction    /    Home",25,r.size.x*.43,D.NOTE,D.TITLE)
	var step:=r.size.x/Sheet.COUNT
	var size_y:=minf(step*1.24,r.size.y*.212)
	for i in Sheet.COUNT:
		var slot:=(i+1)%Sheet.COUNT
		var center:=A.at(r,(i+.5)/Sheet.COUNT,.79)
		var size_xy:=Vector2(step-4.,size_y)
		var area:=Rect2(center-size_xy*.5,size_xy)
		b.draw_rect(area,D.DARK if SAMPLE.has(slot) else D.FAINT)
		if SAMPLE.has(slot):
			D.Prints.draw(b,SAMPLE[slot],area.grow(-1.))
			D.rule(b,area.position,area.size.x,D.ORANGE,5.)
			A.arrow(b,Vector2(center.x,at.y+size*.472),Vector2(center.x,area.position.y-6.))
		else:A.symbol(b,"more",center,step*.34,D.NOTE)
		A.caption(b,Vector2(center.x,area.end.y+25.),str(slot),step-5.,D.RED if SAMPLE.has(slot) else D.NOTE)

static func _sets(b,r:Rect2)->void:
	var bars=b.w.pilot.bars
	var offset:=r.size.x*.307
	var w:=(r.size.x-offset)/Sheet.COUNT
	var h:float=r.size.y*.86/bars.names.size()
	A.caption(b,A.at(r,.15,.057),"Your hotbars",offset-9.,D.NOTE)
	for i in Sheet.COUNT:
		var x:=offset+(i+.5)*w
		A.caption(b,r.position+Vector2(x,r.size.y*.057),str((i+1)%Sheet.COUNT),w-3.,D.NOTE)
	for n in bars.names.size():
		var y:float=r.position.y+r.size.y*.14+n*h
		var chosen:bool=bars.active==n
		var p:=Vector2(r.position.x,y)
		if chosen:
			b.draw_rect(Rect2(p,Vector2(r.size.x,h)),D.FAINT)
			b.draw_rect(Rect2(p,Vector2(6.,h)),D.ORANGE)
		else:D.rule(b,p,r.size.x)
		D.fit(b,p+Vector2(19.,h*.5),bars.names[n],27,offset-27.,D.INK,D.TITLE)
		for i in Sheet.COUNT:
			var id:String=bars.slots[n].get((i+1)%Sheet.COUNT,"")
			var mid:=p+Vector2(offset+(i+.5)*w,h*.5)
			if id:A.machine(b,id,mid,minf(w-3.,h-6.))
			else:A.symbol(b,"more",mid,w*.41,D.NOTE if chosen else D.RULE)

static func _recall(b,r:Rect2)->void:
	var index:int=b.current().details.example.index
	var slot:=(index+1)%Sheet.COUNT
	var mid:=A.at(r,.257,.5)
	Sheet.dial(b,mid,minf(r.size.x*.216,r.size.y*.49-28.),SAMPLE,index,A.choice("hotbars",2)+"/sector/")
	var present:=SAMPLE.has(slot)
	var right:=A.at(r,.767,.294)
	var side:=minf(r.size.y*.555,r.size.x*.383)
	if present:A.machine(b,SAMPLE[slot],right,side)
	else:
		A.corners(b,A.square(right,side*.814),D.NOTE)
		A.symbol(b,"more",right,side*.437,D.NOTE)
	A.caption(b,A.at(r,.767,.607),b.w.works.cards.hearth.name if present else "Empty slot",r.size.x*.43,D.INK,32)
	var key:=Keys.dial_key(b.inputs)
	var hold:bool=b.inputs.pad or key!="MMB"
	var turn:="LT RT" if b.inputs.pad else "[  ]" if hold else "Wheel"
	var hints:=[[key,"Hold to open" if hold else "Open dial"],[turn,"Change bar"]]
	for i in hints.size():
		var p:=A.at(r,.552,.78+i*.143)
		if not i:D.rule(b,p-Vector2.DOWN*r.size.y*.08,r.size.x*.439)
		var shift:=maxf(105.,D.key(b,p,hints[i][0])+11.)
		D.fit(b,p+Vector2.RIGHT*shift,hints[i][1],23,r.size.x*.438-shift,D.NOTE,b.strong)

static func draw(b,r:Rect2,step:int)->void:
	match step:
		0:_assign(b,r)
		1:_sets(b,r)
		2:_recall(b,r)
