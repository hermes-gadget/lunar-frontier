class_name ConstructionBook
extends "res://scripts/ui/navigator.gd"
## A photographic field catalogue. The plates are made from the same rigs as
## the site. Unlock and stock checks are repeated by FieldYard on placement.
const Catalog := preload("res://scripts/sim/catalog.gd")
const Grid := preload("res://scripts/sim/grid.gd")
const Yard := preload("res://scripts/sim/yard.gd")
const SHELVES := ["Field kit","Habitation","Power","Processing","Freight"]
const GROUPS := [
	["hearth","solar","battery","mast","depot","digger","press","wire","rail","reclaim"],
	["hearth","crew_wing","workshop","mast","launch","gallery"],
	["solar","battery","wire","thermal","cell","pylon","receiver","fission","helios","iris"],
	["digger","press","purifier","smelter","assembler","electrolyser","cold"],
	["depot","rail","junction","dispatch","overpass","wire","reclaim"]]
const TOOLS := {
	"wire":{"name":"Power lead","code":"DC","cost":0,"unlock":1,
		"note":"Select two installations to close a circuit. Standard cable reaches 185 m. Two pylons can span 1.4 km."},
	"rail":{"name":"Sled conveyor","code":"S12","cost":1,"unlock":1,
		"note":"Connect an orange output to a blue intake up to 108 m away. Power both ends to move pallets."},
	"reclaim":{"name":"Dismantle","code":"RCL","cost":0,"unlock":1,
		"note":"Reclaim frames and links. Cargo stays on site. After First Light, split obstructing boulders on foot."}}
const PAGESIZE := 10
signal chosen(kind: String)
signal closed
var field: Node
var data: Yard
var tab := 0
var page := PackedStringArray()
var plates := {}
var first := 0


static func spec(kind: String) -> Dictionary:
	return TOOLS.get(kind,Catalog.CARDS.get(kind,{}))


static func available(kind: String) -> bool:
	return TOOLS.has(kind) or kind=="hearth" or (Catalog.CARDS.has(kind) and ResourceLoader.exists(Catalog.model(kind)))


func setup(world: Node) -> void:
	preview_delay=.16
	field=world
	data=world.yard
	attach(world.inputs,world.audio)
	name="Construction book"
	hide()


func open(recommend := "") -> void:
	show()
	if recommend!="" and available(recommend):
		if recommend not in GROUPS[tab]:
			for n in GROUPS.size():
				if recommend in GROUPS[n]:
					tab=n
					break
		_fill()
		selected=maxi(0,page.find(recommend))
	else: _fill()
	clear_page(clampi(selected,0,page.size()-1))
	first=clampi(first,0,maxi(0,page.size()-PAGESIZE))
	effect("submit")


func _fill() -> void:
	page.clear()
	for key in GROUPS[tab]:
		if available(key): page.append(key)


func change_tab(direction: int) -> void:
	tab=posmod(tab+direction,SHELVES.size())
	_fill()
	clear_page()
	first=0
	effect()


func move_focus(step: Vector2i) -> void:
	if step.y!=0: choose(posmod(selected+step.y,page.size()))
	elif step.x!=0: change_tab(step.x)


func scroll_list(step:int) -> void:
	if not page.is_empty():choose(clampi(selected+step,0,page.size()-1))


func back() -> void:
	effect()
	closed.emit()


func secondary() -> void:
	if page.is_empty() or not spec(page[selected]).has("parts"):return
	field.processes.open(0,"",true,page[selected])
	effect("submit")


func accept(id: String = "", _point := Vector2.ZERO) -> void:
	if id=="parts":
		secondary()
		return
	if id=="back":
		back()
		return
	if id.begins_with("tab:"):
		change_tab(id.get_slice(":",1).to_int()-tab)
		return
	if page.is_empty(): return
	var key := page[selected]
	if not TOOLS.has(key) and not data.unlocked(key):
		tip("Complete the previous order to open phase %d." % spec(key).unlock)
		return
	effect("submit")
	chosen.emit(key)


