class_name ExpeditionMenu
extends "res://scripts/ui/navigator.gd"
const Archive := preload("res://scripts/storage/archive.gd")
const Regions:=preload("res://scripts/frontier/sim/manifest.gd")
const Landing:=preload("res://scripts/ui/landing_view.gd")
const Profile:=preload("res://scripts/ui/profile_view.gd")
const HEARTH := "res://assets/identity/title-hearth.webp"
const HARRIER := "res://assets/identity/title-harrier.webp"
const SLOT_DWELL := .22

const FRONT := {"continue":"Continue","new":"New expedition","load":"Load game",
	"settings":"Settings","credits":"Credits","quit":"Quit"}
const PAUSE := {"resume":"Resume","save":"Save game","load":"Load game",
	"settings":"Settings","rescue":"Field recovery","title":"Return to title","quit":"Quit"}
const CONFIRM := {
	"quit":["Leave Lunar Frontier?","Any progress since your last save will be lost.","Quit"],
	"title":["Return to the title?","Any progress since your last save will be lost.","Return to title"],
	"rescue":["Call emergency recovery?","Leave your entire pack in a marked case. Return with 50 health and 15 minutes of air.","Recover suit"]
}
signal command(id: String, argument: String)

var archive: Archive
var art: Texture2D
var page := ""
var parent_page := "title"
var _return_id := ""
var _before_dialog := 0
var _confirm_type := ""
var _arg := ""
var _tabs: Array = []
var _entries: Array[Dictionary] = []
var _slot_pinned:=false
var _top := 0
var _capacity := 6
var latest := ""
var recent:Dictionary={}
var landings:Array=[]
var sections:Array=[]
var landing:Dictionary={}
var _unlimited := false
var _scheme := 0
var district:=0
var world_seed:=1
var _seeded:=false
var progress := 0.
var load_label := ""
var readout := ""
var reduction := false
var build_version := ""
var allow_rescue:=true
var allow_photo:=false
var incident:Dictionary={}


func setup(ctl: Inputs, mix: Audio, files: Archive) -> void:
	attach(ctl,mix)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	archive=files
	landings=JSON.parse_string(FileAccess.get_file_as_string("res://assets/frontier_geo/survey.json")).districts
	sections=Profile.Section.read(landings)
	build_version = ProjectSettings.get_setting("application/config/version")
	name = "FrontEnd"


func show_home(paused := false, at := 0) -> void:
	landing.clear()
	preview_delay=0.
	parent_page = "pause" if paused else "title"
	page = parent_page
	var saves:=archive.list_slots()
	recent=saves[0] if not saves.is_empty() and saves[0].valid else {}
	latest=recent.get("key","")
	if not paused:
		var late:=Landing.Programme.Career.ERAS.find(recent.get("order",""))>=7
		art=load(HARRIER if late else HEARTH)
	_tabs = (PAUSE.keys() if paused else FRONT.keys())
	if paused and not allow_rescue:_tabs.erase("rescue")
	if latest.is_empty():
		_tabs.erase("continue")
		_tabs.erase("load")
	_confirm_type=""
	message=""
	visible=true
	clear_page(clampi(at,0,_tabs.size()-1))


func show_incident(info:Dictionary)->void:
	incident=info.duplicate()
	page="incident"
	parent_page="pause"
	_confirm_type=""
	district=incident.district
	world_seed=incident.seed
	_tabs=["restart","title"] if incident.fatal else ["resume"]
	message=""
	preview_delay=0.
	visible=true
	clear_page(0)

func open_sheet(which: String) -> void:
	if which!="district":
		_return_id=which
	page=which
	_top=0
	# A slot owns an action in the footer. Keep its target while the pointer
	# travels over other rows. Direct clicks and digital input stay immediate.
	preview_delay=SLOT_DWELL if which in ["load","save"] else 0.
	if which in ["load","save"]:
		_slot_pinned=false
		_entries=archive.list_slots(which=="save")
		_tabs=[]
		for item in _entries: _tabs.append(item.key)
	elif which=="new":
		_scheme=0
		_unlimited=false
		district=0
		_seeded=false
		_tabs=["mode","start","back"]
	elif which=="district":
		if not _seeded:
			world_seed=randi_range(100000,999999)
			_seeded=true
		_tabs=["site0","site1","site2","site3","site4","reroll","launch","back"]
	elif which=="credits": _tabs=["back"]
	clear_page(district if which=="district" else 0)


