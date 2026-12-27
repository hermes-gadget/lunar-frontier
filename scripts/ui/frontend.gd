class_name ExpeditionMenu
extends "res://scripts/ui/navigator.gd"
const Archive := preload("res://scripts/storage/archive.gd")
const Regions:=preload("res://scripts/frontier/sim/manifest.gd")
const PICTURE := "res://assets/identity/title.png"

const FRONT := {"continue":"Continue","new":"New expedition","load":"Load game",
	"settings":"Settings","credits":"Credits","quit":"Quit"}
const PAUSE := {"resume":"Resume","save":"Save game","load":"Load game",
	"settings":"Settings","rescue":"Field recovery","title":"Return to title","quit":"Quit"}
const CONFIRM := {
	"quit":["Leave Lunar Frontier?","Any progress since your last save will be lost.","Quit"],
	"title":["Return to the title?","Any progress since your last save will be lost.","Return to title"],
	"rescue":["Call emergency recovery?","Return to shelter or the landing site. Lose 5 minutes and leave ordinary cargo in a marked cache.","Recover suit"],
	"load":["Load this colony?","Progress since your last save will be lost.","Load game"],
	"save":["Overwrite this slot?","The previous save will be held as a fallback if the new file becomes unreadable.","Save game"]
}
signal command(id: String, argument: String)

var archive: Archive
var art: Texture2D
var page := ""
var parent_page := "title"
var previous_page := ""
var previous_index := 0
var _before_dialog := 0
var _confirm_type := ""
var _arg := ""
var _tabs: Array = []
var _entries: Array[Dictionary] = []
var _top := 0
var _capacity := 6
var latest := ""
var _unlimited := false
var _scheme := 0
var district:=0
var world_seed:=1
var progress := 0.
var load_label := ""
var readout := ""
var reduction := false
var build_version := ""


func setup(ctl: Inputs, mix: Audio, files: Archive) -> void:
	attach(ctl,mix)
	archive=files
	if ResourceLoader.exists(PICTURE): art = load(PICTURE)
	build_version = ProjectSettings.get_setting("application/config/version")
	name = "FrontEnd"


func show_home(paused := false, at := 0) -> void:
	parent_page = "pause" if paused else "title"
	page = parent_page
	latest = archive.latest()
	_tabs = (PAUSE.keys() if paused else FRONT.keys())
	if latest.is_empty():
		_tabs.erase("continue")
		_tabs.erase("load")
	_confirm_type=""
	message=""
	visible=true
	clear_page(clampi(at,0,_tabs.size()-1))


func open_sheet(which: String) -> void:
	previous_index=selected
	previous_page=page
	page=which
	_top=0
	if which in ["load","save"]:
		_entries=archive.list_slots(which=="save")
		_tabs=[]
		for item in _entries: _tabs.append(item.key)
	elif which=="new":
		_scheme=0
		_unlimited=false
		_tabs=["mode","start","back"]
	elif which=="district":
		district=0
		world_seed=randi_range(100000,999999)
		_tabs=["site0","site1","site2","site3","site4","reroll","launch","back"]
	elif which=="credits": _tabs=["back"]
	clear_page()


func begin_loading(label: String) -> void:
	page="loading"
	load_label=label
	progress=.0
	_confirm_type=""
	visible=true
	clear_page()


func intercept(event: InputEvent) -> bool:
	if page=="loading": return true
	if page=="pause" and event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_START:
		back()
		return true
	return false


func move_focus(direction: Vector2i) -> void:
	if not _confirm_type.is_empty():
		choose(int(direction.x>0 or direction.y>0))
		return
	if page=="new" and direction.x!=0:
		if _tabs[selected]=="mode" and _scheme!=int(direction.x>0): _select_scheme(int(direction.x>0))
		elif _tabs[selected]=="unlimited" and _unlimited!=(direction.x>0):
			_unlimited=direction.x>0
			effect()
		return
	if _tabs.is_empty() or direction.y==0: return
	choose(wrapi(selected+direction.y,0,_tabs.size()))
	_scroll()


func scroll_list(step:int) -> void:
	if not _confirm_type.is_empty() or _tabs.is_empty():return
	if page in ["save","load"] and _entries.size()>_capacity:
		pan_to(_top+step,selected-_top)
	else:choose(clampi(selected+step,0,_tabs.size()-1))


func pan_to(start:int,anchor:int) -> void:
	_top=clampi(start,0,maxi(0,_entries.size()-_capacity))
	choose(clampi(_top+anchor,0,_entries.size()-1))


