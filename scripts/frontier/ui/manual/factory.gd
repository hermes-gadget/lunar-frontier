extends RefCounted
## Assembly line from the live ore and press recipes. Flow quantities are
## nominal, before starvation, scheduling, transport and power losses.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const A:=preload("res://scripts/frontier/ui/manual/figures.gd")
const Energy:=preload("res://scripts/frontier/ui/manual/energy.gd")

static func _belt(b,a:Vector2,z:Vector2,blocked:=false)->void:
	b.line(a,z,D.INK,23.)
	b.line(a,z,D.STEEL,17.)
	for i in range(1,ceili(a.distance_to(z)/18.)):
		var p:=a+Vector2.RIGHT*18.*i
		b.line(p-Vector2.DOWN*6.,p+Vector2.DOWN*6.,D.SILVER,5.)
	var mid:=a.lerp(z,.5)
	if blocked:
		b.draw_circle(mid,26.,D.PAPER,true,-1.,true)
		A.symbol(b,"close",mid,49.,D.RED)
	else:
		b.draw_circle(mid,16.,D.GREEN,true,-1.,true)
		b.chevron(mid-Vector2.RIGHT*3.,Vector2.RIGHT,8.,D.LIGHT,3.8)

static func _ports(b,r:Rect2,step:int)->void:
	var ore:Dictionary=b.w.net.recipes.ore
	var press:Dictionary=b.w.net.recipes.press
	var input:int=press.inputs.ore
	var output:int=press.outputs.frame
	var mined:float=60.*ore.outputs.ore/ore.seconds
	var made:float=output*minf(mined/input,60./press.seconds)
	var names:=["digger","press","depot"]
	var labels:=["%.2f ore / min"%mined,"%d ore in %.0f s"%[input,press.seconds],"%.2f frames / min"%made]
	var side:=minf(r.size.y*.54,r.size.x*.229)
	var centers:=[A.at(r,.139,.423),A.at(r,.5,.423),A.at(r,.861,.423)]
	for i in 2:
		var a:Vector2=centers[i]+Vector2.RIGHT*side*.474
		var z:Vector2=centers[i+1]-Vector2.RIGHT*side*.474
		var focus:=i<step
		if focus:_belt(b,a,z)
		else:b.draw_dashed_line(a,z,D.NOTE,3.,10.,true,true)
		var p:=a.lerp(z,.5)-Vector2.DOWN*minf(r.size.y*.175,77.)
		if i<=step:A.item(b,"ore" if not i else "frame",p,minf(r.size.x*.116,r.size.y*.239))

	for i in names.size():
		var center:Vector2=centers[i]
		var ink:=D.RED if step==i else D.NOTE
		var width:=r.size.x*.284
		var foot:=Vector2(center.x,A.at(r,0,.787).y)
		A.machine(b,names[i],center,side,Color.WHITE if i<=step else Color("ffffff86"))
		A.caption(b,foot,b.w.works.cards[names[i]].name,width,D.INK)
		A.caption(b,Vector2(center.x,A.at(r,0,.918).y),labels[i],width,ink,25)
		if i==step:D.rule(b,Vector2(center.x-width*.425,foot.y-27.),width*.85,D.ORANGE,4.)
		A.inspect(b,"ports",i,A.square(center,side))
	for i in 2:
		var ink:=D.GREEN if i<step else D.NOTE
		A.terminus(b,centers[i]+Vector2.RIGHT*side*.474,ink)
		A.terminus(b,centers[i+1]-Vector2.RIGHT*side*.474,ink,false)
	var caption:String=["Outgoing ore","Matched feed","Finished frames"][step]
	A.caption(b,A.at(r,.5,.063),caption,r.size.x*.57,D.GREEN,26)

static func _pipe(b,r:Rect2)->void:
	var source:=A.at(r,.132,.581)
	var tank:=A.at(r,.869,.581)
	var extent:=minf(r.size.x*.232,r.size.y*.531)
	var start:=source+Vector2.RIGHT*extent*.461
	var end:=tank-Vector2.RIGHT*extent*.461
	var high:=A.at(r,.481,.233)
	var run:=PackedVector2Array([start,A.at(r,.346,.581),A.at(r,.438,.233),A.at(r,.605,.233),A.at(r,.694,.581),end])
	b.draw_polyline(run,D.INK,23.,true)
	b.draw_polyline(run,A.BLUE,17.,true)
	for i in range(1,run.size()-1):
		var cap:=run[i]
		b.draw_circle(cap,14.,D.INK,true,-1.,true)
		b.draw_circle(cap,9.,D.SILVER,true,-1.,true)
	for i in [1,3]:
		var p:Vector2=run[i]
		var z:Vector2=run[i+1]
		b.chevron(p.lerp(z,.5),p.direction_to(z),7.,D.LIGHT,3.)
	for pair in [[source,start],[end,tank]]:
		b.line(pair[0],pair[1],D.INK,18.)
		b.line(pair[0],pair[1],A.BLUE,12.)
	A.machine(b,"pump",source,extent)
	A.machine(b,"tank",tank,extent)
	A.terminus(b,start,A.BLUE)
	A.terminus(b,end,A.BLUE,false)
	A.caption(b,A.at(r,.525,.065),"Highest point",r.size.x*.375,A.BLUE)
	var measure:=Vector2(high.x+r.size.x*.04,start.y)
	b.draw_dashed_line(start+Vector2.RIGHT*31.,measure,D.NOTE,2.,9.,true,true)
	A.Ground.measure(b,measure,Vector2(measure.x,high.y+15.),"Rise",true)
	A.caption(b,A.at(r,.133,.919),b.w.works.cards.pump.name,r.size.x*.267)
	A.caption(b,A.at(r,.523,.825),"84 m head",r.size.x*.323,D.RED,30)
	A.caption(b,A.at(r,.869,.919),b.w.works.cards.tank.name,r.size.x*.267)

