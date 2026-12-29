extends RefCounted
## Journal browsing has its own focus. Only Track writes the active pin.
const J:=preload("res://scripts/frontier/sim/field_journal.gd")
const Letters:=preload("res://scripts/frontier/ui/letterboard.gd")
const Style:=preload("res://scripts/frontier/ui/field_style.gd")
const PAGE:=5
const LABELS:={"track":"Track","rename":"Rename","sign":"Sign","lamp":"Light","delete":"Delete","read":"Transcribe","cancel":"Cancel","confirm":"Confirm"}
const EMPTY:=[
	"Survey attachments arrive over the radio as the settlement grows. They stay here until you decide to investigate.",
	"Collect a field recorder and transcribe it here to locate the signal in its notes.",
	"The radio transcript starts when you receive your first call.",
	"Use New marker to name a turn or cave entrance. Only the points you add are saved."]
var editor:=Letters.new()
var active:=false
var placing:=false
var selected:=0
var tab:=0
var pages:=[[],[],[],[]]
var query:=""
var command:=0
var confirm:={}
var _return:={}
var _before_marker:={}
var _tab_keys:={}
var _triggers:={}

func reset(a)->void:
	editor.close(a)
	active=false
	placing=false
	_return={}
	_before_marker={}
	confirm={}
	_triggers.clear()

func current()->Dictionary:
	if selected<0 or selected>=pages[tab].size():return {}
	return pages[tab][selected]

func _reset_input(a)->void:
	a._fit_on_draw=false
	a.panning=false
	a._grip=MOUSE_BUTTON_NONE
	a._held=Vector2i.ZERO
	a._clear_pointer()
	a.areas.clear()
	a.queue_redraw()

func _view(a)->Dictionary:
	return {"layer":a.layer,"origin":a.origin,"level":a.level,"metres":a.metres,"first":a.first,"cursor":a.cursor}

func _restore_view(a,view:Dictionary)->void:
	a.layer=view.layer
	a.origin=view.origin
	a.level=view.level
	a.metres=view.metres
	a.cursor=view.cursor
	a.first=view.first
	if not active:a._refresh_sidebar()

func open(a)->void:
	if not active:
		_return=_view(a)
		active=true
		query=""
		selected=0
		tab=J.LEADS
		a.w.pilot.journal.reconcile(a.w)
		refresh(a,true)
	_reset_input(a)

func back(a)->bool:
	if editor.active:editor.close(a)
	elif confirm:
		confirm={}
		command=0
	elif placing:
		placing=false
		_restore_view(a,_before_marker)
		_before_marker={}
	elif active:
		active=false
		_restore_view(a,_return)
		_return={}
	else:return false
	_reset_input(a)
	return true

func focus(a)->void:
	var row:=current()
	var point:Vector3=row.get("pin",{}).get("pos",a.w.actor.position)
	a.origin=a._xz(point)
	a.level=point.y
	a.layer=1 if a.w.geo.height(point.x,point.z)-point.y>2. else 0
	a.metres=.54 if row.get("radius",0.) else .29
	a.queue_redraw()

func refresh(a,first_match:=false,key:="")->void:
	_tab_keys.clear()
	pages=a.w.pilot.journal.pages(a.w,query)
	if first_match and not pages[tab]:
		for i in pages.size():
			if pages[i]:
				tab=i
				break
	_select_key(a,key)

func _select_key(a,key:String)->void:
	for i in pages[tab].size():
		if pages[tab][i].key==key:
			_select(a,i)
			return
	_select(a,0)

func _select(a,index:int)->void:
	selected=posmod(index,pages[tab].size()) if pages[tab] else 0
	command=0
	confirm={}
	focus(a)

func _tab(a,index:int)->void:
	_tab_keys[tab]=current().get("key","")
	tab=posmod(index,J.TAGS.size())
	_select_key(a,_tab_keys.get(tab,""))
	_reset_input(a)

