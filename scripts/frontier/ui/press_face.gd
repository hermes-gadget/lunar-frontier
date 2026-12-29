extends RefCounted
const Equipment:=preload("res://scripts/frontier/ui/equipment_elevation.gd")
const Check:=preload("res://scripts/frontier/ui/machine_check.gd")
## 2.1 M1 machine face. The station Operation tab is the straight-on face of
## the physical machine: a drawn faceplate on the left, the state line, five
## instrument cells, the cycle band and four zone blocks on the right.
## The press is the M1 face; the same grammar serves every recorded machine.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const S:=preload("res://scripts/frontier/ui/field_style.gd")
const Art:=preload("res://scripts/frontier/ui/studies.gd")
const Trace:=preload("res://scripts/frontier/industry/input_trace.gd")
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
const FAULT:=Color("ff8b7f")
const EDGE:=Color("33454b")
const FOCUS:=Color("fff8df")
const PANEL:=Color("131e23")
const WINDOW:=60.

var _samples:={}
var _front_tex:Texture2D
var _equipment:=Equipment.new()

static func applies(w:Node,id:int)->bool:
	if id not in w.net.machines:return false
	if id in w.hab.pieces:return false
	var m:Dictionary=w.net.machines[id]
	var kind:String=w.works.sites.get(id,{}).get("kind",m.kind)
	if kind=="roadheader":return false
	if kind in w.net.Grid.SOURCES or kind in w.net.Grid.STORAGE or kind=="fuel_cell":return false
	if not w.net.cards.has(kind):return false
	return not w.net.options(id,w.era(),w.sandbox).is_empty()

static func _action_count(w:Node,m:Dictionary)->int:
	return 12 if m.kind in ["digger","bore"] else 11

static func _instruments(m:Dictionary)->Array:
	var tools:Array=[["pin","Pin on visor",9]]
	if m.kind in ["digger","bore"]:tools.append(["haul","Haul estimate",10])
	tools.append(["meter","Meter",9+tools.size()])
	return tools

func draw(b)->void:
	var w:Node=b.w
	var id:int=b.subject()
	if not applies(w,id):return
	var m:Dictionary=w.net.machines[id]
	var span:Vector2=b.span
	b.draw_rect(Rect2(Vector2.ZERO,span),Color(.01,.015,.02,.62))
	var mrg:float=clampf(span.x*.026,22.,50.)
	var left:float=mrg
	var right:float=span.x-mrg
	var top:float=mrg*.5
	var surface:=Rect2(left-18.,top-14.,(right-left)+36.,span.y-top-mrg*.55+8.)
	b.draw_rect(surface,BODY)
	b.draw_rect(Rect2(surface.position,Vector2(surface.size.x,3.)),CERAMIC)
	b.draw_rect(Rect2(surface.position,Vector2(surface.size.x,1.)),DEEP)
	if not b.context.has("face_focus") and Equipment.power_needed(w,m):
		b.context.face_zone=3
		b.context.face_focus=8
	var face:int=int(b.context.get("face_zone",0))
	var focus:int=int(b.context.get("face_focus",0))
	focus=clampi(focus,0,_action_count(w,m)-1)
	if focus<4:face=focus
	b.context.face_zone=face
	b.context.face_focus=focus
	var compact:bool=b.compact_instrument()
	var recipe:Dictionary=w.net.recipes.get(m.recipe,{})
	var duty:Dictionary=w.net.drive_estimate(m) if m.recipe!="" else {}
	var state:=state_line(w,m)
	var recipe_line:=_recipe_line(w,m)
	var status_ink:=_state_ink(state)
	if compact:
		_compact_face(b,w,m,recipe,duty,state,recipe_line,status_ink,face,focus)
		return
	_wide_face(b,w,m,recipe,duty,state,recipe_line,status_ink,face,focus)



