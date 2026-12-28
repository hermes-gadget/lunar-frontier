extends RefCounted
## Craft, 2.1 M1: a fabrication bench. Feedstock -> suit tool -> finished part
## on one horizontal rail with one dominant action. Reads the same ledger rows
## and registers the same control ids (row/<id>, tab/N, apply, aux, next,
## prev, ten_less, ten_more, amount) so every input path keeps working.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const S:=preload("res://scripts/frontier/ui/field_style.gd")
const Art:=preload("res://scripts/frontier/ui/studies.gd")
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
const FAULT:=Color("ff968a")

static func _label(b,at:Vector2,text:String,px:int,colour:Color,face:Font=null,align:=0.)->void:
	if text=="":return
	b.copy(at,text,px,colour,face,align)

static func _header(b,w:Node,left:float,right:float,top:float)->float:
	# Title, the instrument it is (portable fabricator), and one exit.
	var y:float=top+30.
	_label(b,Vector2(left,y+6.),"Craft",44,CERAMIC,D.TITLE)
	var tw:float=b.measure("Craft",44,D.TITLE)
	_label(b,Vector2(left+tw+22.,y+8.),"Portable fabricator",24,SECOND)
	var back:=Rect2(right-152.,top-6.,152.,52.)
	b.area(back,"back")
	if b.hovered=="back":b.draw_rect(back,LIFTED)
	var kx:float=back.position.x+12.
	kx+=D.key(b,Vector2(kx,back.get_center().y),"Esc")+10.
	_label(b,Vector2(kx,back.get_center().y),"Back",22,TEXT,b.strong)
	D.rule(b,Vector2(left,top+70.),right-left,Color("33454b"),2.)
	return top+70.

static func _tabs(b,left:float,right:float,y:float)->float:
	if b.tabs.size()<2:return y
	var labels:=["All recipes","Emergency","Batch"]
	var x:=left
	var widest:float=0.
	for i in b.tabs.size():
		var text:String=labels[i] if i<labels.size() else str(b.tabs[i])
		var tw:float=maxf(96.,b.measure(text,26,D.TITLE)+38.)
		widest=maxf(widest,tw)
		var tab:=Rect2(x,y+6.,tw,48.)
		var id:String="tab/"+str(i)
		b.area(tab,id)
		var on:bool=i==b.tab
		if b.hovered==id:b.draw_rect(tab,LIFTED)
		_label(b,tab.get_center()+Vector2(0.,-2.),text,26,CERAMIC if on else SECOND,D.TITLE,.5)
		if on:D.rule(b,Vector2(x+10.,y+54.),tw-20.,ORANGE,5.)
		x+=tw
	D.rule(b,Vector2(left,y+58.),right-left,Color("33454b"),2.)
	return y+58.

static func draw(b)->void:
	var w:Node=b.w
	var span:Vector2=b.span
	b.draw_rect(Rect2(Vector2.ZERO,span),Color(.01,.015,.02,.66))
	var m:float=clampf(span.x*.030,32.,58.)
	var left:float=m
	var right:float=span.x-m
	# One continuous graphite working surface with an ivory ceramic lip.
	var top:float=m*.55
	var surface:=Rect2(left-24.,top-18.,(right-left)+48.,span.y-top-m*.62+12.)
	b.draw_rect(surface,BODY)
	b.draw_rect(Rect2(surface.position.x,surface.end.y-5.,surface.size.x,5.),Color("0b1316"))
	b.draw_rect(Rect2(surface.position,Vector2(surface.size.x,4.)),CERAMIC)
	b.draw_rect(Rect2(surface.position.x,surface.position.y+4.,surface.size.x,2.),Color("0b1316"))
	var y:float=_header(b,w,left,right,top)
	y=_tabs(b,left,right,y+8.)
	if b.tab==2:
		_batch(b,w,Rect2(left,y+18.,right-left,span.y-y-18.-m-66.))
		_footer(b,w,Rect2(left,span.y-m-52.,right-left,52.))
		return
	var strip:=Rect2(left,y+16.,right-left,118.)
	_strip(b,w,strip)
	var bench:=Rect2(left,strip.end.y+16.,right-left,span.y-strip.end.y-16.-m-66.)
	_bench(b,w,bench)
	_footer(b,w,Rect2(left,span.y-m-52.,right-left,52.))