func _actions()->Array:
	if confirm:return ["cancel","confirm"]
	var row:=current()
	if not row:return []
	if row.get("unread",false):return ["read"]
	if tab==J.MARKERS:return ["track","rename","sign","lamp","delete"]
	return ["track"] if row.pin and not row.done else []

func _actions_move(a,step:int)->void:
	var actions:=_actions()
	if actions:command=posmod(command+step,actions.size())
	a.queue_redraw()

func _activate(a,action:String)->void:
	var row:=current()
	if action not in _actions():return
	var w:Node=a.w
	var journal:RefCounted=w.pilot.journal
	match action:
		"track":
			w.pilot.pin=row.pin.duplicate()
			# Only an explicit Track commits a new atlas view. Further
			# browsing stays independent, including the cave slice.
			focus(a)
			_return=_view(a)
			_return.cursor=-1
			_return.first=0
			if tab==J.LOGS:w.pilot.visited[row.pin.id]=true
			a.tip("Tracking   ·   "+str(row.pin.name))
		"rename":
			editor.begin(a,"Rename marker",row.title,J.NAME_LIMIT,_rename.bind(a,row.pin.marker))
		"read":
			var result:String=w.ops.collection.transcribe(w,row.key)
			a.tip(result)
			query=""
			refresh(a,false,row.key)
		"delete":
			confirm={"kind":"delete","marker":row.pin.marker}
			command=0
		"sign","lamp":
			var price:Dictionary=journal.fixture(w,row.pin.marker,action)
			if price.error:
				a.tip(price.error)
				return
			confirm=price
			command=0
		"cancel":back(a)
		"confirm":
			var deleting:bool=confirm.kind=="delete"
			var issue:String=journal.remove(w.pilot,confirm.marker) if deleting else journal.install(w,confirm)
			confirm={}
			refresh(a,false,row.key)
			if issue:a.tip(issue)
			else:a.tip("Marker removed" if deleting else "Installed at "+row.title)
	a.effect("submit")
	a.queue_redraw()

func _search(value:String,a)->String:
	query=value
	refresh(a,true)
	return ""

func _rename(value:String,a,id:int)->String:
	var issue:String=a.w.pilot.journal.rename(a.w.pilot,id,value)
	if not issue:
		query=""
		refresh(a,false,str(id))
	return issue

func _add(label:String,a,pos:Vector3)->String:
	var journal:RefCounted=a.w.pilot.journal
	var issue:String=journal.mark(pos,label)
	if issue:return issue
	placing=false
	_restore_view(a,_before_marker)
	_before_marker={}
	open(a)
	query=""
	tab=J.MARKERS
	refresh(a,false,str(journal.next_id-1))
	a.tip("Marker saved   ·   "+label)
	return ""

func begin_marker(a)->void:
	if confirm or placing:return
	_before_marker=_view(a)
	placing=true
	_reset_input(a)

func mark_at(a,point:Vector2,feet:=false)->void:
	var w:Node=a.w
	var pos:Vector3=w.actor.position
	if not feet:
		var xy:Vector2=a.origin+(point-a.area_map.get_center())*a.metres
		if maxf(absf(xy.x),absf(xy.y))>8000.:
			a.tip("Choose a point in the survey area")
			return
		pos=w.geo.ground(xy)
		if a.layer==1:pos.y=w.geo.floor_at(Vector3(xy.x,a.level,xy.y))
	var title:="Name marker at your feet" if feet else "Name map marker"
	editor.begin(a,title,"Trail %02d"%w.pilot.journal.next_id,J.NAME_LIMIT,_add.bind(a,pos))

