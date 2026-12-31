extends RefCounted
## The fabrication bench displays the ingredients, cycle and finished part.
## Only the current quote can collect materials or start a run.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const S:=preload("res://scripts/frontier/ui/field_style.gd")
const Art:=preload("res://scripts/frontier/ui/studies.gd")
const Job:=preload("res://scripts/frontier/sim/field_job.gd")
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const Readouts:=preload("res://scripts/frontier/ui/readouts.gd")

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
const CONTROL_HEIGHT:=72.

static func _header(b,title:String,left:float,right:float,top:float)->float:
	D.fit(b,Vector2(left,top+36.),title,42,minf(900.,(right-left)*.62),CERAMIC,D.TITLE)
	var back:=Rect2(right-150.,top-2.,150.,60.)
	b.area(back,"back")
	if b.hovered=="back":b.draw_rect(back,LIFTED)
	var key_at:=Vector2(back.position.x+12.,back.get_center().y)
	var cap:=D.key(b,key_at,"B" if b.inputs.pad else "Esc",true)
	b.copy(key_at+Vector2.RIGHT*(cap+12.),"Back",24,TEXT if b.hovered=="back" else SECOND,b.strong)
	D.rule(b,Vector2(left,top+70.),right-left,EDGE,2.)
	return top+70.

static func _tabs(b,left:float,right:float,y:float)->float:
	if b.tabs.size()<2:return y
	var labels:=["For this job","All recipes","Emergency","Batch"]
	var x:=left
	for i in b.tabs.size():
		var text:String=labels[i] if i<labels.size() else str(b.tabs[i])
		var tw:float=maxf(108.,b.measure(text,25,D.TITLE)+36.)
		var tab:=Rect2(x,y+3.,tw,60.)
		var id:String="tab/"+str(i)
		b.area(tab,id)
		var on:bool=i==b.tab
		if b.hovered==id:b.draw_rect(tab,LIFTED)
		b.copy(tab.get_center()+Vector2(0.,-2.),text,25,CERAMIC if on else SECOND,D.TITLE,.5)
		if on:D.rule(b,Vector2(x+8.,tab.end.y-4.),tw-16.,ORANGE,4.)
		x+=tw+6.
	if b.tab!=3 and b.rows.size()>1:
		var tip:=Vector2(right-232.,y+33.)
		if tip.x>x+10.:
			tip.x+=S.keycap(b,tip,"↑ ↓",false,24)+12.
			b.copy(tip,"Recipe",27,SECOND,b.strong)
	return y+66.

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
	var title:String=b.current().get("name","Craft")
	var y:float=_header(b,title,left,right,top)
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
			note=Job.label(w)+" is ready to place   ·   Open Build" if Job.ready(w) else "No suit parts due   ·   Open All recipes to craft other parts"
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
	var tw:float=minf(448. if b.tab==0 else 330.,(area.size.x-gap*(visible-1))/visible)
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
		var offset:=80. if full else 43. if tw<250. else 54.
		Art.specimen(b,part,Vector2(box.position.x+offset*.53,box.get_center().y),64. if full else offset-11.)
		D.fit(b,Vector2(box.position.x+offset,box.position.y+28.),e.name,25,tw-offset-9.,TEXT,b.strong,0.,18)
		var readout:String=e.readout
		if w.ops.forge.get("key","")==e.id:readout="MAKING"
		elif w.ops.receipt.get("key","")==e.id:readout="Complete" if _satisfied(w,part) else "Delivered"
		elif b.tab==0 and not w.sandbox and w.career.era==0:
			readout=" + ".join(w.net.recipes[e.id].inputs.keys().map(func(k):return w.item(k)))
			if part=="oxy_housing":readout="Plate + wire"
		D.fit(b,Vector2(box.position.x+offset,box.position.y+62.),readout,23,tw-offset-9.,RUN if readout=="MAKING" or readout=="Complete" else SECOND,null,0.,20)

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