static func _strip(b,w:Node,area:Rect2)->void:
	# The recipe row: physical tiles, not a directory. Selected keeps a plain
	# index and its name; hover only lifts the seat.
	var count:int=b.rows.size()
	if count==0:
		_label(b,area.position+Vector2(4.,42.),"No recipes match",26,SECOND)
		return
	var gap:float=12.
	var tw:float=minf(206.,(area.size.x-gap*(count-1))/count)
	for i in count:
		var e:Dictionary=b.rows[i]
		var box:=Rect2(area.position.x+i*(tw+gap),area.position.y,tw,area.size.y)
		var id:String="row/"+e.id
		b.area(box,id,i)
		var on:bool=i==b.selected
		var hot:bool=b.hovered==id
		b.draw_rect(box,DEEP if not (on or hot) else LIFTED)
		if on:
			b.draw_rect(Rect2(box.position,Vector2(box.size.x,4.)),SELECTED)
			b.draw_rect(Rect2(box.position,Vector2(4.,box.size.y)),SELECTED)
		# Small silhouette: the same picture the Pack shows for this good.
		var part:String=w.net.recipes[e.id].outputs.keys()[0]
		var art:=Rect2(box.position.x+10.,box.position.y+18.,62.,62.)
		Art.specimen(b,part,art.get_center(),54.)
		var lines:PackedStringArray=b.wrap_text(e.name,21,tw-84.)
		for j in mini(2,lines.size()):
			D.fit(b,Vector2(art.end.x+10.,box.position.y+34.+j*24.),lines[j],21,tw-84.,TEXT,b.strong)
		var readout:String=e.readout
		var tint:Color=RUN if readout=="MAKING" else SECOND
		D.fit(b,Vector2(art.end.x+10.,box.position.y+34.+mini(2,lines.size())*24.+4.),readout,19,tw-84.,tint,b.strong)

static func _station(b,w:Node,box:Rect2,kind:String,part:String,name:String,sub:String,sub_tint:Color)->void:
	# One physical seat on the instrument: recessed well, ivory lip, caption.
	b.draw_rect(box,DEEP)
	b.draw_rect(Rect2(box.position,Vector2(box.size.x,3.)),LIFTED)
	b.draw_rect(Rect2(box.position.x,box.end.y-3.,box.size.x,3.),CERAMIC)
	var side:float=minf(box.size.x*.78,box.size.y*.62)
	var centre:=Vector2(box.get_center().x,box.position.y+box.size.y*.40)
	if kind=="item":Art.specimen(b,part,centre,side)
	elif kind=="design":D.Prints.draw(b,part,Rect2(centre-Vector2.ONE*side*.5,Vector2.ONE*side))
	elif kind=="tool":
		# The suit fabricator: die, stroke and handle drawn as an instrument.
		_tool(b,centre,side,0.35)
	_label(b,Vector2(box.get_center().x,box.position.y+box.size.y*.73),name,23,TEXT,b.strong,.5)
	_label(b,Vector2(box.get_center().x,box.position.y+box.size.y*.73+27.),sub,20,sub_tint,null,.5)

static func _tool(b,centre:Vector2,side:float,stroke:float)->void:
	# Original in-engine drawing of the portable fabricator: an ivory die
	# block, a copper pivot and a moving ram over the feedstock pan.
	var s:float=side*.5
	var block:=Rect2(centre-Vector2(s*.62,s*.42),Vector2(s*1.24,s*.84))
	b.draw_rect(block,CERAMIC)
	b.draw_rect(Rect2(block.position,Vector2(block.size.x,6.)),Color("f6f4ea"))
	b.draw_rect(Rect2(block.position.x,block.end.y-10.,block.size.x,10.),Color("b9b7ab"))
	b.draw_rect(Rect2(block.end.x-10.,block.position.y+8.,10.,block.size.y-16.),Color("cfcdc0"))
	# Die opening and the ram: the witness mark is the copper pin.
	b.draw_rect(Rect2(centre.x-s*.30,block.position.y+s*.26,s*.60,s*.24),DEEP)
	b.draw_rect(Rect2(centre.x-s*.18,block.position.y+s*.10,s*.36,s*.30),LIFTED)
	b.draw_rect(Rect2(centre.x-4.,block.position.y+s*.10,8.,s*.60),COPPER)
	var stroke_h:float=clampf(stroke*.55,0.,s*.58)
	b.draw_rect(Rect2(centre.x-s*.12,block.position.y+s*.34-stroke_h*0.,s*.24,stroke_h),Color("9a9f96"))
	for i in 3:
		var px:=block.position.x+s*.16+i*s*.24
		b.draw_circle(Vector2(px,block.end.y-22.),4.2,COPPER,true,-1.,true)
		b.draw_circle(Vector2(px,block.end.y-22.),1.9,DEEP,true,-1.,true)

