extends RefCounted
## Printing and interaction conventions shared with the construction desk.
const S:=preload("res://scripts/frontier/ui/field_style.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")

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
	var ink:=D.LIGHT if selected else D.INK
	if selected:b.draw_rect(r,D.RED if warning else D.INK)
	elif b.hovered==id:b.draw_rect(r,D.LIGHT)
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
		b.draw_rect(r,D.STEEL if b.hovered==id else D.INK)
		var at:=Vector2(r.position.x+19.,r.get_center().y)
		if focus:
			b.draw_rect(Rect2(r.position,Vector2(6.,r.size.y)),D.ORANGE)
			at.x+=D.key(b,at,shortcut,true)+13.
		else:b.chevron(Vector2(r.end.x-26.,at.y),Vector2.RIGHT,8.,D.LIGHT,3.)
		D.fit(b,at,label,25,r.end.x-at.x-(13. if focus else 46.),D.LIGHT,b.strong)
		return
	if id=="reroll":
		b.draw_rect(r,D.INK if focus else D.LIGHT if b.hovered==id else D.FAINT)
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
	D.rule(b,card.position,card.size.x,D.ORANGE,6.)
	var inset:=card.grow_individual(-38.,-34.,-38.,-30.)
	var p:=inset.position+Vector2(0.,30.)
	mark(b,icon,p+Vector2.RIGHT*23.,47.,D.INK)
	D.fit(b,p+Vector2.RIGHT*71.,title,52,inset.size.x-76.,D.INK,D.TITLE)
	D.rule(b,inset.position+Vector2.DOWN*79.,inset.size.x,D.RULE)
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
	command(b,left,cancel,"cancel",selection==0,"B" if b.inputs.pad else "Esc")
	command(b,right,allow,id,selection==1,next if selection==1 else "",danger and selection==1)