func accept(a,id:String)->void:
	if id=="journal":
		if active or placing:back(a)
		else:open(a)
		return
	if id=="marker":
		begin_marker(a)
		return
	if id=="back":
		back(a)
		return
	if id=="in" or id=="out":a._zoom(.67 if id=="in" else 1.5);return
	if id=="slice-up" or id=="slice-down":a.level+=5. if id=="slice-up" else -5.;return
	if placing:
		if id=="feet" or id=="center-point" or id=="":mark_at(a,a.area_map.get_center(),id=="feet")
		if id=="fit":a._fit()
		return
	if id=="fit":focus(a)
	elif id.begins_with("journal/tab/"):_tab(a,int(id.get_slice("/",2)))
	elif id.begins_with("journal/row/"):_select(a,int(id.get_slice("/",2)))
	elif id.begins_with("journal/do/"):_activate(a,id.get_slice("/",2))
	elif id=="query":editor.begin(a,"Search all journal entries",query,32,_search.bind(a),"Search")
	elif id=="clear-search":_search("",a)
	elif id=="more" or id=="less":page(a,1 if id=="more" else -1)
	elif id=="layer-prev" or id=="layer-next":_tab(a,tab+(1 if id=="layer-next" else -1))
	elif id=="" and _actions():_activate(a,_actions()[command])

func page(a,step:int)->void:
	var count:=ceili(float(pages[tab].size())/PAGE)
	if count>1 and not confirm:_select(a,PAGE*posmod(selected/PAGE+step,count))

func intercept(a,e:InputEvent)->bool:
	if e is InputEventJoypadMotion and e.axis in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]:
		if e.axis_value<.2:_triggers.erase(e.axis)
		elif e.axis_value>.65 and not _triggers.has(e.axis):
			_triggers[e.axis]=true
			if not editor.active:accept(a,"journal" if e.axis==JOY_AXIS_TRIGGER_LEFT else "marker")
		return true
	if editor.active:return editor.intercept(a,e)
	if e is InputEventMouse:return false
	if e is InputEventJoypadMotion:return active and not placing
	if not e.is_pressed():return false
	var key:int=e.keycode if e is InputEventKey else KEY_NONE
	if e is InputEventKey and key==KEY_NONE:key=e.physical_keycode
	var btn:int=e.button_index if e is InputEventJoypadButton else -1
	if not e.is_echo() and key in [KEY_J,KEY_G]:
		accept(a,"journal" if key==KEY_J else "marker")
		return true
	if placing:
		if key==KEY_X or btn==JOY_BUTTON_X:mark_at(a,a.area_map.get_center(),true);return true
		if key in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_K]:return true
		if btn in [JOY_BUTTON_LEFT_STICK,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]:return true
		return false
	if not active:return false
	a._clear_pointer()
	if key==KEY_LEFT or btn==JOY_BUTTON_DPAD_LEFT:_actions_move(a,-1)
	elif key==KEY_RIGHT or btn==JOY_BUTTON_DPAD_RIGHT:_actions_move(a,1)
	elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE] or btn==JOY_BUTTON_A:
		if not e.is_echo():accept(a,"")
	elif confirm:
		if key in [KEY_ESCAPE,KEY_BACKSPACE] or btn==JOY_BUTTON_B:back(a)
	elif key==KEY_UP or btn==JOY_BUTTON_DPAD_UP:_select(a,selected-1)
	elif key==KEY_DOWN or btn==JOY_BUTTON_DPAD_DOWN:_select(a,selected+1)
	elif key==KEY_PAGEUP:page(a,-1)
	elif key==KEY_PAGEDOWN:page(a,1)
	elif key in [KEY_F,KEY_SLASH] or btn==JOY_BUTTON_Y:accept(a,"query")
	elif key==KEY_X or btn==JOY_BUTTON_X:accept(a,"clear-search")
	elif key==KEY_Q or btn==JOY_BUTTON_LEFT_SHOULDER:_tab(a,tab-1)
	elif key in [KEY_E,KEY_TAB] or btn==JOY_BUTTON_RIGHT_SHOULDER:_tab(a,tab+1)
	elif key in [KEY_MINUS,KEY_EQUAL]:accept(a,"out" if key==KEY_MINUS else "in")
	elif key==KEY_C or btn==JOY_BUTTON_RIGHT_STICK:focus(a)
	elif key in [KEY_ESCAPE,KEY_BACKSPACE] or btn==JOY_BUTTON_B:back(a)
	return true

