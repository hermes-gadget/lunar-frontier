extends RefCounted
## The fabrication bench displays the ingredients, cycle and finished part.
## Only the current quote can collect materials or start a run.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const S:=preload("res://scripts/frontier/ui/field_style.gd")
const Art:=preload("res://scripts/frontier/ui/studies.gd")
const Job:=preload("res://scripts/frontier/sim/field_job.gd")
const Supply:=preload("res://scripts/frontier/sim/supply.gd")

const BODY:=Color("182227")
const DEEP:=Color("10181c")
const LIFTED:=Color("28373c")
const CERAMIC:=Color("ebe8dc")
const ON_CERAMIC:=Color("142126")
const COPPER:=Color("a36948")
const SELECTED:=Color("9ad9ec")
const ORANGE:=Color("ff8548")
const TEXT:=Color("f4f3e9")
const SECOND:=Color("bdcbce")
const RUN:=Color("87e2c3")
const CAUTION:=Color("ffd08a")
const EDGE:=Color("33454b")

static func _header(b,title:String,sub:String,left:float,right:float,top:float)->float:
	var y:float=top+30.
	D.fit(b,Vector2(left,y+6.),title,42,minf(900.,(right-left)*.62),CERAMIC,D.TITLE)
	if sub!="":
		b.copy(Vector2(left,y+40.),sub,20,SECOND)
	var back:=Rect2(right-134.,top-6.,134.,48.)
	b.area(back,"back")
	if b.hovered=="back":b.draw_rect(back,LIFTED)
	D.key(b,Vector2(back.position.x+12.,back.get_center().y),"Esc",true)
	b.copy(Vector2(back.position.x+64.,back.get_center().y),"Back",21,TEXT if b.hovered=="back" else SECOND,b.strong)
	D.rule(b,Vector2(left,top+70.),right-left,EDGE,2.)
	return top+70.

static func _tabs(b,left:float,right:float,y:float)->float:
	if b.tabs.size()<2:return y
	var labels:=["For this job","All recipes","Emergency","Batch"]
	var x:=left
	for i in b.tabs.size():
		var text:String=labels[i] if i<labels.size() else str(b.tabs[i])
		var tw:float=maxf(108.,b.measure(text,24,D.TITLE)+36.)
		var tab:=Rect2(x,y+6.,tw,44.)
		var id:String="tab/"+str(i)
		b.area(tab,id)
		var on:bool=i==b.tab
		if b.hovered==id:b.draw_rect(tab,LIFTED)
		b.copy(tab.get_center()+Vector2(0.,-2.),text,24,CERAMIC if on else SECOND,D.TITLE,.5)
		if on:D.rule(b,Vector2(x+8.,y+50.),tw-16.,ORANGE,4.)
		x+=tw
	return y+54.

static func draw(b)->void:
	var w:Node=b.w
	var span:Vector2=b.span
	b.draw_rect(Rect2(Vector2.ZERO,span),Color(.01,.015,.02,.66))
	var m:float=clampf(span.x*.030,32.,58.)
	var left:float=m
	var right:float=span.x-m
	var top:float=m*.55
	var surface:=Rect2(left-24.,top-18.,(right-left)+48.,span.y-top-m*.62+12.)
	b.draw_rect(surface,BODY)
	b.draw_rect(Rect2(surface.position.x,surface.end.y-5.,surface.size.x,5.),Color("0b1316"))
	b.draw_rect(Rect2(surface.position,Vector2(surface.size.x,4.)),CERAMIC)
	b.draw_rect(Rect2(surface.position.x,surface.position.y+4.,surface.size.x,2.),Color("0b1316"))
	var e:Dictionary=b.current()
	var title:String=e.get("name","Craft")
	var sub:="Current batch" if b.tab==3 else ""
	var y:float=_header(b,title,sub,left,right,top)
	y=_tabs(b,left,right,y+8.)
	if b.tab==3:
		_batch(b,w,Rect2(left,y+18.,right-left,span.y-y-18.-m-56.))
	else:
		var strip:=Rect2(left,y+10.,right-left,90.)
		_strip(b,w,strip)
		_bench(b,w,Rect2(left,strip.end.y+8.,right-left,span.y-strip.end.y-8.-m-56.))
	_footer(b,Rect2(left,span.y-m-50.,right-left,50.))