static func _arrow(b,from:Vector2,to:Vector2,tint:Color)->void:
	b.draw_line(from,to,tint,3.,true)
	var dir:Vector2=(to-from).normalized()
	var tip:=to
	b.draw_colored_polygon(PackedVector2Array([tip,tip-dir*18.+dir.orthogonal()*9.,tip-dir*18.-dir.orthogonal()*9.]),tint)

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

	var rail_top:float=area.position.y
	var rail_h:float=clampf(area.size.y-340.,240.,430.)
	var gap:float=area.size.x*.075
	var ix:float=area.position.x
	var iw:float=(area.size.x-gap*2.)*.30
	var tw:float=(area.size.x-gap*2.)*.30
	var ow:float=(area.size.x-gap*2.)*.30
	var sx:float=ix+iw+gap
	var ox:float=sx+tw+gap

	# Inputs: one pan per ingredient, stacked vertically when two are needed.
	var keys:Array=cost.keys()
	var pan_h:float=minf(rail_h,(rail_h-(keys.size()-1)*10.)/maxi(1,keys.size()))
	for i in keys.size():
		var k:String=keys[i]
		var pan:=Rect2(ix,rail_top+i*(pan_h+10.),iw,pan_h)
		var have:int=bag.get(k,0)
		var need:int=cost[k]
		var tint:Color=RUN if have>=need else (CAUTION if active else FAULT)
		_station(b,w,pan,"item",k,b.w.item(k),"%d / %d in pack"%[have,need],tint)
	var tool:=Rect2(sx,rail_top,tw,rail_h)
	_station(b,w,tool,"tool","", "Suit fabricator","%.1f s per run"%recipe.seconds,SECOND)
	var out:=Rect2(ox,rail_top,ow,rail_h)
	var carried:int=bag.get(part,0)
	_station(b,w,out,"item",part,e.name,"Carried %d"%carried,TEXT)

	# Feed rail between the three seats.
	var midy:float=rail_top+rail_h*.40
	_arrow(b,Vector2(ix+iw+12.,midy),Vector2(sx-12.,midy),Color("4d646b"))
	_arrow(b,Vector2(sx+tw+12.,midy),Vector2(ox-12.,midy),Color("4d646b"))

	# The exact line the player reads before paying.
	var line_y:float=rail_top+rail_h+50.
	var terms:PackedStringArray=[]
	for k in keys:terms.append("%d %s"%[cost[k],b.w.item(k)])
	var sentence:="%s → %d %s · %d s"%[" + ".join(terms),output,e.name,ceili(seconds)]
	D.fit(b,Vector2(area.position.x,line_y),sentence,32,area.size.x,CERAMIC,D.TITLE)
	D.rule(b,Vector2(area.position.x,line_y+24.),area.size.x,Color("33454b"),2.)

	# Status line: what is missing, or what is paid and running.
	var status_y:float=line_y+56.
	if active:
		var left_s:float=(forge.remaining-forge.time/recipe.seconds)*recipe.seconds/rate
		var note:="Making %d %s · Run %d of %d · %d s left"%[forge.total, e.name, forge.total-forge.remaining+1, forge.total, ceili(maxf(0.,left_s))]
		D.fit(b,Vector2(area.position.x,status_y),note,26,area.size.x*.66,RUN,b.strong)
		D.fit(b,Vector2(area.end.x,status_y),"Inputs paid",24,area.size.x*.3,SECOND,b.strong,1.)
		var frac:float=clampf(1.-float(forge.remaining)/maxi(1,forge.total)+forge.time/recipe.seconds/maxi(1,forge.total),0.,1.)
		_band(b,Rect2(area.position.x,status_y+22.,area.size.x,8.),frac,RUN,maxi(1,forge.total))
	elif busy:
		D.fit(b,Vector2(area.position.x,status_y),"Suit fabricator busy",26,area.size.x*.66,CAUTION,b.strong)
		D.fit(b,Vector2(area.end.x,status_y),w.net.recipes[forge.key].name+" in production",22,area.size.x*.32,SECOND,null,1.)
	elif missing.is_empty():
		var extra:=""
		if w.works.cards.has("hearth") and not w.works.count("hearth") and w.works.cards.hearth.cost.has(part):
			extra="   ·   Hearth %d / %d carried"%[w.pilot.cargo.get(part,0),w.works.cards.hearth.cost[part]]
		D.fit(b,Vector2(area.position.x,status_y),"Ready to craft"+extra,26,area.size.x*.66,RUN,b.strong)
	else:
		var missing_text:PackedStringArray=[]
		for k in missing:missing_text.append("%d %s"%[missing[k],b.w.item(k)])
		D.fit(b,Vector2(area.position.x,status_y),"Need "+" + ".join(missing_text),26,area.size.x*.66,FAULT,b.strong)
		D.fit(b,Vector2(area.end.x,status_y),"Scan for "+b.w.item(missing.keys()[0]),22,area.size.x*.32,SECOND,null,1.)

	# Controls: runs stepper (secondary) and one unmistakable action.
	var ctrl_y:float=status_y+82.
	_stepper(b,Rect2(area.position.x,ctrl_y,minf(560.,area.size.x*.46),66.))
	var verb:String=e.verb
	if verb=="":
		verb="Craft %d %s"%[output,e.name]
	var primary:=Rect2(area.end.x-minf(360.,area.size.x*.28),ctrl_y,minf(360.,area.size.x*.28),66.)
	if active:
		_action(b,primary,"apply","View batch",true)
	elif verb=="Fabricate":
		_action(b,primary,"apply","Craft %d %s"%[output,e.name],missing.is_empty())
	else:
		_action(b,primary,"apply",verb,true)
	if e.aux!="":
		var aux:=Rect2(primary.position.x-190.,ctrl_y,176.,66.)
		_action(b,aux,"aux",e.aux,true,false)

