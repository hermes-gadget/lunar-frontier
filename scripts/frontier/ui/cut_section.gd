extends RefCounted
## The sections are dimensioned diagrams of the selected cutter, independent
## of the site. The visor reports the actual volume at the contact point.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Design:=preload("res://scripts/frontier/ui/design_pages.gd")

static func _measure(b,a:Vector2,z:Vector2,label:String,accent:=false)->void:
	var ink:=D.RED if accent else D.NOTE
	var dir:=a.direction_to(z)
	var end:=dir.orthogonal()*10.
	b.line(a,z,ink,1.8)
	b.line(a-end,a+end,ink,2.)
	b.line(z-end,z+end,ink,2.)
	var p:=a.lerp(z,.5)
	var size:=Vector2(b.measure(label,26,D.TITLE)+16.,31.)
	b.draw_rect(Rect2(p-size*.5,size),D.PAPER)
	b.copy(p,label,26,ink,D.TITLE,.5)

static func _tabs(b,r:Rect2,values:Dictionary,selected:String,interactive:=true)->void:
	var w:=(r.size.x+6.)/values.size()
	for i in values.size():
		var id:String=values.keys()[i]
		var slot:=Rect2(r.position.x+i*w,r.end.y-94.,w-6.,94.)
		var active:bool=interactive and id==selected
		if interactive:
			b.area(slot,"tool/"+id)
			if b.hovered=="tool/"+id or active:b.draw_rect(slot,D.LIGHT if not active else D.FAINT)
		D.rule(b,slot.position,slot.size.x,D.ORANGE if active else D.RULE,4. if active else 1.5)
		var p:=slot.get_center()
		var label:String=Design.NAMES.get(id,id)
		D.fit(b,p-Vector2.DOWN*16.,label,21,w-18.,D.NOTE,null,.5)
		D.fit(b,p+Vector2.DOWN*17.,values[id],28,w-18.,D.RED if active else D.INK,D.TITLE,.5)

static func _hatched(b,shape:PackedVector2Array,colour:Color)->void:
	b.draw_colored_polygon(shape,Color(colour,.2))
	var left:float=INF
	var right:float=-INF
	var bottom:float=-INF
	for p in shape:
		left=minf(left,p.x)
		right=maxf(right,p.x)
		bottom=maxf(bottom,p.y)
	var start:=left
	while start<right+750.:
		var origin:=Vector2(start,bottom+1.)
		var path:=PackedVector2Array([origin,origin-Vector2(760.,760.)])
		for clipped in Geometry2D.intersect_polyline_with_polygon(path,shape):
			if clipped.size()>1:b.draw_polyline(clipped,Color(colour,.76),1.9,true)
		start+=16.

static func _round(b,p:Vector2,radius:float,fill:bool)->void:
	var arc:=PackedVector2Array()
	for i in 55:
		var unit:=Vector2.from_angle(PI*i/54.)
		arc.append(p+Vector2(unit.x,-unit.y if fill else unit.y)*radius)
	var tone:=D.GREEN if fill else D.RED
	_hatched(b,arc,tone)
	b.draw_polyline(arc,tone,3.,true)
	b.draw_arc(p,radius,0.,TAU,96,D.NOTE,1.3,true)
	b.draw_circle(p,6.,D.ORANGE,true,-1.,true)