static func _strip(b,w:Node,area:Rect2)->void:
	var count:int=b.rows.size()
	if count==0:
		var note:="No matching recipes"
		if b.tab==0 and b.query.is_empty():
			note="Hearth is ready to place   ·   Open Build" if Job.ready(w) else "No suit parts due   ·   Open All recipes to craft other parts"
		D.fit(b,area.position+Vector2(4.,40.),note,24,area.size.x-8.,SECOND)
		return
	var gap:float=8.
	var limit:=maxi(2,floori((area.size.x-130.)/214.))
	var first:int=floori(float(b.selected)/limit)*limit if count>limit else 0
	if count>limit:
		for d in [-1,1]:
			var box:=Rect2(area.position.x if d<0 else area.end.x-56.,area.position.y+8.,56.,58.)
			var to:=first+limit if d>0 else first-1
			var id:="ingredient/strip/"+str(to)
			var enabled:=to>=0 and to<count
			if enabled:b.area(box,id)
			b.draw_rect(box,LIFTED if b.hovered==id else DEEP)
			b.copy(box.get_center(),"◀" if d<0 else "▶",24,TEXT if enabled else EDGE,b.strong,.5)
		area=area.grow_individual(-65,0,-65,0)
	var visible:=mini(count,limit)
	var tw:float=minf(348. if b.tab==0 else 295.,(area.size.x-gap*(visible-1))/visible)
	for i in range(first,mini(count,first+visible)):
		var e:Dictionary=b.rows[i]
		var box:=Rect2(area.position.x+(i-first)*(tw+gap),area.position.y,tw,area.size.y)
		var id:String="row/"+e.id
		b.area(box,id,i)
		var on:bool=i==b.selected
		var hot:bool=b.hovered==id
		b.draw_rect(box,DEEP if not (on or hot) else LIFTED)
		if on:b.draw_rect(Rect2(box.position,Vector2(6.,box.size.y)),SELECTED)
		if hot:b.draw_rect(box,TEXT,false,2.)
		var part:String=w.net.recipes[e.id].outputs.keys()[0]
		var full:bool=tw>=270.
		var offset:=80. if full else 54.
		Art.specimen(b,part,Vector2(box.position.x+offset*.53,box.get_center().y),64. if full else 42.)
		D.fit(b,Vector2(box.position.x+offset,box.position.y+30.),e.name,23,tw-offset-9.,TEXT,b.strong,0.,17)
		var readout:String=e.readout
		if w.ops.forge.get("key","")==e.id:readout="MAKING"
		elif w.ops.receipt.get("key","")==e.id:readout="Complete" if _satisfied(w,part) else "Delivered"
		elif b.tab==0 and not w.sandbox and w.career.era==0:
			readout=" + ".join(w.net.recipes[e.id].inputs.keys().map(func(k):return w.item(k)))
		D.fit(b,Vector2(box.position.x+offset,box.position.y+62.),readout,20,tw-offset-9.,RUN if readout=="MAKING" or readout=="Complete" else SECOND,null,0.,16)

static func _satisfied(w,part:String)->bool:
	var need:int=Job.parts(w).get(part,0)
	return need>0 and Job.stock(w).get(part,0)>=need

static func _rail(b,x0:float,x1:float,y:float)->void:
	# One continuous shadowed beam the three seats stand on.
	b.draw_rect(Rect2(x0,y,x1-x0,20.),LIFTED)
	b.draw_rect(Rect2(x0,y+20.,x1-x0,6.),Color("0a1114"))
	b.draw_rect(Rect2(x0,y-3.,x1-x0,3.),CERAMIC)
	for i in range(1,9):
		b.draw_rect(Rect2(x0+(x1-x0)*i/9.-1.,y+4.,2.,12.),Color("1d2b31"))

static func _plate(b,centre:Vector2,text:String,ink:Color)->void:
	var tw:float=b.measure(text,21,b.strong)+28.
	var r:=Rect2(centre.x-tw*.5,centre.y-16.,tw,32.)
	b.draw_rect(r,LIFTED if ink==SECOND else ink)
	b.copy(Vector2(centre.x,r.get_center().y),text,21,DEEP if ink!=SECOND else SECOND,b.strong,.5)

