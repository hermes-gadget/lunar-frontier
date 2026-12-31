extends "res://scripts/ui/navigator.gd"
## Survey unit shared by the polar atlas layers. Cue numbers match
## the visor, including when a sample was exhausted after the pulse.
const Readouts:=preload("res://scripts/frontier/ui/readouts.gd")
const Sounding:=preload("res://scripts/frontier/geo/sounding.gd")
const Marks:=preload("res://scripts/frontier/ui/marks.gd")
const Swatches:=preload("res://scripts/frontier/ui/swatches.gd")
const Prints:=preload("res://scripts/frontier/ui/prints.gd")
const MODES:=["Survey","Caves","Power","Freight","Pressure","Sites","Regions"]
const SYMBOL:=["scanner","floor","power","logistics","pressure","sites","atlas"]
const CERAMIC:=Color("ebe8dc")
const GRAPHITE:=Color("151e23")
const RECESS:=Color("0d1418")
const SLATE:=Color("26353c")
const RIM:=Color("394b53")
const SIGNAL:=Color("ff793d")
const SEAGLASS:=Color("87e2c3")
const SIDE:=496.
var w:Node
var origin:=Vector2.ZERO
var metres:=1.
var layer:=0
var level:=0.
var area_map:=Rect2()
var rows:=[]
var cursor:=-1
var first:=0

func _bounds()->void:
	area_map=Rect2(16,172,span.x-SIDE-48.,span.y-250.)

func _button(r:Rect2,id:String,symbol:String,label:="",key:="",active:=false)->void:
	area(r,id)
	var lit:=hovered==id
	var fg:=GRAPHITE if active or lit else CERAMIC
	draw_rect(r,SIGNAL if lit else (CERAMIC if active else RIM))
	if active:draw_rect(Rect2(r.position,Vector2(r.size.x,4)),SIGNAL)
	var width:=0. if symbol.is_empty() else 30.
	if key:width+=maxf(27.,measure(key,18,strong)+16.)
	if label:width+=measure(label,21,strong)+(11. if width else 0.)
	var pos:=r.get_center()-Vector2(width*.5,0)
	if symbol:
		Marks.draw(self,symbol,Rect2(pos-Vector2(0,15),Vector2(30,30)),fg)
		pos.x+=30.
	if key:
		var cap:=Rect2(pos-Vector2(0,14),Vector2(maxf(27.,measure(key,18,strong)+16.),28))
		draw_rect(cap,fg)
		copy(cap.get_center(),key,18,GRAPHITE if fg==CERAMIC else CERAMIC,strong,.5)
		pos.x+=cap.size.x
	if label:copy(pos+Vector2(11. if key or symbol else 0.,0),label,21,fg,strong)

func _frame(log_open:=false,placing:=false)->void:
	var r:=area_map
	draw_rect(Rect2(0,0,span.x,r.position.y),GRAPHITE)
	draw_rect(Rect2(0,0,16,span.y),GRAPHITE)
	draw_rect(Rect2(0,r.end.y,span.x,span.y-r.end.y),GRAPHITE)
	draw_rect(Rect2(r.end.x,0,span.x-r.end.x,span.y),GRAPHITE)
	draw_rect(Rect2(16,14,span.x-32,82),CERAMIC)
	draw_rect(Rect2(16,14,85,82),SIGNAL)
	Marks.draw(self,"reference" if log_open else "atlas",Rect2(32,28,53,53),GRAPHITE)
	for x in [24.,93.,span.x-24.]:
		for y in [23.,87.]:
			draw_circle(Vector2(x,y),3,Color("566469"))
			line(Vector2(x-2,y+2),Vector2(x+2,y-2),GRAPHITE,1.)
	copy(Vector2(124,43),"FIELD JOURNAL" if log_open else "POLAR ATLAS",35,GRAPHITE,DISPLAY)
	clipped(Vector2(124,76),"%s     /     Survey %06d"%[w.sector(),w.world_seed],20,span.x-800.,SLATE,strong)
	if not placing:
		_button(Rect2(span.x-640,29,194,52),"journal","atlas" if log_open else "reference","Atlas" if log_open else "Journal","LT" if inputs.pad else "J")
		_button(Rect2(span.x-433,29,228,52),"marker","pinned","New marker","RT" if inputs.pad else "G")
	_button(Rect2(span.x-191,29,147,52),"back","","Back",inputs.hint("back"))
	if log_open:return
	var x:=r.position.x
	var tw:=(r.size.x-100.)/float(MODES.size())
	_button(Rect2(x,108,44,54),"layer-prev","","","LB" if inputs.pad else "Q")
	for i in MODES.size():
		_button(Rect2(x+51+tw*i,108,tw-4,54),"tab/"+str(i),SYMBOL[i] if tw>150. else "",MODES[i],"",i==layer)
	_button(Rect2(r.end.x-44,108,44,54),"layer-next","","","RB" if inputs.pad else "E")
	draw_rect(r.grow(1),RIM,false,2.)

