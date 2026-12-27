extends RefCounted
## The logbook pairs a photographed specimen with the actual workshop recipe.
## All unlocks and inventory changes remain in Science and Book.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const F:=preload("res://scripts/frontier/ui/folio.gd")
const Art:=preload("res://scripts/frontier/ui/studies.gd")
const TOPICS:={
	"construction":["frame","Larger blueprints"],
	"geology":["instrument","Underground survey"],
	"processing":["gear","Faster fabrication"],
	"logistics":["pack","Backpack frame"],
	"energy":["battery_cell","Regenerative charging"],
	"life":["scrubber","Extended EVA"],
	"robotics":["controller","Remote construction"],
	"orbit":["flight_rack","Personal flight"]
}

static func _specimen(b,e:Dictionary)->String:
	var key:String=e.id.get_slice("/",1)
	match e.id.get_slice("/",0):
		"tech":return TOPICS[key][0]
		"method":return b.w.net.recipes[key].outputs.keys()[0]
		"search","blank","terminal":return "instrument" if e.id=="search" else "log" if e.id=="blank" else "transceiver"
	for k in ["crystal","inclusion","instrument","log"]:
		if b.w.item(k)==e.name:return k
	if e.id.begins_with("proof/"):return "instrument"
	return "log"

static func draw(b)->void:
	var body:=F.leaves(b)
	_index(b,body[0])
	var r:Rect2=body[1]
	var e:Dictionary=b.current()
	if e.is_empty():
		D.heading(b,r,b.tabs[b.tab],"No results")
		D.note(b,r.grow_individual(0.,-150.,0.,0.),"Try a shorter search or switch to another tab.")
		return
	var key:String=e.id.get_slice("/",1)
	if e.id.begins_with("method/") and e.details.get("standard","") in b.w.net.recipes:
		_comparison(b,r,e,b.w.net.recipes[key],b.w.net.recipes[e.details.standard])
	elif e.id.begins_with("tech/"):_upgrade(b,r,e,key)
	else:_field_record(b,r,e)

static func _symbol(b,c:Vector2)->void:
	# A section through the analysis cell, with the sample on its slide.
	var outline:=PackedVector2Array()
	for p in [Vector2(-10,-22),Vector2(-10,-4),Vector2(-25,19),Vector2(-22,23),
			Vector2(22,23),Vector2(25,19),Vector2(10,-4),Vector2(10,-22)]:
		outline.append(c+p)
	b.draw_polyline(outline,D.PAPER,3.4,true)
	b.draw_line(c+Vector2(-16,-23),c+Vector2(16,-23),D.PAPER,4.)
	b.draw_colored_polygon(PackedVector2Array([c+Vector2(-9,4),c+Vector2(9,4),
		c+Vector2(17,17),c+Vector2(-17,17)]),D.ORANGE)
	b.draw_circle(c+Vector2(2,-5),2.9,D.ORANGE)
	b.draw_circle(c+Vector2(-2,-13),2.,D.ORANGE)

static func _index(b,r:Rect2)->void:
	var mid:=r.position+Vector2(0.,56.)
	_symbol(b,mid+Vector2(28,0))
	b.copy(mid+Vector2(71,-3),"Research",42,D.LIGHT,D.TITLE)
	var wide:=minf(r.size.x*.422,r.size.x-243.)
	F.search(b,Rect2(r.end.x-wide,mid.y-28.,wide,55.))
	D.rule(b,r.position+Vector2.DOWN*100.,r.size.x,D.STEEL)
	F.tabs(b,Rect2(r.position.x,r.position.y+111.,r.size.x,62.))
	var area:=r.grow_individual(0,-192.,0,-72.)
	var cap:=maxi(5,mini(8,floori(area.size.y/85.)))
	b.capacity=cap
	b._reveal()
	var scrolling:bool=b.rows.size()>cap
	var width:=area.size.x-(28. if scrolling else 0.)
	var step:=area.size.y/cap
	for i in range(b.top,mini(b.rows.size(),b.top+cap)):
		var box:=Rect2(area.position.x,area.position.y+(i-b.top)*step,width,step-2.)
		var e:Dictionary=b.rows[i]
		var key:String="row/"+e.id
		b.area(box,key,i)
		_row(b,box,e,i==b.selected,b.hovered==key)
	b.scrollbar(Rect2(area.end.x-19.,area.position.y,19.,area.size.y),b.top,cap,b.rows.size())
	if b.rows.is_empty():b.copy(area.position+Vector2(11,30),"No entries",24,D.SILVER)
	D.rule(b,Vector2(r.position.x,r.end.y-66.),r.size.x,D.STEEL)
	F.footer(b,r)

