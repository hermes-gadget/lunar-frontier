extends RefCounted
## A measured sketch of this actual cabin. Draw fixtures and all service
## marks in deck space so a rotated module reads like its build plan.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Editions:=preload("res://scripts/frontier/hab/editions.gd")
const Cabin:=preload("res://scripts/frontier/hab/cabin.gd")
const Crew:=preload("res://scripts/crew/crew_art.gd")
const PINE:=Color("23675e")

static func draw(b,r:Rect2,e:Dictionary)->void:
	var data:Dictionary=e.details
	var h=b.w.hab
	var module:Dictionary=h.pieces.get(data.room,{})
	var plan:bool=module.get("kind","") in ["room","control","concourse","portico"]
	var info:Dictionary=h.inspect(data.item if data.item else data.room)
	var active:bool=info.get("commissioned",false)
	var header:String="Cabin   /   "+b.w.works.site_name(data.room) if not module.is_empty() else "Habitat equipment"
	var status:="Online" if active else "Standby"
	if data.item in h.fittings.blocked:
		status="Blocked"
		active=false
	if data.room_op in ["light","print"]:status="Cabin finish"
	D.heading(b,r,header,e.name,status,D.GREEN if active else D.RED)
	var body:=r.grow_individual(0,-141.,0.,0.)
	var picture:=Rect2(body.position,Vector2(body.size.x*.525,minf(body.size.y*.694,body.size.x*.54)))
	var at:=Vector2(picture.end.x+30.,picture.position.y)
	var width:=body.end.x-at.x
	var item:=Rect2(at,Vector2(width,picture.size.y))
	if data.room_op=="print":
		proof(b,picture,data.edition)
		_editions(b,item,data)
	else:
		if plan:_plan(b,picture,module,data)
		else:D.Prints.draw(b,data.kind,picture.grow(-17.))
		_detail(b,item,data,info,plan)
	var line:=Vector2(body.position.x,picture.end.y+14.)
	D.rule(b,line,body.size.x,D.INK,2.)
	var notes:=Rect2(line+Vector2.DOWN*16.,Vector2(body.size.x,body.end.y-line.y-16.))
	D.note(b,notes,e.description,25,D.INK)

static func proof(b,r:Rect2,index:int)->void:
	var px:=minf((r.size.y-13.)/397.,(r.size.x-26.)/300.)
	var start:=r.get_center()-Vector2(150.,198.5)*px
	var frame:=Rect2(start,Vector2(300.,397.)*px)
	b.draw_rect(Rect2(frame.position+Vector2(1.,2.),frame.size+Vector2.ONE*8.),Color("233e4831"))
	b.draw_rect(frame.grow(4.),Editions.NAVY)
	for block in Editions.shapes(index):
		var poly:=PackedVector2Array()
		for point in block[1]:poly.append(start+point*px)
		b.draw_colored_polygon(poly,block[0])
	D.fit(b,start+Vector2(18.,60.)*px,Editions.TITLES[index].to_upper(),roundi(52.*px),264.*px,Editions.NAVY,D.TITLE)
	D.fit(b,start+Vector2(66.,376.)*px,"%02d    /    "%index+Editions.NOTES[index],roundi(17.*px),216.*px,Editions.NAVY,b.strong,0.,13)

static func _editions(b,r:Rect2,data:Dictionary)->void:
	var keys:=Editions.available(b.w)
	var p:=r.position+Vector2.DOWN*24.
	var fleet:bool=data.edition>=Editions.FLEET
	var survey:bool=not fleet and data.edition>=Editions.SERIES
	var first:=Editions.FLEET if fleet else Editions.SERIES if survey else 0
	var count:=Editions.TITLES.size()-first if fleet else Editions.MILESTONES.size() if survey else Editions.SERIES
	var spacing:=(r.size.y-98.)/count
	D.fit(b,p,"Service prints" if fleet else "Survey prints" if survey else "Cabin prints",36,r.size.x,D.INK,D.TITLE)
	D.rule(b,p+Vector2.DOWN*28.,r.size.x,D.INK,2.)
	var on_wall:int=b.w.hab.state[data.room].get("edition",0)
	for row in count:
		var i:=first+row
		var here:bool=i==on_wall
		var active:=keys.has(i)
		var y:=p.y+28.+spacing*(row+.5)
		if here:b.draw_rect(Rect2(p.x,y-12.,8.,24.),D.ORANGE)
		var ink:=PINE if here else D.INK if active else D.NOTE
		var ref:="—" if not i else "%02d"%i
		b.copy(Vector2(p.x+16.,y),ref,19,ink,b.strong)
		var title:String=Editions.TITLES[i]
		if not active:
			if i==Editions.YARD:title="Six surface deliveries"
			elif fleet:title=Editions.Trials.JOBS[row].name
			elif survey:title="First log" if row==0 else "%d logs"%Editions.MILESTONES[row]
			else:title=["","","","First arrival","First harvest","First flight"][i]
		D.fit(b,Vector2(p.x+66.,y),title,23,r.size.x-70.,ink,D.TITLE if active else null)
		D.rule(b,Vector2(p.x,y+spacing*.5),r.size.x)
	var footer:="Proof   /   "+str(data.stat)
	if survey:footer="Records   /   %d of %d"%[b.w.ops.collection.notes.size(),Editions.MILESTONES.back()]
	D.fit(b,Vector2(p.x,r.end.y-13.),footer,20,r.size.x,D.NOTE,b.strong)