# ---------- 26-spec wide reflow (05 machine) ----------
func _wide_face(b,w:Node,m:Dictionary,recipe:Dictionary,duty:Dictionary,state:String,recipe_line:String,status_ink:Color,face:int,focus:int)->void:
	var left:=36.
	var right:=1884.
	var colx:=780.
	var colw:=right-colx
	# Identity band y36–102: subject, station tabs, Back (one row, 66-U seats).
	var sid:int=b.subject()
	D.fit(b,Vector2(left,69.),w.works.site_name(sid)+"  ·  %03d"%sid,45,560.,CERAMIC,D.TITLE,0.,34.)
	var tx:=572.
	for i in b.tabs.size():
		var tlabel:String=str(b.tabs[i])
		var tw:float=maxf(150.,b.measure(tlabel,27,D.TITLE)+36.)
		var tid:String="tab/"+str(i)
		var tbox:=Rect2(tx,36.,tw,66.)
		b.area(tbox,tid)
		if b.tab==i:
			b.draw_rect(tbox,LIFTED)
			b.draw_rect(Rect2(tbox.position.x,tbox.end.y-4.,tw,4.),ORANGE)
		elif b.hovered==tid:b.draw_rect(tbox,Color(EDGE,.7))
		D.fit(b,tbox.get_center(),tlabel,27,tw-24.,CERAMIC if b.tab==i else SECOND,D.TITLE,.5,22.)
		tx+=tw+12.
	var back:=Rect2(right-120.,36.,120.,66.)
	b.area(back,"back")
	if b.hovered=="back":b.draw_rect(back,LIFTED)
	D.key(b,Vector2(back.position.x+12.,back.get_center().y),"Esc",true)
	D.fit(b,Vector2(back.position.x+58.,back.get_center().y),"Back",27,56.,TEXT if b.hovered=="back" else SECOND,b.strong,0.,20.)
	# Face stays stationary. The press sits between two label rails (78 U
	# each): Feed throat / Dies above, Output tray / Mains feed below.
	_drawing(b,Rect2(left,204.,720.,666.),m,recipe,duty,face,false,false)
	var label_names:Array=Equipment.part_names(m,_tray_label(m,recipe))
	var seat_x:Array=[36.,402.]
	var seat_y:Array=[126.,870.]
	var fplate:=Rect2(36.,210.,720.,636.)
	var anchors:Array=[_front_pt(fplate,"feed_throat"),_front_pt(fplate,"fixed_die"),_front_pt(fplate,"output_tray"),_front_pt(fplate,"mains")]
	# The Output tray leader lands on its outline's upper-left corner (same rw/rh
	# as the region drawn in _draw_press_plate), clear of the fill bar.
	var tfit:=_front_fit(fplate)
	var thw:=clampf(tfit.size.x*0.16,34.,110.)*0.5
	var thh:=maxf(clampf(tfit.size.y*0.12,30.,90.),64.)*0.5
	anchors[2]=anchors[2]+Vector2(-thw,-thh)
	# The Dies leader lands on the die outline's upper-left corner, clear of the fixed block.
	var dsp:=_die_spacing(m)
	anchors[1]=Vector2(anchors[1].x-thw,anchors[1].y-dsp-8.)
	for i in 4:
		var sx:float=float(seat_x[i%2])
		var sy:float=float(seat_y[i/2])
		var sbox:=Rect2(sx,sy,354.,66.)
		var sel:bool=face==i
		var foc:bool=focus==i
		var centre:=sbox.get_center()
		if m.kind=="press":b.line(Vector2(centre.x,sbox.end.y if i<2 else sbox.position.y),anchors[i],Color(SELECTED if sel else EDGE,.9),1.6)
		b.area(sbox,"face/zone/"+str(i))
		b.draw_rect(sbox,LIFTED if b.hovered=="face/zone/"+str(i) else DEEP)
		b.draw_rect(sbox,SELECTED if sel else (FOCUS if foc else Color(EDGE,.8)),false,2.5 if (sel or foc) else 1.3)
		D.fit(b,centre,str(label_names[i]),27,330.,CERAMIC if (sel or foc) else SECOND,b.strong,.5,22.)
		if foc:
			b.draw_rect(sbox.grow(3.),Color("0b1316"),false,3.)
			b.draw_rect(sbox.grow(1.5),FOCUS,false,2.)
	# --- State and Recipes and orders, y126–192 (66 tall).
	var bw:=360.
	var box:=Rect2(right-bw,126.,bw,66.)
	b.area(box,"face/recipes")
	var hot:bool=b.hovered=="face/recipes"
	b.draw_rect(box,CERAMIC if Equipment.power_needed(w,m) and not hot else ORANGE if not hot else Color("ffa066"))
	b.draw_rect(Rect2(box.position,Vector2(box.size.x,4.)),Color("ffc09c"))
	D.fit(b,box.get_center(),"Recipes and orders",27,bw-32.,ON_CERAMIC,b.strong,.5,22.)
	if focus==4:
		b.draw_rect(box.grow(3.),Color("0b1316"),false,3.)
		b.draw_rect(box.grow(1.5),FOCUS,false,2.)
	D.fit(b,Vector2(colx+8.,160.),state,33,colw-bw-32.,status_ink,b.strong,0.,24.)
	# --- Five meters y204–324, widths 192/204/180/222/258 + 4 gaps of 12.
	var widths:Array=[192.,204.,180.,222.,258.]
	var cells:Array=[]
	cells.append(["Drawing now","%.2f kW"%(m.kw if m.powered else 0.),""])
	if duty.is_empty():
		cells.append(["Rated draw","—",""])
		cells.append(["Drive speed","%d%%"%m.pace,""])
		cells.append(["Next run","—",""])
	else:
		cells.append(["Rated draw","%.2f kW"%duty.kw,"at %d%% drive"%m.pace])
		cells.append(["Drive speed","%d%%"%m.pace,"of rated"])
		cells.append(["Next run","%.1f s"%duty.seconds,"%.3f kWh"%duty.kwh])
	cells.append(["Temperature","%.1f °C"%m.heat,"Trip at 90 °C"])
	var mx:=colx
	for i in cells.size():
		var cw:float=float(widths[i])
		var mb:=Rect2(mx,204.,cw,120.)
		b.draw_rect(mb,PANEL)
		b.draw_rect(mb,Color(EDGE,.6),false,1.2)
		D.fit(b,Vector2(mb.position.x+14.,mb.position.y+28.),cells[i][0],21,cw-28.,SECOND,b.strong,0.,18.)
		D.fit(b,Vector2(mb.position.x+14.,mb.position.y+70.),str(cells[i][1]),30,cw-28.,TEXT,D.TITLE,0.,24.)
		if str(cells[i][2])!="":D.fit(b,Vector2(mb.position.x+14.,mb.position.y+102.),str(cells[i][2]),18,cw-28.,SECOND, null,0.,16.)
		mx+=cw+12.
	# --- Recipe and cycle, y336–414 (two 33-U lines + live bar beside cycle text).
	D.fit(b,Vector2(colx+8.,358.),recipe_line,33,colw-16.,CERAMIC,b.strong,0.,26.)
	var has_cycle:bool=m.progress>0.
	var stopped:bool=not m.enabled or m.tripped or not m.powered or str(m.get("hold_reason",""))!=""
	var y2:=400.
	if has_cycle:
		var frac:float=clampf(m.progress,0.,1.)
		var secs:float=(1.-frac)*(duty.get("seconds",0.) if not duty.is_empty() else 0.)
		var ctxt:String=("Cycle held at %d%%"%roundi(frac*100.)) if stopped else "Cycle %d%% · %d s left"%[roundi(frac*100.),ceili(maxf(0.,secs))]
		D.fit(b,Vector2(colx+8.,y2),ctxt,24,420.,RUN if not stopped else CAUTION,b.strong,0.,20.)
		var bar:=Rect2(right-420.,y2-13.,412.,22.)
		F_band(b,bar,frac,RUN if not stopped else CAUTION,24)
	else:
		D.fit(b,Vector2(colx+8.,y2),"No cycle in progress",24,420.,SECOND, null,0.,20.)
	# --- Reading window y438–870: always both zones of the spread. A block with
	# more than four measured lines pages independently while its neighbour
	# stays visible, so neither arrow can hide an action or focus.
	var blocks:Array=_blocks(w,m,recipe,duty)
	var spread:int=0 if face<=1 else 1
	var first:=spread*2
	var per:=4
	for idx in [first,first+1]:
		var reading:Dictionary=blocks[idx]
		reading.lines=_wrap_readings(b,reading.lines,24,colw-36.)
	var la:int=blocks[first].lines.size()
	var lb:int=blocks[first+1].lines.size()
	var pages_n:=maxi(1,maxi(ceili(float(la)/float(per)),ceili(float(lb)/float(per))))
	var pg:=clampi(int(b.context.get("face_page",0)),0,pages_n-1)
	b.context.face_page=pg
	for k in 2:
		var idx:int=first+k
		var bl:Dictionary=blocks[idx]
		var by:=438.+k*222.
		var block:=Rect2(colx,by,colw,210.)
		var selected:bool=face==idx
		var focused:bool=focus==idx
		b.draw_rect(block,PANEL)
		if selected:
			b.draw_rect(block,Color(SELECTED,.10))
			b.draw_rect(Rect2(block.position,Vector2(4.,block.size.y)),SELECTED)
		b.draw_rect(block,Color(EDGE,.7),false,1.3)
		D.fit(b,Vector2(colx+14.,by+32.),bl.name,33,270.,CERAMIC,b.strong,0.,26.)
		if bl.qualifier!="":D.fit(b,Vector2(colx+colw-356.,by+32.),str(bl.qualifier),24,colw-646.,(bl.ink if bl.ink!=TEXT else SECOND),b.strong,1.,18.)
		var nlines:int=bl.lines.size()
		var lines:Array=[]
		if nlines<=per:
			lines=bl.lines
		else:
			var start:=mini(pg*per,((nlines-1)/per)*per)
			lines=bl.lines.slice(start,mini(nlines,start+per))
		var ly:=by+78.
		for line in lines:
			D.fit(b,Vector2(colx+14.,ly),str(line),24,colw-36.,bl.ink,b.strong,0.,24.)
			ly+=33.
		var abox:=Rect2(colx+colw-336.,by,336.,66.)
		var aid:String="face/act/"+str(bl.id)
		b.area(abox,aid)
		var ah:bool=b.hovered==aid
		b.draw_rect(abox,ORANGE if bl.get("priority",false) else LIFTED if ah else DEEP)
		b.draw_rect(abox,Color(EDGE,.9) if not ah else FOCUS,false,1.8)
		D.fit(b,abox.get_center(),bl.action,27,abox.size.x-28.,ON_CERAMIC if bl.get("priority",false) else TEXT if ah else SECOND,b.strong,.5,22.)
		if focused:
			b.draw_rect(block.grow(3.),FOCUS,false,2.5)
		var af:int=int(bl.get("idx",5))
		if focus==af:
			b.draw_rect(abox.grow(3.),Color("0b1316"),false,3.)
			b.draw_rect(abox.grow(1.5),FOCUS,false,2.)
	# --- Range and paging, y882–948 (66 tall).
	var rtxt:="Zones %d–%d of 4"%[first+1,first+2]
	if pages_n>1:
		rtxt+="   ·   Readings %d / %d"%[pg+1,pages_n]
	else:
		rtxt+="   ·   Select a zone label"
	D.fit(b,Vector2(colx+8.,915.),rtxt,24,colw-180.,SECOND,b.strong,0.,22.)
	var pv:=Rect2(right-144.,882.,66.,66.)
	var nx:=Rect2(right-66.,882.,66.,66.)
	_page_arrow(b,"face/page/prev",pv,pg>0,"◀")
	_page_arrow(b,"face/page/next",nx,pg+1<pages_n,"▶")
	# --- Tools y978–1044: 66 high, 12 apart.
	var tools:=_instruments(m)
	var x:=colx
	for tool in tools:
		var id:String="face/tool/"+str(tool[0])
		var tw:float=minf(284.,(right-colx-345.)/tools.size()-12.)
		var tbox:=Rect2(x,978.,tw,66.)
		b.area(tbox,id)
		var th:bool=b.hovered==id
		b.draw_rect(tbox,LIFTED if th else DEEP)
		b.draw_rect(tbox,Color(EDGE,.9) if not th else FOCUS,false,1.6)
		D.fit(b,tbox.get_center(),str(tool[1]),27,tw-24.,TEXT if th else SECOND,b.strong,.5,20.)
		if focus==int(tool[2]):
			b.draw_rect(tbox.grow(3.),Color("0b1316"),false,3.)
			b.draw_rect(tbox.grow(1.5),FOCUS,false,2.)
		x+=tw+12.
	_help(b,m,Rect2(right-345.,978.,345.,66.),27)
	# Binding hint under the face.
	var labels:=_binding_labels(b.w,m)
	if m.kind in ["digger","bore"]:labels.append("Haul estimate")
	labels.append("Production meter")
	var key:String="A" if b.inputs.pad else "Enter"
	var verb:String=labels[clampi(focus,0,labels.size()-1)] if focus<labels.size() else "Inspect"
	var hint:="%s  Focus   ·   %s  %s"%["D-pad" if b.inputs.pad else "Arrows",key,verb]
	if focus<4:
		hint="D-pad up/down   Zones and actions" if b.inputs.pad else "Up/down   Zones and actions"
		if pages_n>1:hint+="   ·   Left/right   Readings"
	D.fit(b,Vector2(left,966.),hint,21,700.,SECOND,null,0.,18.)

func _page_arrow(b,id:String,box:Rect2,enabled:bool,glyph:String,px:=30)->void:
	if enabled:b.area(box,id)
	b.draw_rect(box,LIFTED if enabled and b.hovered==id else DEEP)
	b.draw_rect(box,Color(EDGE,.9) if enabled else Color(EDGE,.4),false,1.4)
	D.fit(b,box.get_center(),glyph,px,box.size.x-10.,TEXT if enabled else Color(SECOND,.35),null,.5,20.)



# Dispatch retains completed products across recipe changes. Count only
# units still stored here, never unrelated ore or parcels already sent.
static func _tray_stock(m:Dictionary,recipe:Dictionary)->Dictionary:
	var tray:={}
	var outputs:Dictionary=recipe.get("outputs",{})
	if not outputs.is_empty():
		var part:String=outputs.keys().front()
		tray[part]=m.stock.get(part,0)
	if m.kind=="press":
		for key in m.dispatch:
			if key in tray:continue
			var qty:=mini(m.dispatch[key],m.stock.get(key,0))
			if qty>0:tray[key]=qty
	return tray

static func _tray_count(m:Dictionary,recipe:Dictionary)->int:
	var qty:=0
	for count in _tray_stock(m,recipe).values():qty+=int(count)
	return qty

static func _tray_label(m:Dictionary,recipe:Dictionary)->String:
	var qty:=_tray_count(m,recipe)
	return "Output tray   × %d"%qty if qty else "Output tray"

