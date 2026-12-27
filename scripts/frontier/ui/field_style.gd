extends RefCounted
## Paint and hardware used across the field desk. Keep copper for operator
## actions and warm white for the active row. Process lamps use green/amber.
const Marks:=preload("res://scripts/frontier/ui/marks.gd")
const Prints:=preload("res://scripts/frontier/ui/prints.gd")
const Parts:=preload("res://scripts/frontier/ui/swatches.gd")
const SHELL:=Color("ebe8dc")
const EDGE:=Color("b8bcb7")
const DEEP:=Color("10181c")
const BODY:=Color("182227")
const METAL:=Color("253238")
const KEY:=Color("33454b")
const RIM:=Color("47585c")
const FOCUS:=Color("fff8df")
const TEXT:=Color("f4f3e9")
const SECOND:=Color("c3d0d1")
const MUTED:=Color("aababd")
const ACCENT:=Color("ff793d")
const READY:=Color("87e2c3")
const LACK:=Color("ffbd6e")
const FAULT:=Color("ff897e")
const PRINT:=Color("334349")
const STRIPE:=Color("ed662b")
const DARK_ACCENT:=Color("98350c")

static func paint(b,r:Rect2,c:Color,n:=10.)->void:
	# Integral plate with a single cut corner. Adjacent squared-off sides
	# can sit flush, unlike a collection of rounded rectangles.
	if n<=0.:
		b.draw_rect(r,c)
		return
	var a:=r.position
	var z:=r.end
	b.draw_colored_polygon(PackedVector2Array([a,Vector2(z.x,a.y),Vector2(z.x,z.y-n),
			Vector2(z.x-n,z.y),Vector2(a.x,z.y)]),c)

static func hatch(b,r:Rect2,c:Color)->void:
	var x:=r.position.x
	var size:=r.size.y*.65
	while x+size+5.<r.end.x:
		var p:=Vector2(x,r.end.y)
		b.draw_colored_polygon(PackedVector2Array([p,p+Vector2(size,-r.size.y),
				p+Vector2(size+5.,-r.size.y),p+Vector2(5,0)]),c)
		x+=11.

static func screw(b,p:Vector2,light:=true)->void:
	b.draw_circle(p,4.6,EDGE if light else RIM,true,-1.,true)
	b.draw_circle(p,2.8,PRINT if light else DEEP,true,-1.,true)
	b.line(p+Vector2(-2,1),p+Vector2(2,-1),EDGE if light else KEY,1.25)

static func fit(b,p:Vector2,value:String,px:int,width:float,col:Color,face:Font=null,align:=0.,smallest:=18)->void:
	if value.is_empty() or width<8.:return
	var length:float=b.measure(value,px,face)
	if length>width and px>smallest:
		px=maxi(smallest,floori(px*width/length))
		length=b.measure(value,px,face)
	if length>width:b.clipped(p-Vector2(width*align,0),value,px,width,col,face)
	else:b.copy(p,value,px,col,face,align)

static func rule(b,p:Vector2,width:float,col:=RIM)->void:
	b.draw_rect(Rect2(p,Vector2(width,1.5)),col)

static func band(b,area:Rect2,value:float,ink:Color,segments:=0)->void:
	b.draw_rect(area,DEEP)
	var w:=area.size.x*clampf(value,0.,1.)
	if w>0.:b.draw_rect(Rect2(area.position,Vector2(w,area.size.y)),ink)
	for i in range(1,segments):
		b.draw_rect(Rect2(area.position.x+area.size.x*i/segments,area.position.y,1.75,area.size.y),METAL)

static func window(b,r:Rect2,c:=DEEP)->void:
	b.draw_rect(r,c)
	b.draw_rect(r,Color(RIM,.79),false,1.2)
	b.draw_rect(Rect2(r.position,Vector2(r.size.x,3.)),Color(0.,0.,0.,.34))

static func reticle(b,r:Rect2,pitch:=28.,tone:=Color("668483"))->void:
	var p:=r.get_center()
	var rail:=Color(tone,.17)
	for i in range(-floori(r.size.x/(pitch*2.)),floori(r.size.x/(pitch*2.))+1):
		var x:=p.x+i*pitch
		b.draw_rect(Rect2(x,r.position.y,1.,r.size.y),rail)
	for i in range(-floori(r.size.y/(pitch*2.)),floori(r.size.y/(pitch*2.))+1):
		var y:=p.y+i*pitch
		b.draw_rect(Rect2(r.position.x,y,r.size.x,1.),rail)
	for i in [-1.,1.]:
		for j in [-1.,1.]:
			var corner:=p+Vector2(i,j)*(r.size*.5-Vector2.ONE*8.)
			b.line(corner,corner-Vector2(i*12.,0),tone,2.)
			b.line(corner,corner-Vector2(0,j*12.),tone,2.)