static func _detail(b,r:Rect2,data:Dictionary,info:Dictionary,plan:bool)->void:
	var p:=r.position+Vector2.DOWN*28.
	var w:=r.size.x
	var state:Dictionary=b.w.hab.state.get(data.room,{})
	D.fit(b,p,data.stat,48,w,D.INK,D.TITLE)
	D.fit(b,p+Vector2.DOWN*47.,data.caption,23,w,PINE,b.strong)
	D.rule(b,p+Vector2.DOWN*74.,w,D.INK,2.)
	var area:=r.grow_individual(0.,-111.,0.,0.)
	if data.room_op=="light":
		for k in Cabin.LIGHTS.size():
			var row:=area.size.y/4.
			var at:=area.position+Vector2.DOWN*row*(k+.5)
			b.draw_circle(at+Vector2.RIGHT*22.,18.,D.INK)
			b.draw_circle(at+Vector2.RIGHT*22.,13.,Cabin.HUES[k])
			var chosen:bool=state.get("lighting",0)==k
			D.fit(b,at+Vector2.RIGHT*58.,Cabin.LIGHTS[k],24,w-60.,PINE if chosen else D.NOTE,D.TITLE if chosen else null)
		return
	if data.room_op=="floor":
		var lines:=[
			["Pressure","%.0f%%"%(100.*info.pressure)],
			["Oxygen","%.1f%%"%(100.*info.oxygen)],
			["Cabin","%.1f °C"%info.temperature],
			["Room","%.0f m³"%info.volume],
			["Connected","%.0f m³"%info.circuit_volume],
			["Circuit","%.2f kW"%info.kw]
		]
		var row:=area.size.y/lines.size()
		for k in lines.size():
			var at:=area.position+Vector2.DOWN*row*(k+.5)
			D.fit(b,at,lines[k][0],22,w*.45,D.NOTE,b.strong)
			D.fit(b,at+Vector2.RIGHT*w,lines[k][1],mini(26,maxi(20,int(row*.77))),w*.54,D.INK,D.TITLE,1.)
			D.rule(b,at+Vector2.DOWN*row*.5,w)
		return
	if data.has("growth"):
		var n:int=roundi(data.growth*100.)
		D.fit(b,area.position+Vector2.DOWN*23.,"Growth   /   %d%%"%n,22,w,D.NOTE,b.strong)
		for k in 20:
			var at:=area.position+Vector2(k*w/20.,47.)
			b.draw_rect(Rect2(at,Vector2(w/20.-3.,21.)),PINE if n>=5*(k+1) else D.RULE)
		area=area.grow_individual(0.,-82.,0.,0.)
	if plan:D.Prints.draw(b,data.kind,area)
	else:
		var line:="%.0f%% air    /    %.1f °C"%[100.*info.get("pressure",0.),info.get("temperature",0.)]
		D.fit(b,area.get_center()-Vector2.RIGHT*w*.5,line,24,w,D.INK,b.strong)

static func _flat(v:Vector3)->Vector2:
	return Vector2(v.x,v.z)

