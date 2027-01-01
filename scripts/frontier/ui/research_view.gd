extends RefCounted
## The analysis bench keeps its index, inspection surface and instrument controls
## in one coordinate space. Larger UI settings reflow the sheet, including on 4:3.
## All unlocks and inventory changes remain in Science and Book.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const F:=preload("res://scripts/frontier/ui/folio.gd")
const Art:=preload("res://scripts/frontier/ui/studies.gd")
const Figures:=preload("res://scripts/frontier/ui/research_diagrams.gd")
const Science:=preload("res://scripts/frontier/ui/science.gd")
const TOPICS:={
	"construction":["frame","Larger blueprints"],
	"geology":["instrument","Scientific finds"],
	"processing":["gear","Faster fabrication"],
	"logistics":["motor","Pack capacity"],
	"energy":["battery_cell","Lamp endurance"],
	"life":["scrubber","Extended EVA"],
	"robotics":["controller","Remote construction"],
	"orbit":["flight_rack","Flight pack"]
}

static func _specimen(b,e:Dictionary)->String:
	var key:String=e.id.get_slice("/",1)
	match e.id.get_slice("/",0):
		"tech":return TOPICS[key][0]
		"probe","evidence":return e.details.item
		"cores":return key
		"method":return b.w.net.recipes[key].outputs.keys()[0]
		"search","blank","terminal":return "instrument" if e.id=="search" else "log" if e.id=="blank" else "transceiver"
	for k in ["crystal","inclusion","instrument","log"]:
		if b.w.item(k)==e.name:return k
	if e.id.begins_with("proof/"):return "instrument"
	return "log"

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

static func draw(b)->void:
	var size:=Vector2(minf(1868.,b.span.x-32.),minf(1040.,b.span.y-32.)).floor()
	var shell:=Rect2((b.center-size*.5).round(),size)
	var spine:=maxf(478.,floorf(size.x*.315))
	var width:=size.x-spine
	b.draw_rect(Rect2(Vector2.ZERO,b.span),Color(.01,.015,.02,.64))
	b.draw_rect(shell,D.DARK)
	var head:=Rect2(shell.position,Vector2(size.x,96.))
	_header(b,head,spine)
	var left:=Rect2(head.position.x,head.end.y,spine,size.y-96.)
	_index(b,left.grow_individual(-19.,0.,-19.,0.))
	var paper:=Rect2(left.end.x,head.end.y,width,left.size.y)
	D.face(b,paper)
	var r:=paper.grow_individual(-33.,-18.,-31.,-22.)
	var e:Dictionary=b.current()
	var bill:Dictionary=b.science.present(b,e)
	if e.is_empty():
		_title(b,r,"No matches",b.tabs[b.tab],D.NOTE)
		D.note(b,r.grow_individual(0.,-113.,0.,0.),"Try a shorter search or clear it to see this section.",27)
		return
	var key:String=e.id.get_slice("/",1)
	if e.id.begins_with("method/") and e.details.get("standard","") in b.w.net.recipes:
		_comparison(b,r,e,b.w.net.recipes[key],b.w.net.recipes[e.details.standard])
	elif e.id.begins_with("tech/"):_upgrade(b,r,e,key,bill)
	else:_field_record(b,r,e)

