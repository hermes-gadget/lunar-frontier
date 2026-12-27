extends RefCounted
## Saved plans and the in-progress selection use one top view. Positions
## are relative to the first piece. Record and salvage stay in Works.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Sheet:=preload("res://scripts/frontier/ui/assembly_sheet.gd")
const Design:=preload("res://scripts/frontier/ui/design_pages.gd")
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const WIRES:={"power":Color("a66608"),"belt":Color("16705a"),"pipe":Color("306992"),"lift":Color("146665")}

static func plane(p:Vector3)->Vector2:return Vector2(p.x,p.z)

static func _selection(w,ids:Array)->Dictionary:
	var plan:={"parts":[],"outside":[],"links":[],"paths":[],"ports":[]}
	if ids.is_empty() or not w.works.sites.has(ids[0]):return plan
	var origin:Vector3=w.works.sites[ids[0]].pos
	for id in ids:
		if not w.works.sites.has(id):return {}
		var piece:Dictionary=w.works.sites[id].duplicate()
		piece.pos-=origin
		plan.parts.append(piece)
	for link in w.net.links.values():
		var a:int=ids.find(link.a)
		var z:int=ids.find(link.b)
		if a<0 and z<0:continue
		if a>=0 and z>=0:
			var points:=PackedVector3Array()
			for point in link.path:points.append(point-origin)
			if points.size()>=2:plan.paths.append({"kind":link.kind,"points":points})
			plan.links.append(link)
		else:
			var out:bool=a>=0
			var pin:Vector3=w.net.port(link.a if out else link.b,link.kind,out)
			plan.outside.append({"kind":link.kind,"out":out,"part":maxi(a,z)})
			plan.ports.append({"kind":link.kind,"out":out,"pos":pin-origin})
	return plan

static func _layout(w,plan:Dictionary,drawing:Dictionary)->Dictionary:
	var boxes:=[]
	var footprint:AABB=w.works.box(plan.parts[0])
	var legend:={}
	for i in plan.parts.size():
		var p:Dictionary=plan.parts[i]
		var box:AABB=w.works.box(p)
		footprint=footprint.merge(box)
		if not legend.has(p.kind):legend[p.kind]={"qty":0,"index":legend.size()+1}
		legend[p.kind].qty+=1
		var level:float=p.pos.y
		if p.kind in w.hab.catalog and w.hab.shape(p) in ["floor","roof"]:level-=1000.
		boxes.append({"at":plane(box.position),"size":plane(box.size),"kind":p.kind,
			"num":legend[p.kind].index,"level":level,"machine":p.kind in w.net.cards})
	for path in drawing.paths:
		for point in path.points:footprint=footprint.expand(point)
	for socket in drawing.ports:footprint=footprint.expand(socket.pos)
	boxes.sort_custom(func(a,c):return a.level<c.level)
	return {"bounds":footprint,"boxes":boxes,"legend":legend}

