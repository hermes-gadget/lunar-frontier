extends RefCounted
## Drawing conventions for construction. Text baselines, rules and key
## legends share a single scale across the index and the drawings.
const TITLE:=preload("res://assets/identity/apogee.ttf")
const Marks:=preload("res://scripts/frontier/ui/marks.gd")
const Prints:=preload("res://scripts/frontier/ui/prints.gd")
const Parts:=preload("res://scripts/frontier/ui/swatches.gd")
const PAPER:=Color("e7e5db")
const LIGHT:=Color("f6f5ee")
const INK:=Color("172328")
const NOTE:=Color("435055")
const RULE:=Color("a8b1aa")
const FAINT:=Color("cdd0c7")
const DARK:=Color("19262c")
const LIFT:=Color("293b43")
const STEEL:=Color("46595f")
const SILVER:=Color("b5c5c8")
const ORANGE:=Color("ee582c")
const FOCUS:=Color("fff8df")
const RED:=Color("9a311c")
const GREEN:=Color("1e6a56")
const MINT:=Color("90dfc2")

static func fit(b,at:Vector2,label:String,size:int,width:float,tint:Color,font:Font=null,align:=0.,minimum:=19)->void:
	if label.is_empty() or width<6.:return
	var length:float=b.measure(label,size,font)
	var px:=size if length<=width else maxi(mini(size,minimum),floori(size*width/length))
	# Hinting can round individual glyphs up at the new size.
	while px>minimum and b.measure(label,px,font)>width:px-=1
	b.clipped(at-Vector2.RIGHT*minf(width,b.measure(label,px,font))*align,label,px,width,tint,font)

static func rule(b,p:Vector2,width:float,tint:=RULE,thick:=1.45)->void:
	b.draw_rect(Rect2(p,Vector2(width,thick)),tint)

static func face(b,r:Rect2)->void:
	b.draw_rect(r,PAPER)
	# A folded seam between the graphite spine and the drawing.
	b.draw_rect(Rect2(r.position,Vector2(3.,r.size.y)),Color("030f1238"))
	b.draw_rect(Rect2(r.position+Vector2.RIGHT*3.,Vector2(3.,r.size.y)),Color("030f1217"))

static func key_pixels(b)->int:
	# Physical size includes the viewport stretch on small displays.
	var scale:float=b.units*b.get_viewport().get_final_transform().y.length()
	return clampi(ceili(12./maxf(.45,scale)),20,24)

static func key_width(b,label:String)->float:
	return maxf(29.,b.measure(label,key_pixels(b),b.strong)+14.)

static func key(b,at:Vector2,label:String,dark:=false)->float:
	var size:=key_pixels(b)
	var width:=key_width(b,label)
	var height:=float(size+10)
	var tile:=Rect2(at-Vector2.DOWN*height*.5,Vector2(width,height))
	b.draw_rect(tile,STEEL if dark else RULE)
	b.draw_rect(tile.grow_individual(0,0,0,-2.8),PAPER if dark else LIGHT)
	b.copy(tile.get_center()-Vector2.DOWN*1.5,label,size,INK,b.strong,.5)
	return width

static func button(b,r:Rect2,id:String,name:String,shortcut:String,primary:=false,alert:=false)->void:
	b.area(r,id)
	var hot:bool=b.hovered==id
	var foreground:=LIGHT if primary else RED if alert else INK
	if primary:
		b.draw_rect(r,RED if alert else INK)
		if hot:b.draw_rect(r,FOCUS if not alert else ORANGE,false,2.)
	elif hot:
		b.draw_rect(r,LIGHT)
		b.draw_rect(r,STEEL,false,2.)
	var y:=r.get_center().y
	var cap:=key(b,Vector2(r.position.x+14.,y),shortcut,primary)
	var x:=r.position.x+cap+27.
	fit(b,Vector2(x,y),name,24,r.end.x-x-13.,foreground,b.strong)