func _tabs(a)->void:
	var box:Rect2=a.area_map
	var width:float=(box.size.x-100.)/4.
	a._button(Rect2(box.position.x,108,44,54),"layer-prev","","","LB" if a.inputs.pad else "Q")
	for i in 4:
		var label:="%s   %d"%[J.TAGS[i],pages[i].size()]
		a._button(Rect2(box.position.x+51.+width*i,108,width-5.,54),"journal/tab/"+str(i),"",label,"",i==tab)
	a._button(Rect2(box.end.x-44,108,44,54),"layer-next","","","RB" if a.inputs.pad else "E")

func _list(a)->void:
	var x:float=a.area_map.end.x+16.
	var width:float=a.SIDE
	var rows:Array=pages[tab]
	var first:=selected/PAGE*PAGE
	var pad:bool=a.inputs.pad
	var search:=Rect2(x,108,width-62,54)
	a.area(search,"query")
	a.draw_rect(search,a.RIM if a.hovered=="query" else a.SLATE)
	a.Marks.draw(a,"search",Rect2(x+11,119,30,30),a.CERAMIC)
	a.clipped(Vector2(x+54,135),query if query!="" else "Search all entries",21,width-180,a.TEXT,a.strong)
	a.copy(Vector2(search.end.x-16.,135),"Y" if pad else "F",20,a.SEAGLASS,a.strong,1.)
	a._button(Rect2(x+width-54,108,54,54),"clear-search","close")
	a.copy(Vector2(x+6,200),"%s     /     %d of %d"%[J.TAGS[tab].to_upper(),selected+1 if rows else 0,rows.size()],20,a.CERAMIC,a.strong)
	if rows.size()>PAGE:
		a._button(Rect2(x+width-117,177,54,46),"less","back")
		a._button(Rect2(x+width-54,177,54,46),"more","forward")
	if rows.is_empty():
		var note:String=EMPTY[tab] if not query else "No matches in this section. Check the other tabs or clear the search."
		a.paragraph(Vector2(x+12,266),note,23,width-32.,a.SUB)
		return
	var height:=minf(122.,(a.span.y-458.)/PAGE)
	for index in range(first,mini(rows.size(),first+PAGE)):
		var row:Dictionary=rows[index]
		var rect:=Rect2(x,235+(index-first)*height,width,height-5.)
		var id:="journal/row/"+str(index)
		a.area(rect,id)
		var on:=selected==index
		var ink:Color=a.GRAPHITE if on else a.CERAMIC
		var note:Color=a.SLATE if on else a.SUB
		a.draw_rect(rect,a.CERAMIC if on else (a.RIM if a.hovered==id else a.SLATE))
		if on:a.draw_rect(Rect2(rect.position,Vector2(6,rect.size.y)),a.SIGNAL)
		var p:=Vector2(x+19,rect.get_center().y)
		var sym:String="check" if row.done else ["scanner","reference","crew","pinned"][tab]
		a.Marks.draw(a,sym,Rect2(p-Vector2(0,17),Vector2(34,34)),ink)
		p.x+=49
		a.clipped(p-Vector2(0,16),row.title,23,width-84.,ink,a.strong)
		var source:String=row.source
		if row.get("analysed",false):source="Analysed    /    "+source
		elif row.done:source="Recovered    /    "+source
		elif _tracking(a,row):source="Tracking    /    "+source
		a.clipped(p+Vector2(0,17),source,19,width-84.,note)
	_actions_strip(a,x,width)

func _tracking(a,row:Dictionary)->bool:
	if not row.pin:return false
	var pin:Dictionary=a.w.pilot.pin
	for key in ["marker","lead","id"]:
		if row.pin.has(key):return is_same(pin.get(key),row.pin[key])
	return pin.get("pos")==row.pin.pos