## Keep overlong identifiers readable. wrap_text breaks at spaces only.
static func _wrap_readings(b,lines:Array,px:int,width:float)->Array:
	var out:=[]
	for raw in lines:
		for line:String in b.wrap_text(str(raw),px,width,b.strong):
			while line.length()>1 and b.measure(line,px,b.strong)>width:
				var length:=line.length()-1
				while length>1 and b.measure(line.left(length),px,b.strong)>width:length-=1
				out.append(line.left(length))
				line=line.substr(length)
			out.append(line)
	return out

# ---------- 26-spec §5 compact floor (reference px × 2.5 = book U) ----------
func _compact_face(b,w:Node,m:Dictionary,recipe:Dictionary,duty:Dictionary,state:String,recipe_line:String,status_ink:Color,face:int,focus:int)->void:
	# The full instrument is already fitted to the window. Enlarge type
	# inside its seats and paginate at the measured size instead.
	var scale:=clampf(float(b.interface_scale),1.,1.25)
	# On taller windows give the extra height to the elevation. Move
	# its callouts by half that distance and everything below it in full.
	var extra:=clampf(b.span.y-1080.,0.,360.)
	var left:=30.
	var right:=1890.
	var sid:int=b.subject()
	# Identity / tabs / Back: y30–140 (110 U = 44 ref px).
	D.fit(b,Vector2(left+10.,88.),w.works.site_name(sid)+"  ·  %03d"%sid,roundi(52.*scale),640.,CERAMIC,D.TITLE,0.,40.)
	var tx:=700.
	var tw:=(right-220.-tx+20.)/maxi(1,b.tabs.size())-20.
	for i in b.tabs.size():
		var tlabel:String=str(b.tabs[i])
		var tid:String="tab/"+str(i)
		var tbox:=Rect2(tx,30.,tw,110.)
		b.area(tbox,tid)
		if b.tab==i:
			b.draw_rect(tbox,LIFTED)
			b.draw_rect(Rect2(tx,136.,tw,4.),ORANGE)
		elif b.hovered==tid:b.draw_rect(tbox,Color(EDGE,.7))
		D.fit(b,tbox.get_center(),tlabel,roundi(40.*scale),tw-20.,CERAMIC if b.tab==i else SECOND,D.TITLE,.5,34.)
		tx+=tw+20.
	var back:=Rect2(right-200.,30.,200.,110.)
	b.area(back,"back")
	b.draw_rect(back,LIFTED if b.hovered=="back" else DEEP)
	b.draw_rect(back,Color(EDGE,.9),false,1.5)
	D.fit(b,back.get_center(),"Back",roundi(44.*scale),170.,TEXT,b.strong,.5,34.)
	# Keep the two pairs of part labels level with their leaders.
	_drawing(b,Rect2(452.,158.,1016.,330.+extra),m,recipe,duty,face,true,false)
	var names:Array=Equipment.part_names(m,_tray_label(m,recipe))
	for i in 4:
		var box:=Rect2(left if i%2==0 else 1488.,(190. if i<2 else 320.)+extra*.5,402.,110.)
		var sel:bool=face==i
		var foc:bool=focus==i
		b.area(box,"face/zone/"+str(i))
		b.draw_rect(box,LIFTED if b.hovered=="face/zone/"+str(i) else Color(DEEP,.92))
		b.draw_rect(box,Color(EDGE,.8),false,1.5)
		if sel:
			b.draw_rect(box,SELECTED,false,3.)
			b.draw_rect(Rect2(box.position,Vector2(5.,box.size.y)),SELECTED)
		if foc:
			b.draw_rect(box.grow(4.),Color("0b1316"),false,3.5)
			b.draw_rect(box.grow(2.),FOCUS,false,2.)
		var label:String=names[i]
		var ink:=CERAMIC if sel else SECOND
		var px:=roundi(40.*scale)
		if "×" in label and b.measure(label,px,b.strong)>box.size.x-24.:
			# Keep a live tray count on the label, clear of the small plate.
			D.fit(b,box.get_center()-Vector2.DOWN*25.,label.get_slice("×",0).strip_edges(),px,box.size.x-24.,ink,b.strong,.5,34.)
			D.fit(b,box.get_center()+Vector2.DOWN*25.,"×"+label.get_slice("×",1),roundi(34.*scale),box.size.x-24.,ink,b.strong,.5,32.)
		else:
			D.fit(b,box.get_center(),label,px,box.size.x-24.,ink,b.strong,.5,34.)
	# A running or ready state already names the mounted recipe.
	var product:String=recipe.get("name","")
	if product!="" and state.ends_with(" · "+product):
		recipe_line=recipe_line.trim_prefix(product+"  ·  ")
	D.fit(b,Vector2(left,511.+extra),state,roundi(44.*scale),900.,status_ink,b.strong,0.,34.)
	D.fit(b,Vector2(left,570.+extra),recipe_line,roundi(36.*scale),900.,SECOND,b.strong,0.,30.)
	_help(b,m,Rect2(right-950.,484.+extra,360.,110.),roundi(38.*scale))
	var rb:=Rect2(right-570.,484.+extra,570.,110.)
	b.area(rb,"face/recipes")
	var rh:bool=b.hovered=="face/recipes"
	b.draw_rect(rb,CERAMIC if Equipment.power_needed(w,m) and not rh else ORANGE if not rh else Color("ffa066"))
	b.draw_rect(Rect2(rb.position,Vector2(rb.size.x,4.)),Color("ffc09c"))
	if focus==4:
		b.draw_rect(rb.grow(4.),Color("0b1316"),false,3.5)
		b.draw_rect(rb.grow(2.),FOCUS,false,2.)
	D.fit(b,rb.get_center(),"Recipes and orders",roundi(40.*scale),rb.size.x-32.,ON_CERAMIC,b.strong,.5,32.)
	# The cycle belongs to the machine. Paging one instrument never hides it.
	var progress:=clampf(float(m.progress),0.,1.)
	var stopped:bool=not m.enabled or m.tripped or not m.powered or m.get("hold_reason","")!=""
	var cycle:="No active run"
	if progress>0.:
		var seconds:=ceili((1.-progress)*float(duty.get("seconds",0.)))
		cycle="Held at %d%%"%roundi(progress*100.) if stopped else "%d%%  ·  %d s left"%[roundi(progress*100.),seconds]
	var cells:Array=[["Drawing now","%.2f kW"%(m.kw if m.powered else 0.)],["Drive speed","%d%%"%m.pace],["Cycle",cycle]]
	for i in cells.size():
		var cb:=Rect2(left+i*624.,606.+extra,612.,126.)
		b.draw_rect(cb,PANEL)
		b.draw_rect(cb,Color(EDGE,.6),false,1.2)
		D.fit(b,Vector2(cb.position.x+16.,cb.position.y+29.),cells[i][0],roundi(34.*scale),cb.size.x-32.,SECOND,b.strong)
		D.fit(b,Vector2(cb.position.x+16.,cb.position.y+85.),cells[i][1],roundi(46.*scale),cb.size.x-32.,TEXT,D.TITLE,0.,38.)
		if i==2 and progress>0.:
			b.draw_rect(Rect2(cb.position.x,cb.end.y-7.,cb.size.x*progress,7.),CAUTION if stopped else RUN)
	var bl:Dictionary=_blocks(w,m,recipe,duty,true)[face]
	var per:=2
	var reading_px:=roundi(36.*scale)
	var heading_px:=roundi(34.*scale)
	var readings:Array=bl.lines
	var qualifier:String=bl.qualifier
	if qualifier==product:qualifier=""
	if b.measure(qualifier,heading_px,b.strong)>right-left-580.:
		readings.push_front(qualifier)
		qualifier=""
	var wrapped:=_wrap_readings(b,readings,reading_px,right-left-44.)
	var pages_n:=maxi(1,ceili(float(wrapped.size())/per))
	var pg:=clampi(int(b.context.get("face_page",0)),0,pages_n-1)
	b.context.face_page=pg
	var sb:=Rect2(left,742.+extra,right-left,178.)
	b.draw_rect(sb,PANEL)
	b.draw_rect(Rect2(sb.position,Vector2(5.,sb.size.y)),SELECTED)
	var heading:String=["Extraction" if m.kind in ["digger","bore"] else "Inputs","Operating limits","Output stock","Power supply"][face]
	D.fit(b,Vector2(left+20.,773.+extra),heading,roundi(40.*scale),540.,CERAMIC,b.strong,0.,34.)
	D.fit(b,Vector2(right-20.,773.+extra),qualifier,heading_px,right-left-580.,bl.ink if bl.ink!=TEXT else SECOND,b.strong,1.,30.)
	var ly:=831.+extra
	for line in wrapped.slice(pg*per,(pg+1)*per):
		b.copy(Vector2(left+20.,ly),line,reading_px,bl.ink,b.strong)
		ly+=56.
	# Arrows, current reading and action or tool controls.
	var fy:=940.+extra
	_page_arrow(b,"face/page/prev",Rect2(left,fy,110.,110.),pg>0,"◀",roundi(40.*scale))
	_page_arrow(b,"face/page/next",Rect2(left+130.,fy,110.,110.),pg+1<pages_n,"▶",roundi(40.*scale))
	var lbl:="Reading %d / %d"%[pg+1,pages_n] if pages_n>1 else "All readings"
	if focus>=9:lbl="Tools"
	if focus>=9:
		D.fit(b,Vector2(left+270.,fy+55.),lbl,roundi(40.*scale),300.,SECOND,b.strong,0.,30.)
	else:
		var guide:="↑ ↓  Focus"
		if focus<4 and pages_n>1:guide+="    ← →  Readings"
		elif focus==8:guide+="    →  Tools"
		D.fit(b,Vector2(left+270.,fy+29.),lbl,roundi(40.*scale),740.,SECOND,b.strong,0.,30.)
		D.fit(b,Vector2(left+270.,fy+85.),guide,roundi(30.*scale),740.,SECOND,null,0.,28.)
	if focus>=9:
		var tools:=_instruments(m)
		var tx2:float=right-420.*tools.size()+20.
		for tool in tools:
			var id:String="face/tool/"+str(tool[0])
			var tool_width:=400.
			var tbox:=Rect2(tx2,fy,tool_width,110.)
			b.area(tbox,id)
			var th:bool=b.hovered==id
			b.draw_rect(tbox,LIFTED if th else DEEP)
			b.draw_rect(tbox,Color(EDGE,.9) if not th else FOCUS,false,1.8)
			D.fit(b,tbox.get_center(),str(tool[1]),roundi(36.*scale),tool_width-24.,TEXT if th else SECOND,b.strong,.5,28.)
			if focus==int(tool[2]):b.draw_rect(tbox.grow(3.),FOCUS,false,3.)
			tx2+=tool_width+20.
	else:
		var abox:=Rect2(right-560.,fy,560.,110.)
		var aid:String="face/act/"+str(bl.id)
		b.area(abox,aid)
		var ah:bool=b.hovered==aid
		b.draw_rect(abox,ORANGE if bl.get("priority",false) else LIFTED if ah else DEEP)
		b.draw_rect(abox,Color(EDGE,.9) if not ah else FOCUS,false,1.8)
		D.fit(b,abox.get_center(),bl.action,roundi(40.*scale),520.,ON_CERAMIC if bl.get("priority",false) else TEXT if ah else SECOND,b.strong,.5,32.)
		if focus==int(bl.get("idx",5)):b.draw_rect(abox.grow(3.),FOCUS,false,3.)
		# Visible Tools seat, independent of the action (110 U, 20 U gap).
		var tbtn:=Rect2(abox.position.x-240.,fy,220.,110.)
		b.area(tbtn,"face/pager/tools")
		var tbh:bool=b.hovered=="face/pager/tools"
		b.draw_rect(tbtn,LIFTED if tbh else DEEP)
		b.draw_rect(tbtn,Color(EDGE,.9) if not tbh else FOCUS,false,1.6)
		D.fit(b,tbtn.get_center(),"Tools",roundi(38.*scale),190.,TEXT if tbh else SECOND,b.strong,.5,30.)


