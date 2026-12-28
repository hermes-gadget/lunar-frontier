extends RefCounted
## Dimension leaders follow the very same orthographic camera as the
## miniature. Measurements use the nominal footprint of the installed piece.
const D:=preload("res://scripts/frontier/ui/draft.gd")

static func draw(b,r:Rect2,e:Dictionary)->void:
	var w:Node=b.w
	var card:Dictionary=w.works.cards[e.id]
	var locked:bool=card.era>w.era()
	var missing:int=w.net.total(e.details.missing)
	var title:String=card.name
	var legend:String=card.category+"    /    "+w.career.ERAS[card.era]
	var status:="Locked    /    Era %02d"%(card.era+1) if locked else ""
	D.heading(b,r,legend,title,status,D.RED)
	var controls:=Rect2(r.position.x,r.end.y-63.,r.size.x,63.)
	D.actions(b,controls,e,true,missing>0 and not locked)
	var columns:=2 if card.cost.size()>1 else 1
	var rows:=ceili(card.cost.size()/float(columns))
	var step:=clampf((r.size.y-615.)/maxi(1,rows),42.,56.)
	if r.size.y<880. and rows>=4:step=43.
	var bill_area:=Rect2(r.position.x,controls.position.y-84.-rows*step,r.size.x,60.+rows*step)
	bill(b,bill_area,e.details.get("bill",card.cost),e.details.stock,w.unlimited)
	var body:=Rect2(r.position.x,r.position.y+122.,r.size.x,bill_area.position.y-r.position.y-141.)
	var gap:=30.
	var x:=floorf(body.size.x*.68)
	var model:=Rect2(body.position,Vector2(x,body.size.y))
	var aside:=body.grow_individual(-x-gap,0,0,0)
	var measured:=model_diagram(b,model,e.id)
	var specs:={}
	if not measured:specs["Base"]="%.1f × %.1f m"%[card.size.x,card.size.z]
	specs["Height"]="%.1f m"%card.size.y
	if card.get("kw",0.)>0.:specs["Load"]="%.2f kW"%card.kw
	var text:=aside.grow_individual(0,-9.,0,-(specs.size()*45.+86.))
	D.note(b,text,e.description,24,D.INK)
	var y:=aside.end.y-specs.size()*45.-46.
	for key in specs:
		D.rule(b,Vector2(aside.position.x,y-23.),aside.size.x)
		D.fit(b,Vector2(aside.position.x,y),key,22,aside.size.x*.36,D.NOTE)
		D.fit(b,Vector2(aside.end.x,y),specs[key],22,aside.size.x*.64,D.INK,b.strong,1.)
		y+=45.
	var turn:=Rect2(aside.position.x,aside.end.y-58.,aside.size.x,56.)
	rotate_controls(b,turn)

static func bill(b,r:Rect2,cost:Dictionary,stock:Dictionary,unlimited:bool)->void:
	D.rule(b,r.position,r.size.x,D.INK,2.6)
	var p:=r.position+Vector2.DOWN*32.
	b.copy(p,"Materials",31,D.INK,D.TITLE)
	if b.page=="build":
		var note:="← →   Choose part    A   Recipe" if b.inputs.pad else "Select a part to open Craft"
		D.fit(b,p+Vector2(183,0),note,22,r.size.x-335.,D.NOTE,b.strong)
	b.copy(Vector2(r.end.x,p.y),"Unlimited" if unlimited else "Have / Need",22,D.NOTE,null,1.)
	var cols:=2 if cost.size()>1 else 1
	var rows:=ceili(cost.size()/float(cols))
	var gap:=28.
	var width:=(r.size.x-gap*(cols-1))/cols
	var step:=(r.size.y-58.)/maxi(1,rows)
	for i in cost.size():
		var key:String=cost.keys()[i]
		var required:int=cost[key]
		var held:int=stock.get(key,0)
		var enough:bool=held>=required or unlimited
		var ink:=D.GREEN if enough else D.RED
		var pos:=r.position+Vector2((width+gap)*(i/rows),58.+(i%rows)*step)
		var cell:=Rect2(pos.x,pos.y,width,step)
		b.area(cell,"cost/"+key)
		if b.hovered=="cost/"+key or b.context.get("cost_item","")==key:
			b.draw_rect(cell,D.LIGHT)
			b.draw_rect(cell.grow(-2.),D.INK,false,2.)
		D.rule(b,pos,width,D.RULE,1.)
		var side:=minf(60.,step-3.)
		var y:=pos.y+step*.5
		D.Parts.draw(b,key,Rect2(pos.x,y-side*.5,side,side))
		var amount:=str(required) if unlimited else "%d / %d"%[held,required]
		var space:=minf(width*.36,maxf(39. if unlimited else 68.,b.measure(amount,25,D.TITLE)+11.))
		var x:=pos.x+side+12.
		var clickable:bool=b.page=="build" and not enough
		var extra:=108. if clickable else 28.
		D.fit(b,Vector2(x,y),b.w.item(key),23,pos.x+width-space-extra-5.-x,D.INK)
		D.fit(b,Vector2(pos.x+width-extra,y),amount,25,space,ink,D.TITLE,1.)
		if enough:D.Marks.draw(b,"check",Rect2(pos.x+width-21.,y-11.,22.,22.),ink)
		elif clickable:
			var button:=Rect2(pos.x+width-98.,pos.y+3.,98.,step-6.)
			var highlight:bool=b.hovered=="cost/"+key or b.context.get("cost_item","")==key
			b.draw_rect(button,Color("ff995b") if highlight else D.DARK)
			var colour:=D.INK if highlight else D.LIGHT
			b.copy(button.get_center()-Vector2(7,0),"Recipe",20,colour,b.strong,.5)
			b.chevron(Vector2(button.end.x-13.,y),Vector2.RIGHT,4.,colour,2.)
		else:b.draw_rect(Rect2(pos.x+width-16.,y-3.,13.,6.),ink)