static func excavation(b,r:Rect2,mode:String,key:String)->void:
	var kit=b.w.work
	var controls:bool=b.page=="tools"
	var round_cut:=mode in ["dig","fill"]
	var fill:=mode=="fill"
	var dims:Vector3=kit.size_m if controls else Vector3.ONE*2. if round_cut else Vector3(6.,5.,8.)
	var slope:float=kit.slope if controls and mode=="tunnel" else 0.
	var values:={"width":"%.1f m"%dims.x}
	if not round_cut:
		values["height"]="%.1f m"%dims.y
		values["length"]="%.1f m"%dims.z
	if mode=="tunnel":values.grade="%+.0f%%"%(slope*100.)
	var board:=r.grow_individual(0,0,0,-131.)
	var plot:=board.grow_individual(0,-33.,0,-152.)
	var center:=plot.get_center()
	var bottom:=plot.end.y
	var scale:=minf(plot.size.x*.63/dims.z,plot.size.y/(dims.y+absf(slope)*dims.z))
	var half:=dims.z*scale*.5
	var rise:=dims.y*scale*.5
	var climb:=dims.z*slope*scale*.5
	var terrain_y:=center.y if mode!="tunnel" else center.y-rise-absf(climb)-12.
	var bed:=PackedVector2Array()
	for i in 61:
		var t:=i/60.
		var noise:=sin(t*71.)*1.5+sin(t*29.)*2.3+sin(t*119.)
		var y:=terrain_y+noise
		if mode=="grade":y+=.9*(.5-t)*plot.size.y
		bed.push_back(Vector2(lerpf(plot.position.x+14.,plot.end.x-14.,t),y))
	var body:=bed.duplicate()
	body.push_back(Vector2(bed[-1].x,bottom+4.))
	body.push_back(Vector2(bed[0].x,bottom+4.))
	b.draw_colored_polygon(body,D.FAINT)
	for j in range(1,5):
		var trace:=PackedVector2Array()
		for i in bed.size():
			var sample:=bed[i]
			sample.y=lerpf(sample.y,bottom,float(j)/5.)+sin(.24*i+j)*4.
			trace.push_back(sample)
		b.draw_polyline(trace,Color("adb6ad"),1.2,true)
	b.draw_polyline(bed,D.NOTE,2.5,true)
	if round_cut:_round(b,center,half,fill)
	elif mode=="tunnel":
		var left:=center+Vector2(-half,rise+climb)
		var right:=center+Vector2(half,rise-climb)
		var lift:=Vector2.UP*rise*2.
		var shape:=PackedVector2Array([left,right,right+lift,left+lift])
		b.draw_colored_polygon(shape,D.PAPER)
		_hatched(b,shape,D.RED)
		shape.append(left)
		b.draw_polyline(shape,D.RED,2.5,true)
		_measure(b,right+Vector2.RIGHT*65.,right+lift+Vector2.RIGHT*65.,"%.1f m"%dims.y,key=="height")
	else:
		for i:float in [-1.,1.]:
			var side:=center+Vector2.RIGHT*half*i
			var outer:=side-Vector2.DOWN*half*i*plot.size.y*.9/(plot.size.x-28.)
			_hatched(b,PackedVector2Array([center,side,outer]),D.RED if i>0 else D.GREEN)
		b.line(center-Vector2.RIGHT*half,center+Vector2.RIGHT*half,D.INK,3.5)
		b.draw_circle(center,5.,D.ORANGE,true,-1.,true)
	for x in [center.x-half,center.x+half]:
		b.line(Vector2(x,bottom+9.),Vector2(x,bottom+39.),D.NOTE,1.5)
	_measure(b,Vector2(center.x-half,bottom+32.),Vector2(center.x+half,bottom+32.),"%.1f m"%dims.z,key=="length" or round_cut)
	_tabs(b,board,values,key,controls)
	var message:String={
		"dig":"Remove rock with a spherical cut. The excavated material becomes loose spoil for filling and grading.",
		"fill":"Build up the ground using loose spoil. Cut rock first if the tool runs short.",
		"grade":"Level a pad at the chosen height. The cutter removes high ground and uses spoil to fill the low side.",
		"tunnel":"Cut a passage forward from the entrance. Negative grade descends away from you. Check the visor for clearance before cutting."
	}[mode]
	if not controls:message+=" Use "+b.w.controls.hint("wheel")+" to adjust the profile."
	D.note(b,r.grow_individual(0,-r.size.y+105.,0,0),message,23,D.INK)