func _help(b,m:Dictionary,box:Rect2,px:int)->void:
	var label:=Check.caption(b.w,m)
	if label=="":return
	b.area(box,"review_path")
	var hot:bool=b.hovered=="review_path"
	var colour:=CAUTION if Check.offered(b.w,m) else SECOND
	b.draw_rect(box,LIFTED if hot else DEEP)
	b.draw_rect(box,FOCUS if hot else colour,false,2.)
	var key:="RS" if b.inputs.pad else "P"
	D.fit(b,box.get_center(),key+"   "+label,px,box.size.x-24.,FOCUS if hot else colour,b.strong,.5,px-4.)

func _tools_line(b,left:float,right:float,y:float,m:Dictionary)->void:
	var tools:=_instruments(m)
	var x:=left
	for tool in tools:
		var id:String="face/tool/"+str(tool[0])
		var tw:float=b.measure(tool[1],17,b.strong)+28.
		var box:=Rect2(x,y,tw,32.)
		b.area(box,id)
		var hot:bool=b.hovered==id
		b.draw_rect(box,LIFTED if hot else DEEP)
		b.draw_rect(box,Color(EDGE,.9) if not hot else FOCUS,false,1.4)
		D.fit(b,box.get_center(),tool[1],17,tw-10.,TEXT if hot else SECOND,b.strong,.5,13)
		if int(b.context.get("face_focus",0))==int(tool[2]):
			b.draw_rect(box.grow(3.),Color("0b1316"),false,3.)
			b.draw_rect(box.grow(1.5),FOCUS,false,2.)
		x+=tw+8.

static func _feed_action(m:Dictionary)->String:
	return "Start belt" if m.kind in ["digger","bore"] else "Trace supply"

static func _binding_labels(w:Node,m:Dictionary)->Array:
	var labels:=[]
	for part in Equipment.part_names(m,"Output tray"):labels.append("Inspect "+part)
	labels.append_array(["Recipes and orders",_feed_action(m),"Set drive speed","Transfer","Connect power" if Equipment.power_needed(w,m) else "Inspect power","Pin on visor"])
	return labels

func _binding_hint(b,left:float,y:float,m:Dictionary)->void:
	var f:=int(b.context.get("face_focus",0))
	var labels:=_binding_labels(b.w,m)
	if m.kind in ["digger","bore"]:labels.append("Haul estimate")
	labels.append("Production meter")
	var key:String="A" if b.inputs.pad else "Enter"
	var verb:String=labels[clampi(f,0,labels.size()-1)] if f<labels.size() else "Inspect"
	var tip:String="D-pad  Focus   ·   %s  %s"%[key,verb]
	D.fit(b,Vector2(left,y),tip,14,maxf(120.,b.span.x-2.*b.span.x*.026),SECOND, null,0.,11)

static func _state_ink(state:String)->Color:
	if state.begins_with("Thermal") or state.begins_with("Breaker") or state.begins_with("No power") or state.begins_with("Output full"):return FAULT
	if state.begins_with("Buffer full"):return FAULT
	if state.begins_with("Waiting") or state.begins_with("In transit"):return CAUTION
	if state.begins_with("Running") or state=="Order complete · Powered idle":return RUN
	return SECOND

static func _recipe_line(w:Node,m:Dictionary)->String:
	if m.recipe=="":return "No recipe loaded"
	var name:String=w.net.recipes[m.recipe].name
	if m.has("program") and m.jobs.is_empty():return name+"  ·  Stock rules"
	if m.jobs.is_empty():return name+("  ·  No open order" if m.limited else "  ·  Continuous")
	var n:=0
	for job in m.jobs:n+=job.remaining
	return name+"  ·  %d run%s left%s"%[n,"" if n==1 else "s"," overall" if m.jobs.size()>1 else ""]

static func state_line(w:Node,m:Dictionary)->String:
	if not m.commissioned:return "Awaiting commissioning"
	if m.limited and m.jobs.is_empty():
		if not m.enabled:return "Order complete · Breaker open"
		if m.tripped:return "Order complete · Thermal trip"
		if str(m.get("hold_reason",""))!="":return "Order complete · Automatic pause"
		if not m.powered:return "Order complete · No power"
		return "Order complete · Powered idle"
	if m.recipe=="":return "Idle · Choose a recipe"
	if not m.enabled:return "Breaker open"
	if m.tripped:return "Thermal trip · restarts below 45 °C"
	if str(m.get("hold_reason",""))!="":return "Automatic pause"
	if not m.powered:return "No power"
	if m.has("stock_hold"):return m.stock_hold
	var rname:String=w.net.recipes[m.recipe].name
	# A completed tick may still have running=true after advancing the queue.
	# Only a paid cycle belongs to the recipe now mounted in the press.
	if m.progress>0. or not m.batch.is_empty():return "Running · "+rname
	var cycle:Dictionary=Trace.cycle(w.net,m)
	if not cycle.gap.is_empty() or not cycle.pending.is_empty():
		if w.net.total(m.stock)>=m.capacity:return "Buffer full · Clear space for input"
		if not cycle.gap.is_empty():return "Waiting for "+w.item(cycle.gap.keys()[0])
		return "In transit · "+w.item(cycle.pending.keys()[0])
	if _output_shortfall(w,m)>0:return "Output full · Clear buffer space"
	return "Ready · "+rname

# Mirror Network._prepare at the boundary before the next dispatch. Inputs
# consumed by that run release their own slots, even in a full buffer.
static func _output_shortfall(w:Node,m:Dictionary)->int:
	if m.recipe=="" or m.progress>0. or not m.batch.is_empty() or (m.limited and m.jobs.is_empty()):return 0
	var recipe:Dictionary=w.net.recipes[m.recipe]
	for key in recipe.inputs:
		if m.stock.get(key,0)<recipe.inputs[key]:return 0
	return maxi(0,w.net.total(m.stock)+w.net.total(recipe.outputs)-w.net.total(recipe.inputs)-m.capacity)

func _state_row(b,left:float,right:float,y:float,state:String,recipe_line:String,ink:Color,id:String)->float:
	var label:String="Recipes and orders"
	var bw:float=minf(right-left-20.,b.measure(label,19,b.strong)+30.)
	var box:=Rect2(right-bw,y,bw,42.)
	b.area(box,id)
	var hot:bool=b.hovered==id
	b.draw_rect(box,ORANGE if not hot else Color("ffa066"))
	b.draw_rect(Rect2(box.position,Vector2(box.size.x,3.)),Color("ffc09c"))
	D.fit(b,box.get_center(),label,19,bw-16.,ON_CERAMIC,b.strong,.5)
	if int(b.context.get("face_focus",0))==4:
		b.draw_rect(box.grow(3.),Color("0b1316"),false,3.)
		b.draw_rect(box.grow(1.5),FOCUS,false,2.)
	D.fit(b,Vector2(left,y+13.),state,26,maxf(80.,right-left-bw-18.),ink,b.strong)
	b.copy(Vector2(left,y+39.),recipe_line,17,SECOND)
	return y+50.

