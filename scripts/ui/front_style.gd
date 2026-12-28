extends RefCounted
## Printing and interaction conventions shared with the construction desk.
const S:=preload("res://scripts/frontier/ui/field_style.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const SAFETY:=Color("ff8744")
const COPPER:=Color("98532e")
const RECESS:=Color("0d181e")

static func mark(b,id:String,p:Vector2,d:float,tint:Color)->void:
	D.Marks.draw(b,id,Rect2(p-Vector2.ONE*d*.5,Vector2.ONE*d),tint)

static func photo(b,r:Rect2,tex:Texture2D)->void:
	# Frame the action between the helmet readouts in the source capture.
	var size:=tex.get_size()
	var safe:=Rect2(size*Vector2(.03,.162),size*Vector2(.94,.565))
	var half:=r.size*.5*minf(safe.size.x/r.size.x,safe.size.y/r.size.y)
	var source:=Rect2(safe.get_center()-half,half*2.)
	b.draw_texture_rect_region(tex,r,source)

static func frame(b,maximum:Vector2)->Rect2:
	var size:Vector2=maximum.min(b.span-Vector2(58.,54.)).floor()
	return Rect2((b.center-size*.5).round(),size)

static func header(b,r:Rect2,icon:String,title:String,note:String,changed:=false)->void:
	b.draw_rect(r,D.DARK)
	var y:=r.get_center().y
	mark(b,icon,Vector2(r.position.x+59.,y),49.,SAFETY)
	var p:=Vector2(r.position.x+107.,y)
	b.copy(p,title,55,D.LIGHT,D.TITLE)
	p.x+=b.measure(title,55,D.TITLE)+39.
	var exit:=Rect2(r.end.x-179.,y-32.,151.,64.)
	D.fit(b,p,note,24,exit.position.x-p.x-21.,SAFETY if changed else D.SILVER,b.strong)
	b.area(exit,"back")
	if b.hovered=="back":b.draw_rect(exit,D.STEEL)
	var key:=Vector2(exit.position.x+13.,y)
	key.x+=D.key(b,key,"B" if b.inputs.pad else "Esc",true)+11.
	b.copy(key,"Back",24,D.PAPER,b.strong)

# The raised edge is the moving part of each selector. Its position, printed
# state and colour all change together, including on a greyscale display.
static func toggle(b,mid:Vector2,on:bool,hot:bool,down:bool,ink:=D.INK)->void:
	var rail:=Rect2(mid-Vector2(47.,21.),Vector2(94.,42.))
	b.draw_rect(rail,RECESS)
	b.draw_rect(rail.grow(-3.),D.GREEN if on else D.STEEL)
	var cap:=Rect2(mid+Vector2(2. if on else -42.,-16.),Vector2(40.,32.))
	b.draw_rect(cap,COPPER if on else D.NOTE)
	b.draw_rect(cap.grow_individual(0.,-3. if down else 0.,0.,-4.),SAFETY if on else D.LIGHT)
	for i in 3:
		b.draw_rect(Rect2(cap.position+Vector2(11.+8.*i,6.),Vector2(2.,17.)),COPPER if on else D.RULE)
	if hot:b.draw_rect(rail.grow(3.),ink,false,2.)
	b.copy(mid-Vector2.RIGHT*63.,"On" if on else "Off",24,ink,b.strong,1.)

static func primary(b,r:Rect2,label:String,id:String,key:String)->void:
	var down:bool=b.pressed(id)
	b.draw_rect(r,COPPER)
	b.draw_rect(r.grow_individual(0.,-4. if down else 0.,0.,-5.),Color("ffae67") if b.hovered==id else SAFETY)
	var p:=Vector2(r.position.x+18.,r.get_center().y-2.)
	if key!="":p.x+=D.key(b,p,key)+13.
	b.chevron(Vector2(r.end.x-24.,p.y),Vector2.RIGHT,8.,RECESS,3.)
	D.fit(b,p,label,26,r.end.x-p.x-46.,RECESS,b.strong)

static func spread(b,maximum:Vector2,fraction:float)->Array[Rect2]:
	var open:=frame(b,maximum)
	var width:=floorf(open.size.x*fraction)
	var index:=Rect2(open.position,Vector2(width,open.size.y))
	var page:=open.grow_individual(-width,0.,0.,0.)
	b.draw_rect(index,D.DARK)
	D.face(b,page)
	return [index.grow_individual(-31.,-31.,-31.,-30.),page.grow_individual(-40.,-31.,-39.,-32.)]

# A controller focus may move onto a button, but a mouse hover must never
# change the answer to a confirmation. The caller registers the hit region.
static func command(b,r:Rect2,label:String,id:String,selected:bool,key:String,warning:=false)->void:
	var ink:=D.LIGHT if selected else D.RED if warning else D.INK
	if selected:b.draw_rect(r,D.RED if warning else D.INK)
	else:b.draw_rect(r,D.LIGHT if b.hovered==id else D.FAINT)
	if b.hovered==id:b.draw_rect(Rect2(r.position,Vector2(5.,r.size.y)),D.ORANGE)
	var p:=Vector2(r.position.x+19.,r.get_center().y)
	if key!="":p.x+=D.key(b,p,key,selected)+13.
	D.fit(b,p,label,25,r.end.x-p.x-12.,ink,b.strong)

static func action(b,r:Rect2,label:String,id:String,shortcut:="")->void:
	var index:int=b._tabs.find(id)
	b.area(r,id,index)
	var focus:bool=index==b.selected
	if id in ["start","launch"]:
		# Enter/A can select a site or toggle the option under the pointer.
		# Only print the shortcut on this button when it will activate it.
		primary(b,r,label,id,shortcut if focus else "")
		return
	if id=="reroll":
		b.draw_rect(r,RECESS if b.pressed(id) else D.INK if focus else D.LIGHT if b.hovered==id else D.FAINT)
		var p:=Vector2(r.position.x+24.,r.get_center().y)
		var ink:=D.LIGHT if focus else D.INK
		if focus:
			p.x-=11.
			p.x+=D.key(b,p,shortcut,true)+11.
		else:
			mark(b,"rotate",p,28.,ink)
			p.x+=27.
		D.fit(b,p,label,24,r.end.x-p.x-11.,ink,b.strong)
		return
	command(b,r,label,id,focus,shortcut if focus or id=="back" else "")

static func notice(b,title:String,icon:String,dimensions:Vector2)->Rect2:
	b.areas.clear()
	b.draw_rect(Rect2(Vector2.ZERO,b.span),Color("03090dd1"))
	var size:Vector2=dimensions.min(b.span-Vector2(88.,82.))
	var card:=Rect2((b.center-size*.5).round(),size)
	b.draw_rect(card,D.PAPER)
	b.draw_rect(Rect2(card.position,Vector2(card.size.x,111.)),D.DARK)
	var inset:=card.grow_individual(-38.,-34.,-38.,-30.)
	var p:=inset.position+Vector2(0.,21.)
	mark(b,icon,p+Vector2.RIGHT*23.,52.,SAFETY)
	D.fit(b,p+Vector2.RIGHT*71.,title,52,inset.size.x-76.,D.LIGHT,D.TITLE)
	return inset.grow_individual(0.,-100.,0.,0.)

static func confirm(b,heading:String,body_text:String,allow:String,id:String,selection:int,icon:="warning",cancel:="Cancel")->void:
	var inner:=notice(b,heading,icon,Vector2(906.,377.))
	var p:=inner.position+Vector2(0.,20.)
	b.paragraph(p,body_text,26,inner.size.x,D.NOTE)
	var danger:=icon in ["warning","clinic","rotate"]
	answers(b,inner,cancel,allow,id,selection,danger)

static func answers(b,inner:Rect2,cancel:String,allow:String,id:String,selection:int,danger:bool)->void:
	var next:="A" if b.inputs.pad else "Enter"
	var left:=Rect2(inner.position.x,inner.end.y-66.,270.,66.)
	var right:=Rect2(inner.end-Vector2(323.,66.),Vector2(323.,66.))
	b.area(left,"cancel")
	b.area(right,id)
	command(b,left,cancel,"cancel",selection==0,next if selection==0 else ("B" if b.inputs.pad else "Esc"))
	command(b,right,allow,id,selection==1,next if selection==1 else "",danger)
