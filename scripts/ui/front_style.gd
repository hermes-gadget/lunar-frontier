extends RefCounted
## Enamel plates, recessed switches and action keys shared by the expedition
## menus. Geometry is in FlightCanvas units. Every button registers its full
## painted area, including its shortcut and the edge of the key.
const S:=preload("res://scripts/frontier/ui/field_style.gd")
const HEADER:=82.
const GUTTER:=24.
const FOOT:=94.

static func mark(b,id:String,p:Vector2,d:float,tint:Color)->void:
	S.Marks.draw(b,id,Rect2(p-Vector2.ONE*d*.5,Vector2.ONE*d),tint)

static func plate(b,size:Vector2,title:String,icon:String,note:="")->Rect2:
	var dims:Vector2=size.min(b.span-Vector2(72,64))
	var r:=Rect2((b.center-dims*.5).round(),dims)
	var head:=Rect2(r.position,Vector2(r.size.x,HEADER))
	var p:=head.position
	S.paint(b,Rect2(p+Vector2(0,7),dims),Color("05090bd2"),16.)
	S.paint(b,r.grow(2.),S.RIM,14.)
	S.paint(b,r,S.BODY,14.)
	b.draw_rect(head,S.SHELL)
	b.draw_rect(Rect2(p,Vector2.ONE*HEADER),S.ACCENT)
	mark(b,icon,p+Vector2.ONE*HEADER*.5,51.,S.DEEP)
	S.screw(b,p+Vector2(10,10))
	S.screw(b,head.end-Vector2(11,HEADER-10))
	var w:float=0.
	if not note.is_empty():
		w=b.measure(note,22,b.SMALL)+82.
		b.copy(Vector2(head.end.x-30,head.get_center().y),note,22,S.PRINT,b.SMALL,1.)
		S.hatch(b,Rect2(head.end-Vector2(w+24.,HEADER*.5+8.),Vector2(58.,16.)),S.EDGE)
	S.fit(b,p+Vector2(110,HEADER*.5),title.to_upper(),37,head.size.x-164.-w,S.DEEP,b.DISPLAY)
	b.draw_rect(Rect2(p+Vector2.DOWN*HEADER,Vector2(dims.x,4)),S.DEEP)
	var floor_strip:=Rect2(p.x,r.end.y-FOOT,dims.x,FOOT)
	S.rule(b,floor_strip.position,dims.x,S.RIM)
	S.screw(b,r.position+Vector2(11,dims.y-12.),false)
	S.screw(b,r.end-Vector2(15,15),false)
	return r

static func body(r:Rect2)->Rect2:
	return r.grow_individual(-GUTTER,-HEADER-GUTTER,-GUTTER,-FOOT-18.)

static func left(r:Rect2,w:float)->Rect2:
	return Rect2(r.position.x+GUTTER,r.end.y-FOOT+16.,w,FOOT-32.)

static func right(r:Rect2,w:float)->Rect2:
	return Rect2(r.end.x-w-GUTTER,r.end.y-FOOT+16.,w,FOOT-32.)

static func button(b,r:Rect2,label:String,id:String,index:=-1,active:=false,key:="",primary:=false)->void:
	b.area(r,id,index)
	var hover:bool=b.hovered==id
	var light:=active or primary
	var ink:=S.DEEP if light else S.TEXT
	var colour:=S.FOCUS if active else (S.ACCENT if primary else S.KEY)
	var cap:=r.grow_individual(0.,0.,0.,-4.)
	S.paint(b,r,S.DEEP)
	S.paint(b,cap,colour)
	if active:b.draw_rect(Rect2(cap.position,Vector2(7.,cap.size.y)),S.STRIPE)
	if hover:b.draw_rect(cap.grow(-2.),S.DEEP if light else S.SHELL,false,2.5)
	var m:=cap.get_center()
	var x:=cap.position.x+17.
	if not key.is_empty():
		x+=S.keycap(b,Vector2(x,m.y),key,light)+10.
	var w:=cap.end.x-x-16.
	S.fit(b,Vector2(x+w*.5,m.y),label,24,w,ink,b.strong,.5)

static func back(b,r:Rect2,index:=-1)->void:
	button(b,left(r,191.),"Back","back",index,index>=0 and index==b.selected,"B" if b.inputs.pad else "Esc")

static func toggle(b,r:Rect2,on:bool,ink:=S.TEXT)->void:
	var label:="On" if on else "Off"
	var track:=Rect2(r.end.x-78,r.get_center().y-19.,78.,38.)
	b.copy(Vector2(track.position.x-14,r.get_center().y),label,23,ink,b.strong,1.)
	b.draw_rect(track,S.DEEP)
	if on:b.draw_rect(track.grow(-3.),S.READY)
	else:b.draw_rect(track.grow(-3.),S.KEY)
	var thumb:=Rect2(track.position+Vector2(41. if on else 6.,6.),Vector2(31,26))
	b.draw_rect(thumb,S.DEEP if on else S.SHELL)

static func confirm(b,heading:String,body_text:String,allow:String,id:String,choice:int,icon:="warning",cancel:="Cancel")->void:
	b.areas.clear()
	b.draw_rect(Rect2(Vector2.ZERO,b.span),Color("03070bcf"))
	var r:=plate(b,Vector2(873.,357.),heading,icon)
	b.paragraph(r.position+Vector2(36,HEADER+46.),body_text,25,r.size.x-72.,S.SECOND)
	# Hover alone must never authorise an overwrite or exit. Mouse activation
	# uses the explicit target, controller activation the highlighted choice.
	button(b,left(r,224.),cancel,"cancel",-1,choice==0,"B" if b.inputs.pad else "Esc")
	button(b,right(r,301.),allow,id,-1,choice==1,("A" if b.inputs.pad else "Enter") if choice==1 else "")