static func _row(b,r:Rect2,e:Dictionary,active:bool,hover:bool)->void:
	if active or hover:
		b.draw_rect(r,D.LIFT if active else Color("25353b"))
		b.draw_rect(Rect2(r.position,Vector2(6.,r.size.y)),D.ORANGE if active else D.STEEL)
	var y:=r.get_center().y
	var key:=_specimen(b,e)
	var x:=r.position.x+104.
	var edge:=r.end.x-12.
	Art.specimen(b,key,Vector2(r.position.x+54.,y),minf(78.,r.size.y-6.))
	var caption:String=e.note
	var label:String=e.readout
	if e.id.begins_with("tech/"):
		caption=TOPICS[e.id.get_slice("/",1)][1]
		if label not in ["READY","FITTED"]:label=""
	elif e.id.begins_with("method/"):
		caption=b.w.item(key)
		if label!="KNOWN":label=""
	if active:
		b.chevron(Vector2(edge-6.,y),Vector2.RIGHT,8.,D.PAPER,2.75)
		edge-=30.
	if label in ["FITTED","KNOWN","READY"]:
		D.Marks.draw(b,"checkmark" if label!="READY" else "upgrade",Rect2(edge-34.,y-16.,32.,32.),D.MINT)
		edge-=45.
	var width:=edge-x
	D.fit(b,Vector2(x,y-15.),e.name,28,width,D.LIGHT,D.TITLE)
	D.fit(b,Vector2(x,y+16.),caption,21,width,D.SILVER)

static func _field_record(b,r:Rect2,e:Dictionary)->void:
	var key:=_specimen(b,e)
	D.heading(b,r,b.tabs[b.tab],e.name,e.readout)
	var row:=r.grow_individual(0,-147.,0,-119.)
	var size:=minf(row.size.x*.411,row.size.y*.73)
	var swatch:=Rect2(row.end.x-size,row.position.y,size,size)
	Art.study(b,swatch,key)
	Art.specimen(b,key,Vector2(swatch.get_center().x,swatch.end.y+99.),136.,true)
	var brief:=row.grow_individual(0,0,-size-36.,0)
	D.fit(b,brief.position+Vector2.DOWN*24.,e.note,26,brief.size.x,D.INK,b.strong)
	D.rule(b,brief.position+Vector2.DOWN*61.,brief.size.x,D.RULE)
	D.note(b,brief.grow_individual(0,-95.,0,0),e.description,25,D.NOTE)
	if e.verb!="":
		D.rule(b,Vector2(r.position.x,r.end.y-92.),r.size.x)
		F.actions(b,r,e)

static func _comparison(b,r:Rect2,e:Dictionary,alt:Dictionary,base:Dictionary)->void:
	var k:String=alt.outputs.keys()[0]
	var unlocked:bool=e.readout=="KNOWN"
	var phase:String=b.w.career.ERAS[alt.era]
	D.heading(b,r,"Alternate method    /    "+phase,e.name,"Known" if unlocked else "Study required",D.GREEN if unlocked else D.NOTE)
	var top:=r.position.y+128.
	var study_height:=floorf(r.size.y*.299)
	var rect:=Rect2(r.position.x,top,r.size.x,study_height)
	var image_width:=minf(r.size.x*.392,study_height*1.23)
	var image:=Rect2(rect.end.x-image_width,rect.position.y-3.,image_width,study_height-9.)
	Art.study(b,image,k)
	var text_width:=r.size.x-image_width-12.
	var info:=Vector2(r.position.x,top+46.)
	var title:String=b.w.item(k)
	D.fit(b,info,title,43,text_width,D.INK,D.TITLE)
	var size:=minf(81.,study_height*.282)
	D.Prints.draw(b,alt.maker,Rect2(info.x-3.,info.y+35.,size,size))
	var at:=info+Vector2(size+13.,35.+size*.5)
	D.fit(b,at,b.w.net.cards[alt.maker].name,25,text_width-size-13.,D.INK,b.strong)
	var data:=Vector2(info.x,rect.end.y-78.)
	var rate:float=60.*alt.outputs[k]/float(alt.seconds)
	var old_rate:float=60.*base.outputs[k]/float(base.seconds)
	var wh:float=alt.kw*alt.seconds/(3.6*alt.outputs[k])
	var old_wh:float=base.kw*base.seconds/(3.6*base.outputs[k])
	_delta(b,data,rate,old_rate,"Output per minute",text_width*.49,false)
	_delta(b,data+Vector2(text_width*.51,0.),wh,old_wh,"Energy per unit",text_width*.48,true)
	var end:=r.end.y-121.
	var header:=Vector2(r.position.x,rect.end.y+2.)
	var w:=r.size.x
	var labels:=["Process","Inputs","Outputs","Per minute"]
	var widths:=[0.,.233,.51,.789,1.]
	D.rule(b,header,w,D.INK,3.)
	for i in 4:
		D.fit(b,header+Vector2(w*widths[i]+(10. if i!=0 else 0.),33.),labels[i],27,w*(widths[i+1]-widths[i])-10.,D.INK,D.TITLE)
	var height:=(end-header.y-58.)*.5
	var stripe:=Rect2(header+Vector2(0.,58.),Vector2(w,height))
	_formula(b,stripe,base,false,k,widths)
	stripe.position.y+=height
	_formula(b,stripe,alt,true,k,widths)
	D.rule(b,Vector2(r.position.x,end),w,D.INK,2.)
	var action:String="View finds" if e.verb=="Finds" else e.verb
	F.guidance(b,r,e,e.details.guidance,action)