static func key_size(b,key:String,px:=18)->float:
	return maxf(28.,b.measure(key,px,b.strong)+14.)

static func keycap(b,p:Vector2,key:String,dark:=false,px:=18)->float:
	var width:=key_size(b,key,px)
	var r:=Rect2(p-Vector2(0,15),Vector2(width,30))
	b.draw_rect(r,DEEP if dark else SHELL)
	b.draw_rect(Rect2(r.position.x,r.end.y-3,width,3.),PRINT if dark else EDGE)
	b.copy(r.get_center()-Vector2(0,1),key,px,SHELL if dark else DEEP,b.strong,.5)
	return width

static func hint(b,p:Vector2,key:String,label:String)->float:
	var x:=keycap(b,p,key)+11.
	b.copy(p+Vector2(x,0),label,19,SECOND)
	return x+b.measure(label,19)+28.

static func button(b,r:Rect2,caption:String,key:String,shortcut:="",main:=false,icon:="")->void:
	if caption.is_empty() and icon.is_empty():return
	b.area(r,key)
	var hot:bool=b.hovered==key
	var colour:Color=ACCENT if main else KEY
	if hot:colour=FOCUS if main else RIM
	var ink:Color=DEEP if main else TEXT
	b.draw_rect(r,DEEP)
	var cap:=r.grow_individual(0,0,0,-3.5)
	b.draw_rect(cap,colour)
	rule(b,cap.position,cap.size.x,Color(1.,1.,1.,.25))
	if hot:b.draw_rect(cap,FOCUS,false,2.)
	var m:=cap.get_center()
	if icon!="":
		var d:=minf(32.,cap.size.y-9.)
		Marks.draw(b,icon,Rect2(m-Vector2.ONE*d*.5,Vector2.ONE*d),ink)
		return
	var pad:=14.
	if shortcut!="":
		pad+=keycap(b,Vector2(cap.position.x+pad,m.y),shortcut,main)+11.
	var max_width:=cap.size.x-pad-14.
	fit(b,Vector2(cap.position.x+pad+max_width*.5,m.y),caption,23,max_width,ink,b.strong,.5)

static func actions(b,r:Rect2,e:Dictionary,plan:=false)->void:
	if e.verb=="":return
	if e.id=="pace" and e.details.get("minimum",false):
		var half:=(r.size.x-9.)*.5
		b.draw_rect(Rect2(r.position,Vector2(half,r.size.y)),DEEP)
		fit(b,r.position+Vector2(half,r.size.y)*.5,"Minimum speed",21,half-18.,MUTED,b.strong,.5)
		button(b,Rect2(r.end.x-half,r.position.y,half,r.size.y),"Faster","aux","X",true)
		return
	var aux:bool=e.aux!=""
	var gap:=9.
	var secondary:=0.
	var suffix:=0.
	if plan:suffix=clampf(r.size.x*.22,138.,174.)
	if aux:secondary=(r.size.x-gap)*.477 if not plan else r.size.x*.337
	var first:=r.size.x-(secondary+gap if aux else 0.)-(suffix+gap if plan else 0.)
	var available:bool=not e.get("disabled",false)
	button(b,Rect2(r.position,Vector2(first,r.size.y)),e.verb,"apply","A" if b.inputs.pad else "Enter",available)
	if plan:
		button(b,Rect2(r.position.x+first+gap,r.position.y,suffix,r.size.y),"Plan","design_plan","RS" if b.inputs.pad else "P")
	if aux:button(b,Rect2(r.end.x-secondary,r.position.y,secondary,r.size.y),e.aux,"aux","X")

static func lamps(b,entry:Dictionary,active:bool)->Color:
	if entry.tint==b.OKAY:return Color("0c614c") if active else READY
	if entry.tint==b.WARN:return DARK_ACCENT if active else LACK
	if entry.tint==b.ERROR:return Color("99261d") if active else FAULT
	return PRINT if active else SECOND

static func stamp(b,box:Rect2,key:String,colour:Color)->void:
	Marks.draw(b,key if key in Marks.IDS else "notice",box,colour)

static func product(w:Node,recipe:String)->String:
	if recipe not in w.net.recipes:return ""
	var output:Dictionary=w.net.recipes[recipe].outputs
	return output.keys().front() if output else ""