func _actions_strip(a,x:float,width:float)->void:
	var actions:=_actions()
	var y:float=a.span.y-208.
	if not actions:
		var status:="Analysed" if current().get("analysed",false) else "Recovered" if current().get("done") else "Radio transcript"
		a.copy(Vector2(x+12,y+72),status,21,a.SUB,a.strong)
		return
	if actions==["track"] and a.w.pilot.pin and not _tracking(a,current()):
		a.clipped(Vector2(x+12,y+94),"Current pin   ·   "+a.w.pilot.pin.name,20,width-24,a.SIGNAL,a.strong)
	for i in actions.size():
		var second:=i>=2
		var columns:=3 if second else mini(2,actions.size())
		var cell:float=(width+6.)/columns
		var box:=Rect2(x+cell*(i-2 if second else i),y+(65. if second else 0.),cell-6.,58.)
		var key:="A" if a.inputs.pad else "↵"
		var label:String=LABELS[actions[i]]
		if actions[i]=="track" and a.w.pilot.pin:
			label="Tracking" if _tracking(a,current()) else "Replace pin"
		a._button(box,"journal/do/"+actions[i],"",label,key if command==i else "",command==i)

func _description(a)->void:
	var panel:=Rect2(a.area_map.position.x,a.area_map.end.y+10.,a.area_map.size.x,192.)
	a.draw_rect(panel,a.SLATE)
	a.draw_rect(Rect2(panel.position,Vector2(6.,panel.size.y)),a.SIGNAL)
	var at:=panel.position+Vector2(26,31)
	var width:=panel.size.x-52.
	var row:=current()
	if not row:
		a.copy(at,"Field journal",26,a.CERAMIC,a.strong)
		a.copy(at+Vector2(0,52),"Choose a tab above the map.",22,a.SUB)
		return
	var note:String=row.text
	var label:String=row.title
	var tag:String=row.source
	if confirm:
		if confirm.kind=="delete":
			label="Delete "+row.title+"?"
			note="This removes the digital marker. Any physical sign or light stays in place."
			if a.w.pilot.pin.get("marker")==confirm.marker:note+=" Tracking will end."
		else:
			label="Install "+str(a.w.works.cards[confirm.kind].name)+"?"
			note="Build at "+row.title+" using "+a.w.goods(confirm.cost)+". The digital marker remains."
		tag="REVIEW"
	elif tab==J.LEADS:
		label=row.item if row.item.begins_with(row.title) else label+"    /    "+row.item
	elif tab==J.MARKERS:
		note="Digital markers are free. Build within 22 m of this point."
		note+="\nSign    ·    "+a.w.goods(a.w.works.cards.sign.cost)
		note+="\nLight    ·    "+a.w.goods(a.w.works.cards.lamp.cost)
	elif tab==J.RADIO:
		label=row.source
		tag="TRANSMISSION"
	if row.pin and not confirm:
		var delta:Vector3=row.pin.pos-a.w.actor.position
		tag="%s   %s   %+d m"%[a._bearing(delta),J.Sounding.distance(delta.length()),roundi(delta.y)]
	if row.done:tag="ANALYSED" if row.get("analysed",false) else "RECOVERED"
	var reserved:=minf(width*.5,a.measure(tag,20,a.strong)+24.)
	a.clipped(at,label,26,width-reserved,a.CERAMIC,a.strong)
	Style.fit(a,at+Vector2(width,0),tag,20,reserved-8.,a.SEAGLASS,a.strong,1.)
	a.line(at+Vector2(0,25),at+Vector2(width,25),a.RIM,2.)
	a.paragraph(at+Vector2(0,56),note,22,width,a.TEXT,null,1.26)