static func _orders(b,r:Rect2,step:int)->void:
	var press:Dictionary=b.w.net.recipes.press
	var cycles:=1
	if step==1:cycles=b.current().details.example.value
	if step==2:cycles=ceili(float(b.w.works.cards.hearth.cost.frame)/press.outputs.frame)
	var count:int=press.outputs.frame*cycles
	var ore:int=press.inputs.ore*cycles
	var left:=A.at(r,.138,.537)
	var center:=A.at(r,.50,.537)
	var right:=A.at(r,.859,.537)
	var side:=minf(r.size.x*.246,r.size.y*.544)
	if step==0:
		var y:=r.position.y+r.size.y*.127
		var p:=Vector2(right.x,y)
		var z:=Vector2(left.x,y)
		var path:=PackedVector2Array([right-Vector2.DOWN*side*.424,p,p.lerp(z,.342)])
		b.draw_polyline(path,D.GREEN,3.,true)
		b.line(z.lerp(p,.342),z,D.GREEN,3.)
		A.arrow(b,z,left-Vector2.DOWN*side*.424,D.GREEN)
		A.caption(b,Vector2(center.x,y),"Repeat",r.size.x*.21,D.GREEN)
	elif step==1:
		var y:=A.at(r,0,.138).y
		var p:=Vector2(left.x,y)
		var z:=Vector2(right.x,y)
		b.line(p,z,D.GREEN,3.)
		for i in cycles+1:
			var v:=p.lerp(z,float(i)/cycles)
			A.point(b,v,D.GREEN,6.)
			if i<cycles:
				var label:="%.0f s"%press.seconds
				var horizontal:=p.lerp(z,(i+.5)/cycles)
				b.draw_rect(Rect2(horizontal-Vector2(46.,17.),Vector2(92.,34.)),D.PAPER)
				A.caption(b,horizontal,label,87.,D.GREEN,24)
	else:
		A.symbol(b,"pinned",A.at(r,.335,.124),43.,D.RED)
		A.caption(b,A.at(r,.526,.124),"Hearth frame order",r.size.x*.338,D.RED)
	A.machine(b,"press",center,side)
	A.item(b,"ore",left,side*.77)
	A.item(b,"frame",right,side*.823)
	for x in [.253,.637]:
		A.arrow(b,A.at(r,x,.537),A.at(r,x+.104,.537),D.GREEN,4.)
	A.caption(b,A.at(r,.137,.906),"%d ore"%ore,r.size.x*.262)
	var run_label:="%d runs"%cycles if cycles>1 else "Per cycle"
	A.caption(b,A.at(r,.5,.906),run_label,r.size.x*.257,D.RED)
	A.caption(b,A.at(r,.859,.906),"%d frames"%count if count>1 else "1 frame",r.size.x*.268)

static func _stalls(b,r:Rect2,step:int)->void:
	if step==2:
		Energy.heat(b,r,false)
		return
	var side:=minf(r.size.x*.292,r.size.y*.631)
	var a:=A.at(r,.184,.444)
	var z:=A.at(r,.811,.444)
	var outlet:=a+Vector2.RIGHT*side*.463
	var inlet:=z-Vector2.RIGHT*side*.459
	_belt(b,outlet,inlet,true)
	b.line(a,outlet,D.INK,14.)
	b.line(inlet,z,D.INK,14.)
	A.machine(b,"digger" if not step else "press",a,side)
	A.machine(b,"press" if not step else "depot",z,side)
	A.terminus(b,outlet,D.GREEN)
	A.terminus(b,inlet,D.RED,false)
	var cargo:=A.at(r,.5,.185)
	A.item(b,"ore" if not step else "frame",cargo,minf(r.size.x*.143,r.size.y*.285))
	if step==1:
		var bar:=r.grow_individual(-r.size.x*.685,-r.size.y*.731,-r.size.x*.058,-r.size.y*.209)
		b.draw_rect(bar,D.RED)
		for i in range(1,10):b.draw_rect(Rect2(A.at(bar,i/10.,0),Vector2(3.,bar.size.y)),D.PAPER)
		A.caption(b,A.at(r,.184,.894),"Output blocked",r.size.x*.333,D.RED)
		A.caption(b,A.at(r,.811,.894),"Depot full",r.size.x*.289)
	else:
		A.symbol(b,"filter",A.at(r,.50,.663),57.,D.RED)
		A.caption(b,A.at(r,.184,.894),"Check stock",r.size.x*.355)
		A.caption(b,A.at(r,.811,.894),"Waiting for ore",r.size.x*.352,D.RED)
		A.caption(b,A.at(r,.5,.847),"Filter",r.size.x*.225,D.RED,24)

static func draw(b,r:Rect2,id:String,step:int)->void:
	match id:
		"ports":_ports(b,r,step)
		"lines":
			if step==2:_pipe(b,r)
			else:A.Route.diagram(b,r,"belt" if step==0 else "lift",0,"")
		"orders":_orders(b,r,step)
		"power":Energy.power(b,r,step)
		"stalls":_stalls(b,r,step)
		"automatic":Energy.automatic(b,r,step)
		"forecast":
			var entries:Array=[
				[["piece","solar","Generation"],["mark","grid","Demand"],["piece","battery","Reserve"]],
				[["mark","shift","Shift clock"],["mark","sun","Check sunlight"],["mark","stop","Stops for hazards"]],
				[["piece","cold","Cryogenic plant"],["mark","power","75 kW generated"],["mark","shift","60 s continuous"]],
			][step]
			A.sequence(b,r,entries,step!=0)
