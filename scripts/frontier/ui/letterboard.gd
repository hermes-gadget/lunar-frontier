extends RefCounted
## The same on-screen keys work for signs, design names and controller
## searches. A draft never alters the world until the pilot accepts it.
const S:=preload("res://scripts/frontier/ui/field_style.gd")
const KEYS:="ABCDEFGHIJKLMNOPQRSTUVWXYZ -/.1234567890"
const COLUMNS:=10
const ROWS:=4
var active:=false
var title:=""
var verb:=""
var draft:=""
var caret:=0
var limit:=24
var fresh:=false
var focus:=0
var lower:=false
var warning:=""
var _submit:Callable

func begin(b,heading:String,value:String,max_chars:int,save:Callable,action:="Save")->void:
	active=true
	title=heading
	verb=action
	limit=max_chars
	draft=value.left(limit)
	fresh=not draft.is_empty()
	caret=draft.length()
	focus=0
	lower=false
	warning=""
	_submit=save
	b.searching=false
	b.hovered=""
	b.areas.clear()
	b._held=Vector2i.ZERO
	b.queue_redraw()

func close(b)->void:
	active=false
	_submit=Callable()
	b.hovered=""
	b._held=Vector2i.ZERO
	b.areas.clear()
	b.queue_redraw()

func save(b)->void:
	if not active:return
	if _submit.is_valid():warning=_submit.call(draft.strip_edges())
	if not warning.is_empty():return
	close(b)
	b.effect("submit")
	b.rebuild()

func move(dir:Vector2i)->void:
	var line:=posmod(focus/COLUMNS+dir.y,ROWS)
	focus=line*COLUMNS+posmod(focus%COLUMNS+dir.x,COLUMNS)

func _type(value:String)->void:
	if fresh:
		draft=""
		caret=0
	fresh=false
	if draft.length()>=limit:
		warning="Maximum length reached"
		return
	draft=draft.insert(caret,value)
	caret+=value.length()
	warning=""

func _remove(forward:=false)->void:
	warning=""
	if fresh:
		draft=""
		caret=0
		fresh=false
	elif forward and caret<draft.length():draft=draft.erase(caret,1)
	elif not forward and caret>0:
		caret-=1
		draft=draft.erase(caret,1)

func _letter(index:int)->String:
	return KEYS[index].to_lower() if lower else KEYS[index]

func _press(b,key:String)->void:
	match key:
		"edit/cancel":close(b)
		"edit/case":lower=not lower
		"edit/backspace":_remove()
		"edit/save":save(b)
		_:
			if not key.begins_with("char/"):return
			focus=int(key.substr(5))
			_type(_letter(focus))

func intercept(b,e:InputEvent)->bool:
	if e is InputEventMouse:
		b.pointer=e.position/b.units
		b.hovered=b.hit(b.pointer).get("id","")
		if e is InputEventMouseButton and e.pressed:
			if e.button_index==MOUSE_BUTTON_RIGHT:close(b)
			elif e.button_index==MOUSE_BUTTON_LEFT:_press(b,b.hovered)
		return true
	if e is InputEventJoypadMotion:return e.axis not in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]
	if e is InputEventJoypadButton and e.pressed:
		match e.button_index:
			JOY_BUTTON_A:_type(_letter(focus))
			JOY_BUTTON_B:close(b)
			JOY_BUTTON_X:_remove()
			JOY_BUTTON_Y:save(b)
			JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER:lower=not lower
			JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN:return false
		return true
	if e is InputEventKey and e.pressed:
		if e.ctrl_pressed and e.keycode==KEY_A:
			fresh=true
			return true
		match e.keycode:
			KEY_ESCAPE:close(b)
			KEY_ENTER,KEY_KP_ENTER:
				if not e.echo:save(b)
			KEY_BACKSPACE:_remove()
			KEY_DELETE:_remove(true)
			KEY_LEFT,KEY_RIGHT,KEY_HOME,KEY_END:
				if e.keycode==KEY_HOME:caret=0
				elif e.keycode==KEY_END:caret=draft.length()
				else:caret=clampi(caret+(-1 if e.keycode==KEY_LEFT else 1),0,draft.length())
				fresh=false
			_:
				if e.unicode>=32 and e.unicode<127 and not e.ctrl_pressed:_type(String.chr(e.unicode))
	return true