func begin_loading(label: String, mode:="", state:Dictionary={}) -> void:
	# Keep only scalar survey metadata. In particular, never retain an
	# archive dictionary or the previous world while preparing its successor.
	landing={}
	if mode=="restore":
		if state.get("district") is int and state.get("seed") is int and state.get("sandbox") is bool and state.get("unlimited") is bool:
			landing={"district":state.district,"seed":state.seed,"restore":true,
					"sandbox":state.sandbox,"unlimited":state.unlimited}
	elif mode in ["campaign","sandbox","unlimited"]:
		landing={"district":district,"seed":world_seed,"restore":false,
				"sandbox":mode!="campaign","unlimited":mode=="unlimited"}
	if not landing.is_empty() and (landing.district<0 or landing.district>=landings.size()):landing.clear()
	page="loading"
	preview_delay=0.
	load_label=label
	progress=.0
	_confirm_type=""
	visible=true
	clear_page()


func intercept(event: InputEvent) -> bool:
	if page=="loading": return true
	if page=="pause" and allow_photo and _confirm_type.is_empty():
		var shutter:bool=event is InputEventKey and event.pressed and not event.echo and (
			event.physical_keycode==KEY_F12 or event.keycode==KEY_F12)
		if shutter or (event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_Y):
			accept("photo")
			return true
	if page=="pause" and event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_START:
		back()
		return true
	return false


func preview_on_hover(id:String)->bool:
	# Only the survey and the archive have a live inspection view. Hovering
	# an action, mode or checkbox does not move the Enter / A destination.
	return (page in ["save","load"] and not _slot_pinned) or (page=="district" and id.begins_with("site"))


func move_focus(direction: Vector2i) -> void:
	if not _confirm_type.is_empty():
		choose(int(direction.x>0 or direction.y>0))
		return
	if page in ["new","district"] and direction.x!=0 and _tabs[selected] in ["launch","start","back"]:
		choose(_tabs.find("back" if direction.x<0 else ("launch" if page=="district" else "start")))
		return
	if page=="new" and direction.x!=0:
		if _tabs[selected]=="mode" and _scheme!=int(direction.x>0): _select_scheme(int(direction.x>0))
		elif _tabs[selected]=="unlimited" and _unlimited!=(direction.x>0):
			_unlimited=direction.x>0
			effect()
		return
	if _tabs.is_empty() or direction.y==0: return
	if page in ["save","load"]:_slot_pinned=true
	choose(wrapi(selected+direction.y,0,_tabs.size()))
	_scroll()


func scroll_list(step:int) -> void:
	if not _confirm_type.is_empty() or _tabs.is_empty():return
	if page in ["save","load"]:_slot_pinned=false
	if page in ["save","load"] and _entries.size()>_capacity:
		pan_to(_top+step,selected-_top)
	else:choose(clampi(selected+step,0,_tabs.size()-1))


func pan_to(start:int,anchor:int) -> void:
	_top=clampi(start,0,maxi(0,_entries.size()-_capacity))
	choose(clampi(_top+anchor,0,_entries.size()-1))


func page_button(direction:int) -> void:
	if page in ["save","load"] and _confirm_type.is_empty():pan_to(_top+direction*_capacity,selected-_top)


func _scroll() -> void:
	_top = clampi(_top,maxi(0,selected-_capacity+1),mini(selected,maxi(0,_entries.size()-_capacity)))


func change_tab(direction: int) -> void:
	if page=="new" and _confirm_type.is_empty(): _select_scheme(1-_scheme)
	elif page in ["load","save"] and _confirm_type.is_empty():
		_slot_pinned=true
		choose(clampi(selected+direction*_capacity,0,_tabs.size()-1))
		_scroll()