static func _ingredient(b,box:Rect2,k:String,name:String,stock:String,ink:Color,id:String,on:bool)->void:
	var actionable:=not id.is_empty()
	var hot:bool=actionable and b.hovered==id
	b.draw_rect(box,LIFTED if on or hot else DEEP)
	if on or hot:b.draw_rect(Rect2(box.position,Vector2(5.,box.size.y)),SELECTED if on else TEXT)
	var centre_y:=box.get_center().y
	Art.specimen(b,k,Vector2(box.position.x+43.,centre_y),minf(72.,box.size.y))
	var name_width:=box.size.x-100.
	if actionable:
		b.area(box,id)
		var tag:=Rect2(box.end.x-122.,box.position.y+10.,110.,box.size.y-20.)
		b.draw_rect(tag,DEEP if on else LIFTED)
		b.draw_rect(tag,SELECTED if on else TEXT if hot else Color("637d85"),false,2.)
		var found:bool=b.current().details.get("offers",{}).has(k)
		b.copy(tag.get_center(),"Find" if found else _input_verb(k),24,TEXT,b.strong,.5)
		name_width-=128.
	D.fit(b,Vector2(box.position.x+88.,centre_y-15.),name,26,name_width,TEXT,b.strong)
	D.fit(b,Vector2(box.position.x+88.,centre_y+17.),stock,24,name_width,ink,b.strong)

static func _casting(b,r:Rect2,c:float,colour:Color)->void:
	var x:=r.position.x
	var y:=r.position.y
	var z:=r.end.x
	var t:=r.end.y
	var profile:=PackedVector2Array([Vector2(x+c,y),Vector2(z-c,y),Vector2(z,y+c),Vector2(z,t-c),
		Vector2(z-c,t),Vector2(x+c,t),Vector2(x,t-c),Vector2(x,y+c)])
	b.draw_colored_polygon(profile,colour)
	b.draw_polyline(PackedVector2Array([profile[6],profile[7],profile[0],profile[1]]),colour.lightened(.37),3.,true)
	b.draw_polyline(PackedVector2Array([profile[2],profile[3],profile[4],profile[5]]),colour.darkened(.28),3.,true)

static func _bushing(b,at:Vector2)->void:
	b.draw_circle(at,8.,Color("565851"),true,-1.,true)
	b.draw_circle(at,6.,Color("c88959"),true,-1.,true)
	b.draw_circle(at,3.,DEEP,true,-1.,true)

static func _die(b,centre:Vector2,stroke:float,per_run:="")->void:
	# Open throat, two ceramic posts and a crosshead riding on the guides.
	# The die's lower lip meets the work face precisely on the paid strike.
	var x:=centre.x
	var y:=centre.y-207.
	var steel:=Color("637880")
	var graphite:=Color("2d3f46")
	_casting(b,Rect2(x-162.,y+10.,324.,192.),19.,DEEP)
	_casting(b,Rect2(x-168.,y+166.,336.,38.),10.,steel)
	b.draw_rect(Rect2(x-125.,y+199.,250.,6.),DEEP)
	for side in [-1.,1.]:
		var post:float=x+side*127.
		var guide_x:float=x+side*84.
		# Insulated return outside each post, routed behind the foot.
		var elbow:=PackedVector2Array([Vector2(post,y+32.),Vector2(post+side*32.,y+32.),
			Vector2(post+side*46.,y+48.),Vector2(post+side*46.,y+129.),
			Vector2(post+side*33.,y+142.),Vector2(post,y+142.)])
		b.draw_polyline(elbow,DEEP,17.,true)
		b.draw_polyline(elbow,COPPER,11.,true)
		b.draw_polyline(elbow,Color("ecaa66"),3.,true)
		_casting(b,Rect2(post-27.,y+16.,54.,170.),12.,CERAMIC)
		b.draw_rect(Rect2(post+16.,y+44.,6.,105.),Color("b3b2aa"))
		for i in 4:
			var v:=Vector2(post-5.,y+67.+i*14.)
			b.draw_line(v-Vector2(11.,-3.),v+Vector2(11.,-3.),ON_CERAMIC,5.,true)
		b.draw_rect(Rect2(post-11.,y+134.,16.,20.),Color("da5a2a"))
		_bushing(b,Vector2(post,y+170.))
		b.draw_rect(Rect2(guide_x-6.,y+40.,12.,113.),steel)
		b.draw_rect(Rect2(guide_x-4.,y+40.,4.,113.),Color("d2e3e4"))
		_casting(b,Rect2(guide_x-12.,y+139.,24.,31.),4.,graphite)
	var ram:=y+75.+52.*smoothstep(0.,1.,stroke)
	b.draw_rect(Rect2(x-33.,y+36.,66.,ram-y-31.),steel)
	b.draw_rect(Rect2(x-24.,y+38.,14.,ram-y-37.),Color("b7cad1"))
	b.draw_rect(Rect2(x+17.,y+37.,11.,ram-y-35.),graphite)
	_casting(b,Rect2(x-49.,y+36.,98.,23.),7.,graphite)
	_casting(b,Rect2(x-94.,ram,188.,22.),5.,steel)
	_casting(b,Rect2(x-56.,ram+18.,112.,15.),5.,Color("ae6942"))
	b.draw_rect(Rect2(x-49.,ram+29.,98.,4.),Color("f8bc76"))
	b.draw_rect(Rect2(x-63.,y+160.,126.,8.),CERAMIC)
	_casting(b,Rect2(x-73.,y+167.,146.,25.),5.,graphite)
	for n in 7:
		b.draw_rect(Rect2(x-55.+n*18.,y+174.,6.,11.),DEEP)
	_casting(b,Rect2(x-152.,y+3.,304.,42.),11.,CERAMIC)
	for side in [-1.,1.]:_bushing(b,Vector2(x+side*127.,y+24.))
	b.copy(Vector2(x,y+24.),"Suit fabricator",25,ON_CERAMIC,D.TITLE,.5)
	if per_run!="":D.fit(b,Vector2(x,centre.y+47.),per_run,22,396.,SECOND,b.strong,.5)

