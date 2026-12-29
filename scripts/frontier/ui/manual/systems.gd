extends RefCounted
## Plates for the service manual. Schematic readings are explicitly marked
## as examples. All costs, time and capacity figures come from the simulation.
const A:=preload("res://scripts/frontier/ui/manual/figures.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const District:=preload("res://scripts/frontier/sim/districts.gd")
const Papers:=["watch","food","survey_team","services","programme","trial","coolant","dispatch_rules"]
const AQUA:=Color("287a82")

static func _assembly(b,r:Rect2,inputs:Array,kind:String,output:String,caption:String)->void:
	var unit:=minf(r.size.x*.24,r.size.y*.46)
	var stock_size:=minf(r.size.x*.13,r.size.y*.24)
	var fork:=A.at(r,.325,.44)
	for i in inputs.size():
		var position:=A.at(r,.135,.44+(i-(inputs.size()-1)*.5)*.288)
		A.item(b,inputs[i],position,stock_size)
		var joint:=Vector2(fork.x,position.y)
		b.line(position+Vector2.RIGHT*stock_size*.51,joint,D.NOTE,2.8)
		b.line(joint,fork,D.NOTE,2.8)
	A.point(b,fork,D.GREEN,6.)
	A.arrow(b,fork,A.at(r,.41,.44),D.GREEN)
	A.machine(b,kind,A.at(r,.532,.44),unit)
	A.arrow(b,A.at(r,.66,.44),A.at(r,.758,.44),D.GREEN)
	A.item(b,output,A.at(r,.86,.44),unit*.78)
	A.caption(b,A.at(r,.53,.87),caption,r.size.x*.83)

static func _rack(b,r:Rect2)->void:
	var residents:=3
	var n:=District.RACK
	var bay:=Rect2(A.at(r,.045,.29),r.size*Vector2(.91,.37))
	var minutes:=roundi(n*District.KIT/60./residents)
	A.caption(b,A.at(r,.5,.18),"Example    /    %d kits    ·    %d specialists"%[n,residents],r.size.x*.94,D.NOTE)
	b.draw_rect(bay,D.DARK)
	for i in n:
		var slot:=Rect2(bay.position+Vector2.RIGHT*i*(bay.size.x/n),Vector2(bay.size.x/n,bay.size.y))
		b.draw_rect(slot.grow(-5.),D.LIFT)
		A.item(b,"life_kit",slot.get_center(),minf(slot.size.x-8.,slot.size.y*.88))
		if i>0 and i%(n/residents)==0:b.line(slot.position,slot.position+Vector2.DOWN*slot.size.y,D.PAPER,3.)
	A.caption(b,A.at(r,.5,.856),"%d minutes on watch"%minutes,r.size.x*.93,D.GREEN,34)

static func _thresholds(b,r:Rect2,step:int)->void:
	# One feed example. A start threshold of two, stop threshold of six.
	var readings:=[6,5,4,3,2,3,4,5,6,5,4]
	var graph:=Rect2(A.at(r,.062,.20),r.size*Vector2(.71,.61))
	var labels:=r.size.x*.19
	b.draw_rect(graph.grow(6.),D.LIGHT)
	for value:int in [2,6]:
		var y:=graph.end.y-graph.size.y*value/8.
		var ink:=D.GREEN if value==2 else D.RED
		b.draw_dashed_line(Vector2(graph.position.x,y),Vector2(graph.end.x,y),ink,2.6,9.,true,true)
		D.fit(b,Vector2(graph.end.x+14.,y+8.),"Start  2" if value==2 else "Stop  6",25,labels,ink,D.TITLE)
	var last:=Vector2.ZERO
	for i in readings.size():
		var p:=graph.position+Vector2(graph.size.x*i/float(readings.size()-1),graph.size.y*(1.-readings[i]/8.))
		if i:b.line(last,p,D.GREEN if i>4 and i<=8 else D.NOTE,4.)
		if i==4 or i==8:A.point(b,p,D.GREEN if i==4 else D.RED)
		last=p
	A.caption(b,A.at(r,.50,.10),"Example    /    "+("Depot stock" if step==1 else "Whole batches"),r.size.x*.9,D.NOTE,23)
	A.caption(b,A.at(r,.42,.958),"Wait             Run             Wait",graph.size.x,D.NOTE,22)

static func _bars(b,r:Rect2,values:Array,labels:Array,title:String)->void:
	var wide:=r.size.x*.51
	A.caption(b,A.at(r,.5,.15),title,r.size.x*.94,D.NOTE)
	for i in values.size():
		var pos:=A.at(r,.31,.37+i*.225)
		var strip:=Rect2(pos-Vector2.DOWN*r.size.y*.054,Vector2(wide,r.size.y*.108))
		var pct:float=values[i]
		b.draw_rect(strip,D.FAINT)
		b.draw_rect(Rect2(strip.position,strip.size*Vector2(pct,1.)),[D.NOTE,AQUA,D.RED][i])
		D.fit(b,Vector2(pos.x-18.,pos.y+9.),labels[i],25,r.size.x*.277,D.INK,D.TITLE,1.)
		D.fit(b,Vector2(strip.end.x+14.,pos.y+9.),"%d%%"%roundi(100.*pct),27,r.size.x*.162,D.INK,D.TITLE)

static func draw(b,r:Rect2,id:String,step:int)->void:
	match id:
		"watch":
			if step==0:_assembly(b,r,["clean_water","filter","seal"],"assembler","life_kit","Life-support kit    /    30 person-minutes")
			elif step==1:_rack(b,r)
			else:A.sequence(b,r,[["piece","assembler","Relief line"],["item","life_kit","1 per resident"],["piece","hearth","Restart here"]])
		"food":
			if step==0:A.sequence(b,r,[["item","water","Water"],["piece","greenhouse","120 s"],["item","produce","Harvest"]])
			elif step==1:_assembly(b,r,["produce","produce"],"mess","meal","Two harvests    /    One packed meal")
			else:A.sequence(b,r,[["item","produce","+35 health"],["item","meal","Full heal"],["item","ration","Full heal"]],false)
		"survey_team":
			if step==0:A.sequence(b,r,[["mark","scanner","Delayed echo"],["mark","journal","Journal"],["mark","map","Search area"]])
			elif step==1:A.sequence(b,r,[["item","morrow_probe","Morrow"],["piece","lab","Analysis"],["item","nickel_bar","Fluxed nickel"]])
			else:A.sequence(b,r,[["item","sable_probe","Sable"],["piece","lab","Analysis"],["item","silica","Recovered silica"]])
		"services":
			if step==0:A.sequence(b,r,[["piece","depot","Ore in"],["piece","press","Copied section"],["piece","depot","Parts out"]])
			elif step==1:A.sequence(b,r,[["piece","solar","Live grid"],["mark","links","Review"],["piece","press","New drive"]])
			else:A.sequence(b,r,[["item","frame","Local stock"],["mark","belt","One tier"],["piece","depot","Keep cargo"]])
		"programme":
			if step==0:A.sequence(b,r,[["piece","press","Drive"],["item","frame","Output"],["piece","depot","Stock sensor"]])
			else:_thresholds(b,r,step)
		"trial":
			if step==0:_bars(b,r,[1.,.65,.35],["Rated","Measured","Shortfall"],"Example    /    Last 60 seconds")
			elif step==1:A.sequence(b,r,[["mark","shift","5 minutes"],["piece","press","One process"],["item","frame","Count output"]],false)
			else:A.sequence(b,r,[["mark","production","Output"],["mark","power","Energy"],["mark","warning","Peak heat"]],false)
		"coolant":
			if step==0:A.sequence(b,r,[["item","water","Cold feed"],["piece","smelter","Jacket on"],["item","warm_water","Return"]])
			elif step==1:A.sequence(b,r,[["item","warm_water","Hot return"],["piece","radiator","Reject heat"],["item","water","Cold feed"]])
			else:A.sequence(b,r,[["item","warm_water","Stored heat"],["piece","heat_exchanger","Exchanger"],["item","distillate","Distillate"]])
		"dispatch_rules":
			if step==0:_bars(b,r,[1.,.75,.5],["Capacity","Minimum","Aboard"],"Example    /    Waiting for a load")
			elif step==1:A.sequence(b,r,[["piece","terminal","Departure"],["mark","dispatch","Reserved"],["piece","depot","Receiving store"]])
			else:A.sequence(b,r,[["piece","depot","Return cargo"],["mark","shift","Wait limit"],["piece","terminal","Home"]])