static func _map(b,r:Rect2,parts:Dictionary,drawing:Dictionary,selected:int)->void:
	var bounds:AABB=parts.bounds
	var frame:=r.grow_individual(-43.,-21.,-43.,-28.)
	var step:=minf(frame.size.x/maxf(1.,bounds.size.x),frame.size.y/maxf(1.,bounds.size.z))
	var origin:=frame.get_center()-plane(bounds.get_center())*step
	var spacing:=step
	while spacing<22.:spacing*=2.
	while spacing>54.:spacing*=.5
	b.draw_rect(r,Color("dbe0d8"))
	var x:=r.position.x+fposmod(origin.x-r.position.x,spacing)
	while x<r.end.x:
		b.line(Vector2(x,r.position.y),Vector2(x,r.end.y),Color("c1cbc2"),1.)
		x+=spacing
	var z:=r.position.y+fposmod(origin.y-r.position.y,spacing)
	while z<r.end.y:
		D.rule(b,Vector2(r.position.x,z),r.size.x,Color("c1cbc2"),1.)
		z+=spacing
	var shape:Rect2
	for part in parts.boxes:
		shape=Rect2(origin+part.at*step,(part.size*step).max(Vector2.ONE*2.))
		b.draw_rect(shape,Color("aebfbb") if part.machine else Color("ccd0cb"))
		b.draw_rect(shape,D.INK,false,1.7)
		if minf(shape.size.x,shape.size.y)>50.:
			if part.machine and parts.boxes.size()<=24:D.Prints.draw(b,part.kind,shape.grow(-3.))
			var corner:=shape.position-Vector2(13.,12.)
			b.draw_rect(Rect2(corner,Vector2(32.,25.)),D.INK)
			b.copy(corner+Vector2(16.,12.),"%02d"%part.num,18,D.LIGHT,D.TITLE,.5)
	for path in drawing.paths:
		if path.points.is_empty():continue
		var previous:=origin+plane(path.points[0])*step
		var tint:Color=WIRES[path.kind]
		for j in range(1,path.points.size()):
			var next:=origin+plane(path.points[j])*step
			b.line(previous,next,D.LIGHT,7.)
			b.line(previous,next,tint,4.)
			if previous.distance_to(next)>28. and path.kind!="power":
				b.chevron(previous.lerp(next,.6),previous.direction_to(next),8.,tint,3.)
			previous=next
	for i in drawing.ports.size():
		var pin:Dictionary=drawing.ports[i]
		var end:=origin+plane(pin.pos)*step
		var hue:Color=WIRES[pin.kind]
		if i==selected:b.draw_circle(end,19.,D.RED,false,3.,true)
		b.draw_circle(end,10.,D.LIGHT,true,-1.,true)
		b.draw_circle(end,8.,hue,true,-1.,true)
		if pin.kind!="power" and not pin.out:b.draw_circle(end,4.,D.LIGHT,true,-1.,true)
	b.draw_circle(origin,13.,D.LIGHT,true,-1.,true)
	b.draw_circle(origin,10.,D.ORANGE,true,-1.,true)
	for d in [Vector2.UP,Vector2.RIGHT]:b.line(origin-d*6.,origin+d*6.,D.INK,2.)
	b.copy(r.position+Vector2(19.,27.),"N",18,D.INK,D.TITLE,.5)
	b.chevron(r.position+Vector2(19.,47.),Vector2.UP,7.,D.INK,2.5)
	for metres in [20,10,5,2,1]:
		var distance:float=step*metres
		if distance>r.size.x*.19:continue
		var p:=Vector2(r.position.x+14.,r.end.y-14.)
		b.line(p,p+Vector2.RIGHT*distance,D.INK,2.5)
		for i in 2:
			var point:=p+Vector2.RIGHT*distance*i
			b.line(point-Vector2.DOWN*5.,point+Vector2.DOWN*5.,D.INK,2.)
		b.copy(p+Vector2(distance+13.,0.),"%d m"%metres,18,D.INK,D.TITLE)
		break

static func _legend(b,r:Rect2,key:Dictionary,plan:Dictionary,selected:int,removing:=false)->void:
	var anchor:String=plan.parts.front().kind
	var p:=r.position+Vector2.DOWN*18.
	b.draw_circle(p+Vector2.RIGHT*9.,8.,D.ORANGE,true,-1.,true)
	D.fit(b,p+Vector2.RIGHT*31.,("Remove    /    " if removing else "Anchor    /    ")+b.w.works.cards[anchor].name,25,r.size.x-31.,D.RED if removing else D.INK,D.TITLE)
	p.y+=33.
	var outside:int=plan.outside.size()
	var hold:=minf(r.size.y*.42,59.+36.*outside) if outside else 0.
	var n:=mini(key.size(),maxi(1,floori((r.end.y-p.y-hold-30.)/67.)))
	var h:=minf(109.,(r.end.y-p.y-hold-30.)/n)
	for i in n:
		var name:String=key.keys()[i]
		var y:=p.y+h*.5
		var side:=minf(h-4.,r.size.x*.24)
		D.rule(b,p,r.size.x)
		b.copy(Vector2(p.x,y),"%02d"%key[name].index,21,D.NOTE,D.TITLE)
		D.Prints.draw(b,name,Rect2(p.x+32.,y-side*.5,side,side))
		var title:String=b.w.works.cards[name].name
		var label:=Vector2(p.x+side+42.,y)
		var width:=r.size.x-side-96.
		D.fit(b,label,title,25,width,D.INK,D.TITLE)
		b.copy(Vector2(r.end.x,y),"×%d"%key[name].qty,23,D.INK,D.TITLE,1.)
		p.y+=h
	if n<key.size():b.copy(p+Vector2.DOWN*16.,"+ %d other types"%(key.size()-n),20,D.NOTE)
	if not outside:return
	p.y=r.end.y-hold
	D.rule(b,p,r.size.x)
	b.copy(p+Vector2.DOWN*25.,("Disconnect %d" if removing else "Reconnect %d")%outside,25,D.RED if removing else D.INK,D.TITLE)
	var max_items:=mini(outside,maxi(1,floori((hold-51.)/36.)))
	var first:=clampi(selected-max_items+1,0,outside-max_items)
	for i in range(first,first+max_items):
		var line:Dictionary=plan.outside[i]
		var kind:String=line.kind
		var text:String=Design.LINK[kind][0]
		if kind!="power":text+="   /   "+("Out" if line.out else "In")
		var at:=p+Vector2(11.,66.+(i-first)*36.)
		if selected==i:b.draw_circle(at,14.,D.RED,false,2.,true)
		b.draw_circle(at,8.,WIRES[kind],true,-1.,true)
		if line.kind!="power" and not line.out:b.draw_circle(at,4.,D.PAPER,true,-1.,true)
		D.fit(b,at+Vector2.RIGHT*24.,text,21,r.size.x-37.,D.INK)