static func _delta(b,pos:Vector2,value:float,old:float,label:String,width:float,less:bool)->void:
	var ratio:=(value/old-1.)*100. if old>0. else 0.
	var color:=D.NOTE if absf(ratio)<.5 else (D.GREEN if (ratio<0.)==less else D.RED)
	var caption:="Same" if absf(ratio)<.5 else ("%+.0f%%"%ratio)
	D.fit(b,pos,caption,52,width,color,D.TITLE)
	D.fit(b,pos+Vector2.DOWN*44.,label,22,width,D.NOTE)

static func _formula(b,r:Rect2,recipe:Dictionary,alt:bool,k:String,widths:Array)->void:
	var w:=r.size.x
	var pos:=r.position
	var middle:=Vector2(pos.x,r.get_center().y)
	D.rule(b,pos,w,D.RULE)
	var step:=minf(33.,r.size.y*.254)
	var width:float=w*widths[1]
	D.fit(b,middle-Vector2.DOWN*step,"Alternate" if alt else "Standard",31,width-9.,D.INK,D.TITLE)
	D.fit(b,middle,b.w.net.cards[recipe.maker].name,21,width-6.,D.NOTE)
	D.fit(b,middle+Vector2.DOWN*step,"%.1f s   %.2f kW"%[recipe.seconds,recipe.kw],21,width-6.,D.NOTE)
	for i in [1,2]:
		var form:Dictionary=recipe.inputs if i==1 else recipe.outputs
		var items:=form.keys()
		var n:=maxi(1,items.size())
		var h:=minf(74.,(r.size.y-12.)/n)
		var side:=minf(58.,minf(w*.061,h-3.))
		var x:float=pos.x+widths[i]*w+6.
		var wide:float=w*(widths[i+1]-widths[i])-13.
		for j in n:
			var y:=middle.y+h*(j-.5*(n-1))
			var area:=Rect2(x,y-side*.5,side,side)
			if items.is_empty():
				D.Marks.draw(b,"seam",area,D.INK)
				D.fit(b,Vector2(x+side+8.,y),"Seam",22,wide-side-9.,D.INK)
			else:
				var item:String=items[j]
				D.Parts.draw(b,item,area)
				var text:String="%d × "%form[item]+b.w.item(item)
				_ingredient(b,Vector2(x+side+9.,y),wide-side-9.,h,text)
	var out:=int(recipe.outputs[k])
	var at:=middle+Vector2(w*widths[3]+10.,0.)
	var space:float=r.end.x-at.x
	var ship:=60.*out/float(recipe.seconds)
	var cost:float=recipe.kw*recipe.seconds/(3.6*out)
	D.fit(b,at-Vector2.DOWN*18.,"%.2f"%ship,39,space,D.INK,D.TITLE)
	D.fit(b,at+Vector2.DOWN*22.,"%.2f Wh each"%cost,21,space,D.NOTE)