static func _plan(b,r:Rect2,room:Dictionary,data:Dictionary)->void:
	var h=b.w.hab
	var unit:=minf(r.size.x-17.,r.size.y-51.)/8.
	var center:=r.get_center()-Vector2.DOWN*16.
	var side:=4.*unit
	var outline:=Rect2(center-Vector2.ONE*side,Vector2.ONE*side*2.)
	b.draw_rect(outline,D.LIGHT)
	for i in range(-3,4):
		var d:=i*unit
		b.draw_line(center+Vector2(d,-side),center+Vector2(d,side),D.RULE if not i else D.FAINT,1.6)
		b.draw_line(center+Vector2(-side,d),center+Vector2(side,d),D.RULE if not i else D.FAINT,1.6)
	b.draw_rect(outline,D.INK,false,5.)
	b.draw_rect(outline.grow(-7.),D.NOTE,false,1.5)
	for door in h.sockets(room):
		var dir:=_flat(h.turn(door.dir,-room.yaw))
		var axis:=dir.orthogonal()*unit
		var mid:=center+dir*side
		var linked:bool=h.links.get(room.id,{}).has(door.slot)
		b.draw_line(mid-axis,mid+axis,D.LIGHT,18.)
		var ink:=PINE if linked else D.STEEL
		for sign:float in [-1.,1.]:
			var end:=mid+axis*sign
			b.draw_line(end-dir*10.,end+dir*6.,ink,4.)
			b.draw_line(end-dir*6.,end-axis*sign*.75-dir*6.,ink,3.)
		if linked:b.draw_circle(mid,6.,ink)
		else:b.draw_line(mid-axis,mid+axis,ink,4.)
	if room.kind=="control":
		for x in [-1.15,1.15]:
			_fixture(b,center+Vector2(x,-2.31)*unit,Vector2.ONE*unit*1.91,"control",D.STEEL,0)
	for id in h.fixtures.get(room.id,[]):
		var obj:Dictionary=h.pieces[id]
		var offset:=_flat(h.turn(obj.pos-room.pos,-room.yaw))
		var size:=_flat(h.catalog[obj.kind].size)
		var ink:=D.RED if h.fittings.blocked.has(id) else D.ORANGE if id==data.item else PINE if obj.kind in ["plant","greenhouse"] else D.NOTE
		_fixture(b,center+offset*unit,size*unit,obj.kind,ink,obj.yaw-room.yaw)
		if id==data.item:
			for point in h.fittings._marks.get(id,[]):
				var foot:=center+_flat(h.turn(point-room.pos,-room.yaw))*unit
				b.draw_circle(foot,5.5,D.ORANGE,false,2.4,true)
	var positions:Array=b.w.crew.positions()
	for i in positions.size():
		if h.zone_at(positions[i])!=room.id:continue
		var mark:=center+_flat(h.turn(positions[i]-room.pos,-room.yaw))*unit
		var tint:Color=Crew.PROFILES.values()[i][1]
		b.draw_circle(mark,12.,D.LIGHT,true,-1.,true)
		b.draw_circle(mark,10.,D.INK,true,-1.,true)
		b.draw_circle(mark,6.,tint,true,-1.,true)
	var actor=b.w.actor
	var pilot:bool=h.zone_at(actor.position)==room.id
	if pilot:
		var foot:=center+_flat(h.turn(actor.position-room.pos,-room.yaw))*unit
		var nose:=_flat(h.turn(Vector3.FORWARD.rotated(Vector3.UP,actor.yaw),-room.yaw))
		var flank:=nose.orthogonal()
		for tint in [D.LIGHT,D.RED]:
			var m:=1.29 if tint==D.LIGHT else 1.
			b.draw_colored_polygon(PackedVector2Array([foot+nose*18.*m,foot+(flank*12.-nose*12.)*m,foot-nose*7.*m,foot+(-flank*12.-nose*12.)*m]),tint)
	var caption:="1 m grid    /    ○  clear approach" if h.fittings._marks.has(data.item) else "8 × 8 m    /    1 m grid"
	D.fit(b,Vector2(r.get_center().x,r.end.y-7.),caption,20,r.size.x,D.NOTE,b.strong,.5)

static func _fixture(b,at:Vector2,size:Vector2,kind:String,ink:Color,yaw:int)->void:
	var across:=Vector2.RIGHT.rotated(-yaw*PI*.5)
	var down:=Vector2.DOWN.rotated(-yaw*PI*.5)
	var half:=size*.5-Vector2.ONE*1.45
	var x:=across*half.x
	var z:=down*half.y
	b.draw_colored_polygon(PackedVector2Array([at-x-z,at+x-z,at+x+z,at-x+z]),ink)
	var pale:=D.LIGHT
	match kind:
		"lamp","plant":
			b.draw_circle(at,half.x*.64,pale,false,1.7,true)
		"mess":
			for s in [-1.,1.]:
				b.draw_line(at-x*.91+z*.56*s,at+x*.91+z*.56*s,pale,2.1)
				b.draw_circle(at+x*.45*s,half.y*.27,pale,false,1.9,true)
		"greenhouse":
			for i in [-1.,0.,1.]:b.draw_circle(at+x*.58*i,half.y*.43,pale)
		"clinic","bunk":
			b.draw_line(at+x*.49-z*.78,at+x*.49+z*.78,pale,2.4)
			if kind=="clinic":
				b.draw_line(at-x*.47,at+x*.05,pale,4.)
				b.draw_line(at-x*.21-z*.56,at-x*.21+z*.56,pale,4.)
		"recreation","chair":
			b.draw_line(at-x*.91+z*.55,at+x*.91+z*.55,pale,2.1)
			if kind=="recreation":b.draw_line(at-z*.9,at+z*.55,pale,2.)
		_:
			b.draw_line(at-x*.87+z*.53,at+x*.87+z*.53,pale,2.4)
			b.draw_line(at-x*.72-z*.2,at-x*.1-z*.2,pale,3.)