func _select_scheme(index: int, accepted:=false) -> void:
	# The optional materials row changes every subsequent button index.
	# Reject hits on the old layout until the next draw.
	if index!=_scheme:
		areas.clear()
		_clear_pointer()
	_scheme = index
	_tabs=["mode","unlimited","start","back"] if index else ["mode","start","back"]
	selected=_tabs.find("start") if accepted else 0
	if not accepted:effect()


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
	if target=="back":back();return
	if page=="loading" or _tabs.is_empty(): return
	var item: String = _tabs[selected] if target.is_empty() else target
	if item=="back": back(); return
	effect("submit")
	if page=="incident":
		if item=="restart" and incident.fatal:command.emit("start","campaign")
		elif item=="title" and incident.fatal:command.emit("title","")
		elif item=="resume" and not incident.fatal:command.emit("resume","")
		return
	if page in ["load","save"]:
		if selected>=_entries.size(): return
		# Pin digital targets and retries. A passive pointer may still
		# inspect a fresh list, but cannot silently redirect a later Enter.
		_slot_pinned=true
		var save := _entries[selected]
		if page=="load" and not save.valid:
			tip("Expedition ended before Hearth was proven." if save.get("ended",false) else "This colony has no readable checkpoint.")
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
		"campaign","sandbox":
			_select_scheme(int(item=="sandbox"),true)
		"unlimited": _unlimited=not _unlimited
		"start": open_sheet("district")
		"site0","site1","site2","site3","site4":
			district=int(item.right(1))
			choose(_tabs.find("launch"))
		"reroll":
			var before:=world_seed
			while world_seed==before:world_seed=randi_range(100000,999999)
		"launch": command.emit("start","campaign" if _scheme==0 else ("unlimited" if _unlimited else "sandbox"))
		"settings","resume": command.emit(item,"")
		"photo":
			if page=="pause" and allow_photo:command.emit(item,"")


func back() -> void:
	if page=="loading": return
	if page=="incident":
		if incident.fatal:choose(1)
		else:command.emit("resume","")
		return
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
		_:
			show_home(parent_page=="pause")
			selected=maxi(0,_tabs.find(_return_id))


func _draw() -> void:
	if capturing:cap_texts.clear()
	if page.is_empty() or not archive:return
	layout(Vector2(1320.,890.))
	areas.clear()
	if page=="incident":
		Landing.incident(self)
		return
	if page=="loading":
		Landing.loading(self)
		return
	if parent_page=="title":_background()
	else:draw_rect(Rect2(Vector2.ZERO,span),Color("02070b36"))
	if page in ["title","pause"]:Landing.home(self)
	else:
		draw_rect(Rect2(Vector2.ZERO,span),Color("03070b9b"))
		match page:
			"new":Profile.expedition(self)
			"district":Profile.district(self)
			"save","load":Landing.slots(self)
			"credits":Landing.credits(self)
	if not _confirm_type.is_empty():Landing.ask(self)
	draw_note()


func _background() -> void:
	draw_rect(Rect2(Vector2.ZERO,span),INK)
	if art:
		var movement := 0. if reduction else (.5+.5*sin(clock*.081-.94))
		var picture:=framing(movement)
		draw_texture_rect(art,picture,false)
		if picture.position.x>0.:
			fade(Rect2(picture.position.x-1.,0.,picture.size.x*.34,span.y),INK,Color(INK,0.))

func framing(movement:float)->Rect2:
	# Keep the tyre contacts and tower crown inside the frame. Beyond
	# cinema width, let the menu shadow meet the left edge of the photo.
	var size_px:=art.get_size()
	var late:=art.resource_path==HARRIER
	var anchor:=Vector2(.84,.43) if late else Vector2(.89,.83)
	var cover:=maxf(span.x/size_px.x,span.y/size_px.y)*(1.+.033*movement)
	var limit:=span.y/size_px.y*(1.15 if late else 1.29)
	var scaled:=size_px*minf(cover,limit)
	var pos:=(span-scaled)*anchor
	if scaled.x<span.x:pos.x=span.x-scaled.x
	return Rect2(pos,scaled)