func page_button(direction:int) -> void:
	pan_to(_top+direction*_capacity,selected-_top)


func _scroll() -> void:
	_top = clampi(_top,maxi(0,selected-_capacity+1),mini(selected,maxi(0,_entries.size()-_capacity)))


func change_tab(direction: int) -> void:
	if page=="new" and _confirm_type.is_empty(): _select_scheme(1-_scheme)
	elif page in ["load","save"] and _confirm_type.is_empty():
		choose(clampi(selected+direction*_capacity,0,_tabs.size()-1))
		_scroll()


func _select_scheme(index: int) -> void:
	_scheme = index
	_tabs=["mode","unlimited","start","back"] if index else ["mode","start","back"]
	selected=0
	effect()


func _ask(action: String, arg := "") -> void:
	_held=Vector2i.ZERO
	_before_dialog=selected
	_confirm_type=action
	_arg=arg
	clear_page()


func accept(target := "", _point := Vector2.ZERO) -> void:
	if not _confirm_type.is_empty():
		if target=="cancel" or (target.is_empty() and selected==0): back(); return
		if target in ["","yes"]:
			var pending := _confirm_type
			_confirm_type=""
			# The owner can reject a write or a load. A retry must never
			# target the button index that happened to mean "Confirm".
			clear_page(_before_dialog)
			effect("submit")
			command.emit(pending,_arg)
		return
	if page=="loading" or _tabs.is_empty(): return
	var item: String = _tabs[selected] if target.is_empty() else target
	if item=="back": back(); return
	effect("submit")
	if page in ["load","save"]:
		if selected>=_entries.size(): return
		var save := _entries[selected]
		if page=="load" and not save.valid:
			tip("This colony has no readable checkpoint.")
			return
		if (page=="save" and save.exists) or (page=="load" and parent_page=="pause"):
			_ask(page,save.key)
		else: command.emit(page,save.key)
		return
	match item:
		"continue": command.emit("load",latest)
		"new","credits","load","save": open_sheet(item)
		"quit","rescue","title": _ask(item)
		"mode":
			choose(_tabs.find("start"))
		"campaign": _select_scheme(0)
		"sandbox": _select_scheme(1)
		"unlimited": _unlimited=not _unlimited
		"start": open_sheet("district")
		"site0","site1","site2","site3","site4":
			district=int(item.right(1))
			choose(_tabs.find("launch"))
		"reroll": world_seed=randi_range(100000,999999)
		"launch": command.emit("start","campaign" if _scheme==0 else ("unlimited" if _unlimited else "sandbox"))
		"settings","resume": command.emit(item,"")


func back() -> void:
	if page=="loading": return
	effect("back")
	if not _confirm_type.is_empty():
		_confirm_type=""
		clear_page(_before_dialog)
		return
	match page:
		"district":
			page="new"
			_select_scheme(_scheme)
			clear_page(_tabs.find("start"))
		"title": _ask("quit")
		"pause": command.emit("resume","")
		_: show_home(parent_page=="pause",previous_index)


func _draw() -> void:
	if page.is_empty() or not archive: return
	layout(Vector2(1230,881))
	areas.clear()
	if page=="loading":
		_loading()
		return
	if parent_page=="title":
		_background()
	else:
		fade(Rect2(Vector2.ZERO,span),Color(.008,.015,.026,.96),Color(.009,.023,.037,.35))
	if page in ["title","pause"]: _menu()
	else:
		draw_rect(Rect2(Vector2.ZERO,span),Color(.01,.024,.036,.81))
		match page:
			"new": _new_game()
			"district": _district()
			"save","load": _slots()
			"credits": _credits()
	if not _confirm_type.is_empty(): _confirm_box()
	draw_note()


func _background() -> void:
	draw_rect(Rect2(Vector2.ZERO,span),INK)
	if art:
		var image_size := art.get_size()
		var factor := maxf(span.x/image_size.x,span.y/image_size.y)
		var movement := 0. if reduction else (.5+.5*sin(clock*.081-.94))
		var scaled := image_size*(factor*(1.+.033*movement))
		var at := (span-scaled)*Vector2(.58,.49)
		draw_texture_rect(art,Rect2(at,scaled),false)
	var left := minf(span.x*.78,1296.)
	fade(Rect2(0,0,left,span.y),Color(.006,.014,.021,.965),CLEAR)
	veil(Rect2(0.,span.y-896.,left*.82,896.),Vector2.DOWN,.72)
	fade(Rect2(0,span.y-189,span.x,189),CLEAR,Color(.009,.016,.024,.82),true)