static func actions(b,r:Rect2,e:Dictionary,plan:=false,need:=false)->void:
	if e.verb.is_empty():return
	var gap:=12.
	var aux:float=0. if e.aux.is_empty() else minf(255.,r.size.x*(.31 if plan else .42))
	var extra:float=minf(254.,r.size.x*.309) if plan else 0.
	var first:=r.size.x-aux-extra-gap*(int(aux>0.)+int(extra>0.))
	if not plan:first=minf(first,358.)
	var missing:bool=plan and need and not b.context.has("assign_slot")
	var left:=r.position.x
	var right:=r.end.x
	var danger:bool=e.verb in ["Confirm removal","Confirm salvage"]
	button(b,Rect2(left,r.position.y,first,r.size.y),"apply",e.verb,"A" if b.inputs.pad else "Enter",not missing,danger)
	if plan:
		button(b,Rect2(left+first+gap,r.position.y,extra,r.size.y),"design_plan","Plan parts","RS" if b.inputs.pad else "P",missing)
	if aux>0.:
		button(b,Rect2(right-aux,r.position.y,aux,r.size.y),"aux",e.aux,"X")

static func heading(b,r:Rect2,group:String,title:String,status:="",tint:=NOTE)->void:
	var close:=Rect2(r.end.x-138.,r.position.y-20.,138.,78.)
	b.area(close,"back")
	if b.hovered=="back":b.draw_rect(close,LIGHT)
	var x:=close.position.x+14.
	x+=key(b,Vector2(x,close.get_center().y),"B" if b.inputs.pad else "Esc")+12.
	b.copy(Vector2(x,close.get_center().y),"Back",22,INK,b.strong)
	var title_size:=64
	var shift:=.5*(TITLE.get_ascent(42)-TITLE.get_descent(42)-TITLE.get_ascent(title_size)+TITLE.get_descent(title_size))
	fit(b,r.position+Vector2.DOWN*(22.+shift),title,title_size,r.size.x-152.,INK,TITLE,0.,32)
	rule(b,r.position+Vector2.DOWN*69.,r.size.x)
	var label:=r.position+Vector2.DOWN*99.
	rule(b,label-Vector2.DOWN*4.,32.,ORANGE,9.)
	var extra:float=0. if status.is_empty() else minf(r.size.x*.35,b.measure(status,25,TITLE)+18.)
	fit(b,label+Vector2.RIGHT*47.,group,23,r.size.x-extra-52.,NOTE,b.strong)
	if extra>0.:fit(b,Vector2(r.end.x,label.y),status,25,extra-9.,tint,TITLE,1.)

static func note(b,r:Rect2,text:String,size:=23,tint:=NOTE)->void:
	if text.is_empty() or r.size.y<15.:return
	var lines:PackedStringArray=b.wrap_text(text,size,r.size.x)
	while lines.size()*size*1.27>r.size.y and size>20:
		size-=1
		lines=b.wrap_text(text,size,r.size.x)
	var leading:=size*1.27
	var limit:=maxi(1,floori(r.size.y/leading))
	var start:=0
	if lines.size()>limit:
		limit=maxi(1,floori((r.size.y-53.)/leading))
		b.notes_area=r
		b.note_count=ceili(float(lines.size())/limit)
		b.note_index=clampi(b.note_index,0,b.note_count-1)
		start=b.note_index*limit
		var p:=Vector2(r.position.x,r.end.y-43.)
		for i in 2:
			var box:=Rect2(p+Vector2(i*140.,0.),Vector2(56.,43.))
			var id:="note_prev" if not i else "note_next"
			b.area(box,id)
			b.draw_rect(box,LIGHT if b.hovered==id else FAINT)
			b.chevron(box.get_center(),Vector2.LEFT if not i else Vector2.RIGHT,7.,INK,3.)
		b.copy(p+Vector2(98.,22.),"%d / %d"%[b.note_index+1,b.note_count],20,INK,b.strong,.5)
		fit(b,p+Vector2(219.,23.),"Right stick   ↑ ↓" if b.inputs.pad else "Wheel    or    ,  .",20,r.size.x-221.,NOTE)
	for i in range(start,mini(start+limit,lines.size())):
		b.copy(r.position+Vector2(0.,size*.62+(i-start)*leading),lines[i],size,tint)