static func _pan(b,centre:Vector2,mid:String,label:String,ink:Color)->void:
	# The reading plate sits beside the pan, leaving the rail and quote clear.
	var tray:=Rect2(centre.x-88.,centre.y-6.,176.,34.)
	Art.specimen(b,mid,Vector2(centre.x,centre.y-45.),72.)
	b.draw_colored_polygon(PackedVector2Array([Vector2(tray.position.x,tray.position.y),Vector2(tray.end.x,tray.position.y),Vector2(tray.end.x-14.,tray.end.y),Vector2(tray.position.x+14.,tray.end.y)]),CERAMIC)
	b.draw_rect(Rect2(tray.position.x+14.,tray.end.y-8.,tray.size.x-28.,8.),Color("bdbbb0"))
	_plate(b,Vector2(centre.x+222.,centre.y-94.),label,ink)

static func _die(b,centre:Vector2,stroke:float,ticks:int,per_run:="")->void:
	# Ceramic die block, copper pivots, a ram that travels inside the window
	# and an ivory index notch that meets the engraved line on the strike.
	var block:=Rect2(centre.x-170.,centre.y-206.,340.,203.)
	b.draw_rect(Rect2(block.position.x+10.,block.end.y-2.,block.size.x-20.,10.),Color("0a1114"))
	b.draw_rect(block,CERAMIC)
	b.draw_rect(Rect2(block.position,Vector2(block.size.x,6.)),Color("f7f5ec"))
	b.draw_rect(Rect2(block.position.x,block.end.y-12.,block.size.x,12.),Color("bdbbb0"))
	b.draw_rect(Rect2(block.end.x-12.,block.position.y+10.,12.,block.size.y-22.),Color("cfcdc0"))
	var win:=Rect2(centre.x-62.,block.position.y+50.,124.,92.)
	b.draw_rect(win,DEEP)
	b.draw_rect(Rect2(win.position.x,win.position.y+2.,win.size.x,3.),Color("0a1114"))
	var travel:float=41.
	var ram_h:float=30.
	var ram:=Rect2(centre.x-52.,win.position.y+8.+(travel-8.)*clampf(stroke,0.,1.),104.,ram_h)
	b.draw_rect(ram,LIFTED)
	b.draw_rect(Rect2(ram.position,Vector2(ram.size.x,3.)),Color("5b757e"))
	b.draw_rect(Rect2(ram.position.x+ram.size.x*.5-3.,ram.position.y+3.,6.,ram.size.y-3.),COPPER)
	# The ivory index notch rides the ram face; it meets the engraved strike
	# line on the window floor exactly when a run completes.
	b.draw_colored_polygon(PackedVector2Array([Vector2(centre.x-11.,ram.end.y-3.),Vector2(centre.x+11.,ram.end.y-3.),Vector2(centre.x,ram.end.y+9.)]),CERAMIC)
	b.draw_rect(Rect2(win.position.x+14.,win.end.y-12.,win.size.x-28.,2.),Color("5d7a84"))
	for i in 4:
		var px:=block.position.x+42.+i*72.
		b.draw_circle(Vector2(px,block.end.y-30.),5.,COPPER,true,-1.,true)
		b.draw_circle(Vector2(px,block.end.y-30.),2.2,DEEP,true,-1.,true)
	b.copy(Vector2(centre.x,block.end.y+32.),"Suit fabricator",19,SECOND,b.strong,.5)
	if per_run!="":b.copy(Vector2(centre.x,block.end.y+54.),per_run,20,TEXT,b.strong,.5)