static func _header(b,r:Rect2,spine:float)->void:
	var c:=r.position+Vector2(50,47)
	_symbol(b,c)
	b.copy(c+Vector2(48,-15),"Research",42,D.LIGHT,D.TITLE)
	var phase:String=b.w.career.name_for()
	if b.w.sandbox:phase="Sandbox"
	elif b.w.career.era<9:phase="Era %02d   ·   "%(b.w.career.era+1)+phase
	D.fit(b,c+Vector2(48,22),phase,23,spine-111.,D.SILVER,b.strong)
	var x:=r.position.x+spine
	var right:=r.end.x-159.
	var edge:=76.
	var tabs:=Rect2(x+edge,r.position.y+4.,right-x-2.*edge,r.size.y-8.)
	b.tab_area=tabs
	var sum:=0.
	for name in b.tabs:sum+=b.measure(name,29,D.TITLE)
	var extra:float=(tabs.size.x-sum)/b.tabs.size()
	var start:=tabs.position.x
	for i in b.tabs.size():
		var w:float=b.measure(b.tabs[i],29,D.TITLE)+extra
		var tab:=Rect2(start,tabs.position.y,w,tabs.size.y)
		var key:="tab/"+str(i)
		b.area(tab,key)
		if b.hovered==key or b.pressed(key):b.draw_rect(tab,D.STEEL if b.pressed(key) else D.LIFT)
		D.fit(b,tab.get_center(),b.tabs[i],29,w-10.,D.LIGHT if b.tab==i else D.SILVER,D.TITLE,.5,23)
		if i==b.tab:D.rule(b,tab.position+Vector2(4.,tab.size.y-6.),w-8.,D.ORANGE,6.)
		start+=w
	for i in 2:
		var key:="next_tab" if i else "prev_tab"
		var slot:=Rect2(tabs.end.x if i else x,tabs.position.y,edge,tabs.size.y)
		b.area(slot,key)
		if b.hovered==key or b.pressed(key):b.draw_rect(slot,D.STEEL if b.pressed(key) else D.LIFT)
		var cap:=Rect2(slot.get_center()-Vector2(24.,21.),Vector2(48.,42.))
		b.draw_rect(cap,D.SILVER,false,2.)
		b.copy(slot.get_center(),(["LB","RB"] if b.inputs.pad else ["Q","E"])[i],23,D.LIGHT,b.strong,.5)
	var back:=Rect2(right+6.,tabs.position.y,147.,tabs.size.y)
	b.area(back,"back")
	if b.hovered=="back" or b.pressed("back"):b.draw_rect(back,D.STEEL if b.pressed("back") else D.LIFT)
	var at:=Vector2(back.position.x+12.,back.get_center().y)
	at.x+=D.key(b,at,"B" if b.inputs.pad else "Esc",true)+12.
	b.copy(at,"Back",24,D.LIGHT,b.strong)

static func _title(b,r:Rect2,name:String,status:String,ink:Color)->void:
	var at:=r.position+Vector2.DOWN*27.
	var sw:float=minf(b.measure(status,29,D.TITLE),r.size.x*.36) if status else 0.
	D.fit(b,at,name,54,r.size.x-sw-25.,D.INK,D.TITLE,0.,32)
	D.fit(b,Vector2(r.end.x,at.y+1.),status,29,sw,ink,D.TITLE,1.,23)
	D.rule(b,r.position+Vector2.DOWN*67.,r.size.x,D.INK,2.5)

static func _index(b,r:Rect2)->void:
	var count:=""
	if b.tab==0:count="%d / %d installed"%[b.w.career.tech.size(),b.w.career.TECH.size()]
	elif b.tab==1:
		var n:=0
		var known:=0
		for recipe in b.w.net.recipes.values():
			if not recipe.alternate or recipe.get("expedition",false):continue
			n+=1
			if b.w.sandbox or b.w.net.learned.has(recipe.id):known+=1
		count="%d / %d studied"%[known,n]
	var extent:float=b.measure(count,23,D.TITLE)+22. if count and not b.searching and not b.query else 0.
	F.search(b,Rect2(r.position.x,r.position.y+8.,r.size.x-extent,64.))
	if extent:D.fit(b,Vector2(r.end.x,r.position.y+40.),count,23,extent-13.,D.SILVER,D.TITLE,1.)
	var area:=r.grow_individual(0.,-85.,0.,-68.)
	var pitch:=79. if b.tab==0 else 98.
	var cap:=clampi(floori(area.size.y/pitch),5,8)
	b.capacity=cap
	b._reveal()
	var bar:=clampf(35./F.pixel_scale(b),44.,69.) if b.rows.size()>cap else 0.
	var step:=area.size.y/cap
	for i in range(b.top,mini(b.rows.size(),b.top+cap)):
		var box:=Rect2(area.position.x,area.position.y+(i-b.top)*step,area.size.x-bar-(5. if bar else 0.),step-4.)
		var e:Dictionary=b.rows[i]
		b.area(box,"row/"+e.id,i)
		_row(b,box,e,i==b.selected)
	b.scrollbar(Rect2(area.end.x-bar,area.position.y,bar,area.size.y),b.top,cap,b.rows.size())
	if b.rows.is_empty():b.copy(area.position+Vector2(12,32),"No entries",25,D.SILVER)
	D.rule(b,Vector2(r.position.x,r.end.y-60.),r.size.x,D.STEEL)
	if b.message or b.searching:
		F.footer(b,r.grow_individual(0,0,0,7.))
		return
	var nav:="D-pad  ·  Select" if b.inputs.pad else "↑ ↓  Select"
	if bar:nav+="      LT RT  ·  Page" if b.inputs.pad else "      PgUp PgDn  Page"
	else:nav+="      LB RB  ·  Tab" if b.inputs.pad else "      Q E  Tab"
	D.fit(b,Vector2(r.position.x+8.,r.end.y-30.),nav,23,r.size.x-16.,D.SILVER,b.strong)