func _strip(b,left:float,right:float,y:float,m:Dictionary,duty:Dictionary,compact:bool)->float:
	var cells:Array=[]
	cells.append(["Drawing now","%.2f kW"%(m.kw if m.powered else 0.)])
	if duty.is_empty():
		cells.append(["Rated draw","—"])
		cells.append(["Drive speed","%d%%"%m.pace])
		cells.append(["Next run","—"])
	else:
		cells.append(["Rated draw","%.2f kW at %d%% drive"%[duty.kw,m.pace]])
		cells.append(["Drive speed","%d%%"%m.pace])
		cells.append(["Next run","%.1f s · %.3f kWh"%[duty.seconds,duty.kwh]])
	cells.append(["Temperature","%.1f °C"%m.heat])
	var gap:=6.
	var count:=cells.size()
	var width:float=(right-left-gap*(count-1))/count
	for i in count:
		var box:=Rect2(left+i*(width+gap),y,width,54.)
		b.draw_rect(box,PANEL)
		b.draw_rect(Rect2(box.position,Vector2(box.size.x,2.)),Color(EDGE,.9))
		b.copy(Vector2(box.position.x+8.,box.position.y+18.),cells[i][0],14,SECOND)
		D.fit(b,Vector2(box.position.x+8.,box.position.y+42.),cells[i][1],(18 if count>=5 else 20),box.size.x-14.,TEXT,b.strong,0.,14)
	if count>=5 and right-left>=560.:
		var box:=Rect2(left+4*(width+gap),y,width,54.)
		b.copy(Vector2(box.position.x+8.,box.position.y+52.),"Trip at 90 °C",12,SECOND)
	return y+58.

func _cycle(b,w:Node,left:float,width:float,y:float,m:Dictionary,duty:Dictionary)->float:
	var r:Dictionary=w.net.recipes.get(m.recipe,{})
	var has_cycle:bool=m.progress>0.
	var stopped:bool=not m.enabled or m.tripped or not m.powered or str(m.get("hold_reason",""))!=""
	if has_cycle:
		var frac:float=clampf(m.progress,0.,1.)
		F_band(b,Rect2(left,y,width,10.),frac,RUN if not stopped else CAUTION,24)
		var secs:float=(1.-frac)*(duty.get("seconds",0.) if not duty.is_empty() else 0.)
		b.copy(Vector2(left,y+30.),("Cycle held at %d%%"%roundi(frac*100.)) if stopped else "Cycle %d%% · %d s left"%[roundi(frac*100.),ceili(maxf(0.,secs))],18,RUN if not stopped else CAUTION,b.strong)
		return y+40.
	b.copy(Vector2(left,y+10.),"No cycle in progress",18,SECOND)
	return y+24.

static func F_band(b,area:Rect2,value:float,ink:Color,segments:int)->void:
	b.draw_rect(area,DEEP)
	var w:=area.size.x*clampf(value,0.,1.)
	if w>0.:b.draw_rect(Rect2(area.position,Vector2(w,area.size.y)),ink)
	for i in range(1,segments):
		b.draw_rect(Rect2(area.position.x+area.size.x*i/segments,area.position.y,1.75,area.size.y),METAL())
static func METAL()->Color:return Color(EDGE,.8)

func _pager(b,left:float,right:float,y:float,face:int)->float:
	var labels:=["Feed throat","Dies","Output tray","Mains feed"]
	var x:=left
	for i in labels.size():
		var tw:float=maxf(86.,b.measure(labels[i],18,b.strong)+24.)
		var box:=Rect2(x,y,tw,34.)
		var id:String="face/zone/"+str(i)
		b.area(box,id)
		var on:bool=i==face
		if on:
			b.draw_rect(box,LIFTED)
			b.draw_rect(Rect2(box.position.x,box_end(box),tw,3.),SELECTED)
		elif b.hovered==id:b.draw_rect(box,Color(EDGE,.5))
		D.fit(b,box.get_center()+Vector2(0.,-1.),labels[i],18,tw-8.,TEXT if on else SECOND,b.strong,.5)
		x+=tw+6.
	# Fifth pager entry: Tools (Pin, and Haul on extractors), so compact mode can
	# reach the tools without a wider layout.
	var tf:=int(b.context.get("face_focus",0))
	var ton:bool=tf>=9
	var tl:String="Tools"
	var tw2:float=maxf(86.,b.measure(tl,18,b.strong)+24.)
	var tbox:=Rect2(x,y,tw2,34.)
	b.area(tbox,"face/pager/tools")
	if ton:
		b.draw_rect(tbox,LIFTED)
		b.draw_rect(Rect2(tbox.position.x,tbox.end.y-3.,tw2,3.),SELECTED)
	elif b.hovered=="face/pager/tools":b.draw_rect(tbox,Color(EDGE,.5))
	D.fit(b,tbox.get_center()+Vector2(0.,-1.),tl,18,tw2-8.,TEXT if ton else SECOND,b.strong,.5)
	if tf==9:
		b.draw_rect(tbox.grow(3.),Color("0b1316"),false,3.)
		b.draw_rect(tbox.grow(1.5),FOCUS,false,2.)
	return y+42.
static func box_end(box:Rect2)->float:return box.end.y

func _zone_block(b,area:Rect2,m:Dictionary,recipe:Dictionary,duty:Dictionary,face:int,compact:bool)->void:
	var w:Node=b.w
	var blocks:Array=_blocks(w,m,recipe,duty)
	var top:=area.position.y
	var height:float=0.
	if compact:
		height=minf(64.,maxf(34.,area.size.y/4.2))
		_zone_rows(b,Rect2(area.position.x,top,area.size.x,minf(area.size.y,150.)),blocks[face],face,false)
		return
	var gap:=8.
	var h:float=(area.size.y-gap*3.)/4.
	for i in 4:
		_zone_rows(b,Rect2(area.position.x,top+i*(h+gap),area.size.x,h),blocks[i],i,true)

# Use the same directed links and last dispatch readings as Network.
# A filter describes permitted cargo. Packets describe actual cargo.
static func _line_readings(w:Node,m:Dictionary,inbound:bool,extract:="")->Array:
	var index:Dictionary=w.net._receivers if inbound else w.net._senders
	var readings:=[]
	for link:Dictionary in index.get(m.id,[]):
		var label:="%s %03d %s %03d"%[str(link.kind).capitalize(),link.id,"from" if inbound else "to",link.a if inbound else link.b]
		if extract!="" and not inbound:
			var receiver:Dictionary=w.net.machines[link.b]
			var card:Dictionary=w.net.cards.get(receiver.get("site_kind",receiver.kind),{})
			if card:label+=" "+str(card.name)
		var status:String=link.status if link.enabled else "Closed"
		if link.enabled and link.full:status="Buffer blocked"
		if link.filter!="":
			label+=" · Filter "+w.item(link.filter)
			if inbound and m.recipe!="" and link.filter not in w.net.recipes[m.recipe].inputs and link.filter!="coolant":
				label+=" (outside recipe)"
		# An empty extractor tray gives dispatch no stock to test against the
		# receiver. Show constraints on this material, never a promised trip.
		if extract!="" and not inbound and link.enabled and not link.full:
			if w.net._line_held(link):status="District in refuge"
			elif not link.packets.is_empty():status="In transit"
			else:
				var dest:Dictionary=w.net.machines[link.b]
				var hold:Dictionary=Trace._hold(w.net,link,extract,false)
				if hold:status=hold.why
				elif dest.limited and dest.jobs.is_empty():status="Destination order complete"
				elif not w.net.accepts(dest,extract):status="Receiver cannot use "+w.item(extract)
				elif w.net.available_space(link.b,extract)<=0:status="No intake space"
				else:status="No cargo on line"
		readings.append(label+" · "+status)
		if not link.packets.is_empty():
			var cargo:={}
			for packet in link.packets:cargo[packet.item]=int(cargo.get(packet.item,0))+1
			readings.append("On line %03d · "%link.id+w.goods(cargo))
	if readings.is_empty():readings.append("No inbound line" if inbound else "No outbound line")
	return readings