func _preview(a)->void:
	var row:=current()
	var pilot:Vector2=a._screen(a.w.actor.position)
	var frame:Rect2=a.area_map
	if a.layer==1:
		for cave in a.Readouts.galleries(a.w):a._gallery(cave)
	if not placing and row.get("cave","")!="" and not row.key.begins_with("echo_"):
		for cave in a.w.geo.caves:
			if cave.name!=row.cave:continue
			var mouth:Vector3=cave.pos if cave.pos.distance_to(row.pin.pos)<cave.exit.distance_to(row.pin.pos) else cave.exit
			a._spot(mouth,row.cave+" · entrance",a.WARN,7.)
			break
	for marker in a.w.pilot.journal.markers.values():
		if not placing and row.get("pin",{}).get("marker")==marker.marker:continue
		a._spot(marker.pos,marker.name,a.SEAGLASS,5.,true,marker)
	if a.w.pilot.pin:
		var pin:Dictionary=a.w.pilot.pin
		a._spot(pin.pos,pin.name,a.SIGNAL,7.,true,pin)
	if frame.grow(-18.).has_point(pilot):
		a.draw_circle(pilot,15.,a.RECESS)
		a.chevron(pilot,Vector2.UP.rotated(-a.w.actor.yaw),9.,a.CERAMIC,4.)
	if not placing and row and row.pin:
		var target:Vector2=a._screen(row.pin.pos)
		a._guide(pilot,target,a.SEAGLASS)
		a.search_ring(target,row.radius,a.SEAGLASS)
		if frame.grow(-12.).has_point(target):
			a.draw_circle(target,7.,a.RECESS)
			a.draw_circle(target,4.,a.SEAGLASS)
			a._caption(target,"Search area" if row.radius else row.pin.name,a.SEAGLASS,true,21.)
	if placing:
		for i in 4:
			var axis:=Vector2.UP.rotated(i*PI*.5)
			var centre:=frame.get_center()
			a.line(centre+axis*10.,centre+axis*32.,a.RECESS,5.)
			a.line(centre+axis*10.,centre+axis*32.,a.CERAMIC,2.)

func _place_guide(a)->void:
	var x:float=a.area_map.end.x+16.
	a.copy(Vector2(32,134),"Choose a position for the new marker",26,a.CERAMIC,a.strong)
	a.draw_rect(Rect2(x,108,a.SIDE,62),a.SLATE)
	a.copy(Vector2(x+20,139),"DIGITAL MARKER",20,a.SEAGLASS,a.strong)
	a.paragraph(Vector2(x+18,221),"Click the map or pan the crosshair to a turn. Choose your feet to preserve your current height underground.",23,a.SIDE-48.,a.TEXT)
	a._button(Rect2(x,388,a.SIDE,68),"center-point","","At crosshair","A" if a.inputs.pad else "Enter",true)
	a._button(Rect2(x,467,a.SIDE,68),"feet","","At my feet","X")
	a._button(Rect2(x,546,a.SIDE,68),"back","","Cancel",a.inputs.hint("back"))
	a.paragraph(Vector2(x+18,672),"Markers cost nothing. No trail is recorded.",21,a.SIDE-42.,a.SUB)

func draw(a)->void:
	if not placing:a.area_map.size.y-=206.
	a._terrain()
	a._frame(true,placing)
	a.area(a.area_map,"chart")
	if placing:_place_guide(a)
	else:
		_tabs(a)
		_list(a)
		_description(a)
	_preview(a)
	a._legend()
	a._typeset()
	a.draw_rect(Rect2(0,a.span.y-64.,a.span.x,64.),a.RECESS)
	var pad:bool=a.inputs.pad
	var help:="WASD   Pan      Wheel   Zoom      Click   Mark here" if placing else "↑ ↓   Browse      ← →   Choose action      Enter   Use      F   Search      X   Clear search      WASD   Pan      Wheel   Zoom"
	if pad:help="LS   Pan      RS   Zoom      A   Mark here" if placing else "D-pad ↑ ↓   Browse      ← →   Choose action      A   Use      Y   Search      X   Clear search      LS   Pan      RS   Zoom"
	a.copy(Vector2(30,a.span.y-32),help,20,a.CERAMIC,a.strong)
	a.draw_note()
	if editor.active:editor.draw(a)