func _bearing(delta:Vector3)->String:
	if delta.x*delta.x+delta.z*delta.z<.0001:
		if absf(delta.y)<.5:return "Here"
		return "Above" if delta.y>0. else "Below"
	var degrees:=Sounding.bearing(delta)
	var direction:String=["N","NE","E","SE","S","SW","W","NW"][roundi(degrees/45.)%8]
	return "%03d° %s"%[degrees,direction]

func _readout(row:Dictionary,index:int,r:Rect2)->void:
	var id:="readout/"+str(index)
	area(r,id)
	var hover:=hovered==id
	var on:=index==cursor
	var ink:=GRAPHITE if on else CERAMIC
	var note:=SLATE if on else Color("c2d1d2")
	var accent:=Color("075c53") if on else SEAGLASS
	draw_rect(r,CERAMIC if on else (RIM if hover else SLATE))
	if on or hover or row.alarm:
		draw_rect(Rect2(r.position,Vector2(5,r.size.y)),SIGNAL if on or hover else WARN)
	var p:=r.get_center()
	var tile:=Rect2(r.position.x+14.,p.y-39.,78.,78.)
	draw_rect(tile,GRAPHITE)
	if row.has("echo"):Swatches.draw(self,row.pin.item,tile.grow(-2))
	elif row.has("design"):Prints.draw(self,row.design,tile.grow(-1))
	elif row.has("symbol"):Marks.draw(self,row.symbol,tile.grow(-14),SIGNAL if row.alarm else SEAGLASS)
	else:Marks.draw(self,"warning" if row.alarm else SYMBOL[layer],tile.grow(-18),WARN if row.alarm else CERAMIC)
	var base:=Vector2(tile.end.x+16.,p.y)
	var width:=r.end.x-base.x-14.
	var vector:Vector3=row.pos-w.actor.position
	# Use separate lines for endpoints. The long names players give their
	# stations would otherwise hide the entire destination at small sizes.
	var title:String=row.get("departure",row.name)
	var distance:=Sounding.distance(vector.length())
	var bearing:=_bearing(vector)
	if row.has("echo"):
		draw_rect(Rect2(tile.position-Vector2(4,5),Vector2(25,25)),SEAGLASS)
		copy(tile.position+Vector2(8,7),str(row.number),19,GRAPHITE,strong,.5)
	var bold:=23
	while measure(title,bold,strong)>width and bold>19:bold-=1
	clipped(base-Vector2(0,34),title,bold,width,ink,strong)
	if row.has("destination"):
		clipped(base,("↔  " if row.get("paired",false) else "→  ")+row.destination,20,width,ink,strong)
		var state_colour:=Color("9d351c") if row.alarm and on else (WARN if row.alarm else accent)
		clipped(base+Vector2(0,34),row.detail,19,width-34.,state_colour,strong)
		if w.pilot.pin.get("pos")==row.pos:Marks.draw(self,"pinned",Rect2(r.end.x-44.,base.y+19.,29.,29.),accent)
		return
	if row.has("echo"):
		var quality:int=row.echo.get("confidence",0)
		var evidence:String="  ·  "+Sounding.QUALITY[quality]+" confidence" if quality>0 else ""
		if row.has("method"):
			var depth:float=row.echo.get("depth",row.pin.get("depth",0.))
			var profile:String="↓%.0f m"%depth if depth>=.5 else ("Ice lens" if row.pin.kind=="frost" else "Seam")
			var label:String=row.method+"  ·  "+profile
			var right:=0.
			if quality>0:
				right=45.
				for j in 3:
					var height:=8.+7.*j
					draw_rect(Rect2(base.x+width-34.+j*12.,base.y+10.-height,8.,height),accent if j<quality else Color(note,.28))
			if measure(label,19,strong)>width-right:label=w.book.Seam.method(w,row.pin.item,true)+"  ·  "+profile
			clipped(base,label,19,width-right,note,strong)
		else:
			clipped(base,row.detail+evidence,19,width,note)
	else:
		clipped(base,row.detail,19,width,Color("9d351c") if row.alarm and on else (WARN if row.alarm else note),strong)
	var guide:="%s   %s   %+d m"%[bearing,distance,roundi(vector.y)]
	var tracked:bool=w.pilot.pin.get("pos")==row.pos
	if vector.x*vector.x+vector.z*vector.z>=.0001:
		chevron(base+Vector2(8,34),Vector2.UP.rotated(deg_to_rad(Sounding.bearing(vector))),7.,accent,2.5)
	clipped(base+Vector2(26,34),guide,19,width-54.,accent,SMALL)
	if tracked:Marks.draw(self,"pinned",Rect2(r.end.x-44.,base.y+19.,29.,29.),accent)

