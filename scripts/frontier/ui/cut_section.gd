extends RefCounted
## The sections are dimensioned diagrams of the selected cutter, independent
## of the site. The visor reports the actual volume at the contact point.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Design:=preload("res://scripts/frontier/ui/design_pages.gd")

const Folio:=preload("res://scripts/frontier/ui/folio.gd")
const Ground:=preload("res://scripts/frontier/ui/ground_section.gd")
const Offset:=preload("res://scripts/frontier/ui/offset_plot.gd")
const Course:=preload("res://scripts/frontier/dig/course.gd")

static func _tabs(b,r:Rect2,values:Dictionary,selected:String,labels:Dictionary=Design.NAMES)->void:
	var w:=(r.size.x+6.)/values.size()
	for i in values.size():
		var id:String=values.keys()[i]
		var slot:=Rect2(r.position.x+i*w,r.end.y-94.,w-6.,94.)
		var active:=id==selected
		b.area(slot,"tool/"+id)
		if b.hovered=="tool/"+id or active:b.draw_rect(slot,D.FAINT if active else D.LIGHT)
		D.rule(b,slot.position,slot.size.x,D.ORANGE if active else D.RULE,4. if active else 1.5)
		var p:=slot.get_center()
		D.fit(b,p-Vector2.DOWN*17.,labels.get(id,id),21,w-18.,D.NOTE,null,.5)
		var side:=maxf(43.,ceilf(25./Folio.pixel_scale(b))) if active and slot.size.x>=180. else 0.
		D.fit(b,p+Vector2.DOWN*17.,values[id],28,w-side*2.-12.,D.RED if active else D.INK,D.TITLE,.5)
		if side:
			for step in [-1,1]:
				var action:="tool/"+id+("/less" if step<0 else "/more")
				var x:=slot.position.x if step<0 else slot.end.x-side
				var button:=Rect2(x,slot.position.y+4.,side,slot.size.y-4.)
				b.area(button,action)
				if b.hovered==action:b.draw_rect(button,D.LIGHT)
				b.chevron(button.get_center(),Vector2.RIGHT*step,7.,D.INK,2.6)

static func excavation(b,r:Rect2,mode:String,key:String)->void:
	var kit=b.w.work
	var controls:bool=b.page=="tools"
	var round_cut:=mode in ["dig","fill"]
	var dims:Vector3=kit.size_m if controls else Vector3.ONE*2. if round_cut else Vector3(6.,5.,8.)
	var slope:float=0. if round_cut else kit.slope
	var board:=r.grow_individual(0,0,0,-124. if controls else -157.)
	Ground.draw(b,board.grow_individual(0,0,0,-113. if controls else 0.),mode,dims,slope,key)
	var message:String={
		"dig":"Aim at bare rock. The spherical cutter turns excavated material into loose spoil for grading or filling.",
		"fill":"Raise the surface with loose spoil. If you run short, cut rock first to refill the tool.",
		"grade":"Cut the high side and fill the low side. Height sets how far the tool can reach above and below the pad.",
		"tunnel":"Aim at the entrance. A negative grade descends away from you. Check the visor for clearance before cutting."
	}[mode]
	if controls:
		var values:={"width":"%.1f m"%dims.x}
		if round_cut:
			values.east="%+.2f m"%kit.nudge.x
			values.north="%+.2f m"%(0.-kit.nudge.z)
			values.elevation="%+.2f m"%kit._offset
		else:
			values.height="%.1f m"%dims.y
			values.length="%.1f m"%dims.z
			values.grade="%+.0f%%"%(slope*100.)
		var labels:=Design.NAMES.duplicate()
		if mode=="grade":labels.grade="Pad grade"
		_tabs(b,board,values,key,labels)
		D.note(b,r.grow_individual(0,-r.size.y+100.,0,0),message,23,D.INK)
	else:
		D.rule(b,Vector2(r.position.x,board.end.y+22.),r.size.x,D.INK,2.)
		var tips:=r.grow_individual(0,-r.size.y+113.,0,0)
		var width:=tips.size.x*.63
		D.note(b,Rect2(tips.position,Vector2(width,tips.size.y)),message,23,D.INK)
		for i in 2:
			var at:=tips.position+Vector2(width+39.,i*48.+16.)
			var offset:=D.key(b,at,b.inputs.hint("survey" if i==0 else "wheel"))+13.
			var caption:="Lock aim" if i==0 else "Set width" if round_cut else "Adjust profile"
			D.fit(b,at+Vector2.RIGHT*offset,caption,22,r.end.x-at.x-offset,D.NOTE,b.strong)

