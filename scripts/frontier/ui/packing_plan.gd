extends RefCounted
## Predict one departure from the real holds, using dispatch's packing rule.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Art:=preload("res://scripts/frontier/ui/studies.gd")
const Bill:=preload("res://scripts/frontier/industry/waybill.gd")
const Holds:=Bill.Holds

static func draw(b,r:Rect2,e:Dictionary)->void:
	var w=b.w
	var net=w.net
	var job:Dictionary=b.context.job
	var back:bool=b.tab==2 or e.id=="cycle/b"
	var origin:Dictionary=net.machines.get(job.b if back else job.a,{})
	var dest:Dictionary=net.machines.get(job.a if back else job.b,{})
	var key:String=e.id.get_slice("/",1) if e.id.begins_with("cap/") else ""
	D.heading(b,r,e.note,e.name,e.readout)
	var top:=r.position+Vector2.DOWN*140.
	if not origin or not dest:
		D.note(b,r.grow_individual(0,-154,0,0),"Build a powered hold within 22 m of each station. Each needs a different hold.\n\n"+e.description)
		return
	var box:bool=origin.kind=="cradle" or dest.kind=="cradle"
	var limit:Dictionary=job.returns if back else job.outgoing
	var due:Dictionary=net.incoming(dest.id)
	net.merge(due,net.freight_reserved(dest.id))
	var load:={}
	if box:load=origin.stock
	elif limit or not back:load=Bill.cargo(net.items,origin,dest,limit,{} if back else job.returns,due,32,9600.,192)
	var gap:=""
	if box and origin.kind!=dest.kind:gap="Pair a cradle with another cradle."
	elif box and dest.stock and not back:gap="Empty the receiving container before dispatch."
	elif not w.works.power(origin.id) or not w.works.power(dest.id):gap="Power both holds before dispatch."
	elif not load and back and not limit:gap="No return order. The train comes back empty."
	elif not load:gap="Check sending stock, incoming shipments and intake limits."
	var width:=r.size.x
	var h:=clampf(r.size.y*.29,140.,223.)
	var panel:=Rect2(top,Vector2(width,h))
	b.draw_rect(panel,D.DARK)
	var side:=panel.position+Vector2(27.,32.)
	var stamp:="Return" if back else "Outbound"
	D.fit(b,side,"%s    /    %03d → %03d"%[stamp,origin.id,dest.id],24,width*.47,D.PAPER,b.strong)
	var count:=Holds.used(net.items,load)
	var kg:=Holds.mass(net.items,load)
	D.fit(b,side+Vector2.DOWN*(h*.36),"%d / %d slots"%[count,16 if box else 32],36,width*.48,D.LIGHT,D.TITLE)
	D.fit(b,side+Vector2.DOWN*(h-65.),"%d units   ·   %.1f kg"%[net.total(load),kg],23,width*.48,D.SILVER,b.strong)
	var pitch:=minf((width*.43)/8.,(h-26.)/4.)
	var grid:=panel.end-Vector2(8.*pitch+24.,h*.5+2.*pitch)
	for i in (16 if box else 32):
		var cell:=Rect2(grid+Vector2(i%8,floori(i/8.))*pitch,Vector2.ONE*pitch).grow(-2.)
		b.draw_rect(cell,D.ORANGE if i<count else D.NOTE)
	top.y+=h+37.
	if gap!="":
		D.fit(b,top,gap,23,width,D.RED,b.strong)
		top.y+=49.
	if key!="":
		var span:=minf(r.end.y-top.y-46.,minf(width*.36,216.))
		if span>65.:
			Art.study(b,Rect2(top,Vector2.ONE*span),key)
			var x:=top+Vector2(span+29.,27.)
			var line:=minf(49.,span*.28)
			D.fit(b,x,"Trip limit     "+str(limit.get(key,0)),28,width-span-38.,D.INK,b.strong)
			D.fit(b,x+Vector2.DOWN*line,"At origin     "+str(origin.stock.get(key,0)),25,width-span-38.,D.NOTE)
			D.fit(b,x+Vector2.DOWN*line*2.,"Will load     "+str(load.get(key,0)),26,width-span-38.,D.GREEN,b.strong)
			top.y+=span+14.
	if top.y>r.end.y-38.:return
	var note:String=e.description
	if key!="":note="Load in selection order. An empty outbound list takes all available goods except return cargo."
	elif load and not e.id.begins_with("cycle/"):note="Next load    /    "+str(w.goods(load))+"\n\n"+note
	D.note(b,Rect2(top,Vector2(width,r.end.y-top.y)),note)