static func _row(b,r:Rect2,e:Dictionary,active:bool)->void:
	var id:String="row/"+e.id
	var hover:bool=b.hovered==id
	if active or hover:
		b.draw_rect(r,D.STEEL if b.pressed(id) else D.LIFT if active else Color("243337"))
		b.draw_rect(r,D.FOCUS if active else D.SILVER,false,2.)
	if active:b.draw_rect(Rect2(r.position,Vector2(7.,r.size.y)),D.ORANGE)
	var y:=r.get_center().y
	var key:=_specimen(b,e)
	var side:=minf(79.,r.size.y-5.)
	var x:=r.position.x+side+18.
	var edge:=r.end.x-13.
	Art.specimen(b,key,Vector2(r.position.x+side*.5+11.,y),side)
	var caption:String=e.note
	var state:=""
	var color:=D.SILVER
	if e.id.begins_with("tech/"):
		caption=TOPICS[e.id.get_slice("/",1)][1]
		var terms:Dictionary=e.details.terms
		state="Installed" if e.details.fitted else "Ready" if terms.ready else "Available" if terms.available else e.readout.capitalize()
		if e.details.fitted or terms.ready:color=D.MINT
		elif terms.available:color=Color("ffca91")
	elif e.id.begins_with("method/"):
		caption=b.w.item(key)
		if e.readout=="KNOWN":
			state="Studied"
			color=D.MINT
		elif e.details.source:
			state="Ready"
			color=Color("ffca91")
	elif e.readout:state=e.readout.capitalize()
	var span:=edge-x
	var sw:float=b.measure(state,23,D.TITLE)+11. if state else 0.
	var lower:bool=b.measure(e.name,27,D.TITLE)>span-sw
	D.fit(b,Vector2(x,y-16.),e.name,30,span if lower else span-sw,D.LIGHT,D.TITLE,0.,22)
	D.fit(b,Vector2(x,y+16.),caption,23,span-sw if lower else span,D.SILVER)
	if state:D.fit(b,Vector2(edge,y+16. if lower else y-15.),state,23,sw-10.,color,D.TITLE,1.)

static func _actions(b,r:Rect2,e:Dictionary,text:String)->void:
	var line:=Vector2(r.position.x,r.end.y-94.)
	D.rule(b,line,r.size.x,D.RULE,2.)
	var end:=r.end.x
	for id in ["apply","aux"]:
		var label:String=e.verb if id=="apply" else e.aux
		if not label:continue
		if label=="Finds":label="View finds"
		var key:="X" if id=="aux" else "A" if b.inputs.pad else "Enter"
		var width:float=b.measure(label,24,b.strong)+b.measure(key,22,b.strong)+66.
		var slot:=Rect2(end-width,r.end.y-73.,width,72.)
		b.area(slot,id)
		var primary:bool=id=="apply"
		var hot:bool=b.hovered==id or b.pressed(id)
		var spend:bool=label=="Install" or label.begins_with("Confirm")
		if primary or spend:
			b.draw_rect(slot,D.RED if spend else D.INK)
			if hot:b.draw_rect(slot.grow(-3.),D.ORANGE if b.pressed(id) else D.FOCUS,false,3.)
		else:
			b.draw_rect(slot,D.LIGHT if hot else D.PAPER)
			b.draw_rect(slot,D.INK if hot else D.RULE,false,2.)
		var at:=Vector2(slot.position.x+16.,slot.get_center().y)
		at.x+=D.key(b,at,key,primary or spend)+13.
		D.fit(b,at,label,24,slot.end.x-at.x-9.,D.LIGHT if primary or spend else D.INK,b.strong)
		end=slot.position.x-14.
	var width:=end-r.position.x-8.
	var px:=23
	var lines:PackedStringArray=b.wrap_text(text,px,width)
	while lines.size()>3 and px>20:
		px-=1
		lines=b.wrap_text(text,px,width)
	for i in lines.size():
		D.fit(b,Vector2(r.position.x,r.end.y-42.+(i-(lines.size()-1)*.5)*27.),lines[i],px,width,D.NOTE)