static func _bench(b,w:Node,area:Rect2)->void:
	var e:Dictionary=b.current()
	if e.is_empty():return
	var recipe:Dictionary=w.net.recipes.get(e.id,{})
	if recipe.is_empty():return
	var part:String=recipe.outputs.keys()[0]
	var qty:int=b.quantity()
	var per_run:int=recipe.outputs[part]
	var output:int=per_run*qty
	var cost:={}
	Supply.add(cost,recipe.inputs,qty)
	var bag:Dictionary=w.pilot.cargo
	var missing:=Supply.shortfall(cost,bag)
	var forge:Dictionary=w.ops.forge
	var active:bool=forge.get("key")==e.id
	var busy:bool=not forge.is_empty()
	var rate:float=w.ops.craft_rate()
	var seconds:float=recipe.seconds*qty/rate
	var keys:Array=cost.keys()

	var rail_y:float=area.position.y+minf(area.size.y*.62,area.size.y-242.)
	var x0:float=area.position.x
	var x1:float=area.end.x
	_rail(b,x0,x1,rail_y)
	var pan_x:float=x0+minf(200.,area.size.x*.125)
	var die_x:float=(x0+x1)*.5
	var out_x:float=x1-minf(240.,area.size.x*.15)

	var review:bool=not active and not w.ops.receipt.is_empty()
	var collect:Dictionary=e.details.get("collect",{})
	var offers:bool=e.details.get("craft_op")=="collect" and not busy and not review
	var scanning:bool=e.details.get("craft_op")=="scan" and not missing.is_empty()
	var first:int=1 if offers else 0
	var selected:int=b.context.get("ingredient_index",0) if b.context.get("input_recipe","")==e.id else 0
	var options:Array=missing.keys()
	selected=posmod(selected,maxi(1,options.size()+first))
	for i in keys.size():
		var k:String=keys[i]
		var py:float=rail_y-i*minf(164.,(rail_y-area.position.y-112.)/maxi(1,keys.size()-1))
		if active:
			_pan(b,Vector2(pan_x,py),k,"Inputs paid",RUN)
		elif review:
			_pan(b,Vector2(pan_x,py),k,"%d %s left"%[bag.get(k,0),w.item(k).to_lower()],SECOND)
		else:
			_pan(b,Vector2(pan_x,py),k,"%d / %d in pack"%[bag.get(k,0),cost[k]],CAUTION if missing.has(k) else SECOND)
			if k in missing and (not busy or scanning):
				var id:String="ingredient/"+e.id+"/"+k
				var rect:=Rect2(pan_x+106.,py-68.,minf(258.,die_x-pan_x-290.),56.)
				var on:bool=selected==options.find(k)+first
				b.area(rect,id)
				b.draw_rect(rect,LIFTED if b.hovered==id or on else DEEP)
				b.draw_rect(rect,SELECTED if on else EDGE,false,2.)
				D.fit(b,rect.get_center(),_input_label(w,k),21,rect.size.x-18.,TEXT,b.strong,.5)
			else:
				D.fit(b,Vector2(pan_x+106.,py-43.),w.item(k),23,minf(258.,die_x-pan_x-290.),SECOND,b.strong)

	var progress:float=0.
	var stroke:float=0.
	if active:
		progress=clampf(1.-float(forge.remaining)/maxi(1,forge.total)+forge.time/maxi(1.,recipe.seconds)/maxi(1,forge.total),0.,1.)
		stroke=clampf(forge.time/maxi(0.001,recipe.seconds),0.,1.)
		# One frame of unmistakable contact when a run lands, then the ram
		# resets for the next run.
		if w.ops.strike>0. and w.ops.strike_key==recipe.id:stroke=1.
	elif w.ops.strike>0. and w.ops.strike_key==recipe.id:
		# The batch just paid out: the last strike still holds on the press.
		stroke=1.
	_die(b,Vector2(die_x,rail_y),stroke,forge.get("total",0),"%d %s · %d s per run"%[per_run,w.item(part).to_lower()+("s" if per_run>1 and not w.item(part).ends_with("s") else ""),ceili(recipe.seconds)])

	# Product silhouette: the largest thing on the rail.
	Art.specimen(b,part,Vector2(out_x,rail_y-96.),186.)
	b.copy(Vector2(out_x,rail_y+22.),e.name,22,TEXT,b.strong,.5)
	var have:int=bag.get(part,0)
	var need:int=e.details.get("needed",0)
	if active:
		var still:int=forge.remaining*per_run
		b.copy(Vector2(out_x,rail_y+46.),"%d carried   ·   %d still making"%[have,still],18,RUN,null,.5)
	elif need:
		var available:int=e.details.get("available",have)
		var goal:String="Hearth" if w.career.era==0 and not w.sandbox else "Current job"
		b.copy(Vector2(out_x,rail_y+46.),"%s   ·   %d / %d available"%[goal,available,need],18,RUN if available>=need else SECOND,null,.5)
	else:
		b.copy(Vector2(out_x,rail_y+46.),"%d carried"%have,18,SECOND,null,.5)

	if not active and not w.ops.receipt.is_empty():
		_receipt(b,w,area,rail_y)
		return

	var line_y:float=rail_y+88.
	if active:
		var left_s:float=(forge.remaining-forge.time/recipe.seconds)*recipe.seconds/rate
		var noun:String=(e.name.to_lower()+"s") if output>1 and not e.name.ends_with("s") else e.name.to_lower()
		D.fit(b,Vector2(x0,line_y),"Making %s   ·   Run %d of %d   ·   %d s left"%[noun,forge.total-forge.remaining+1,forge.total,ceili(maxf(0.,left_s))],28,area.size.x*.70,RUN,b.strong)
		_bar(b,Rect2(x0,line_y+26.,area.size.x*.70,8.),progress,RUN,forge.total)
		_action(b,Rect2(x1-minf(300.,area.size.x*.22),line_y-12.,minf(300.,area.size.x*.22),58.),"apply","View batch",true)
		b.copy(Vector2(x0,area.end.y-38.),"Inputs stay in the tool until the batch clears",18,SECOND)
		return

	if busy:
		_glyph(b,Vector2(x0+13.,line_y+13.),"wait",CAUTION)
		var status:="Scan while the suit works" if scanning else "Suit fabricator busy"
		D.fit(b,Vector2(x0+34.,line_y),status,26,area.size.x*.5,CAUTION,b.strong)
		D.fit(b,Vector2(x1,line_y),w.net.recipes[forge.key].name+" in production",20,area.size.x*.3,SECOND,null,1.)
		var command:=Rect2(x1-minf(340.,area.size.x*.26),area.end.y-64.,minf(340.,area.size.x*.26),64.)
		if scanning:
			_input_actions(b,command,_input_label(w,options[selected]),options.size())
		else:
			_action(b,command,"tab/3","View batch",true)
		return

	var terms:PackedStringArray=[]
	for k in keys:terms.append("%d %s"%[cost[k],b.w.item(k)])
	var plural:String=e.name if output==1 else (e.name.to_lower()+"s" if not e.name.ends_with("s") else e.name.to_lower())
	D.fit(b,Vector2(x0,line_y),"%s  →  %d %s  ·  %d s"%[" + ".join(terms),output,plural,ceili(seconds)],30,area.size.x*.74,CERAMIC,D.TITLE)
	var sy:float=line_y+46.
	if missing.is_empty():
		_glyph(b,Vector2(x0+13.,sy+10.),"ok",RUN)
		D.fit(b,Vector2(x0+34.,sy),"Ready to craft",24,area.size.x*.5,RUN,b.strong)
	else:
		var missing_text:PackedStringArray=[]
		for k in missing:missing_text.append("%d %s"%[missing[k],b.w.item(k)])
		_glyph(b,Vector2(x0+13.,sy+10.),"short",CAUTION)
		D.fit(b,Vector2(x0+34.,sy),"Need "+" + ".join(missing_text),24,area.size.x*.55,CAUTION,b.strong)

	var ctrl_y:float=area.end.y-58.
	var button:=Rect2(x1-minf(340.,area.size.x*.26),ctrl_y,minf(340.,area.size.x*.26),64.)
	_stepper(b,Rect2(x0,ctrl_y,minf(560.,area.size.x*.42),64.))
	if missing.is_empty():
		_action(b,button,"apply",("Craft %d %s"%[output,("frame" if part=="frame" and output==1 else ("frames" if part=="frame" else plural))]),true)
	else:
		if offers:
			var sources:PackedStringArray=[]
			for line in collect.lines:
				var label:String="Kestrel" if line.id==w.freight.vehicle else "Case" if line.id in w.caches else "Depot"
				sources.append("%s %03d   ·   %s"%[label,line.id,w.goods(line.parts)])
			var quote:String="   /   ".join(sources)
			D.fit(b,Vector2(x0,sy+31.),quote,20,area.size.x*.86,SECOND,b.strong)
		elif collect.get("limited",false):
			D.fit(b,Vector2(x0,sy+34.),"Pack full   ·   Free space to collect nearby stock",21,area.size.x*.65,CAUTION,b.strong)
		var label:String="Collect missing" if offers and selected==0 else _input_label(w,options[selected-first])
		_input_actions(b,button,label,options.size()+first)