static func _formula(w:Node,cost:Dictionary,quantity:int,name:String,seconds:float)->String:
	var terms:=PackedStringArray()
	for k in cost:terms.append("%d %s"%[cost[k],w.item(k)])
	return "%s  →  %d %s  ·  %d s"%[" + ".join(terms),quantity,name,ceili(seconds)]

static func _bench(b,w:Node,area:Rect2)->void:
	var e:Dictionary=b.current()
	if e.is_empty():return
	var recipe:Dictionary=w.net.recipes.get(e.id,{})
	if recipe.is_empty():return
	var part:String=recipe.outputs.keys()[0]
	# Review returns to one run, even after a bulk order. A payout for a
	# different recipe must not hide the requirements of the selected part.
	var review:bool=w.ops.forge.is_empty() and not w.ops.receipt.is_empty()
	var qty:int=1 if review else b.quantity()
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

	# Reserve a separate readout and command lane below the rail even at 125%.
	var rail_y:float=area.position.y+minf(area.size.y*.52,area.size.y-264.)
	var x0:float=area.position.x
	var x1:float=area.end.x
	_rail(b,x0,x1,rail_y)
	var die_x:=area.get_center().x
	var out_width:=minf(480.,area.size.x*.28)
	var out_x:=x1-out_width*.5
	var readout_width:=area.size.x-out_width-24.
	var command_width:=minf(396.,area.size.x*.30)
	var command:=Rect2(x1-command_width,area.end.y-CONTROL_HEIGHT,command_width,CONTROL_HEIGHT)

	var locations:Dictionary=e.details.get("offers",{})
	var collect:Dictionary=e.details.get("collect",{})
	var offers:bool=e.details.get("craft_op")=="collect" and not busy and not review
	var scanning:bool=e.details.get("craft_op")=="scan" and not missing.is_empty()
	var first:int=1 if offers else 0
	var selected:int=b.context.get("ingredient_index",0) if b.context.get("input_recipe","")==e.id else 0
	var options:Array=missing.keys()
	selected=posmod(selected,maxi(1,options.size()+first))
	var row_gap:=8.
	var row_h:=minf(CONTROL_HEIGHT,(rail_y-area.position.y-28.-row_gap*(keys.size()-1))/maxi(1,keys.size()))
	var stack_h:=keys.size()*(row_h+row_gap)-row_gap
	var inputs_y:=minf(rail_y-106.-stack_h*.5,rail_y-16.-stack_h)
	var inputs_width:=minf(610.,area.size.x*.34)
	for i in keys.size():
		var k:String=keys[i]
		var slot:=Rect2(x0,inputs_y+i*(row_h+row_gap),inputs_width,row_h)
		var stock:="%d / %d in pack"%[bag.get(k,0),cost[k]]
		var ink:=CAUTION if missing.has(k) else SECOND
		var id:=""
		if active:
			stock="Inputs paid"
			ink=RUN
		elif not review and k in missing and (not busy or scanning):
			id="ingredient/"+e.id+"/"+k
			if locations.has(k):stock+=" · "+b.distance_text(locations[k].distance)
		_ingredient(b,slot,k,w.item(k),stock,ink,id,not id.is_empty() and selected==options.find(k)+first)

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
	var run_note:=""
	if busy and not review:
		var unit:String=w.item(part).to_lower()
		if per_run>1 and not unit.ends_with("s"):unit+="s"
		run_note="%d %s · %d s per run"%[per_run,unit,ceili(recipe.seconds/rate)]
	_die(b,Vector2(die_x,rail_y),stroke,run_note)

	# Product silhouette: the largest thing on the rail.
	Art.specimen(b,part,Vector2(out_x,rail_y-108.),212.)
	D.fit(b,Vector2(out_x,rail_y+49.),e.name,27,out_width-20.,TEXT,b.strong,.5)
	var have:int=bag.get(part,0)
	var need:int=e.details.get("needed",0)
	var out_note:="%d carried"%have
	var out_ink:=SECOND
	if active:
		var still:int=forge.remaining*per_run
		out_note="%d carried · %d still making"%[have,still]
		out_ink=RUN
	elif need:
		var available:int=e.details.get("available",have)
		var goal:String=Job.label(w) if Job.opening(w) else "Current job"
		out_note="%s · %d / %d available"%[goal,available,need]
		if b.measure(out_note,22,b.strong)>out_width-20.:out_note="%s · %d / %d"%[goal,available,need]
		if available>=need:out_ink=RUN
	D.fit(b,Vector2(out_x,rail_y+86.),out_note,26,out_width-20.,out_ink,b.strong,.5,22)

	var line_y:=rail_y+78.
	var plural:String=e.name if output==1 else (e.name.to_lower()+"s" if not e.name.ends_with("s") else e.name.to_lower())
	if review:
		_receipt(b,w,Vector2(x0,line_y),readout_width,command)
		D.fit(b,Vector2(x0,line_y+47.),_formula(w,cost,output,plural,seconds),30,readout_width,CERAMIC,D.TITLE,0.,22)
		return

	if active:
		var left_s:float=(forge.remaining-forge.time/recipe.seconds)*recipe.seconds/rate
		var noun:String=(e.name.to_lower()+"s") if output>1 and not e.name.ends_with("s") else e.name.to_lower()
		D.fit(b,Vector2(x0,line_y),"Making %s · Run %d of %d · %d s left"%[noun,forge.total-forge.remaining+1,forge.total,ceili(maxf(0.,left_s))],28,readout_width,RUN,b.strong)
		_bar(b,Rect2(x0,line_y+30.,readout_width,8.),progress,RUN,forge.total)
		_action(b,command,"apply","View batch",true)
		return

	if busy:
		_glyph(b,Vector2(x0+13.,line_y),"wait",CAUTION)
		D.fit(b,Vector2(x0+34.,line_y),w.net.recipes[forge.key].name+" in production",28,readout_width-34.,CAUTION,b.strong)
		if scanning:
			_input_actions(b,command,_input_label(w,options[selected],locations),options.size())
		else:
			_action(b,command,"tab/3","View batch",true)
		return

	D.fit(b,Vector2(x0,line_y),_formula(w,cost,output,plural,seconds),32,readout_width,CERAMIC,D.TITLE,0.,24)
	var sy:float=line_y+40.
	if missing.is_empty():
		_glyph(b,Vector2(x0+13.,sy),"ok",RUN)
		D.fit(b,Vector2(x0+34.,sy),"Ready to craft",26,readout_width-34.,RUN,b.strong)
	else:
		var missing_text:PackedStringArray=[]
		for k in missing:missing_text.append("%d %s"%[missing[k],b.w.item(k)])
		_glyph(b,Vector2(x0+13.,sy),"short",CAUTION)
		D.fit(b,Vector2(x0+34.,sy),"Need "+" + ".join(missing_text),26,readout_width-34.,CAUTION,b.strong)

	_stepper(b,Vector2(x0,command.position.y))
	if missing.is_empty():
		_action(b,command,"apply",("Craft %d %s"%[output,("frame" if part=="frame" and output==1 else ("frames" if part=="frame" else plural))]),true)
	else:
		if offers:
			var sources:PackedStringArray=[]
			for line in collect.lines:
				var label:String="Kestrel" if line.id==w.freight.vehicle else "Case" if line.id in w.caches else "Depot"
				sources.append("%s %s · %s"%[label,Readouts.source_number(w,line.id),w.goods(line.parts)])
			var quote:String="  /  ".join(sources)
			D.fit(b,Vector2(x0,sy+34.),quote,23,area.size.x*.86,SECOND,b.strong)
		elif collect.get("limited",false):
			D.fit(b,Vector2(x0,sy+34.),"Pack full · Free space to collect nearby stock",23,readout_width,CAUTION,b.strong)
		elif locations.has(options[selected]):
			var source:Dictionary=locations[options[selected]]
			var note:="%d available   ·   %s"%[source.available,b.Locator.where(w,source)]
			if source.offline:note+="   ·   Offline"
			D.fit(b,Vector2(x0,sy+34.),note,23,readout_width,SECOND,b.strong)
		elif collect.get("committed",false):
			D.fit(b,Vector2(x0,sy+34.),"A queued order needs this stock. Check the hold first.",23,readout_width,CAUTION,b.strong)
		var label:String="Collect missing" if offers and selected==0 else _input_label(w,options[selected-first],locations)
		_input_actions(b,command,label,options.size()+first)