func _blocks(w:Node,m:Dictionary,recipe:Dictionary,duty:Dictionary,compact:=false)->Array:
	var blocks:Array=[]
	var rname:String=recipe.get("name","")
	var zone:=Equipment.part_names(m,"Output tray")
	# Feed throat
	var short:Dictionary={}
	var cycle:Dictionary=Trace.cycle(w.net,m)
	if not cycle.gap.is_empty():short=cycle.gap
	var qualifier:String=""
	if m.limited and m.jobs.is_empty():qualifier="No open order"
	elif not m.batch.is_empty():qualifier="Inputs in current batch"
	elif not short.is_empty():qualifier="Needs "+w.goods(short)
	elif not cycle.pending.is_empty():qualifier="On line · "+w.goods(cycle.pending)
	var lines:Array=[]
	for k in recipe.get("inputs",{}):
		lines.append("In stock %d  ·  Per run %d %s"%[m.stock.get(k,0),recipe.inputs[k],w.item(k)])
	if lines.is_empty():
		if recipe.is_empty():lines.append("No recipe loaded")
		elif m.kind in ["digger","bore"]:
			qualifier=w.item(m.ore)
			lines.append("Seam feeds the cutter directly. No input belt needed." if m.kind=="digger" else "Drill draws directly from the deposit.")
		else:lines.append("No external inputs")
	if m.kind=="press":
		if not recipe.is_empty():
			if recipe.inputs.size()==1:lines[0]+=" → "+w.goods(recipe.outputs)
			else:lines.append("Per run → "+w.goods(recipe.outputs))
		lines.append_array(_line_readings(w,m,true))
	else:
		if not short.is_empty():lines.append("Missing   "+w.goods(short))
		if not cycle.pending.is_empty():lines.append("In transit   "+w.goods(cycle.pending))
		if m.kind in ["digger","bore"]:lines.append_array(_line_readings(w,m,false))
		elif not recipe.is_empty():lines.append(_recipe_line(w,m))
	blocks.append({"name":zone[0],"qualifier":qualifier,"lines":lines,"action":_feed_action(m),"id":"feed","idx":5,"ink":CAUTION if not short.is_empty() and not (m.limited and m.jobs.is_empty()) else TEXT})
	# Dies
	var dlines:Array=[]
	dlines.append("Temperature %.1f °C  ·  trip at 90 °C"%m.heat)
	dlines.append("Rated draw %.2f kW at %d%% drive"%[duty.get("kw",m.demand),m.pace])
	if duty:dlines.append("Next run   %.1f s  ·  %.3f kWh"%[duty.seconds,duty.kwh])
	dlines.append("Slowing saves peak power but costs more per run.")
	var st:=state_line(w,m)
	if "Thermal trip" in st:dlines.push_front("Add a radiator or coolant, or lower the drive speed.")
	blocks.append({"name":zone[1],"qualifier":rname,"lines":dlines,"action":"Set drive speed","id":"dies","idx":6,"ink":TEXT})
	# Output tray
	var part:String=""
	var per:int=0
	for k in recipe.get("outputs",{}):
		part=k
		per=recipe.outputs[k]
		break
	var slines:Array=[]
	var stock_total:int=w.net.total(m.stock)
	var buffer_cap:int=m.capacity
	var tray:=_tray_stock(m,recipe)
	if not tray.is_empty():
		var products:=PackedStringArray()
		for key in tray:products.append("%s × %d"%[w.item(key),tray[key]])
		slines.append("In tray  "+" · ".join(products))
	else:
		slines.append("In tray  —")
	var buffer:= "Buffer %d / %d"%[stock_total,buffer_cap]
	var hold:Dictionary=w.net.manual_buffer(m.id)
	var reserved:int=hold.processing+hold.incoming
	if reserved:buffer+=" · %d reserved"%reserved
	slines.append(buffer)
	for k in recipe.get("outputs",{}):
		if k!=part:slines.append("Also in tray   %s × %d"%[w.item(k),m.stock.get(k,0)])
	var rated:float=0.
	if part!="" and not duty.is_empty() and duty.seconds>0.:rated=float(per)*60./duty.seconds
	slines.append("Rated  %.1f /min at %d%% drive"%[rated,m.pace])
	slines.append("Measured  "+_measured(w,m,part))
	var shortage:=_output_shortfall(w,m)
	if m.kind=="press":
		slines.append_array(_line_readings(w,m,false))
	blocks.append({"name":zone[2],"qualifier":"Free %d more for next run"%shortage if shortage>0 else "%d free"%hold.free,"lines":slines,"action":"Transfer","id":"output","idx":7,"ink":TEXT})
	# Mains feed
	var bus:Dictionary=w.net.grid.networks.get(m.bus,{})
	var mains:Array=[]
	# Compact keeps the draw meter immediately above the readings.
	if compact:mains.append("Breaker closed" if m.enabled else "Breaker open")
	else:mains.append("Drawing now %.2f kW  ·  Breaker %s"%[m.kw if m.powered else 0.,"Closed" if m.enabled else "Open"])
	var sl:float=float(m.get("served_last",-1.))
	mains.append("Last paid interval —" if sl<0. else "Last paid interval %.2f kW"%sl)
	mains.append("Requested %.2f kW  ·  Priority %d"%[m.kw,m.priority])
	if m.tripped:mains.append("Thermal trip · restarts below 45 °C")
	if "Breaker open" in st:mains.append("Recover  Service → Breaker")
	elif "Automatic pause" in st:mains.append("Recover  Service → Automatic loads")
	var isolated:=Equipment.power_needed(w,m)
	if isolated:
		mains.push_front("Run a lead from this machine to a powered grid.")
	blocks.append({"name":zone[3],"qualifier":"No cable" if isolated else "Grid %03d"%bus.get("id",0),"lines":mains,"action":"Connect power" if isolated else "Inspect power","id":"mains","idx":8,"ink":CAUTION if isolated else FAULT if (m.tripped or not m.enabled) else TEXT,"priority":isolated})
	return blocks

static func _measured(w:Node,m:Dictionary,part:String)->String:
	# Units of this product recovered in the machine's own output history,
	# last 60 s (batches can yield more than one unit).
	if part=="":return "No readings yet"
	if m.has("meter"):
		var gauge:Dictionary=w.net.meter_reading(m.id)
		if gauge.get("product")==part:return "%.1f /min · last %.1f s"%[gauge.rate,gauge.seconds]
	var outs:Array=m.get("outs",[])
	var seen:=false
	var units:=0
	var clock:float=w.net.clock
	for e in outs:
		if e.size()<2 or str(e[1])!=part:continue
		seen=true
		if float(e[0])>clock-WINDOW:units+=int(e[2]) if e.size()>2 else 1
	if not seen:return "No readings yet"
	return "%.1f /min · last 60 s"%[float(units)*60./WINDOW]

func _zone_rows(bk,box:Rect2,block:Dictionary,index:int,wide:bool)->void:
	var zone_id:String="face/zone/"+str(index)
	var act_id:String="face/act/"+str(block.id)
	var selected:bool=int(bk.context.get("face_zone",0))==index
	var focused:bool=int(bk.context.get("face_focus",0))==index
	bk.area(box,zone_id)
	if selected:
		bk.draw_rect(box,Color(SELECTED,.12))
		bk.draw_rect(Rect2(box.position,Vector2(4.,box.size.y)),SELECTED)
	# name + qualifier
	var tx:=box.position.x+12.
	D.fit(bk,Vector2(tx,box.position.y+15.),block.name,20,box.size.x-190.,CERAMIC,bk.strong)
	if block.qualifier!="":
		D.fit(bk,Vector2(box.end.x-168.,box.position.y+14.),block.qualifier,15,154.,(block.ink if block.ink!=TEXT else SECOND),bk.strong,1.,13)
	# readings
	var count:int=maxi(1,block.lines.size())
	var avail:float=box.size.y-30.
	var lh:float=minf(18.,avail/float(count))
	var fsize:=16 if lh>=15.5 else 14
	var ly:=box.position.y+31.
	for line in block.lines:
		if ly>box.end.y-4.:break
		D.fit(bk,Vector2(tx,ly),line,fsize,box.size.x-178.,block.ink,bk.strong if block.ink!=TEXT else null,0.,13)
		ly+=lh
	# named action button, right
	var abox:=Rect2(box.end.x-158.,box.position.y+14.,146.,36.)
	var aid:String="face/act/"+str(block.id)
	bk.area(abox,aid)
	var hot:bool=bk.hovered==aid
	bk.draw_rect(abox,LIFTED if hot else DEEP)
	bk.draw_rect(abox,Color(EDGE,.9) if not hot else FOCUS,false,1.6)
	D.fit(bk,abox.get_center(),block.action,16,abox.size.x-10.,TEXT if hot else SECOND,bk.strong,.5,13)
	if focused:
		bk.draw_rect(box.grow(3.),FOCUS,false,2.5)
		bk.draw_rect(box.grow(1.),Color("0b1316"),false,1.)
	var af:int=int(block.get("idx",5))
	if int(bk.context.get("face_focus",0))==af:
		bk.draw_rect(abox.grow(3.),Color("0b1316"),false,3.)
		bk.draw_rect(abox.grow(1.5),FOCUS,false,2.)


const FRONT_ANCHORS:={
	"feed_throat":Vector2(.34,.30),
	"fixed_die":Vector2(.50,.52),
	"moving_die":Vector2(.50,.47),
	"output_tray":Vector2(.50,.86),
	"mains":Vector2(.82,.80),
	"breaker":Vector2(.82,.68),
	"heat_fins":Vector2(.50,.22),
	"catch_left":Vector2(.08,.12),
	"catch_right":Vector2(.92,.12)
}
const FRONT_PIXELS:=Vector2(1864.,1794.)

func _front_fit(plate:Rect2)->Rect2:
	# Aspect-fit rect of the front render inside the paper plate (shared by the
	# drawing, anchors, regions, cues and the wide label leaders).
	var pad:=maxf(8.,minf(plate.size.x,plate.size.y)*0.04)
	var avail:=Rect2(plate.position+Vector2(pad,pad),plate.size-Vector2(pad*2.,pad*2.))
	var ts:=minf(avail.size.x/FRONT_PIXELS.x,avail.size.y/FRONT_PIXELS.y)
	var dst_size:=FRONT_PIXELS*ts
	return Rect2(avail.position+(avail.size-dst_size)*0.5,dst_size)

func _front_pt(plate:Rect2,key:String)->Vector2:
	var a:Vector2=FRONT_ANCHORS.get(key,Vector2(.5,.5))
	var d:=_front_fit(plate)
	return d.position+d.size*a

var _die_output:Dictionary={}
var _die_closed_until:Dictionary={}

func _die_closed(m:Dictionary)->bool:
	# Only paid product registrations close the dies. An interrupted or
	# cancelled batch can reset progress without producing anything.
	return Engine.get_process_frames()<int(_die_closed_until.get(int(m.get("id",0)),0))

