extends RefCounted
## Plan view of the saved geometry. The first selected piece is its handle.
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const WIRES:={"power":Color("f0b456"),"belt":Color("69e9ce"),"pipe":Color("7dbfff"),"lift":Color("93edde")}

static func plane(p:Vector3)->Vector2:return Vector2(p.x,p.z)

static func layout(w,plan:Dictionary)->Dictionary:
	var boxes:=[]
	var footprint:AABB=w.works.box(plan.parts[0])
	for p in plan.parts:
		var box:AABB=w.works.box(p)
		footprint=footprint.merge(box)
		var group:int=1 if p.kind in w.net.cards else 0
		var level:float=p.pos.y
		if p.kind in w.hab.catalog and w.hab.shape(p) in ["floor","roof"]:level-=1000.
		boxes.append({"at":plane(box.position),"size":plane(box.size),"group":group,"level":level})
	for link in plan.links:
		for bend in link.via:footprint=footprint.expand(bend)
	boxes.sort_custom(func(a,c):return a.level<c.level)
	return {"bounds":footprint,"boxes":boxes}

static func draw_map(b,r:Rect2,drawing:Dictionary,sketch:Dictionary)->void:
	var bounds:AABB=sketch.bounds
	var step:=minf((r.size.x-76.)/maxf(1.,bounds.size.x),(r.size.y-50.)/maxf(1.,bounds.size.z))
	var start:=r.get_center()-plane(bounds.get_center())*step
	var spacing:=step
	while spacing<18.:spacing*=2.
	while spacing>50.:spacing*=.5
	b.draw_rect(r,Color("0a1c29"))
	var x:=r.position.x+fposmod(start.x-r.position.x,spacing)
	while x<r.end.x:
		b.line(Vector2(x,r.position.y),Vector2(x,r.end.y),Color("193544"),1.)
		x+=spacing
	var z:=r.position.y+fposmod(start.y-r.position.y,spacing)
	while z<r.end.y:
		b.line(Vector2(r.position.x,z),Vector2(r.end.x,z),Color("193544"),1.)
		z+=spacing
	for part in sketch.boxes:
		var shape:=Rect2(start+part.at*step,(part.size*step).max(Vector2.ONE*1.5))
		var tone:=Color("75afa7") if part.group else Color("82b1ce")
		b.draw_rect(shape,Color(tone,.35 if part.group else .18))
		b.draw_rect(shape,tone,false,1.5)
	for link in drawing.paths:
		var previous:=start+plane(link.points[0])*step
		var tint:Color=WIRES[link.kind]
		for j in range(1,link.points.size()):
			var next:=start+plane(link.points[j])*step
			b.line(previous,next,tint,2.5)
			if previous.distance_to(next)>28. and link.kind!="power":
				b.chevron(previous.lerp(next,.6),previous.direction_to(next),6.,tint,2.)
			previous=next
	b.draw_circle(start,13.,b.INK)
	b.draw_circle(start,10.,b.COPPER,false,2.)
	b.line(start-Vector2(6,0),start+Vector2(6,0),b.PAPER,2.)
	b.line(start-Vector2(0,6),start+Vector2(0,6),b.PAPER,2.)
	for socket in drawing.ports:
		var endpoint:=start+plane(socket.pos)*step
		var delta:=endpoint-start
		if delta.length_squared()<19.*19.:
			endpoint=start+19.*(Vector2.UP if delta.is_zero_approx() else delta.normalized())
			b.line(start.lerp(endpoint,.62),endpoint,WIRES[socket.kind],1.5)
		b.draw_circle(endpoint,7.,b.INK)
		b.draw_circle(endpoint,5.,WIRES[socket.kind])
		if socket.kind!="power" and not socket.out:b.draw_circle(endpoint,2.5,b.INK)
	b.copy(r.position+Vector2(20,25),"N",16,b.SUB,b.SMALL,.5)
	b.chevron(r.position+Vector2(20,45),Vector2.UP,6.,b.SUB,2.)

static func card(b,rect:Rect2,entry:Dictionary)->void:
	var w:Node=b.w
	var index:=int(entry.id)
	var plan:Dictionary=w.works.templates[index]
	var q:=layout(w,plan)
	var size:Vector3=q.bounds.size
	var origin:=rect.position+Vector2(30,33)
	var width:=rect.size.x-60.
	b.clipped(origin,entry.name,29,width,b.PAPER,b.strong)
	b.clipped(origin+Vector2(0,41),entry.note+"   ·   %.1f × %.1f m   ·   %.1f m high"%[size.x,size.z,size.y],19,width,b.SUB)
	var bottom:=rect.end.y-83.
	var screen:=Rect2(origin+Vector2(0,74),Vector2(width,bottom-origin.y-249.))
	draw_map(b,screen,w.works.drawing(index),q)
	var handle:String=plan.parts[0].get("label",w.works.cards[plan.parts[0].kind].name)
	b.clipped(Vector2(origin.x,screen.end.y+22),"Anchor    /    "+handle,19,width-180.,b.TEXT)
	b.copy(Vector2(origin.x+width,screen.end.y+22),"%d EXTERNAL"%plan.outside.size(),17,b.WARN if plan.outside else b.SUB,b.SMALL,1.)
	var remote:int=w.work.remote
	var at:Vector3=w.works.sites[remote].pos if remote in w.works.sites else w.actor.position
	var quote:Dictionary=w.works.template_bill(index)
	var local:Dictionary=w.works.available(at,remote)
	var missing:=Supply.shortfall(quote,local)
	var available:bool=w.unlimited or missing.is_empty()
	var label:="REQUIRED    /    READY" if available else "MISSING AT SITE    /    %d MATERIAL%s"%[missing.size(),"" if missing.size()==1 else "S"]
	b.copy(Vector2(origin.x,screen.end.y+63),label,17,b.OKAY if available else b.WARN,b.SMALL)
	var lines:PackedStringArray=b.wrap_text(w.goods(quote if available else missing),19,width)
	for i in mini(2,lines.size()):
		var text:String=lines[i]+("  …" if i==1 and lines.size()>2 else "")
		b.clipped(Vector2(origin.x,screen.end.y+94+i*25),text,19,width,b.TEXT)
	var bw:=(width-24.)/3.
	b.action_button(Rect2(origin.x,bottom,bw,56),entry.verb,"apply",true)
	b.action_button(Rect2(origin.x+bw+12.,bottom,bw,56),"RS   Plan" if w.controls.pad else "P   Plan","design_plan")
	b.action_button(Rect2(origin.x+2.*(bw+12.),bottom,bw,56),entry.aux,"aux")