static func line(b,r:Rect2,e:Dictionary,kind:String)->void:
	var editing:bool=b.page=="tools"
	var tier:int=b.w.work.tier if editing else 1
	var specimens:Array={"power":["solar","press"],"pipe":["purifier","tank"],"belt":["digger","press"],"lift":["digger","junction"]}[kind]
	var zone:=r.grow_individual(0,0,0,-301.)
	var s:=minf(zone.size.x*.303,zone.size.y-77.)
	var offset:=zone.size.y*.12 if kind=="lift" else 0.
	var points:=[Vector2(zone.position.x+zone.size.x*.18,zone.get_center().y+offset),Vector2(zone.position.x+zone.size.x*.82,zone.get_center().y-offset)]
	var a:Vector2=points[0]+Vector2.RIGHT*s*.35
	var z:Vector2=points[1]-Vector2.RIGHT*s*.35
	var middle:=r.get_center().x
	var wire:=PackedVector2Array([a,Vector2(middle,a.y),Vector2(middle,z.y),z])
	b.draw_polyline(wire,D.INK,8.,true)
	b.draw_polyline(wire,D.ORANGE if kind=="power" else D.GREEN,4.,true)
	for i in 2:
		var pt:Vector2=points[i]
		D.Prints.draw(b,specimens[i],Rect2(pt-Vector2.ONE*s*.5,Vector2.ONE*s))
		var tag:String=["Source","Destination"][i] if kind!="power" else ["Generator","Load"][i]
		b.copy(Vector2(pt.x,zone.position.y+19.),tag,23,D.NOTE,b.strong,.5)
		var node:Vector2=a.lerp(wire[1],.52) if i==0 else wire[2].lerp(z,.48)
		b.draw_circle(node,15.,D.INK,true,-1.,true)
		if kind=="power":b.draw_circle(node,7.,D.ORANGE,true,-1.,true)
		else:b.chevron(node,Vector2.RIGHT,7.,D.LIGHT,3.)
	var length:=60 if kind=="power" else 24
	var bill:Dictionary=b.w.net.material_cost(kind,length,tier) if editing else e.details.rate
	var strip:=Rect2(r.position.x,zone.end.y+13.,r.size.x,99.)
	D.rule(b,strip.position,strip.size.x,D.INK,2.)
	b.copy(strip.position+Vector2.DOWN*29.,"First %d m"%length,26,D.INK,D.TITLE)
	D.fit(b,strip.position+Vector2.DOWN*68.,b.w.goods(bill),23,r.size.x,D.INK,b.strong)
	var guide:String=e.details.get("guide","")
	if editing:
		var product:String=b.w.work.filter
		var name:String=b.w.item(product) if product else "Any compatible product"
		guide="Tier %d    /    %s\nChoose the product to carry. The installed route keeps its own settings."%[tier,name]
	D.note(b,r.grow_individual(0,-r.size.y+168.,0,0),guide,23,D.INK)

static func _storeys(b,panel:Rect2,cut:float)->void:
	# A schematic section in 4 m increments referenced to the operator.
	# Only the housing renderer is clipped, never the physical structure.
	var deck:=panel.size.y*.274
	var base:=panel.get_center().y+deck*.5
	var origin:float=b.w.actor.position.y
	var left:=panel.position.x+145.
	var right:=panel.end.x-76.
	var count:=4
	var bay:=(right-left)/count
	for floor_idx in range(-1,2):
		var level:float=origin+floor_idx*4.
		var y:float=base-floor_idx*deck
		var visible:bool=level<cut
		var ink:=D.NOTE if visible else D.RULE
		D.fit(b,Vector2(panel.position.x+10.,y),"%.1f m"%level,23,121.,ink,D.TITLE)
		b.line(Vector2(left-28.,y),Vector2(left-16.,y),ink,2.)
		for i in count:
			var wall:=Rect2(left+bay*i,y-deck,bay,deck)
			if not visible:
				b.draw_dashed_line(wall.position,Vector2(wall.position.x,y),ink,2.,8.)
				b.draw_dashed_line(wall.position,Vector2(wall.end.x,wall.position.y),ink,2.,8.)
				continue
			b.draw_rect(wall,D.FAINT)
			b.draw_rect(wall.grow_individual(-9.,-9.,-9.,-12.),D.PAPER)
			b.draw_rect(wall,ink,false,2.)
			b.line(Vector2(wall.position.x+8.,y-13.),Vector2(wall.end.x-8.,y-13.),ink,2.)
			var stud:=wall.get_center()
			var port:=Rect2(stud-Vector2(bay*.24,deck*.28),Vector2(bay*.48,deck*.5))
			b.draw_rect(port,D.FAINT)
			b.line(port.position,port.end,D.RULE,2.)
			b.line(Vector2(port.end.x,port.position.y),Vector2(port.position.x,port.end.y),D.RULE,2.)
		if visible:b.line(Vector2(left,y),Vector2(right,y),D.INK,3.)
		else:
			b.draw_dashed_line(Vector2(left,y),Vector2(right,y),ink,2.,8.)
			b.draw_dashed_line(Vector2(right,y),Vector2(right,y-deck),ink,2.,8.)
	if is_inf(cut):return
	var line_y:=clampf(base-(cut-origin)*deck*.25,panel.position.y+7.,panel.end.y-7.)
	b.line(Vector2(left-14.,line_y),Vector2(right+52.,line_y),D.ORANGE,4.)
	b.chevron(Vector2(right+27.,line_y),Vector2.LEFT,10.,D.RED,4.)