static func rotate_controls(b,r:Rect2)->void:
	for i in 2:
		var left:bool=i==0
		var id:="turn_left" if left else "turn_right"
		var box:=Rect2(r.position.x if left else r.end.x-55.,r.position.y,55.,r.size.y)
		b.area(box,id)
		b.draw_rect(box,D.LIGHT if b.hovered==id else D.FAINT)
		b.chevron(box.get_center(),Vector2.LEFT if left else Vector2.RIGHT,8.,D.INK,3.)
	var label:="LT  Rotate  RT" if b.inputs.pad else "Z  Rotate  R"
	if b.measure(label,19,b.strong)>r.size.x-118.:label="Rotate"
	D.fit(b,r.get_center(),label,20,r.size.x-118.,D.INK,b.strong,.5)

static func model_diagram(b,r:Rect2,key:String)->bool:
	var image:Texture2D=b.thumbnail(key)
	if not image:
		D.Prints.draw(b,key,r.grow(-22.))
		return false
	var view=b.showroom
	var rect:Rect2=view.projected
	var box:AABB=b.w.works.box({"kind":key,"pos":Vector3.ZERO,"yaw":0})
	box.position.y=minf(box.position.y,view.base_y)
	var side:Vector3=view.camera.basis.z
	var corner:=Vector3(box.end.x if side.x>0 else box.position.x,box.position.y,box.end.z if side.z>0 else box.position.z)
	var edge:=Vector3(box.position.x if side.x>0 else box.end.x,box.position.y,box.position.z if side.z>0 else box.end.z)
	var points:=PackedVector2Array()
	for p in [corner,Vector3(edge.x,edge.y,corner.z),edge,Vector3(corner.x,edge.y,edge.z)]:
		var sample:Vector2=view.on_sheet(p)
		rect=rect.expand(sample)
		points.append(sample)
	var inner:=r.grow_individual(-52.,-3.,-52.,-61.)
	var scale:=minf(inner.size.x/maxf(1.,rect.size.x),inner.size.y/maxf(1.,rect.size.y))
	var origin:=inner.get_center()-rect.get_center()*scale
	points=Transform2D(0.,Vector2.ONE*scale,0.,origin)*points
	b.draw_colored_polygon(points,Color("202a3118"))
	# The front edges belong to the mounting plane, even on an open truss.
	for i in 4:b.line(points[i],points[(i+1)%4],D.RULE,1.35)
	b.draw_texture_rect(image,Rect2(origin,Vector2(image.get_size())*scale),false)
	_measure(b,points[0],points[1],box.size.x)
	_measure(b,points[0],points[3],box.size.z)
	return points[0].distance_to(points[1])>=94. and points[0].distance_to(points[3])>=94.

static func _measure(b,a:Vector2,c:Vector2,value:float)->void:
	if a.distance_to(c)<94.:return
	var d:=a.direction_to(c)
	var n:=d.orthogonal()
	if n.y<0:n=-n
	var p:=a+n*34.
	var q:=c+n*34.
	b.line(a+n*6.,p+n*10.,D.NOTE,1.5)
	b.line(c+n*6.,q+n*10.,D.NOTE,1.5)
	b.line(p,q,D.NOTE,1.5)
	for end in [p,q]:
		b.line(end-(d+n)*5.,end+(d+n)*5.,D.INK,2.5)
	var text:="%.1f m"%value
	var extent:=Vector2(b.measure(text,20,b.strong)+10.,27.)
	var at:=p.lerp(q,.5)
	b.draw_rect(Rect2(at-extent*.5,extent),D.PAPER)
	b.copy(at,text,20,D.NOTE,b.strong,.5)