static func _stepper(b,box:Rect2)->void:
	# Quantity: −/+ and bulk, all on one physical scale. The number is the
	# same editable cell the ledger's amount_edit writes into.
	D.rule(b,box.position+Vector2(0.,0.),box.size.x,Color("33454b"),2.)
	_label(b,Vector2(box.position.x,box.position.y+36.),"Runs",22,SECOND)
	var x:float=box.position.x+64.
	var cells:=[["ten_less","−10",74.],["prev","−",56.],["amount","",96.],["next","+",56.],["ten_more","+10",74.]]
	for c in cells:
		var cell:=Rect2(x,box.position.y+8.,c[2],50.)
		b.area(cell,c[0])
		var hot:bool=b.hovered==c[0]
		if c[0]=="amount":
			b.draw_rect(cell,CERAMIC)
			var count:="All" if b.quantity()==99999 else str(b.quantity())
			if b.amount_edit:count=b._digits+"▏" if b._digits!="" else "▏"
			D.fit(b,cell.get_center(),count,30,cell.size.x-8.,ON_CERAMIC,D.TITLE,.5)
		else:
			b.draw_rect(cell,LIFTED if hot else DEEP)
			_label(b,cell.get_center()+Vector2(0.,-1.),c[1],24,TEXT if hot else SECOND,b.strong,.5)
		x+=c[2]+6.

static func _batch(b,w:Node,area:Rect2)->void:
	var e:Dictionary=b.current()
	if e.is_empty():return
	if e.id=="idle":
		_label(b,Vector2(area.position.x,area.position.y+120.),"Ready",56,CERAMIC,D.TITLE)
		_label(b,Vector2(area.position.x,area.position.y+186.),"No batch running",30,SECOND)
		_label(b,Vector2(area.position.x,area.position.y+236.),"Choose a field process to begin crafting.",24,SECOND)
		return
	var forge:Dictionary=w.ops.forge
	var recipe:Dictionary=w.net.recipes[forge.key]
	var part:String=recipe.outputs.keys()[0]
	var left_s:float=(forge.remaining-forge.time/recipe.seconds)*recipe.seconds/w.ops.craft_rate()
	_label(b,Vector2(area.position.x,area.position.y+56.),recipe.name,54,CERAMIC,D.TITLE)
	_label(b,Vector2(area.position.x,area.position.y+114.),"Run %d of %d · %d s left"%[forge.total-forge.remaining+1,forge.total,ceili(maxf(0.,left_s))],28,RUN,b.strong)
	var frac:float=clampf(1.-float(forge.remaining)/maxi(1,forge.total)+forge.time/recipe.seconds/maxi(1,forge.total),0.,1.)
	_band(b,Rect2(area.position.x,area.position.y+140.,minf(760.,area.size.x*.5),10.),frac,RUN,maxi(1,forge.total))
	_label(b,Vector2(area.position.x,area.position.y+196.),"Inputs paid — held in the tool, not in your pack",24,SECOND)
	var y:float=area.position.y+240.
	for k in forge.escrow:
		Art.specimen(b,k,Vector2(area.position.x+34.,y+30.),48.)
		_label(b,Vector2(area.position.x+70.,y+38.),b.w.item(k),26,TEXT)
		_label(b,Vector2(area.position.x+420.,y+38.),"%d"%forge.escrow[k],26,SECOND,b.strong,1.)
		y+=62.
	var verb:String=e.verb
	var primary:=Rect2(area.end.x-minf(360.,area.size.x*.28),area.end.y-70.,minf(360.,area.size.x*.28),66.)
	_action(b,primary,"apply",verb,true)
	var carry:=Rect2(primary.position.x-minf(300.,area.size.x*.24)-16.,area.end.y-70.,minf(300.,area.size.x*.24),66.)
	_action(b,carry,"aux","Return to recipes",true,false)