static func _drawing(b,r:Rect2,model:Dictionary,plan:Dictionary,drawing:Dictionary,selected:int,removing:bool)->void:
	var width:=floorf(r.size.x*.56)
	_map(b,Rect2(r.position,Vector2(width,r.size.y)),model,drawing,selected)
	_legend(b,r.grow_individual(-width-31.,0,0,0),model.legend,plan,selected,removing)

static func removal(b,r:Rect2,e:Dictionary,ids:Array)->void:
	if not e.has("_plan"):
		e._plan=_selection(b.w,ids)
		if not e._plan.get("parts",[]).is_empty():e._sheet=_layout(b.w,e._plan,e._plan)
	if e.has("_sheet"):_drawing(b,r,e._sheet,e._plan,e._plan,-1,true)

static func card(b,r:Rect2,e:Dictionary)->void:
	var w:Node=b.w
	var edit:bool=b.page=="selection"
	var archive:bool=b.page=="blueprints"
	var index:int=-1 if edit else int(e.id) if archive else b.context.index
	if not e.has("_plan"):
		e._plan=_selection(w,w.work.selection) if edit else w.works.templates[index]
	var plan:Dictionary=e._plan
	if plan.is_empty() or plan.parts.is_empty():
		D.heading(b,r,b.title,e.name)
		D.note(b,r.grow_individual(0,-155.,0,-96.),"Select an installed piece to set the anchor.",24,D.INK)
		D.actions(b,Rect2(r.position.x,r.end.y-63.,r.size.x,63.),e)
		return
	var drawing:Dictionary=plan if edit else w.works.drawing(index)
	if not e.has("_sheet"):e._sheet=_layout(w,plan,drawing)
	var model:Dictionary=e._sheet
	var size:Vector3=model.bounds.size
	var label:String=e.note if archive else b.title
	if archive and w.work.remote:label="Mast %03d    /    Depot stock within 22 m"%w.work.remote
	D.heading(b,r,label,e.name,"%.1f × %.1f m    /    %.1f m high"%[size.x,size.z,size.y])
	var bottom:=Rect2(r.position.x,r.end.y-63.,r.size.x,63.)
	var body:=r.grow_individual(0,-151.,0,-91. if e.verb else 0.)
	var missing:=false
	var space:=183.
	if archive:
		var id:int=w.work.remote
		var at:Vector3=w.works.sites[id].pos if id in w.works.sites else w.actor.position
		var stock:Dictionary=w.works.available(at,id)
		var cost:Dictionary=drawing.cost
		var need:=Supply.shortfall(cost,stock)
		missing=not w.unlimited and not need.is_empty()
		if cost.size()<=6:
			space=85.+ceili(cost.size()*.5)*57.
			Sheet.bill(b,body.grow_individual(0,-body.size.y+space-22.,0,0),cost,stock,w.unlimited)
		else:
			var text:="Missing here" if missing else "Materials"
			D.note(b,body.grow_individual(0,-body.size.y+space-21.,0,0),text+"\n"+w.goods(need if missing else cost))
	else:
		D.rule(b,Vector2(body.position.x,body.end.y-space),body.size.x)
		D.note(b,body.grow_individual(0,-body.size.y+space-24.,0,0),e.description,23,D.INK)
	var selected:=int(e.id.get_slice("/",1)) if e.id.begins_with("edge/") else -1
	var top:=body.grow_individual(0,0,0,-space-24.)
	_drawing(b,top,model,plan,drawing,selected,e.id=="delete")
	D.actions(b,bottom,e,archive,missing)