func _die_spacing(m:Dictionary)->float:
	# Registered travel: open 26 U, closing linearly with cycle progress to 10 U;
	# a held cycle keeps its progress, so the die holds its position.
	var id:int=int(m.get("id",0))
	var p:float=clampf(float(m.progress),0.,1.)
	var made:=0
	for amount in m.get("made",{}).values():made+=int(amount)
	var frame:=Engine.get_process_frames()
	var prev:Vector2i=_die_output.get(id,Vector2i(made,frame))
	if frame-prev.y>2 or made<prev.x:_die_closed_until.erase(id)
	elif made>prev.x:_die_closed_until[id]=frame+30
	_die_output[id]=Vector2i(made,frame)
	if _die_closed(m):return 10.
	if bool(m.running) or p>0.:
		return lerpf(26.,10.,p)
	return 26.

func _draw_press_plate(b,box:Rect2,plate:Rect2,m:Dictionary,recipe:Dictionary,duty:Dictionary,face:int,compact:bool,hits:bool,tex:Texture2D)->void:
	# Aspect-fit original straight-on faceplate render (assets/plates/press_front.png),
	# with anchors and state cues (dies, breaker, tray, heat) mapped by normalised position.
	var dst:=_front_fit(plate)
	b.draw_texture_rect_region(tex,dst,Rect2(Vector2.ZERO,tex.get_size()),Color(1,1,1,1))
	# --- state cues drawn over the render at their anchors
	var running:bool=bool(m.running) and bool(m.powered)
	var die_p:=_front_pt(plate,"fixed_die")
	var mov_p:=_front_pt(plate,"moving_die")
	# Registered travel: blocks close from 26 U to 10 U with cycle progress and
	# hold at the current fraction when the cycle is interrupted.
	var spacing:=_die_spacing(m)
	b.draw_rect(Rect2(die_p.x-12.,die_p.y-5.,24.,10.),Color("26353b"))
	b.draw_rect(Rect2(mov_p.x-12.,die_p.y-spacing-5.,24.,10.),Color("26353b"))
	# Ivory notch under the moving block meets the fixed-block witness at closure.
	var closed_enough:bool=_die_closed(m)
	b.draw_rect(Rect2(die_p.x-2.,die_p.y-5.,4.,2.),Color("d9d7cb"))
	# The moving notch is shown while clearly open or at the completion latch; near
	# closure below 16 U spacing it is omitted so no rounded pixel touches the witness.
	if closed_enough:
		b.draw_rect(Rect2(die_p.x-2.,die_p.y-spacing+3.,4.,2.),Color("f7f5ec"))
	elif spacing>16.:
		b.draw_rect(Rect2(die_p.x-2.,die_p.y-spacing+3.,4.,2.),Color("5a6764"))
	var br_p:=_front_pt(plate,"breaker")
	b.draw_rect(Rect2(br_p.x-16.,br_p.y-9.,32.,18.),Color("1b2a30"))
	b.draw_rect(Rect2(br_p.x-11.,br_p.y-(7. if m.enabled else -3.),22.,5.),Color("d9d7cb") if m.enabled else Color("c96a4a"))
	var supply_p:=_front_pt(plate,"mains")
	b.draw_circle(supply_p,10.,DEEP)
	b.draw_circle(supply_p,6.,RUN if m.powered and m.enabled else FAULT)
	var tray_p:=_front_pt(plate,"output_tray")
	var cnt:=_tray_count(m,recipe)
	var fill:=clampf(float(cnt)/maxf(1.,float(m.capacity)),0.,1.)
	var sil:=Color("a3b1b4") if cnt>0 else Color("42545a")
	var sc:=Vector2(tray_p.x-8.,tray_p.y-14.)
	b.draw_colored_polygon(PackedVector2Array([sc+Vector2(-6.,4.),sc+Vector2(0.,-5.),sc+Vector2(6.,4.)]),sil)
	if cnt>0 and not compact:
		D.fit(b,Vector2(tray_p.x+2.,tray_p.y-6.),str(cnt),28,88.,Color("f4f3e9"),b.strong,0.,18.)
	b.draw_rect(Rect2(tray_p.x-22.,tray_p.y+6.,44.,12.),Color("1b2a30"))
	if fill>0.005:
		b.draw_rect(Rect2(tray_p.x-19.,tray_p.y+9.,38.*fill,6.),Color("a3b1b4"))
	var heat_p:=_front_pt(plate,"heat_fins")
	var hot_frac:=clampf((float(m.heat)-20.)/60.,0.,1.)
	for i in 5:
		var lit:bool=i<int(round(hot_frac*5.))
		b.draw_rect(Rect2(heat_p.x-25.+i*11.,heat_p.y-6.,6.,12.),Color("f0a04a") if lit else Color("4f5d5c"))
	# --- four zone regions anchored on the plate
	var keys:=["feed_throat","fixed_die","output_tray","mains"]
	var regions:Array=[]
	var hit_regions:Array=[]
	var fit:=_front_fit(plate)
	var min_hit:=110. if compact else 66.
	for k in keys:
		var p:=_front_pt(plate,k)
		# Small drawn outline around the physical part; hit target meets the floor.
		var rw:=clampf(fit.size.x*0.16,34.,110.)
		var rh:=clampf(fit.size.y*0.12,30.,90.)
		# The output tray outline carries silhouette, count and bar inside it.
		if k=="output_tray":
			rh=maxf(rh,64.)
			rw=maxf(rw,88.)
		var r:=Rect2(p.x-rw*.5,p.y-rh*.5,rw,rh)
		if k=="fixed_die":
			# Outline covers both die blocks at the current stroke with 3 U of
			# stroke clearance above the moving block and below the fixed block.
			var top_y:=p.y-spacing-5.-3.
			var bot_y:=p.y+5.+3.
			r=Rect2(p.x-rw*.5,top_y,rw,bot_y-top_y)
		regions.append(r)
		var hw:float=maxf(r.size.x,min_hit)
		var hh:float=maxf(r.size.y,min_hit)
		hit_regions.append(Rect2(p.x-hw*.5,p.y-hh*.5,hw,hh))
	for i in regions.size():
		if hits:b.area(hit_regions[i],"face/zone/"+str(i))
		if face==i:
			b.draw_rect(regions[i].grow(2.),DEEP,false,5.)
			b.draw_rect(regions[i],SELECTED,false,3.)
			if compact:
				var side:=i==0 or i==2
				var zone:Rect2=regions[i]
				var end:=Vector2(zone.position.x if side else zone.end.x,zone.get_center().y)
				var start:=Vector2(plate.position.x if side else plate.end.x,plate.get_center().y+(-69. if i<2 else 61.))
				var elbow:=Vector2((start.x+end.x)*.5,start.y)
				var bend:=Vector2(elbow.x,end.y)
				b.draw_polyline(PackedVector2Array([start,elbow,bend,end]),ON_CERAMIC,6.,true)
				b.draw_polyline(PackedVector2Array([start,elbow,bend,end]),SELECTED,3.,true)
				b.draw_circle(end,5.,SELECTED)
	# --- captions beneath the plate with leaders to their anchors
	var labels:=["Feed throat","Dies","Output tray","Mains feed"]
	var cap_y:=plate.end.y+13.
	if hits and cap_y+16.<b.span.y:
		var cell:=box.size.x/4.
		for i in labels.size():
			var lx:=box.position.x+cell*i
			var cbox:=Rect2(lx+2.,cap_y-4.,cell-4.,22.)
			b.area(cbox,"face/zone/"+str(i))
			var from:=Vector2(lx+cell*.5,cap_y-3.)
			var reg:Rect2=regions[i]
			var to:=Vector2(clampf(from.x,reg.position.x+4.,reg.end.x-4.),reg.end.y)
			b.line(from,to,Color(SELECTED if face==i else EDGE,.9),1.5)
			D.fit(b,Vector2(lx+cell*.5,cap_y+9.),labels[i],15,cell-12.,(CERAMIC if face==i else SECOND),b.strong,.5,12.)