static func _input_actions(b,button:Rect2,label:String,count:int)->void:
	_action(b,button,"apply",label,true)
	if count>1:
		var cycle:=Rect2(button.position.x-262.,button.position.y,250.,button.size.y)
		b.area(cycle,"aux")
		b.draw_rect(cycle,LIFTED if b.hovered=="aux" else DEEP)
		D.fit(b,cycle.get_center(),"X    Next input",22,cycle.size.x-16.,TEXT,b.strong,.5)

static func _input_label(w:Node,k:String)->String:
	return ("Scan for " if k in ["ore","basalt","silica"] else "Make ")+w.item(k).to_lower()

static func _glyph(b,centre:Vector2,kind:String,ink:Color)->void:
	if kind=="short":
		b.draw_colored_polygon(PackedVector2Array([centre+Vector2(0.,-11.),centre+Vector2(11.,9.),centre+Vector2(-11.,9.)]),ink)
		b.draw_rect(Rect2(centre.x-1.5,centre.y-3.,3.,7.),DEEP)
		b.draw_circle(centre+Vector2(0.,6.),1.8,DEEP,true,-1.,true)
	elif kind=="ok":
		b.draw_circle(centre,10.,ink,true,-1.,true)
		b.draw_line(centre+Vector2(-5.,0.),centre+Vector2(-1.,4.),DEEP,2.,true)
		b.draw_line(centre+Vector2(-1.,4.),centre+Vector2(5.,-4.),DEEP,2.,true)
	elif kind=="wait":
		b.draw_arc(centre,9.,-PI*.5,PI*.5,10,ink,2.5,true)
		b.draw_rect(Rect2(centre.x-1.,centre.y-9.,2.,18.),ink)