static func _upgrade(b,r:Rect2,e:Dictionary,k:String)->void:
	var w:Node=b.w
	var tech:Array=w.career.TECH[k]
	var terms:Dictionary=e.details.terms
	var fitted:bool=e.details.fitted
	var hint:="Installed" if fitted else ("Ready to install" if terms.ready else "Not installed")
	D.heading(b,r,"Technology    /    "+w.career.ERAS[tech[0]],e.name,hint,D.GREEN if fitted or terms.ready else D.NOTE)
	var key:String=TOPICS[k][0]
	var study:=Rect2(r.position.x,r.position.y+133.,r.size.x,r.size.y*.386)
	var image:=Rect2(study.end.x-study.size.x*.43,study.position.y,study.size.x*.43,study.size.y-18.)
	Art.study(b,image,key)
	var at:=study.position+Vector2(0.,43.)
	var width:=image.position.x-at.x-15.
	D.fit(b,at,TOPICS[k][1],40,width,D.INK,D.TITLE)
	D.note(b,Rect2(at+Vector2.DOWN*43.,Vector2(width,130.)),tech[4],25)
	var next:=Vector2(at.x,study.end.y-69.)
	D.Prints.draw(b,tech[2],Rect2(next-Vector2(0,47),Vector2.ONE*94.))
	var ready:bool=terms.here or fitted or w.sandbox
	D.fit(b,next+Vector2(107,-17),w.works.cards[tech[2]].name,26,width-109.,D.INK,b.strong)
	D.fit(b,next+Vector2(107,16),"Installed" if fitted else "In range" if ready else "Out of range",22,width-109.,D.GREEN if ready else D.RED)
	var p:=Vector2(study.position.x,study.end.y+9.)
	D.rule(b,p,r.size.x,D.INK,3.)
	D.fit(b,p+Vector2.DOWN*37.,"Installation cost" if fitted else "Materials",32,r.size.x*.62,D.INK,D.TITLE)
	b.copy(Vector2(r.end.x,p.y+37.),"Paid" if fitted else "Have / Need",22,D.NOTE,b.strong,1.)
	p.y+=71.
	var terms_items:Dictionary=tech[3]
	var row:=minf(113.,(r.end.y-p.y-122.)/terms_items.size())
	for item:String in terms_items:
		var need:int=terms_items[item]
		var count:int=need if fitted or w.unlimited else e.details.stock.get(item,0)
		var ink:=D.GREEN if count>=need else D.RED
		var side:=minf(row-6.,92.)
		var mid:=p+Vector2.DOWN*row*.5
		D.rule(b,p,r.size.x)
		D.Parts.draw(b,item,Rect2(mid.x,mid.y-side*.5,side,side))
		D.fit(b,mid+Vector2(side+17.,0),w.item(item),26,r.size.x*.63-side-20.,D.INK,b.strong)
		if not fitted:D.rule(b,Vector2(r.end.x-r.size.x*.318,mid.y-4.),r.size.x*.156,D.FAINT,8.)
		if not fitted:D.rule(b,Vector2(r.end.x-r.size.x*.318,mid.y-4.),r.size.x*.156*minf(1.,float(count)/need),ink,8.)
		var amount:=str(need) if fitted else "Unlimited" if w.unlimited else "%d / %d"%[count,need]
		D.fit(b,Vector2(r.end.x,mid.y),amount,29,r.size.x*.14,ink,D.TITLE,1.)
		p.y+=row
	var line:=Vector2(p.x,r.end.y-109.)
	D.rule(b,line,r.size.x)
	var info:String="Install at a powered "+str(w.works.cards[tech[2]].name).to_lower()+" in a sealed room."
	if tech[2]=="workbench":info="Install at the workbench in Hearth or a Research wing."
	if fitted:info="Available throughout this settlement."
	elif w.sandbox:info="Sandbox • No workbench required."
	elif not terms.available:info="Available from "+w.career.ERAS[tech[0]]+"."
	elif terms.ready:info="Install here using local stock."
	elif terms.here:info="Gather the remaining parts and return to this room."
	F.guidance(b,r,e,info)

static func _ingredient(b,p:Vector2,width:float,height:float,text:String)->void:
	# Full item names are essential when choosing among similar machine parts.
	# A narrow folio gets up to two lines, with a fixed leading at each size.
	if b.measure(text,21,b.strong)<=width:
		D.fit(b,p,text,22,width,D.INK,b.strong)
		return
	var size:=mini(23,floori(height*.45))
	if b.measure(text,21,D.TITLE)<=width:
		D.fit(b,p,text,24,width,D.INK,D.TITLE)
		return
	size=clampi(size,18,23)
	var rows:PackedStringArray=b.wrap_text(text,size,width,D.TITLE)
	while rows.size()>2 and size>17:
		size-=1
		rows=b.wrap_text(text,size,width,D.TITLE)
	var step:=minf(height*.5,size*1.13)
	for i in rows.size():
		D.fit(b,p+Vector2(0.,(i-.5*(rows.size()-1))*step),rows[i],size,width,D.INK,D.TITLE)