static func _input_actions(b,button:Rect2,label:String,count:int)->void:
	_action(b,button,"apply",label,true)
	if count>1:
		var cycle:=Rect2(button.position.x-244.,button.position.y,232.,button.size.y)
		b.area(cycle,"aux")
		var hot:bool=b.hovered=="aux"
		b.draw_rect(cycle,LIFTED if hot else DEEP)
		b.draw_rect(cycle,TEXT if hot else EDGE,false,2.)
		var key_at:=Vector2(cycle.position.x+14.,cycle.get_center().y)
		var cap:=D.key(b,key_at,"X",true)
		D.fit(b,key_at+Vector2.RIGHT*(cap+12.),"Next input",24,cycle.size.x-cap-38.,TEXT,b.strong)

static func _input_verb(k:String)->String:
	return "Scan" if k in ["ore","basalt","silica"] else "Make"

static func _input_label(w:Node,k:String,locations:Dictionary)->String:
	if locations.has(k):return "Find "+w.item(k).to_lower()
	return ("Scan for " if _input_verb(k)=="Scan" else "Make ")+w.item(k).to_lower()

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

static func _stepper(b,at:Vector2)->void:
	var label:=at+Vector2.DOWN*CONTROL_HEIGHT*.5
	label.x+=S.keycap(b,label,"← →",false,24)+12.
	b.copy(label,"Runs",27,SECOND,b.strong)
	var x:=label.x+82.
	for c in [["ten_less","−10",84.],["prev","−",62.],["amount","",94.],["next","+",62.],["ten_more","+10",84.]]:
		var id:String=c[0]
		if id in ["prev","ten_more"]:x+=12.
		var cell:=Rect2(x,at.y,c[2],CONTROL_HEIGHT)
		b.area(cell,id)
		var hot:bool=b.hovered==id
		if id=="amount":
			b.draw_rect(cell,CERAMIC)
			var count:="All" if b.quantity()==99999 else str(b.quantity())
			if b.amount_edit:count=b._digits+"▏" if b._digits!="" else "▏"
			D.fit(b,cell.get_center(),count,34,cell.size.x-8.,ON_CERAMIC,D.TITLE,.5)
		else:
			b.draw_rect(cell,LIFTED if hot else DEEP)
			b.draw_rect(cell,TEXT if hot else EDGE,false,2.)
			b.copy(cell.get_center(),c[1],26,TEXT if hot or id in ["prev","next"] else SECOND,b.strong,.5)
		x+=cell.size.x+8.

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
		D.fit(b,Vector2(kx,rect.get_center().y),label,26,rect.end.x-kx-12.,ON_CERAMIC,b.strong)
		return
	b.draw_rect(rect,DEEP)
	b.draw_rect(rect,Color("48606a"),false,2.)
	D.fit(b,rect.get_center(),label,24,rect.size.x-24.,SECOND,b.strong,.5)