static func _bar(b,area:Rect2,fraction:float,ink:Color,ticks:int)->void:
	b.draw_rect(area,DEEP)
	if fraction>0.:b.draw_rect(Rect2(area.position,Vector2(area.size.x*minf(fraction,1.),area.size.y)),ink)
	for i in range(1,mini(13,ticks)):
		b.draw_rect(Rect2(area.position.x+area.size.x*i/ticks,area.position.y,2.,area.size.y),Color("182227"))

static func _stepper(b,box:Rect2)->void:
	b.copy(Vector2(box.position.x,box.position.y+28.),"Runs",20,SECOND)
	var x:float=box.position.x+56.
	for c in [["prev","−",48.],["amount","",86.],["next","+",48.]]:
		var cell:=Rect2(x,box.position.y+2.,c[2],44.)
		b.area(cell,c[0])
		var hot:bool=b.hovered==c[0]
		if c[0]=="amount":
			b.draw_rect(cell,CERAMIC)
			var count:="All" if b.quantity()==99999 else str(b.quantity())
			if b.amount_edit:count=b._digits+"▏" if b._digits!="" else "▏"
			D.fit(b,cell.get_center(),count,28,cell.size.x-8.,ON_CERAMIC,D.TITLE,.5)
		else:
			b.draw_rect(cell,LIFTED if hot else DEEP)
			b.copy(cell.get_center()+Vector2(0.,-1.),c[1],22,TEXT if hot else SECOND,b.strong,.5)
		x+=c[2]+6.
	# Bulk under "More quantities", never leading the scale.
	b.copy(Vector2(x+12.,box.position.y+28.),"More quantities",18,SECOND)
	var bx:float=x+12.+b.measure("More quantities",18)+12.
	for c in [["ten_less","−10",58.],["ten_more","+10",58.]]:
		var cell:=Rect2(bx,box.position.y+9.,c[2],36.)
		b.area(cell,c[0])
		b.draw_rect(cell,LIFTED if b.hovered==c[0] else DEEP)
		b.copy(cell.get_center()+Vector2(0.,-1.),c[1],18,TEXT if b.hovered==c[0] else SECOND,b.strong,.5)
		bx+=c[2]+6.