static func _field_record(b,r:Rect2,e:Dictionary)->void:
	var key:=_specimen(b,e)
	_title(b,r,e.name,e.readout.capitalize(),D.GREEN if e.readout in ["FITTED","RECOVERED","ONLINE"] else D.NOTE)
	var row:=r.grow_individual(0,-106.,0,-115.)
	var side:=minf(row.size.x*.39,row.size.y*.65)
	var swatch:=Rect2(row.end.x-side,row.position.y,side,side)
	Art.study(b,swatch,key)
	Art.specimen(b,key,Vector2(swatch.get_center().x,swatch.end.y+86.),123.,true)
	var brief:=row.grow_individual(0,0,-side-35.,0)
	D.fit(b,brief.position+Vector2.DOWN*24.,e.note,28,brief.size.x,D.INK,b.strong)
	D.rule(b,brief.position+Vector2.DOWN*61.,brief.size.x,D.RULE)
	D.note(b,brief.grow_individual(0,-85.,0,0),e.description,26,D.NOTE)
	if e.verb:_actions(b,r,e,"")

static func _comparison(b,r:Rect2,e:Dictionary,alt:Dictionary,base:Dictionary)->void:
	var item:String=alt.outputs.keys()[0]
	var known:bool=e.readout=="KNOWN"
	var state:="Study complete" if known else "Ready to study" if e.details.source else "Study required"
	_title(b,r,e.name,state,D.GREEN if known or e.details.source else D.NOTE)
	var top:=r.position.y+78.
	var end:=r.end.y-105.
	var w:=r.size.x
	var h:=minf(218.,r.size.y*.233)
	var side:=minf(h-4.,w*.18)
	var y:=top+h*.5
	Art.study(b,Rect2(r.position.x,y-side*.5,side,side),item)
	var x:=r.position.x+side+11.
	var label:=Vector2(x,y-57.)
	var span:=r.position.x+w*.582-x
	D.fit(b,label,b.w.item(item),36,span,D.INK,D.TITLE)
	D.fit(b,label+Vector2.DOWN*53.,"Production from Era %02d"%(alt.era+1),23,span,D.NOTE,b.strong)
	D.fit(b,label+Vector2.DOWN*86.,b.w.career.ERAS[alt.era],25,span,D.INK,D.TITLE)
	var old:=Science.performance(b.w,base)
	var alternative:=Science.performance(b.w,alt)
	var at:=Vector2(r.position.x+w*.59,y-24.)
	_delta(b,at,alternative.rate,old.rate,"Output / min",w*.197,false)
	_delta(b,at+Vector2.RIGHT*w*.213,alternative.wh,old.wh,"Wh per unit",w*.197,true)
	var header:=Vector2(r.position.x,top+h)
	var labels:=["Process","Inputs","Outputs","Per minute"]
	var widths:=[0.,.228,.509,.79,1.]
	D.rule(b,header,w,D.INK,3.)
	for i in 4:
		D.fit(b,header+Vector2(w*widths[i]+(9. if i else 0.),29.),labels[i],27,w*(widths[i+1]-widths[i])-10.,D.INK,D.TITLE)
	var height:=(end-header.y-56.-37.)*.5
	var stripe:=Rect2(header+Vector2(0.,56.),Vector2(w,height))
	_formula(b,stripe,base,old,false,widths)
	stripe.position.y+=height
	_formula(b,stripe,alt,alternative,true,widths)
	D.fit(b,Vector2(r.position.x,end-12.),"Full speed, no upgrades. Energy is per unit of "+b.w.item(item).to_lower()+".",22,w,D.NOTE)
	_actions(b,r,e,e.details.guidance)

static func _delta(b,pos:Vector2,value:float,old:float,label:String,width:float,less:bool)->void:
	var ratio:=(value/old-1.)*100. if old>0. else 0.
	var color:=D.NOTE if absf(ratio)<.5 else (D.GREEN if (ratio<0.)==less else D.RED)
	var caption:="Same" if absf(ratio)<.5 else ("%+.0f%%"%ratio)
	D.fit(b,pos,caption,52,width,color,D.TITLE)
	D.fit(b,pos+Vector2.DOWN*47.,label,24,width,D.NOTE,b.strong)