static func _footer(b,w:Node,box:Rect2)->void:
	if b.message!="":
		var msg:=box
		b.draw_rect(msg,LIFTED)
		b.draw_rect(Rect2(msg.position,Vector2(5.,msg.size.y)),ORANGE)
		var lines:PackedStringArray=b.wrap_text(b.message,20,box.size.x-28.)
		for i in mini(2,lines.size()):
			D.fit(b,Vector2(box.position.x+16.,box.get_center().y+(i-(mini(2,lines.size())-1)*.5)*24.),lines[i],20,box.size.x-30.,TEXT)
		return
	var x:=box.position.x
	var y:=box.get_center().y
	for pair in [["↑ ↓","Recipe"],["← →","Runs"],["Q E" if not b.inputs.pad else "LB RB","Tab"],["Enter","Craft"],["Esc","Back"]]:
		if x+80.>box.end.x:break
		x+=D.key(b,Vector2(x,y),pair[0],true)+10.
		b.copy(Vector2(x,y),pair[1],20,SECOND)
		x+=b.measure(pair[1],20)+22.

static func _band(b,area:Rect2,fraction:float,ink:Color,ticks:=0)->void:
	b.draw_rect(area,DEEP)
	if fraction>0.:b.draw_rect(Rect2(area.position,Vector2(area.size.x*minf(fraction,1.),area.size.y)),ink)
	for i in range(1,mini(61,ticks)):
		b.draw_rect(Rect2(area.position.x+area.size.x*i/ticks,area.position.y,2.,area.size.y),Color("18222780"))

static func _action(b,rect:Rect2,id:String,label:String,enabled:bool,primary:=true)->void:
	# One dominant action. Enabled primaries take the safety-orange fill with
	# recess ink; a blocked action stays unfilled with a barred mark and its
	# reason is on the status line above, so the target never reads as live.
	b.area(rect,id)
	var hot:bool=b.hovered==id
	var text:String=label
	var left:float=rect.position.x+18.
	if primary and enabled:
		b.draw_rect(rect,ORANGE if not hot else Color("ffa066"))
		b.draw_rect(Rect2(rect.position,Vector2(rect.size.x,3.)),Color("ffc09c"))
		left+=D.key(b,Vector2(left+8.,rect.get_center().y),"A" if b.inputs.pad else "Enter",true)+12.
		D.fit(b,Vector2(left,rect.get_center().y),text,26,rect.end.x-left-12.,ON_CERAMIC,b.strong)
		return
	# Secondary or blocked: flat keyline, reading-contrast text, no fill.
	b.draw_rect(rect,LIFTED if hot else DEEP)
	b.draw_rect(rect,Color("48606a") if not enabled else Color("5b757e"),false,2.)
	if not enabled:
		# Barred glyph: the action cannot fire.
		var c:=Vector2(rect.position.x+26.,rect.get_center().y)
		b.draw_rect(Rect2(c.x-2.,c.y-12.,4.,24.),SECOND)
		b.draw_line(c+Vector2(-10.,10.),c+Vector2(10.,-10.),Color("c9d6d8"),3.,true)
		left=rect.position.x+48.
	else:
		left+=D.key(b,Vector2(left+4.,rect.get_center().y),"X" if id=="aux" else ("A" if b.inputs.pad else "Enter"),true)+12.
	D.fit(b,Vector2(left,rect.get_center().y),text,24,rect.end.x-left-10.,SECOND if not enabled else TEXT,b.strong)