# A receipt may sit in the fabricator while its owner is outside building.
# Label an older delivery explicitly, even if the player has since salvaged
# new stock of the same type.
static func _delivered(w:Node,part:String,n:int)->String:
	var name:String=w.item(part).to_lower()
	var age:=maxi(0,floori(w.elapsed-w.ops.receipt.get("completed",w.elapsed)))
	if age>=10:
		var stamp:="%d s"%age if age<60 else "%d min"%(age/60)
		return "Last batch   ·   %d × %s   ·   %s ago"%[n,name,stamp]
	if n>1 and not name.ends_with("s"):name+="s"
	return "%d %s added to Pack"%[n,name]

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
			_die(b,Vector2((area.position.x+area.end.x)*.5,rail_y),1. if hold else 0.,"%d %s · %d s per run"%[rr.outputs[rpart],w.item(rpart).to_lower()+("s" if rr.outputs[rpart]>1 else ""),ceili(rr.seconds/w.ops.craft_rate())])
			Art.specimen(b,rpart,Vector2(area.end.x-minf(240.,area.size.x*.15),rail_y-96.),186.)
			b.copy(Vector2(area.end.x-minf(240.,area.size.x*.15),rail_y+22.),rr.name,22,TEXT,b.strong,.5)
			D.fit(b,Vector2(area.position.x,rail_y+92.),"Batch complete   ·   %d of %d runs delivered"%[rn,rn],28,area.size.x*.66,RUN,b.strong)
			D.fit(b,Vector2(area.position.x,rail_y+126.),_delivered(w,rpart,rn*rr.outputs[rpart]),22,area.size.x*.66,TEXT)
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
	_die(b,Vector2((x0+area.end.x)*.5,rail_y),stroke,"%d %s · %d s per run"%[per,w.item(part).to_lower()+("s" if per>1 else ""),ceili(recipe.seconds/w.ops.craft_rate())])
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
	if b.message=="":return
	b.draw_rect(box,LIFTED)
	b.draw_rect(Rect2(box.position,Vector2(5.,box.size.y)),ORANGE)
	var lines:PackedStringArray=b.wrap_text(b.message,20,box.size.x-28.)
	for i in mini(2,lines.size()):
		D.fit(b,Vector2(box.position.x+16.,box.get_center().y+(i-(mini(2,lines.size())-1)*.5)*24.),lines[i],20,box.size.x-30.,TEXT)


static func _receipt(b,w:Node,at:Vector2,width:float,command:Rect2)->void:
	# The receipt records what actually arrived in the pack. The recipe
	# below it is a preview only. Confirm still cannot spend anything.
	var rec:Dictionary=w.ops.receipt
	var key:String=rec.get("key","")
	if key=="" or not w.net.recipes.has(key):return
	var r:Dictionary=w.net.recipes[key]
	var part:String=r.outputs.keys()[0]
	var gained:int=int(rec.get("outputs",{}).get(part,0))*int(rec.get("n",1))
	_glyph(b,at+Vector2(13.,0.),"ok",RUN)
	D.fit(b,at+Vector2.RIGHT*34.,_delivered(w,part,gained),28,width-34.,RUN,b.strong)
	var complete:=Job.ready(w)
	# The primary action is bound to review alone, with its own key glyph.
	_action(b,command,"apply","Return to Build" if complete else "Review next batch",true)