static func drive(b,r:Rect2,e:Dictionary)->void:
	var pass_data:Dictionary=b.w.work.course
	var dims:=Vector3(pass_data.width,pass_data.height,pass_data.count*Course.TRAVEL)
	var strip:=r.grow_individual(0,0,0,-119.)
	Ground.draw(b,strip.grow_individual(0,0,0,-117.),pass_data.mode,dims,pass_data.grade*.01,e.id,pass_data)
	var values:={"mode":pass_data.mode.capitalize(),"count":"%d m"%dims.z,"grade":"%+d%%"%pass_data.grade,
		"lift":"%+.2f m"%(pass_data.lift*.25),"width":"%d m"%dims.x,"height":"%d m"%dims.y}
	_tabs(b,strip,values,e.id,{"mode":"Profile","count":"Length","grade":"Grade","lift":"Floor","width":"Width","height":"Height"})
	D.note(b,r.grow_individual(0,-r.size.y+96.,0,0),e.description.get_slice("\n",0),23,D.INK)

static func _storeys(b,panel:Rect2,cut:float)->void:
	# The example follows the cut at the same four-metre pitch as the tool.
	# Isolating a level hides modules by base height, without removing them.
	var deck:=panel.size.y*.274
	var base:=panel.get_center().y+deck*.5
	var origin:float=b.w.actor.position.y
	var left:=panel.position.x+153.
	var right:=panel.end.x-64.
	var bay:=(right-left)/4.
	var middle:=0 if is_inf(cut) else ceili((cut-origin)*.25)-1
	for row in range(-1,2):
		var level:=origin+(middle+row)*4.
		var y:=base-row*deck
		var visible:=level<cut
		var ink:=D.INK if visible else D.NOTE
		var label:=Vector2(left-43.,y-5.)
		D.fit(b,label,"%.1f m"%level,24,110.,ink,D.TITLE,1.)
		if middle+row==0:D.fit(b,label-Vector2.DOWN*32.,"Your level",21,112.,D.RED,b.strong,1.)
		b.line(Vector2(left-30.,y),Vector2(left-11.,y),ink,2.)
		if not visible:
			for i in 5:
				var p:=Vector2(left+bay*i,y)
				b.draw_dashed_line(p,p-Vector2.DOWN*deck,D.RULE,2.,8.)
			b.draw_dashed_line(Vector2(left,y-deck),Vector2(right,y-deck),D.RULE,2.,8.)
			b.copy(Vector2(left+bay*.5,y-deck*.5),"Hidden",22,D.NOTE,b.strong,.5)
			continue
		var floor:=Rect2(left,y-deck,bay*4.,deck)
		b.draw_rect(floor,D.STEEL)
		var fittings:Array=[["air_plant","air_reservoir","workbench","lab"],
			["greenhouse","plant","mess","clinic"],["bunk","recreation","chair","lamp"]][posmod(middle+row+1,3)]
		for i in 4:
			var room:=Rect2(left+bay*i,y-deck,bay,deck)
			var inner:=room.grow_individual(-7.,-10.,-7.,-13.)
			var d:=minf(12.,inner.size.y*.17)
			var a:=inner.position
			var z:=inner.end
			var face:=PackedVector2Array([a+Vector2.DOWN*d,a+Vector2.RIGHT*d,Vector2(z.x-d,a.y),Vector2(z.x,a.y+d),
				Vector2(z.x,z.y-d),z-Vector2.RIGHT*d,Vector2(a.x+d,z.y),Vector2(a.x,z.y-d)])
			b.draw_colored_polygon(face,D.LIFT)
			b.draw_polyline(face+PackedVector2Array([face[0]]),D.SILVER,2.,true)
			var light:=Vector2(room.get_center().x-bay*.14,a.y+3.)
			D.rule(b,light,bay*.28,D.LIGHT,4.)
			D.Prints.draw(b,fittings[i],inner.grow(-3.))
			var brace:=room.position+Vector2.DOWN*deck*.25
			b.line(brace,brace+Vector2.DOWN*deck*.5,D.INK,6.)
			b.line(brace,brace+Vector2.DOWN*deck*.17,D.ORANGE,5.)
		D.rule(b,Vector2(left,y-6.),floor.size.x,D.INK,6.)
		D.rule(b,Vector2(left+8.,y-8.),floor.size.x-16.,D.SILVER,2.)
	if is_inf(cut):return
	var line_y:=base-(cut-origin-middle*4.)*deck*.25
	b.line(Vector2(left-10.,line_y),Vector2(right+51.,line_y),D.ORANGE,5.)
	b.chevron(Vector2(right+29.,line_y),Vector2.LEFT,11.,D.RED,4.)