func _menu() -> void:
	var pause := page=="pause"
	var x := clampf(span.x*.069,76.,164.)
	var shift := 0. if reduction else (1.-smoothstep(0.,.29,page_time))*-17.
	x+=shift
	var y := span.y*.20
	var tracking := clampf(span.y/1080.,.86,1.14)
	var max_title := minf(span.x*.458,850.)
	var px := mini(roundi(119*tracking),floori(max_title/measure("FRONTIER",100,DISPLAY)*100.))
	if not pause:
		badge(Vector2(x+29.,span.y*.097),36.)
		line(Vector2(x+86.,span.y*.097-16),Vector2(x+86.,span.y*.097+16),FAINT,1.35)
		copy(Vector2(x+111.,span.y*.097),"ROOK HIGHLANDS",20,TEXT,SMALL)
		y=span.y*.245
		copy(Vector2(x-5,y),"LUNAR",px,PAPER,DISPLAY)
		copy(Vector2(x-5,y+px*.886),"FRONTIER",px,PAPER,DISPLAY)
	else:
		badge(Vector2(x+27,y-50),32.)
		copy(Vector2(x+89,y-50),"LUNAR FRONTIER",21,TEXT,SMALL)
		copy(Vector2(x,y+23),"PAUSED",66,PAPER,DISPLAY)
		copy(Vector2(x,y+98),readout,24,SUB,strong)
	var labels := PAUSE if pause else FRONT
	var row := minf(68.,span.y*.056)
	var origin := Vector2(x,span.y*(.438 if pause else .50))
	if origin.y+(_tabs.size()-.5)*row>span.y-124: origin.y=span.y-124.-(_tabs.size()-.5)*row
	var width := minf(413.,span.x*.33)
	for i in _tabs.size():
		var id: String = _tabs[i]
		var hot := selected==i and _confirm_type.is_empty()
		var mid := origin+Vector2(0,row*i)
		var rect := Rect2(mid-Vector2(0,row*.46),Vector2(width,row*.92))
		area(Rect2(mid-Vector2(0,row*.5),Vector2(width,row)),id,i)
		if hot:
			var p := rect.position
			draw_colored_polygon(PackedVector2Array([p,Vector2(rect.end.x-19,p.y),
				Vector2(rect.end.x,p.y+19),rect.end,Vector2(p.x,rect.end.y)]),COPPER)
			chevron(Vector2(rect.end.x-32,mid.y),Vector2.RIGHT,8.,INK,2.8)
		copy(mid+Vector2(23,0),labels[id],27,INK if hot else PAPER,strong)
	var footer := Vector2(x,span.y-margin-5)
	if not pause:
		copy(footer,"BUILD  "+build_version,17,SUB,SMALL)
		var right := Vector2(span.x-x,footer.y)
		copy(right,"LUNAR SOUTH POLE    /    SECTOR 07",19,PAPER,SMALL,1.,true)
	else:
		hint_key(footer,"B","Esc","Resume")


func _frame(label: String, subtitle: String, w := 1260.) -> Rect2:
	var size_used := Vector2(minf(w,span.x-2.*margin),minf(898.,span.y-2.*margin))
	var r := Rect2(center-size_used*.5,size_used)
	draw_rect(r.grow(44),Color(INK,.86))
	title_bar(label,subtitle,r.position,r.size.x)
	return r