func draw(b)->void:
	# Only keys in the foreground panel may receive events.
	b.areas.clear()
	b.draw_rect(Rect2(Vector2.ZERO,b.span),Color("050a0dcf"))
	var frame:=Rect2(b.span*.5-Vector2(504,317),Vector2(1008,634))
	b.draw_rect(frame.grow(5.),S.DEEP)
	b.draw_rect(frame,S.BODY)
	b.draw_rect(Rect2(frame.position,Vector2(1008,81)),S.SHELL)
	b.draw_rect(Rect2(frame.position,Vector2(81,81)),S.ACCENT)
	var icon:="search" if verb=="Search" else "rename"
	S.Marks.draw(b,icon,Rect2(frame.position+Vector2(16,16),Vector2.ONE*49.),S.DEEP)
	var at:=frame.position+Vector2(42,26)
	S.fit(b,at+Vector2(66,14),title,32,704,S.DEEP,b.strong)
	b.copy(at+Vector2(924,14),"%d / %d"%[draft.length(),limit],21,S.PRINT,b.strong,1.)
	var field:=Rect2(at+Vector2(0,79),Vector2(924,66))
	S.window(b,field)
	b.draw_rect(field,S.ACCENT,false,2.)
	var px:=28
	while b.measure(draft,px,b.strong)>880. and px>17:px-=1
	var ink:=S.TEXT
	if fresh and draft!="":
		b.draw_rect(Rect2(field.position+Vector2(15,11),Vector2(10.+b.measure(draft,px,b.strong),44.)),S.SHELL)
		ink=S.DEEP
	else:
		var start:=field.position+Vector2(20+b.measure(draft.left(caret),px,b.strong),15)
		b.line(start,start+Vector2.DOWN*36,S.ACCENT,2.)
	b.copy(field.position+Vector2(20,33),draft,px,ink,b.strong)
	var pad:bool=b.inputs.pad
	for i in KEYS.length():
		var box:=Rect2(at+Vector2((i%COLUMNS)*93.,168.+(i/COLUMNS)*68.),Vector2(87,60))
		var letter:=_letter(i)
		var key:="char/"+str(i)
		var active:bool=focus==i if pad else b.hovered==key
		b.area(box,key)
		b.draw_rect(box,S.DEEP)
		var top:=box.grow_individual(0,0,0,-4.)
		b.draw_rect(top,S.ACCENT if active else S.KEY if i<30 else S.METAL)
		S.rule(b,top.position,top.size.x,S.RIM)
		if active:b.draw_rect(top,S.SHELL,false,2.)
		b.copy(top.get_center(),"Space" if letter==" " else letter,20 if letter==" " else 26,S.DEEP if active else S.TEXT,b.strong,.5)
	var y:=at.y+460.
	S.button(b,Rect2(at.x,y,196,60),"Cancel","edit/cancel","B" if pad else "Esc")
	S.button(b,Rect2(at.x+208,y,200,60),"ABC" if lower else "abc","edit/case","LB" if pad else "")
	S.button(b,Rect2(at.x+420,y,220,60),"Delete","edit/backspace","X" if pad else "")
	S.button(b,Rect2(at.x+652,y,272,60),verb,"edit/save","Y" if pad else "Enter",true)
	var hint:="D-pad or left stick to move    ·    A to enter a character" if pad else "Type or click letters    ·    Arrows move the cursor"
	if fresh:hint="The first letter replaces the selected text. Use arrows to edit." if not pad else "A replaces the selection with the highlighted character."
	S.fit(b,at+Vector2(0,561),warning if warning!="" else hint,20,924,S.LACK if warning!="" else S.SECOND)
