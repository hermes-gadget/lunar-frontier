extends RefCounted
## The same on-screen keys work for signs, design names and controller
## searches. A draft never alters the world until the pilot accepts it.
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
	# Clear underlying hit targets as well as visually covering the page.
	b.areas.clear()
	b.draw_rect(Rect2(Vector2.ZERO,b.span),Color("02090ed9"))
	var frame:=Rect2(b.span*.5-Vector2(504,317),Vector2(1008,634))
	b.draw_rect(frame,Color("0b1a24"))
	b.draw_rect(frame,b.BORDER,false,2.)
	var at:=frame.position+Vector2(42,41)
	b.copy(at,"FIELD KIT    /    LETTERING",17,b.COPPER,b.SMALL)
	b.copy(at+Vector2(0,47),title,34,b.PAPER,b.strong)
	var count:="%d / %d"%[draft.length(),limit]
	b.copy(at+Vector2(924,47),count,21,b.SUB,b.SMALL,1.)
	var field:=Rect2(at+Vector2(0,82),Vector2(924,66))
	b.draw_rect(field,Color("24465b") if fresh else b.INK)
	b.draw_rect(field,b.COPPER,false,1.5)
	var px:=28
	while b.measure(draft,px,b.strong)>880. and px>17:px-=1
	b.copy(field.position+Vector2(20,33),draft,px,b.PAPER,b.strong)
	if not fresh:
		var start:=field.position+Vector2(20+b.measure(draft.left(caret),px,b.strong),15)
		b.line(start,start+Vector2.DOWN*36,b.COPPER,2.)
	for i in KEYS.length():
		var r:=Rect2(at+Vector2((i%COLUMNS)*93.,174.+(i/COLUMNS)*68.),Vector2(87,60))
		var letter:=_letter(i)
		var key:="char/"+str(i)
		var hot:bool=focus==i if b.inputs.pad else b.hovered==key
		b.area(r,key)
		b.draw_rect(r,b.COPPER if hot else Color("1b3342"))
		b.copy(r.get_center(),"Space" if letter==" " else letter,21 if letter==" " else 26,b.INK if hot else b.PAPER,b.strong,.5)
	var y:=at.y+461.
	var pad:bool=b.inputs.pad
	b.action_button(Rect2(at.x,y,196,60),"B   Cancel" if pad else "Cancel","edit/cancel")
	b.action_button(Rect2(at.x+208,y,200,60),("LB   " if pad else "")+("ABC" if lower else "abc"),"edit/case")
	b.action_button(Rect2(at.x+420,y,220,60),"X   Delete" if pad else "Delete","edit/backspace")
	b.action_button(Rect2(at.x+652,y,272,60),("Y   " if pad else "")+verb,"edit/save",true)
	var hint:="D-pad or left stick to move    ·    A to enter a character" if pad else "Type or click letters    ·    Arrows move cursor    ·    Enter accepts    ·    Esc cancels"
	if fresh:hint="The first letter replaces the selected text. Use arrows to edit." if not pad else "A replaces the selection with the highlighted character."
	b.clipped(at+Vector2(0,555),warning if warning!="" else hint,19,924,b.WARN if warning!="" else b.SUB)