static func _offset_grid(b,panel:Rect2,key:String,delta:Vector2)->void:
	var kit=b.w.work
	var section:bool=key=="elevation"
	var dims:=Vector2.ZERO
	if kit.tool=="place":
		var size:Vector3=b.w.works.dimensions({"kind":kit.kind,"yaw":kit.yaw})
		dims=Vector2(size.x,size.y if section else size.z)
	var quantum:=.25
	var extent:=dims*.5+delta.abs()
	while extent.x*26./quantum>panel.size.x*.34 or extent.y*26./quantum>panel.size.y*.31:
		quantum*=2.
	var step:=26./quantum
	var c:=panel.get_center()+Vector2.DOWN*(dims.y*step*.5 if section else 0.)
	var at:=c+delta*step
	var first:=c-((c-panel.position)/26.).floor()*26.
	for i in ceili(panel.size.x/26.):
		var x:=first.x+i*26.
		if x<=panel.end.x:b.line(Vector2(x,panel.position.y),Vector2(x,panel.end.y),D.RULE if x==c.x else D.FAINT,1.4)
	for i in ceili(panel.size.y/26.):
		var y:=first.y+i*26.
		if y<=panel.end.y:D.rule(b,Vector2(panel.position.x,y),panel.size.x,D.RULE if y==c.y else D.FAINT)
	var main:=D.NOTE
	var active:=D.ORANGE
	if dims!=Vector2.ZERO:
		var footprint:=Rect2(at-dims*Vector2(.5,1. if section else .5)*step,dims*step)
		var before:=Rect2(footprint.position+c-at,footprint.size)
		if delta!=Vector2.ZERO:b.draw_rect(before,main,false,2.)
		b.draw_rect(footprint,Color("19262c20"))
		b.draw_rect(footprint,active,false,3.)
		if footprint.size.x>=116.:
			var origin:=Vector2(footprint.position.x,footprint.end.y+32.)
			_measure(b,origin,origin+Vector2.RIGHT*footprint.size.x,"%.1f m"%dims.x)
		if footprint.size.y>=90.:
			var origin:=Vector2(footprint.end.x+62.,footprint.position.y)
			_measure(b,origin,origin+Vector2.DOWN*footprint.size.y,"%.1f m"%dims.y)
	b.line(c,at,D.RED,3.)
	b.draw_circle(c,5.,main,true,-1.,true)
	b.draw_circle(at,11.,D.RED,false,2.,true)
	for axis in [Vector2.RIGHT,Vector2.DOWN]:
		b.line(at-axis*20.,at-axis*6.,D.INK,2.)
		b.line(at+axis*6.,at+axis*20.,D.INK,2.)
	var right:=panel.end.x-23.
	if not section:
		b.copy(Vector2(c.x,panel.position.y+19.),"N",20,main,b.strong,.5)
		b.copy(Vector2(right,c.y),"E",20,main,b.strong,.5)
	else:b.copy(Vector2(right,c.y-16.),"0 m",20,main,null,1.)
	b.copy(panel.position+Vector2(14.,22.),"%.2f m / div"%quantum,20,main)

static func positioning(b,stage:Rect2,key:String)->void:
	var kit=b.w.work
	var r:=stage.grow_individual(0,0,0,-129.)
	var panel:=r.grow_individual(0,0,0,-111.)
	var cut:float=b.w.hab_view._cut
	var dx:float=kit.nudge.x
	var north:float=0.-kit.nudge.z
	var z:float=kit._offset
	if key=="isolate":_storeys(b,panel,cut)
	else:_offset_grid(b,panel,key,Vector2(0.,-z) if key=="elevation" else Vector2(dx,-north))
	var controls:={"east":"%+.2f m"%dx,"north":"%+.2f m"%north,"elevation":"%+.2f m"%z}
	if kit.tool.is_empty():controls={}
	controls.isolate="All" if is_inf(cut) else "%.1f m"%cut
	_tabs(b,r,controls,key)
	var text:String="Each step offsets the projection by 25 cm. Lock the point with "+b.w.controls.hint("survey")+" before making fine adjustments."
	if key=="isolate":text="Hide floors above the cut while building inside. Each step moves the cut by one storey. Reset shows all floors."
	D.note(b,stage.grow_individual(0,-stage.size.y+106.,0,0),text,23,D.INK)