func _new_game() -> void:
	var r := _frame("New expedition","01    /    MISSION PROFILE")
	var gap := 22.
	var w := (r.size.x-gap)*.5
	var h := minf(360.,r.size.y*.428)
	var start := r.position+Vector2(0,121.)
	for i in 2:
		var panel := Rect2(start+Vector2(i*(w+gap),0.),Vector2(w,h))
		var active := _scheme==i
		var id := "campaign" if i==0 else "sandbox"
		area(panel,id,0)
		draw_rect(panel,Color("183240") if active else Color("12232e"))
		draw_rect(panel,COPPER if active else BORDER, false,2.)
		if selected==0 and (id==hovered or active):
			line(panel.position,panel.position+Vector2(w,0),COPPER,5.)
		var head := panel.position+Vector2(36,43)
		_draw_mode_icon(head+Vector2(39,21),i,COPPER if active else SUB)
		if active: copy(Vector2(panel.end.x-31,head.y),"SELECTED",19,COPPER,SMALL,1.)
		copy(head+Vector2(0,91),"Campaign" if i==0 else "Sandbox",38,PAPER,strong)
		var body := "Land alone. Mine your first shelter, automate industry and supply a crewed Mars transfer." if i==0 else "Open the full catalogue from arrival. Build freely with working power, production and freight networks."
		paragraph(head+Vector2(0,155),body,24,w-77,TEXT)
	var y := start.y+h+68.
	if _scheme==1:
		var switch := Rect2(start.x,y-34.,r.size.x,68.)
		area(switch,"unlimited",1)
		draw_rect(switch,Color("233844") if selected==1 else NAVY)
		if selected==1:line(switch.position,switch.position+Vector2(0,switch.size.y),COPPER,4.)
		copy(Vector2(switch.position.x+28,y),"Unlimited construction materials",24,PAPER,strong)
		copy(Vector2(switch.end.x-28,y),"ON" if _unlimited else "OFF",23,COPPER if _unlimited else TEXT,SMALL,1.)
	else:
		copy(Vector2(r.position.x,y),"Nine eras    /    Five landing sites    /    Continue after departure",23,SUB)
	var bar := Rect2(r.end-Vector2(330,66),Vector2(330,66))
	action_button(bar,"Select district","start",true,_tabs.find("start"))
	action_button(Rect2(r.position.x,r.end.y-66,199,66),"Back","back",false,_tabs.find("back"))
	if selected==_tabs.find("start"):
		draw_rect(bar.grow(6),PAPER,false,2.)


func _district() -> void:
	var r:=_frame("Landing district","02    /    SOUTH POLAR SURVEY     +     256 KM²")
	var h:=(r.size.y-314.)/5.
	for i in 5:
		var card:=Rect2(r.position+Vector2(0,110+i*h),Vector2(r.size.x,h-9))
		area(card,_tabs[i],i)
		draw_rect(card,Color("253c48") if selected==i else NAVY)
		if district==i: draw_rect(card,COPPER,false,2.)
		var p:=card.position+Vector2(26,card.size.y*.5)
		copy(p,"%02d"%(i+1),21,COPPER,SMALL)
		copy(p+Vector2(66,0),Regions.DISTRICTS[i],27,PAPER,strong)
		clipped(p+Vector2(380,0),Regions.BRIEF[i],22,card.size.x-510,TEXT)
		if district==i:copy(p+Vector2(card.size.x-50,0),"SET",20,COPPER,SMALL,1.)
		if selected==i:line(card.position,card.end-Vector2(card.size.x,0),PAPER,6.)
	var y:=r.end.y-156.
	action_button(Rect2(r.position.x,y-25,300,57),"Reroll seed   %06d"%world_seed,"reroll",false,5)
	copy(Vector2(r.position.x+326,y+4),"Changes samples, side caves and discoveries.",22,SUB)
	action_button(Rect2(r.position.x,r.end.y-66,199,66),"Back","back",false,7)
	action_button(Rect2(r.end-Vector2(425,66),Vector2(425,66)),"Land at "+Regions.DISTRICTS[district],"launch",true,6)


func _draw_mode_icon(p: Vector2, kind: int, tint: Color) -> void:
	if kind==0:
		draw_arc(p,31,-PI*.88,PI*.76,54,tint,2.3,true)
		line(p+Vector2(-32,22),p+Vector2(12,-18),tint,3.)
		pip(p+Vector2(17,-23),6.,tint,true)
		draw_circle(p+Vector2(-18,8),6.,tint)
	else:
		for i in 3:
			var a := p+Vector2(-4,i*12-11)
			var pts := PackedVector2Array([a+Vector2(-35,0),a+Vector2(0,17),a+Vector2(35,0)])
			draw_polyline(pts,tint,2.7,true)
			if i==0:
				draw_polyline(PackedVector2Array([pts[0],a+Vector2(0,-17),pts[2]]),tint,2.7,true)