static func _formula(b,r:Rect2,recipe:Dictionary,perf:Dictionary,alt:bool,widths:Array)->void:
	var w:=r.size.x
	var pos:=r.position
	var middle:=Vector2(pos.x,r.get_center().y)
	D.rule(b,pos,w,D.RULE)
	var step:=minf(33.,r.size.y*.254)
	var width:float=w*widths[1]
	D.fit(b,middle-Vector2.DOWN*step,"Alternate" if alt else "Standard",31,width-9.,D.INK,D.TITLE)
	D.fit(b,middle,b.w.net.cards[recipe.maker].name,24,width-6.,D.NOTE,D.TITLE)
	D.fit(b,middle+Vector2.DOWN*step,"%.1f s   %.2f kW"%[perf.seconds,perf.kw],21,width-6.,D.NOTE)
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
	var at:=middle+Vector2(w*widths[3]+10.,0.)
	var space:float=r.end.x-at.x
	D.fit(b,at-Vector2.DOWN*18.,"%.2f"%perf.rate,39,space,D.INK,D.TITLE)
	D.fit(b,at+Vector2.DOWN*22.,"%.2f Wh each"%perf.wh,21,space,D.NOTE)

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

static func _upgrade(b,r:Rect2,e:Dictionary,k:String,bill:Dictionary)->void:
	var w:Node=b.w
	var tech:Array=w.career.TECH[k]
	var terms:Dictionary=e.details.terms
	var fitted:bool=e.details.fitted
	var status:="Installed" if fitted else "Ready to install" if terms.ready else "Locked"
	if terms.available and not fitted and not terms.ready:
		status="Available · Need parts" if terms.missing else "Available · Visit station"
	var color:=D.GREEN if fitted or terms.ready else D.NOTE if terms.available else D.RED
	_title(b,r,e.name,status,color)
	var data:=Figures.comparison(w,k)
	var body:=r.grow_individual(0.,-77.,0.,-104.)
	var gate:=Rect2(body.position.x,body.end.y-r.size.y*.314,body.size.x,r.size.y*.314)
	var prose:=Rect2(gate.position.x,gate.position.y-75.,gate.size.x,69.)
	Figures.draw(b,Rect2(body.position,Vector2(body.size.x,prose.position.y-body.position.y-8.)),k,data)
	var use:float=minf(b.measure(data[2],27,D.TITLE)+31.,prose.size.x*.293)
	D.fit(b,Vector2(prose.position.x,prose.get_center().y),data[2],27,use-20.,D.GREEN,D.TITLE)
	var width:=prose.size.x-use
	var px:=24
	var lines:PackedStringArray=b.wrap_text(data[3],px,width)
	while lines.size()>2 and px>20:
		px-=1
		lines=b.wrap_text(data[3],px,width)
	for i in lines.size():
		b.copy(Vector2(prose.position.x+use,prose.get_center().y+(i-(lines.size()-1)*.5)*29.),lines[i],px,D.INK)
	D.rule(b,gate.position,gate.size.x,D.INK,2.5)
	var split:=floorf(gate.size.x*.48)
	_requirements(b,gate.grow_individual(0.,0.,split-gate.size.x-16.,0.),e,tech)
	_materials(b,gate.grow_individual(-split-16.,0.,0.,0.),e,tech)
	var info:=_instruction(w,e,tech,bill)
	_actions(b,r,e,info)