static func _action(b,rect:Rect2,id:String,label:String,enabled:bool)->void:
	# The primary carries its own resolved binding, so the glyph and the verb
	# on screen always name the same operation.
	b.area(rect,id)
	var hot:bool=b.hovered==id
	if enabled:
		b.draw_rect(rect,ORANGE if not hot else Color("ffa066"))
		b.draw_rect(Rect2(rect.position,Vector2(rect.size.x,3.)),Color("ffc09c"))
		var glyph:String="X" if id=="aux" else ("A" if b.inputs.pad else "Enter")
		var kx:float=rect.position.x+14.
		kx+=D.key(b,Vector2(kx,rect.get_center().y),glyph,true)+10.
		D.fit(b,Vector2(kx,rect.get_center().y),label,24,rect.end.x-kx-10.,ON_CERAMIC,b.strong)
		return
	b.draw_rect(rect,DEEP)
	b.draw_rect(rect,Color("48606a"),false,2.)
	D.fit(b,rect.get_center(),label,24,rect.size.x-24.,SECOND,b.strong,.5)

static func _batch(b,w:Node,area:Rect2)->void:
	var e:Dictionary=b.current()
	if e.is_empty():return
	if e.id=="idle" or w.ops.forge.is_empty():
		var paid_out:String=w.ops.receipt.get("key","")
		if paid_out!="" and w.net.recipes.has(paid_out):
			# The batch receipt stays on this tab until it is acknowledged; only
			# the ram's position is timed (contact, then lift).
			var rr:Dictionary=w.net.recipes[paid_out]
			var rpart:String=rr.outputs.keys()[0]
			var rn:int=int(w.ops.receipt.get("n",1))
			var rail_y:float=area.position.y+area.size.y*.50
			var hold:bool=w.ops.strike>0. and w.ops.strike_key==paid_out
			_rail(b,area.position.x,area.end.x,rail_y)
			_die(b,Vector2((area.position.x+area.end.x)*.5,rail_y),1. if hold else 0.,rn,"%d %s · %d s per run"%[rr.outputs[rpart],w.item(rpart).to_lower()+("s" if rr.outputs[rpart]>1 else ""),ceili(rr.seconds)])
			Art.specimen(b,rpart,Vector2(area.end.x-minf(240.,area.size.x*.15),rail_y-96.),186.)
			b.copy(Vector2(area.end.x-minf(240.,area.size.x*.15),rail_y+22.),rr.name,22,TEXT,b.strong,.5)
			D.fit(b,Vector2(area.position.x,rail_y+92.),"Batch complete   ·   %d of %d runs delivered"%[rn,rn],28,area.size.x*.66,RUN,b.strong)
			D.fit(b,Vector2(area.position.x,rail_y+126.),"%d %s added to Pack"%[rn*rr.outputs[rpart],w.item(rpart).to_lower()+("s" if rn*rr.outputs[rpart]>1 else "")],22,area.size.x*.66,TEXT)
			_action(b,Rect2(area.end.x-minf(360.,area.size.x*.28),area.end.y-64.,minf(360.,area.size.x*.28),64.),"apply","Return to Build" if Job.ready(w) else "Return to recipes",true)
			return
		D.fit(b,Vector2(area.position.x,area.position.y+80.),"No batch running",40,area.size.x*.6,CERAMIC,D.TITLE)
		b.copy(Vector2(area.position.x,area.position.y+134.),"Nothing is in the suit fabricator. Choose a recipe to begin.",24,SECOND)
		_action(b,Rect2(area.end.x-minf(360.,area.size.x*.26),area.end.y-64.,minf(360.,area.size.x*.26),64.),"tab/1","Browse recipes",true)
		return
	var forge:Dictionary=w.ops.forge
	var recipe:Dictionary=w.net.recipes[forge.key]
	var part:String=recipe.outputs.keys()[0]
	var per:int=recipe.outputs[part]
	var left_s:float=(forge.remaining-forge.time/recipe.seconds)*recipe.seconds/w.ops.craft_rate()
	var frac:float=clampf(1.-float(forge.remaining)/maxi(1,forge.total)+forge.time/recipe.seconds/maxi(1,forge.total),0.,1.)
	var stroke:float=clampf(forge.time/maxi(0.001,recipe.seconds),0.,1.)
	if w.ops.strike>0. and w.ops.strike_key==recipe.id:stroke=1.
	var x0:float=area.position.x
	var rail_y:float=area.position.y+area.size.y*.50
	_rail(b,x0,area.end.x,rail_y)
	# The same live press as the quote, still striking once per run.
	_die(b,Vector2((x0+area.end.x)*.5,rail_y),stroke,forge.total,"%d %s · %d s per run"%[per,w.item(part).to_lower()+(("s") if per>1 else ""),ceili(recipe.seconds)])
	Art.specimen(b,part,Vector2(area.end.x-minf(240.,area.size.x*.15),rail_y-96.),186.)
	b.copy(Vector2(area.end.x-minf(240.,area.size.x*.15),rail_y+22.),recipe.name,22,TEXT,b.strong,.5)
	D.fit(b,Vector2(x0,rail_y+92.),"Run %d of %d   ·   %d s left"%[forge.total-forge.remaining+1,forge.total,ceili(maxf(0.,left_s))],28,area.size.x*.66,RUN,b.strong)
	_bar(b,Rect2(x0,rail_y+122.,area.size.x*.66,8.),frac,RUN,forge.total)
	var paid:PackedStringArray=["Inputs paid"]
	for k in forge.escrow:paid.append("%d %s"%[forge.escrow[k],b.w.item(k)])
	b.copy(Vector2(x0,rail_y+156.),"   ·   ".join(paid)+"   ·   held in the tool, not in your pack",20,SECOND)
	# Confirm returns; Cancel is a separate, deliberate secondary action.
	var ret:=Rect2(area.end.x-minf(340.,area.size.x*.26),area.end.y-64.,minf(340.,area.size.x*.26),64.)
	_action(b,ret,"apply","Return to recipes",true)
	var cancel:=Rect2(ret.position.x-260.,area.end.y-64.,236.,64.)
	b.area(cancel,"aux")
	b.draw_rect(cancel,DEEP)
	b.draw_rect(cancel,Color("48606a"),false,2.)
	D.fit(b,cancel.get_center(),"Cancel batch",24,216.,SECOND,b.strong,.5)