func _slots() -> void:
	var r := _frame("Save game" if page=="save" else "Load game","COLONY ARCHIVE",1300.)
	var top := r.position+Vector2(0.,107.)
	_capacity=maxi(4,floori((r.size.y-210.)/93.))
	var row_h := (r.size.y-210.)/_capacity
	if _confirm_type.is_empty():_scroll()
	if _entries.is_empty():
		copy(top+Vector2(0,54),"No saved colonies found.",28,SUB)
	for i in range(_top,mini(_top+_capacity,_entries.size())):
		var slot := _entries[i]
		var k: String = slot.key
		var hot := i==(selected if _confirm_type.is_empty() else _before_dialog)
		var box := Rect2(top+Vector2(0,(i-_top)*row_h),Vector2(r.size.x-(54. if _entries.size()>_capacity else 0.),row_h-6.))
		area(box.grow_individual(0.,3.,0.,3.),k,i)
		draw_rect(box,Color("233b49") if hot else NAVY)
		if hot: line(box.position,box.position+Vector2(0,box.size.y),COPPER,4.)
		var p := Vector2(box.position.x+24.,box.get_center().y)
		copy(p,Archive.NAMES[k],25,PAPER,strong)
		if slot.valid:
			var label: String = slot.order+"     /     "+slot.sector.to_upper()
			clipped(p+Vector2(214,-17),label,19,box.size.x-535,COPPER if hot else SUB,SMALL)
			var origin := "Backup" if slot.backup else ("Sandbox" if slot.creative else "Campaign")
			copy(p+Vector2(214,16),origin+"    ·    "+Archive.duration(slot.seconds),20,TEXT)
			copy(Vector2(box.end.x-32,p.y),slot.date,22,TEXT,null,1.)
		else:
			copy(p+Vector2(214,0),"Unreadable file" if slot.exists else "Empty",22,ERROR if slot.exists else FAINT)
	if _entries.size()>_capacity:
		scrollbar(Rect2(r.end.x-46.,top.y,46.,row_h*_capacity-6.),_top,_capacity,_entries.size())
	action_button(Rect2(r.position.x,r.end.y-60,187,60),"Back","back")
	copy(r.end-Vector2(0,30),"Select a slot to save" if page=="save" else "Select a colony to resume",21,SUB,null,1.)


func _credits() -> void:
	var r := _frame("Credits","FLIGHT TEAM",1050.)
	var p := r.position+Vector2(0,140.)
	var names := [
		["DIRECTION","Lunar Frontier"],
		["DESIGN AND ENGINEERING","Codex  /  Godot 4.8  /  Jolt Physics"],
		["ART AND TYPE","Original mission hardware and surfaces  /  Blender"],
		["AUDIO","Rook Highlands and original foley  /  Sound"]
	]
	for row in names:
		copy(p,row[0],20,COPPER,SMALL)
		copy(p+Vector2(0,46),row[1],29,PAPER,strong)
		p.y+=124.
	copy(r.end-Vector2(0,29),"Licences are included with the game.",21,SUB,null,1.)
	action_button(Rect2(r.position.x,r.end.y-60,187,60),"Back","back")


func _confirm_box() -> void:
	areas.clear()
	draw_rect(Rect2(Vector2.ZERO,span),Color(.005,.016,.028,.80))
	var box := Rect2(center-Vector2(414,183),Vector2(828,366))
	draw_rect(box,NAVY)
	draw_rect(box,BORDER,false,1.5)
	line(box.position,box.position+Vector2(126,0),COPPER,5.)
	var desc: Array = CONFIRM[_confirm_type]
	var body: String = desc[1]
	var heading:String=desc[0]
	if _confirm_type=="save":heading="Overwrite %s?" % Archive.NAMES[_arg]
	if _confirm_type=="load":heading="Load %s?" % Archive.NAMES[_arg]
	if _confirm_type=="quit" and parent_page=="title": body="Close the game and return to the desktop."
	copy(box.position+Vector2(44,62),heading,35,PAPER,strong)
	paragraph(box.position+Vector2(44,132),body,25,732.,SUB)
	action_button(Rect2(box.end-Vector2(553,106),Vector2(220,63)),"Cancel","cancel",selected==0,0)
	action_button(Rect2(box.end-Vector2(311,106),Vector2(267,63)),desc[2],"yes",selected==1,1)


func _loading() -> void:
	draw_rect(Rect2(Vector2.ZERO,span),Color("081118"))
	var p := center-Vector2(minf(542.,center.x-84),0)
	var width := span.x-p.x*2.
	badge(p+Vector2(53,-116),61.)
	copy(p+Vector2(0,-6),"ROOK HIGHLANDS",47,PAPER,DISPLAY)
	copy(p+Vector2(0,58),load_label,23,TEXT)
	copy(p+Vector2(width,58),"%d%%" % floori(100*progress),23,SUB,SMALL,1.)
	line(p+Vector2(0,118),p+Vector2(width,118),BORDER,4.)
	line(p+Vector2(0,118),p+Vector2(width*clampf(progress,.001,1.),118),COPPER,4.)