static func _requirements(b,r:Rect2,e:Dictionary,t:Array)->void:
	var w:Node=b.w
	var terms:Dictionary=e.details.terms
	var station:String=t[2]
	var era:int=t[0]
	D.fit(b,r.position+Vector2.DOWN*29.,"Era and station",29,r.size.x,D.INK,D.TITLE)
	var row:=(r.size.y-53.)*.5
	var side:=minf(row-8.,89.)
	for i in 2:
		var p:=r.position+Vector2.DOWN*(53.+row*i)
		D.rule(b,p,r.size.x)
		var icon:=Rect2(p+Vector2.DOWN*(row-side)*.5,Vector2.ONE*side)
		var at:=p+Vector2(side+14.,row*.5-17.)
		var width:=r.end.x-at.x
		var name:String=w.works.cards[station].name if i else w.career.ERAS[era]
		var hint:=""
		var passed:bool=terms.here if i else terms.available
		if i:
			D.Prints.draw(b,station,icon)
			hint="In reach" if terms.here else "Station needed here"
			if e.details.fitted:hint="Installation complete"
			if w.sandbox:hint="No station required"
			passed=passed or e.details.fitted
		else:
			b.ProgrammeView.patch(b,icon,era,not terms.available)
			hint="Era %02d   ·   "%(era+1)+("Complete" if w.career.era>era else "Current" if terms.available else "Locked")
			if w.career.project==era and era>w.career.era:hint="Era %02d   ·   Open early"%(era+1)
			if w.sandbox:hint="All eras available"
		D.fit(b,at,name,29,width,D.INK,D.TITLE,0.,22)
		D.fit(b,at+Vector2.DOWN*34.,hint,23,width,D.GREEN if passed else D.RED,b.strong)

static func _materials(b,r:Rect2,e:Dictionary,t:Array)->void:
	var fitted:bool=e.details.fitted
	var waived:bool=b.w.unlimited or (b.w.sandbox and fitted)
	var label:="Included" if waived else "Paid" if fitted else "Have / Need"
	var at:=r.position+Vector2.DOWN*29.
	D.fit(b,at,"Materials",29,r.size.x*.5,D.INK,D.TITLE)
	D.fit(b,Vector2(r.end.x,at.y),label,23,r.size.x*.5,D.NOTE,b.strong,1.)
	var parts:Dictionary=t[3]
	var row:=(r.size.y-53.)/parts.size()
	var p:=r.position+Vector2.DOWN*53.
	for item:String in parts:
		var need:int=parts[item]
		var count:int=e.details.stock.get(item,0)
		var ok:bool=fitted or waived or count>=need
		var ink:=D.GREEN if ok else D.RED
		var side:=minf(row-6.,88.)
		var mid:=p+Vector2.DOWN*row*.5
		D.rule(b,p,r.size.x)
		D.Parts.draw(b,item,Rect2(mid.x,mid.y-side*.5,side,side))
		var amount:="Free" if waived else "× %d"%need if fitted else "%d / %d"%[count,need]
		var span:float=minf(r.size.x*.31,b.measure(amount,30,D.TITLE)+8.)
		var name:=mid+Vector2(side+10.,0. if fitted or waived else -11.)
		D.fit(b,name,b.w.item(item),26,r.end.x-name.x-span-8.,D.INK,b.strong,0.,21)
		D.fit(b,Vector2(r.end.x,mid.y),amount,30,span,ink,D.TITLE,1.)
		if not fitted and not waived:
			var track:=Rect2(name+Vector2(0.,30.),Vector2(r.end.x-name.x-span-19.,8.))
			F.band(b,track,float(count)/need,ink,need)
		p.y+=row

static func _instruction(w:Node,e:Dictionary,t:Array,bill:Dictionary)->String:
	var terms:Dictionary=e.details.terms
	if w.sandbox and e.details.fitted:return "Included in Sandbox. No parts were spent."
	if e.details.fitted:return "Installed throughout this settlement."
	if not terms.available:return "Complete "+w.career.ERAS[t[0]-1]+" to unlock this upgrade."
	if not terms.here:
		if t[2]=="workbench":return "Use the bench in Hearth or W03, or a clear Work bench in a powered, breathable room."
		return "Reach a "+w.works.cards[t[2]].name+" in a powered, breathable room with a clear aisle."
	if not terms.ready:return "Gather the missing parts. Local stock includes your pack, parked Kestrel and depots within 22 m."
	if w.unlimited:return "Unlimited materials."
	if bill.get("missing",{}):return "Local stock changed. Review the parts again."
	var names:=PackedStringArray()
	var depots:=PackedStringArray()
	for source in bill.lines:
		if w.works.sites.get(source.id,{}).get("kind")=="depot":
			depots.append("%03d"%source.id)
		else:names.append("pack" if source.id==1 else "Kestrel")
	if depots:names.append(("depot " if depots.size()==1 else "depots ")+", ".join(depots))
	return "Install from "+" + ".join(names)+"."