static func _footer(b,box:Rect2)->void:
	if b.message=="":
		if b.tab!=3 and b.rows.size()>1:
			var cue:="D-pad ↑ ↓    Change recipe" if b.inputs.pad else "↑ ↓    Change recipe    ·    Or click a part above"
			var details:Dictionary=b.current().get("details",{})
			if not b.w.sandbox and b.w.career.era==0 and b.w.ops.receipt.is_empty() and details.get("short",false) and details.get("craft_op")!="batch":
				cue+="        Select a missing ingredient to find it."
			D.fit(b,box.position+Vector2(0,box.size.y*.5),cue,22,box.size.x,SECOND,b.strong)
		return
	b.draw_rect(box,LIFTED)
	b.draw_rect(Rect2(box.position,Vector2(5.,box.size.y)),ORANGE)
	var lines:PackedStringArray=b.wrap_text(b.message,20,box.size.x-28.)
	for i in mini(2,lines.size()):
		D.fit(b,Vector2(box.position.x+16.,box.get_center().y+(i-(mini(2,lines.size())-1)*.5)*24.),lines[i],20,box.size.x-30.,TEXT)


static func _receipt(b,w:Node,area:Rect2,rail_y:float)->void:
	# A finished batch leaves a receipt, never a fresh quote: the numbers are
	# what the pack actually gained, and the only action is to review.
	var rec:Dictionary=w.ops.receipt
	var key:String=rec.get("key","")
	if key=="" or not w.net.recipes.has(key):return
	var r:Dictionary=w.net.recipes[key]
	var part:String=r.outputs.keys()[0]
	var gained:int=int(rec.get("outputs",{}).get(part,0))*int(rec.get("n",1))
	var line_y:float=rail_y+88.
	_glyph(b,Vector2(area.position.x+13.,line_y+14.),"ok",RUN)
	var nm:String=w.item(part).to_lower()
	if gained!=1:nm+="s" if not nm.ends_with("s") else ""
	D.fit(b,Vector2(area.position.x+34.,line_y),"%d %s added to Pack"%[gained,nm],28,area.size.x*.62,RUN,b.strong)
	var complete:=Job.ready(w)
	# The primary action is bound to review alone, with its own key glyph.
	_action(b,Rect2(area.end.x-minf(360.,area.size.x*.28),line_y-14.,minf(360.,area.size.x*.28),60.),"apply","Return to Build" if complete else "Review next batch",true)