func survey_item()->String:
	if layer!=0 or rows.is_empty():return ""
	var i:int=cursor if cursor>=0 else first
	if i>=rows.size():return ""
	var pin:Dictionary=rows[i].get("pin",{})
	return pin.item if pin.get("kind") in ["seam","frost"] else ""

func case_slot()->int:
	if layer!=5:return -1
	return rows.find_custom(func(row):return row.has("symbol"))

func _sidebar()->void:
	var x:=area_map.end.x+16.
	var y:=area_map.end.y
	var total:=rows.size()
	var pages:=ceili(float(total)/3.)
	var page_text:="%02d / %02d"%[1+first/3,pages] if pages>0 else ""
	var headline:String=Readouts.HEADINGS[layer]
	var survey:bool=survey_item()!=""
	var cases:=case_slot()
	var shortcut:=survey or cases>0
	if layer==0:headline="PULSE RETURNS"
	if cases>=0:headline="FIELD CASES" if cases==0 else "SITES"
	if shortcut and pages>1:headline=("PULSE" if survey else "SITES")+"  "+page_text
	draw_rect(Rect2(x,108,SIDE,y-108),RECESS)
	clipped(Vector2(x+15,134),headline,21,163 if shortcut and pages>1 else 262 if pages>1 else 266 if shortcut else 366,SEAGLASS,SMALL)
	if shortcut:
		var action:="Oxygen kit" if survey_item()=="frost" else "Mining kit"
		if cases>0:action="First site" if cursor>=cases else "Field cases"
		_button(Rect2(x+SIDE-(311. if pages>1 else 205.),111,193.,48.),"mining" if survey else "cases","",action,"LS" if inputs.pad else "K")
	else:copy(Vector2(x+SIDE-(126 if pages>1 else 18),134),page_text,19,SUB,SMALL,1.)
	if pages>1:
		_button(Rect2(x+SIDE-110,111,48,46),"prev","back")
		_button(Rect2(x+SIDE-56,111,48,46),"next","forward")
	var pin_top:=y-252.
	var height:=(pin_top-207.)/3.
	for i in range(first,mini(total,first+3)):
		_readout(rows[i],i,Rect2(x+6,168+height*(i-first),SIDE-12,height-5))
	if rows.is_empty():
		var centre:=Vector2(x+SIDE*.5,(166.+pin_top)*.5-39.)
		Marks.draw(self,SYMBOL[layer],Rect2(centre-Vector2(52,73),Vector2.ONE*104),RIM)
		paragraph(centre+Vector2(0,68),Readouts.EMPTY[layer],23,SIDE-65.,TEXT,null,1.4,.5)
	else:
		copy(Vector2(x+SIDE*.5,pin_top-18.),"D-pad   Select         A   Track" if inputs.pad else "↑ ↓    Select         Enter   Track",19,SUB,strong,.5)
	draw_rect(Rect2(x+6.,pin_top,SIDE-12.,246.),SLATE)
	Marks.draw(self,"pin",Rect2(x+20,pin_top+16,29,29),SIGNAL)
	copy(Vector2(x+61,pin_top+31),"TRACKING",20,SIGNAL,SMALL)
	var pin:Dictionary=w.pilot.pin
	clipped(Vector2(x+22,pin_top+76),pin.get("name","No active pin"),25,SIDE-44.,CERAMIC,strong)
	if pin.is_empty():
		copy(Vector2(x+22,pin_top+119),"Pan to a point and press A" if inputs.pad else "Click a point on the map",21,SUB)
	else:
		var vec:Vector3=pin.pos-w.actor.position
		var path:="%s   %s   %+d m relative"%[_bearing(vec),Sounding.distance(vec.length()),roundi(vec.y)]
		clipped(Vector2(x+22,pin_top+119),path,20,SIDE-44.,TEXT,SMALL)
	_button(Rect2(x+20,y-86,218,59),"clear","","Clear pin","X")
	_button(Rect2(x+249,y-86,227,59),"center","","Recenter","Y" if inputs.pad else "C")

func _footer()->void:
	draw_rect(Rect2(0,span.y-64.,span.x,64.),RECESS)
	var keys:=[["LS","Pan"],["RS","Zoom"],["LB RB","Layer"],["A","Track"],["X","Clear"],["Y","Recenter"]] if inputs.pad else [
		["WASD","Pan"],["Wheel","Zoom"],["Q E","Layer"],["Click","Track"],["F","Fit"],["C","Recenter"]]
	if layer==1:keys.append(["RS ↔" if inputs.pad else "PgUp PgDn","Slice"])
	var p:=Vector2(32,span.y-32)
	for item in keys:
		var wid:=measure(item[0],18,strong)+18.
		draw_rect(Rect2(p-Vector2(0,14),Vector2(wid,28.)),CERAMIC)
		copy(p+Vector2(wid*.5,0),item[0],18,GRAPHITE,strong,.5)
		p.x+=wid+10.
		copy(p,item[1],20,CERAMIC)
		p.x+=measure(item[1],20)+36.