func intercept(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int=event.physical_keycode
		if key>=KEY_0 and key<=KEY_9:
			var index:=9 if key==KEY_0 else key-KEY_1
			if index<page.size():
				choose(index)
				accept()
			return true
	if close_shortcut(event,"build"):
		back()
		return true
	return false


func _price(info: Dictionary) -> String:
	if info.cost==0 or data.unlimited: return "FREE"
	return "%d  FR" % info.cost


func _load_plate(kind: String) -> Texture2D:
	if not plates.has(kind):
		var path:="res://assets/plates/"+kind+".png"
		plates[kind]=load(path) if ResourceLoader.exists(path) else null
	return plates[kind]


func _draw() -> void:
	if not visible or page.is_empty(): return
	interface_scale=field.visor.interface_scale
	layout(Vector2(1420,910))
	areas.clear()
	var w:=minf(1546.,span.x-72.)
	var h:=minf(963.,span.y-52.)
	var frame:=Rect2(center-Vector2(w,h)*.5,Vector2(w,h))
	var top:=frame.position+Vector2(43,34)
	var inside:=w-86.
	var key:=page[selected]
	var info:=spec(key)
	var locked:=not TOOLS.has(key) and not data.unlocked(key)
	var funds:=data.available_frames(field.actor.position)
	var wallet:="UNLIMITED MATERIALS" if data.unlimited else "%d   BUILD FRAMES" % funds
	draw_rect(Rect2(Vector2.ZERO,span),Color(.004,.009,.014,.53))
	draw_rect(frame,Color(.021,.044,.066,.965))
	draw_rect(frame,Color(BORDER,.45),false,1.3)
	title_bar("Construction",wallet,top,inside)
	tab_bar(Rect2(top+Vector2(0,75),Vector2(inside,53)),SHELVES,tab)
	var list_start:=top+Vector2(0,151)
	var row_height:=(h-286.)/PAGESIZE
	var list_width:=inside*.413
	var slot:=Vector2(list_width,row_height-4)
	if selected>=first+PAGESIZE: first=selected-PAGESIZE+1
	if selected<first: first=selected
	for i in range(first,mini(page.size(),first+PAGESIZE)):
		var entry:=page[i]
		var item:=spec(entry)
		var rect:=Rect2(list_start+Vector2.DOWN*(i-first)*row_height,slot)
		var active:=i==selected
		var later:=not TOOLS.has(entry) and not data.unlocked(entry)
		draw_rect(rect,Color("203e50") if active else Color("101e29"))
		if active:
			line(rect.position+Vector2.DOWN*2,rect.position+Vector2.DOWN*(slot.y-1),COPPER,4.)
			line(rect.position+Vector2(3,1),rect.position+Vector2(slot.x,1),Color(OKAY,.36))
		var mid:=rect.position+Vector2(17,slot.y*.5)
		copy(mid,str((i+1)%10).pad_zeros(2),19,FAINT if later else (COPPER if active else SUB),SMALL)
		copy(mid+Vector2(52,0),item.code,19,FAINT if later else OKAY,SMALL)
		clipped(mid+Vector2(123,0),item.name,23,slot.x-248.,SUB if later else PAPER,strong)
		copy(mid+Vector2(slot.x-37,0),"PH %02d"%item.unlock if later else _price(item),19,
			WARN if later or (item.cost>funds and not data.unlimited) else TEXT,SMALL,1.)
		area(rect.grow_individual(0,2.,0,2.),"item:"+entry,i)
		if _pointed==i and hovered=="item:"+entry:
			draw_rect(rect,Color(OKAY,.46),false,1.7)
	var detail:=Rect2(list_start+Vector2(list_width+32.,0),
		Vector2(inside-list_width-32.,PAGESIZE*row_height-4.))
	_detail(detail,key,info,locked)
	var base:=Vector2(top.x,frame.end.y-54.)
	line(base-Vector2(0,44),base+Vector2(inside,-44))
	var x:=base.x
	x+=hint_key(Vector2(x,base.y),"LB / RB","Q / E","Category")
	x+=hint_key(Vector2(x,base.y),"D-pad","W / S","Select")
	x+=hint_key(Vector2(x,base.y),"A","Enter","Use")
	if info.has("parts"):
		action_button(Rect2(top.x+inside-662.,base.y-25.,241,50),"X    Plan parts","parts")
	action_button(Rect2(top.x+inside-407.,base.y-25.,146,50),"Back","back")
	action_button(Rect2(top.x+inside-247.,base.y-25.,247,50),
		"Phase %d"%info.unlock if locked else ("Equip tool" if TOOLS.has(key) else "Place on site"),"begin",true,-1,not locked)
	draw_note()


func _detail(r: Rect2, key: String, info: Dictionary, locked: bool) -> void:
	var p:=r.position
	var w:=r.size.x
	var h:=r.size.y
	var upper:=h*(.453 if info.has("parts") else .535)
	var photo:=Rect2(p,Vector2(w,upper))
	draw_rect(photo,Color("0e2130"))
	fade(photo,Color("1a3544"),Color("101f2b"),true)
	for x in range(0,int(w),28):
		for y in range(0,int(upper),28):
			draw_circle(p+Vector2(x+1,y+1),.93,Color(SUB,.22))
	var plate:=_load_plate(key)
	if plate:
		var ht:=upper-8.
		var size_px:=Vector2(ht*plate.get_width()/plate.get_height(),ht)
		draw_texture_rect(plate,Rect2(photo.get_center()-size_px*.5,size_px),false,Color(1.,1.,1.,.68 if locked else 1.))
	else: _diagram(key,photo)
	copy(p+Vector2(20,24),info.code,22,OKAY,SMALL)
	copy(p+Vector2(w-20,24),"PHASE %02d"%info.unlock if locked else "AVAILABLE",18,WARN if locked else OKAY,SMALL,1.)
	var at:=p+Vector2(0,upper+34)
	copy(at,info.name,32,PAPER,strong)
	copy(at+Vector2.RIGHT*w,_price(info),22,COPPER,SMALL,1.)
	paragraph(at+Vector2(0,45),info.note,22,w-19.,TEXT,null,1.27)
	var size: Vector2=info.get("size",Vector2.ZERO)
	var figures := ["%.1f × %.1f m"%[size.x,size.y],"%.2f kW"%info.get("kw",0.),"Local connection"]
	var titles:=["SITE","LOAD","INTERFACE"]
	if info.get("rail",false): figures[2]="Sled ports"
	if info.has("collar"): figures[2]="Rear collar"
	if key=="solar": figures[1]="4.60 kW peak"
	if key in Grid.CELLS: figures[1]="%.2f kWh"%Grid.CELLS[key].capacity
	if key=="overpass":
		figures[1]="0.40 kW"
		figures[2]="4.8 m high"
		titles[2]="CLEARANCE"
	if key=="cell": figures[1]="6.20 kW peak"
	if key=="fission": figures[1]="40 kW peak"
	if key in ["receiver","iris"]:figures[1]="16 kW peak"
	if key=="helios":figures[1]="350 W"
	if key in ["solar","cell","receiver","fission","helios","iris"]: titles[1]="GENERATION"
	if key in Grid.CELLS: titles[1]="CAPACITY"
	if key in TOOLS:
		match key:
			"wire":
				titles=["REACH","TRUNK","CONTROL"]
				figures=["185 m","1.4 km","Breaker"]
			"rail":
				titles=["REACH","LOAD","SPEED"]
				figures=["108 m","0.18 kW","3.45 m/s"]
			"reclaim":
				titles=["FRAMES","CARGO","CONFIRM"]
				figures=["100% return","Left on site","Hold tool"]
	var y:=r.end.y-71.
	if info.has("parts"):
		var materials:=PackedStringArray()
		for part:String in info.parts:
			materials.append("%d × %s"%[info.parts[part],Catalog.noun(part)])
		var items:="   ·   ".join(materials)
		var scale_px:=21
		while scale_px>16 and measure(items,scale_px)>w-6.:scale_px-=1
		clipped(Vector2(p.x,y-56.),items,scale_px,w-6.,COPPER)
	line(Vector2(p.x,y-25),Vector2(r.end.x,y-25))
	for i in 3:
		var v:=Vector2(p.x+w*i/3.,y)
		copy(v,titles[i],18,SUB,SMALL)
		copy(v+Vector2.DOWN*35,figures[i],23,PAPER,strong)


func _diagram(key: String, photo: Rect2) -> void:
	var c:=photo.get_center()
	var w:=photo.size.x*.287
	for i in range(-2,3):
		draw_arc(c,62.+(i+2)*18.,0,TAU,80,Color(OKAY,.19),1.5,true)
	if key=="rail" or key=="wire":
		var a:=c-Vector2(w,-38)
		var b:=c+Vector2(w,-38)
		var prev:=a
		for i in range(1,41):
			var next:=a.bezier_interpolate(a+Vector2(w,0),b-Vector2(w,0),b,float(i)/40.)
			var normal:=(next-prev).orthogonal().normalized()
			if key=="wire": line(prev,next,Color("de7a3e"),7.)
			else:
				for f in [-1,1]: line(prev+normal*17*f,next+normal*17*f,OKAY,3.)
				if i%2==0: line(next+normal*22,next-normal*22,SUB,3.)
			if i in [10,20,30]: chevron(next,(next-prev).normalized(),10.,PAPER,3.)
			prev=next
		for end in [a,b]:
			draw_circle(end,34.,INK)
			pip(end,31,OKAY if end==b else COPPER)
			pip(end,12,PAPER,true)
	else:
		pip(c,55,COPPER)
		for i in 4:
			var d:=Vector2.UP.rotated(PI*.5*i)
			line(c+d*89,c+d*46,PAPER,3.)
			chevron(c+d*39,-d,13.,PAPER,4.)
