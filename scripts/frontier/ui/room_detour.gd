extends RefCounted
## Local plan, north up like the field map. Draw the quote, never a second
## routing calculation. A remote terminal can be kilometres off this sheet.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const OLD:=Color("ffad77")
const NEW:=Color("87e5d1")
const SHELL:=Color("728b91")

static func _xz(p:Vector3)->Vector2:
	return Vector2(p.x,p.z)

static func footprint(room:AABB)->Rect2:
	return Rect2(_xz(room.position),_xz(room.size))

static func project(r:Rect2,room:Rect2)->Transform2D:
	var margin:=maxf(3.,room.size[room.size.max_axis_index()]*.32)
	var fit:=room.grow(margin)
	var scale:=minf(r.size.x/fit.size.x,r.size.y/fit.size.y)
	return Transform2D(0.,Vector2.ONE*scale,0.,r.get_center()-room.get_center()*scale)

# Enter and leave the crop in source order, including lines whose endpoints
# both lie off the sheet. Vertical lift sections have no plan length.
static func clipped(r:Rect2,a:Vector2,end:Vector2)->PackedVector2Array:
	var delta:=end-a
	var enter:=0.
	var leave:=1.
	for axis in 2:
		if absf(delta[axis])<.00001:
			if a[axis]<r.position[axis] or a[axis]>r.end[axis]:return PackedVector2Array()
			continue
		var u:float=(r.position[axis]-a[axis])/delta[axis]
		var v:float=(r.end[axis]-a[axis])/delta[axis]
		enter=maxf(enter,minf(u,v))
		leave=minf(leave,maxf(u,v))
	if leave<=enter or (leave-enter)*delta.length()<.05:return PackedVector2Array()
	return PackedVector2Array([a+delta*enter,a+delta*leave])

static func _trace(b,crop:Rect2,projection:Transform2D,path:PackedVector3Array,planned:bool)->void:
	var arrow:=PackedVector2Array()
	var best:=0.
	for i in range(1,path.size()):
		var part:=clipped(crop,projection*_xz(path[i-1]),projection*_xz(path[i]))
		if part.is_empty():continue
		var a:=part[0]
		var z:=part[1]
		if not planned:
			b.draw_dashed_line(a,z,OLD,5.,12.,true,true)
			continue
		b.draw_line(a,z,D.DARK,11.,true)
		b.draw_line(a,z,NEW,6.,true)
		var span:=a.distance_to(z)
		if span>best:
			best=span
			arrow=part
	if not planned:return
	for point:Vector3 in path:
		var at:=projection*_xz(point)
		if crop.grow(-8.).has_point(at):
			b.draw_circle(at,7.5,D.DARK,true,-1.,true)
			b.draw_circle(at,6.,NEW,false,3.,true)
	if best>65.:
		var at:=arrow[0].lerp(arrow[1],.54)
		if crop.grow(-13.).has_point(at):
			b.chevron(at,arrow[0].direction_to(arrow[1]),10.,NEW,4.)

static func _plan(b,r:Rect2,receipt:Dictionary)->void:
	var room:=footprint(receipt.room)
	var projection:=project(r,room)
	var bay:Rect2=projection*room
	b.draw_rect(r,D.DARK)
	var step:=projection.x.x*2.
	for axis in 2:
		var axis_vector:=Vector2.RIGHT if axis==0 else Vector2.DOWN
		var length:=r.size[1-axis]
		var along:=r.get_center()[axis]
		along-=floorf((along-r.position[axis])/step)*step
		while along<r.end[axis]:
			var start:=r.position
			start[axis]=along
			b.draw_line(start,start+axis_vector.orthogonal().abs()*length,D.LIFT,1.6)
			along+=step
	b.draw_rect(bay,Color("394f56"))
	b.draw_rect(bay,SHELL,false,2.5)
	for x:float in [bay.position.x,bay.end.x]:
		for y:float in [bay.position.y,bay.end.y]:
			b.draw_rect(Rect2(x-4.,y-4.,8.,8.),D.LIGHT)
	_trace(b,r.grow(-5.),projection,receipt.original,false)
	_trace(b,r.grow(-5.),projection,receipt.path,true)

static func draw(b,r:Rect2,e:Dictionary)->void:
	var data:Dictionary=e.details
	var bay:=footprint(data.bypass.room)
	var stamp:="Review" if e.verb!="Confirm" else "Confirm route"
	if data.missing:stamp="Missing parts"
	D.heading(b,r,e.note,e.name,stamp,D.RED if data.missing else D.GREEN)
	var area:=r.grow_individual(0.,-134.,0.,0.)
	var side:=minf(area.size.x*.49,area.size.y*.68)
	var plan:=Rect2(area.position,Vector2(side,side))
	_plan(b,plan,data.bypass)
	var x:=plan.end.x+28.
	var y:=plan.position.y
	var width:=r.end.x-x
	var line:=side/6.
	D.fit(b,Vector2(x,y+line*.45),"Room   ·   %.1f × %.1f m"%[bay.size.x,bay.size.y],25,width,D.INK,b.strong)
	D.rule(b,Vector2(x,y+line),width)
	for i in 2:
		var a:=Vector2(x,y+(1.66+i*1.19)*line)
		var end:=a+Vector2.RIGHT*57.
		if i==0:b.draw_dashed_line(a,end,D.RED,5.,11.)
		else:
			b.draw_line(a,end,D.GREEN,5.)
			b.chevron(a.lerp(end,.57),Vector2.RIGHT,8.,D.GREEN,3.)
		var label:="Installed" if i==0 else "Proposed"
		var distance:float=data.before if i==0 else data.after
		D.fit(b,end+Vector2.RIGHT*16.,label+"   ·   %.1f m"%distance,25,width-73.,D.INK,b.strong)
	D.rule(b,Vector2(x,y+3.54*line),width)
	D.fit(b,Vector2(x,y+4.18*line),"North up   ·   2 m grid",22,width,D.NOTE,b.strong)
	D.fit(b,Vector2(x,y+5.32*line),data.transit,24,width,D.INK,b.strong)
	var notes:=area.grow_individual(0.,-side-24.,0.,0.)
	D.rule(b,notes.position,notes.size.x)
	notes=notes.grow_individual(0.,-17.,0.,0.)
	D.note(b,notes,data.bill+"\nCargo stays on the line. Place the room separately.",24,D.INK)