func _drawing(b,box:Rect2,m:Dictionary,recipe:Dictionary,duty:Dictionary,face:int,compact:bool,hits:=true)->void:
	var w:Node=b.w
	var plate:=Rect2(box.position.x,box.position.y+6.,box.size.x,box.size.y-30.)
	if compact and plate.size.x>plate.size.y*2.2:
		plate.size.y=minf(plate.size.y,box.size.y-14.)
	b.draw_rect(Rect2(plate.position+Vector2(4.,5.),plate.size),Color("070d10"))
	b.draw_rect(plate,CERAMIC)
	b.draw_rect(Rect2(plate.position,Vector2(plate.size.x,4.)),Color("f7f5ec"))
	b.draw_rect(Rect2(plate.position.x,plate.end.y-7.,plate.size.x,7.),Color("bdbbb0"))
	var px:=plate.position.x
	var py:=plate.position.y
	var pw:=plate.size.x
	var ph:=plate.size.y
	if m.kind!="press":
		_equipment.draw(b,plate,m,face,compact)
		return
	if _front_tex==null:
		_front_tex=load("res://assets/plates/press_front.png")
	var front_tex:Texture2D=_front_tex
	if front_tex!=null:
		_draw_press_plate(b,box,plate,m,recipe,duty,face,compact,hits,front_tex)
		return
	var ink:=Color("435055")
	var dark:=Color("2c3b41")
	# copper retaining catches at the four corners
	for cx in [px+pw*.07,px+pw*.93]:
		for cy in [py+ph*.06,py+ph*.94]:
			b.draw_circle(Vector2(cx,cy),5.5,COPPER,true,-1.,true)
			b.draw_circle(Vector2(cx,cy),2.4,DEEP,true,-1.,true)
	# --- feed hopper and throat (upper left)
	var hop_y:=py+ph*.11
	var hop:=PackedVector2Array([Vector2(px+pw*.10,hop_y),Vector2(px+pw*.42,hop_y),
		Vector2(px+pw*.34,hop_y+ph*.085),Vector2(px+pw*.18,hop_y+ph*.085)])
	b.draw_colored_polygon(hop,Color("cfcdc0"))
	b.draw_polyline(PackedVector2Array([hop[0],hop[1],hop[2],hop[3],hop[0]]),ink,1.6,true)
	var throat:=Rect2(px+pw*.20,hop_y+ph*.085,pw*.12,ph*.10)
	b.draw_rect(throat,dark)
	var fill:float=0.
	for k in recipe.get("inputs",{}):
		fill=minf(1.,float(m.stock.get(k,0))/maxf(1.,recipe.inputs[k]))
		break
	if fill>0.:
		b.draw_rect(Rect2(throat.position.x+2.,throat.end.y-2.-(throat.size.y-4.)*fill,throat.size.x-4.,(throat.size.y-4.)*fill),Color("7b969d"))
	# chute from throat into the die chamber
	b.draw_rect(Rect2(px+pw*.20,hop_y+ph*.185,pw*.035,ph*.10),ink)
	b.draw_rect(Rect2(px+pw*.20,hop_y+ph*.27,pw*.20,ph*.025),dark)
	# --- press frame: top beam, two columns, bottom beam
	var beam_top:=Rect2(px+pw*.10,py+ph*.30,pw*.80,ph*.055)
	var beam_bot:=Rect2(px+pw*.10,py+ph*.61,pw*.80,ph*.055)
	b.draw_rect(beam_top,Color("c9c7bb"));b.draw_rect(beam_bot,Color("c9c7bb"))
	b.draw_rect(Rect2(beam_top.position,Vector2(beam_top.size.x,3.)),Color("f1efe4"))
	b.draw_rect(Rect2(beam_bot.position+Vector2(0,beam_bot.size.y-3.),Vector2(beam_bot.size.x,3.)),Color("a9a79c"))
	for col_x in [px+pw*.10,px+pw*.83]:
		b.draw_rect(Rect2(col_x,beam_top.end.y,pw*.07,beam_bot.position.y-beam_top.end.y),Color("d7d5c9"))
		b.draw_rect(Rect2(col_x+2.,beam_top.end.y,pw*.012,beam_bot.position.y-beam_top.end.y),Color("f1efe4"))
	# heat fins on the top beam
	for i in 5:
		b.draw_rect(Rect2(px+pw*.60+i*pw*.035,beam_top.position.y+ph*.015,pw*.016,ph*.025),Color("8a9691"))
	# --- opposed dies and ram
	var dy:=py+ph*.475
	var dh:=ph*.15
	var fw:=pw*.16
	var left_x:=px+pw*.175
	var fixed:=Rect2(left_x,dy-dh*.5,fw,dh)
	b.draw_rect(fixed,Color("8d968f"))
	b.draw_rect(fixed.grow(-3.),Color("6e7a75"))
	# fixed die gripper grooves
	for i in 3:
		b.draw_rect(Rect2(fixed.position.x+5.,fixed.position.y+dh*.2+i*dh*.25,fw*.5,2.5),Color("4f5d5c"))
	var gap_max:=pw*.085
	var close:float=clampf(m.progress,0.,1.) if m.progress>0. else 0.
	var mx:=fixed.end.x+gap_max*(1.-close)+pw*.012
	var moving:=Rect2(mx,dy-dh*.5,fw,dh)
	b.draw_rect(moving,Color("7f8c8f"))
	b.draw_rect(moving.grow(-3.),Color("3f5158"))
	# ivory index notch on the moving die face
	b.draw_colored_polygon(PackedVector2Array([Vector2(moving.position.x-6.,dy-5.),Vector2(moving.position.x-1.,dy),Vector2(moving.position.x-6.,dy+5.)]),Color("fff4d7"))
	# workpiece in the gap
	if close>0.65:
		b.draw_rect(Rect2(fixed.end.x+2.,dy-5.,maxf(2.,moving.position.x-fixed.end.x-4.),10.),ORANGE)
	# ram rod and hydraulic cylinder from the moving die to the right column
	b.draw_rect(Rect2(moving.end.x,dy-dh*.22,pw*.10,dh*.44),Color("5b757e"))
	b.draw_rect(Rect2(moving.end.x+pw*.10,dy-dh*.32,beam_bot.position.x+beam_bot.size.x-(moving.end.x+pw*.10),dh*.64),Color("34454c"))
	b.draw_rect(Rect2(moving.end.x+pw*.10,dy-dh*.32,3.,dh*.64),Color("f1efe4"))
	# guide rails above and below the dies
	b.draw_rect(Rect2(px+pw*.165,dy-dh*.5-5.,pw*.52,2.5),ink)
	b.draw_rect(Rect2(px+pw*.165,dy+dh*.5+3.,pw*.52,2.5),ink)
	# --- output chute and tray
	var tray:=Rect2(px+pw*.52,py+ph*.755,pw*.34,ph*.105)
	var chute:=PackedVector2Array([Vector2(fixed.end.x+gap_max*.5,dy+dh*.5+8.),
		Vector2(fixed.end.x+gap_max*.5+pw*.09,dy+dh*.5+8.),
		Vector2(tray.position.x+tray.size.x*.30,py+ph*.60),Vector2(tray.position.x+tray.size.x*.06,py+ph*.60)])
	b.draw_colored_polygon(PackedVector2Array([Vector2(fixed.end.x+gap_max*.5,dy+dh*.5+8.),
		Vector2(fixed.end.x+gap_max*.5+pw*.09,dy+dh*.5+8.),
		Vector2(tray.position.x+tray.size.x*.42,py+ph*.745),Vector2(tray.position.x+tray.size.x*.10,py+ph*.745)]),Color("b9b7ab"))
	b.draw_rect(tray,dark)
	var part:String=""
	for k in recipe.get("outputs",{}):
		part=k
		break
	var have:int=m.stock.get(part,0) if part!="" else 0
	var level:float=clampf(float(have)/maxf(1.,float(m.capacity)),0.,1.)
	if level>0.:
		b.draw_rect(Rect2(tray.position.x+3.,tray.end.y-3.-(tray.size.y-6.)*level,tray.size.x-6.,(tray.size.y-6.)*level),Color("c9a27b"))
	if part!="":
		Art.specimen(b,part,Vector2(tray.position.x+tray.size.x*.16,tray.get_center().y-4.),minf(40.,tray.size.y-8.))
	# --- mains terminal box (lower left) with breaker lever
	var mains:=Rect2(px+pw*.12,py+ph*.74,pw*.24,ph*.13)
	b.draw_rect(mains,Color("cfcdc0"))
	b.draw_rect(mains.grow(-4.),dark)
	b.draw_rect(Rect2(mains.position+Vector2(7.,mains.size.y-19.),Vector2(mains.size.x-14.,12.)),Color("1b2a30"))
	var lever_p:=Vector2(mains.end.x-16.,mains.get_center().y+2.)
	var lever_angle:float=(-.55 if m.enabled else 1.05)
	b.draw_line(lever_p,lever_p+Vector2(sin(lever_angle)*16.,-cos(lever_angle)*16.),ORANGE if m.enabled else FAULT,5.)
	b.draw_circle(lever_p,4.2,COPPER,true,-1.,true)
	# conduit from mains box to the frame bottom beam
	b.draw_rect(Rect2(mains.end.x,dy+dh*.5+ph*.02,beam_bot.position.x+2.-(mains.end.x),ph*.012),ink)
	# heat shading when hot
	if m.heat>45.:
		var glow:=clampf((m.heat-45.)/45.,0.,1.)
		b.draw_rect(Rect2(beam_top.position.x+beam_top.size.x-26.,beam_top.end.y+4.,16.,ph*.12),Color(1.,.45,.2,glow*.55))
	# clickable zone regions on the drawing
	var regions:=[Rect2(px+pw*.08,hop_y-8.,pw*.38,ph*.19),
		Rect2(fixed.position.x-6.,dy-dh*.62,pw*.50,dh*1.24),
		Rect2(tray.position.x-8.,tray.position.y-6.,tray.size.x+16.,tray.size.y+10.),
		Rect2(mains.position.x-6.,mains.position.y-4.,mains.size.x+12.,mains.size.y+8.)]
	for i in regions.size():
		if hits:b.area(regions[i],"face/zone/"+str(i))
		if int(b.context.get("face_zone",0))==i:
			b.draw_rect(regions[i],Color(SELECTED,.8),false,2.)
	# evenly spaced captions beneath the plate
	var labels:=["Feed throat","Dies","Output tray","Mains feed"]
	var cap_y:=plate.end.y+13.
	if hits and cap_y+16.<b.span.y:
		var cell:=box.size.x/4.
		for i in labels.size():
			var lx:=box.position.x+cell*i
			var cbox:=Rect2(lx+2.,cap_y-4.,cell-4.,22.)
			b.area(cbox,"face/zone/"+str(i))
			var from:=Vector2(lx+cell*.5,cap_y-3.)
			var reg:Rect2=regions[i]
			var to:=Vector2(clampf(from.x,reg.position.x+4.,reg.end.x-4.),reg.end.y)
			b.line(from,to,Color(SELECTED if face==i else EDGE,.9),1.5)
			D.fit(b,Vector2(lx+cell*.5,cap_y+9.),labels[i],15,cell-12.,(CERAMIC if face==i else SECOND),b.strong,.5,12)

static func SYSelected()->Color:return Color(SELECTED,.8)