static func _support(b,panel:Rect2)->void:
	var kit=b.w.work
	var height:float=kit.waypoint_height()
	var reference:float=b.w.actor.HEADROOM
	var scale:=minf((panel.size.y-112.)/maxf(reference,height),panel.size.x*.18/reference)
	var base:=panel.end.y-52.
	var top:=base-height*scale
	var x:=panel.position.x+panel.size.x*.55
	var foot:=Vector2(x,base)
	var pin:=Vector2(x,top)
	var power:bool=kit.kind=="power"
	var pipe:bool=kit.kind=="pipe"
	var ink:=Color("c8841c") if power else Color("296893") if pipe else D.GREEN
	Ground.shale(b,panel,base,base)
	Ground.suit_figure(b,Vector2(panel.position.x+panel.size.x*.19,base),reference*scale)
	if power and height<=18.:
		b.line(foot,pin,D.INK,18.)
		b.line(foot,pin,D.SILVER,12.)
		b.line(foot,foot.lerp(pin,.19),D.STEEL,27.)
		b.line(foot.lerp(pin,.19),foot.lerp(pin,.26),D.ORANGE,20.)
		b.line(foot-Vector2.RIGHT*27.,foot+Vector2.RIGHT*27.,D.INK,10.)
		for i in 4:
			var insulator:=pin+Vector2.DOWN*(15.+i*8.)
			b.line(insulator-Vector2.RIGHT*14.,insulator+Vector2.RIGHT*14.,D.INK,4.)
	elif pipe or power:
		b.draw_dashed_line(foot,pin,D.NOTE,2.,9.)
	else:
		var count:=maxi(1,roundi((base-top)/48.))
		for i in count:
			var dir:=1. if i%2==0 else -1.
			b.line(foot.lerp(pin,float(i)/count)-Vector2.RIGHT*dir*19.,foot.lerp(pin,float(i+1)/count)+Vector2.RIGHT*dir*19.,D.STEEL,4.)
		for side:float in [-1.,1.]:
			var dx:=Vector2.RIGHT*side*20.
			b.line(foot+dx,pin+dx,D.INK,10.)
			b.line(foot+dx,pin+dx,D.SILVER,5.)
		b.line(foot-Vector2.RIGHT*34.,foot+Vector2.RIGHT*34.,D.INK,10.)
	for side:float in [-1.,1.]:
		var end:=pin+Vector2(panel.size.x*.176*side,14. if power else 0.)
		b.line(pin,end,D.INK,11. if power else 24.)
		b.line(pin,end,ink,5. if power else 18.)
		if not power:b.chevron(pin.lerp(end,.65),Vector2.RIGHT,6.,D.LIGHT,3.)
	b.draw_circle(pin,15.,D.INK,true,-1.,true)
	b.draw_circle(pin,10.,D.LIGHT,true,-1.,true)
	b.draw_circle(pin,7.,D.ORANGE,true,-1.,true)
	var origin:=Vector2(panel.end.x-82.,base)
	b.draw_dashed_line(pin+Vector2.RIGHT*(panel.size.x*.185),Vector2(origin.x-6.,top),D.NOTE,1.5,7.)
	Ground.measure(b,origin,Vector2(origin.x,top),"%.2f m"%height,true)

static func positioning(b,stage:Rect2,key:String)->void:
	var kit=b.w.work
	var r:=stage.grow_individual(0,0,0,-129.)
	var panel:=r.grow_individual(0,0,0,-111.)
	var cut:float=b.w.hab_view._cut
	var dx:float=kit.nudge.x
	var north:float=0.-kit.nudge.z
	var z:float=kit._offset
	if key=="isolate":_storeys(b,panel,cut)
	elif kit.tool=="link":_support(b,panel)
	else:Offset.draw(b,panel,key=="elevation",Vector2(0.,-z) if key=="elevation" else Vector2(dx,-north))
	var controls:={"east":"%+.2f m"%dx,"north":"%+.2f m"%north,"elevation":"%+.2f m"%z}
	if not Design.uses_offset(kit.tool):controls={}
	var labels:=Design.NAMES
	if kit.tool=="link":
		controls={"elevation":"%.2f m"%kit.waypoint_height()}
		labels={"elevation":"Support height","isolate":"Section cut"}
	controls.isolate="All" if is_inf(cut) else "%.1f m"%cut
	_tabs(b,r,controls,key,labels)
	var text:String="Each step offsets the projection by 25 cm. Lock the point with "+b.w.controls.hint("survey")+" before making fine adjustments."
	if key=="isolate":text="Hide modules that start at or above the cut. Each step moves the cut one storey. Reset shows all floors."
	elif kit.tool=="link":text="Choose a source, then press "+b.w.controls.hint("survey")+" to add a point this far above your aim. Existing points keep their height."
	D.note(b,stage.grow_individual(0,-stage.size.y+106.,0,0),text,23,D.INK)
