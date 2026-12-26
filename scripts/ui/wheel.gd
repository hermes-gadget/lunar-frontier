class_name SuitWheel
extends "res://scripts/ui/navigator.gd"
## Tap to browse, or hold and release over a spoke. Both sticks steer the
## same ring. A digital direction steps around it one command at a time.
const MAP:={"build":["Construction","Open the field kit and choose a site tool."],
	"wire":["Power lead","Join two installations on one power circuit."],
	"rail":["Conveyor","Connect an orange output to a blue intake."],
	"aerial":["Survey mast","Operate from a nearby powered relay."],
	"atlas":["Region map","Mark a destination or review the ground."],
	"desk":["Field desk","Orders, inventory, power and the shift clock."],
	"recipes":["Processes","Trace components back to their ingredients."],
	"reclaim":["Dismantle","Recover equipment and structural frames."],
	"scan":["Material scanner","Pick a mineral and send a prospecting pulse."],
	"lamps":["Headlamps","Toggle Kestrel’s front lighting."],
	"view":["Drive camera","Switch between cab and chase views."],
	"cargo":["Kestrel load","Review freight mass and remaining capacity."],
	"clock":["Shift clock","Check local time and wait safely."]}
const WALK:=["build","wire","rail","aerial","atlas","desk","recipes","reclaim"]
const DRIVE:=["scan","lamps","view","cargo","atlas","desk","recipes","clock"]
const RADIUS:=319.
const HOLE:=174.
const WEDGE:=TAU/8.
var game:Node
var group:Array=[]
var vector:=Vector2.ZERO
var _touched:=false
var _held_at_open:=true
var _last:=-1
var _left:=Vector2.ZERO
var _right:=Vector2.ZERO
var _origin:=Vector2.ZERO


func setup(world:Node) -> void:
	game=world
	attach(game.inputs,game.audio)
	process_mode=Node.PROCESS_MODE_PAUSABLE
	hide()


func open() -> void:
	game.show_panel(self)
	show()
	group=DRIVE if game.pilot.driving else WALK
	vector=Vector2.ZERO
	_left=Vector2.ZERO
	_right=Vector2.ZERO
	_held_at_open=true
	_touched=false
	clear_page()
	_last=selected
	_origin=get_viewport().get_mouse_position()
	effect("submit")


func back() -> void:
	effect("back")
	game.close_panel()


func move_focus(d:Vector2i) -> void:
	if d==Vector2i.ZERO: return
	choose(posmod(selected+signi(d.x+d.y),8))
	_touched=true
	vector=Vector2.UP.rotated(selected*WEDGE)


func steer(v:Vector2) -> void:
	if v.length()<=.39: return
	vector=v.normalized()
	_touched=true
	var step:=posmod(roundi(atan2(v.x,-v.y)/WEDGE),8)
	choose(step)
	if step!=_last:inputs.rumble(.12,.045,.034)
	_last=step


func intercept(e:InputEvent) -> bool:
	if inputs.released(e,"wheel") and _held_at_open:
		_held_at_open=false
		if _touched and page_time>.12:accept()
		return true
	if close_shortcut(e,"wheel",[KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8]):
		back()
		return true
	if e is InputEventMouseMotion:
		if _origin.distance_to(e.position)<9. and not _touched:return true
		var v:Vector2=e.position/units-center
		if v.length()>HOLE*.83: steer(v/HOLE)
		elif _touched: vector=Vector2.ZERO
		return true
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		var v:Vector2=e.position/units-center
		if v.length()<HOLE*.83:back()
		else:
			steer(v/HOLE)
			accept()
		return true
	if e is InputEventJoypadMotion:
		match e.axis:
			JOY_AXIS_LEFT_X:_left.x=e.axis_value
			JOY_AXIS_LEFT_Y:_left.y=e.axis_value
			JOY_AXIS_RIGHT_X:_right.x=e.axis_value
			JOY_AXIS_RIGHT_Y:_right.y=e.axis_value
			_:return true
		steer(_left if _left.length_squared()>_right.length_squared() else _right)
		return true
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode>=KEY_1 and e.physical_keycode<=KEY_8:
		selected=e.physical_keycode-KEY_1
		accept()
		return true
	return false


func accept(_id:String="",_point:=Vector2.ZERO) -> void:
	var code:String=group[selected]
	if code in ["build","wire","rail","aerial","reclaim"] and not game.arrival.deployed():
		tip("Unpack the field kit at Shearwater.")
		return
	game.close_panel()
	match code:
		"build":game.open_screen("build")
		"wire","rail","reclaim":game.equip(code)
		"atlas":game.open_screen("map")
		"desk":game.open_screen("log")
		"aerial":game.fabricator.use_mast()
		"recipes":game.open_recipe(0,game.orders.focused)
		"scan":game.open_screen("materials")
		"lamps":game.pilot.toggle_lights()
		"view":game.pilot.toggle_camera()
		"cargo":
			game.desk.where=1
			game.desk.open(2)
		"clock":game.desk.open(4)
	effect("submit")


func _draw() -> void:
	if not visible or group.is_empty():return
	interface_scale=game.visor.interface_scale
	layout(Vector2(1150,925))
	draw_rect(Rect2(Vector2.ZERO,span),Color(.001,.004,.008,.48))
	draw_circle(center,HOLE-5.,Color(.014,.04,.06,.975),true,-1.,true)
	draw_arc(center,HOLE-8.,0.,TAU,96,Color(BORDER,.65),1.7,true)
	for i in group.size():
		var angle:=i*WEDGE
		var key:String=group[i]
		var active:=selected==i
		var tin:=COPPER if active else TEXT
		var poly:=PackedVector2Array()
		var a:=angle-WEDGE*.5+.009
		var b:=angle+WEDGE*.5-.009
		var direction:=Vector2.UP.rotated(angle)
		var outer:=RADIUS+(9. if active else 0.)
		for j in 18:
			var ray:=Vector2.UP.rotated(lerpf(a,b,j/17.))
			poly.append(center+ray*outer)
		for j in range(17,-1,-1):
			var ray:=Vector2.UP.rotated(lerpf(a,b,j/17.))
			poly.append(center+ray*HOLE)
		draw_colored_polygon(poly,Color("203948") if active else Color(.021,.065,.093,.95))
		draw_arc(center,outer,a-PI*.5,b-PI*.5,24,tin if active else BORDER,5. if active else 1.4,true)
		var p:=center+direction*(HOLE+(outer-HOLE)*.48)
		_glyph(p,key,tin)
		if not inputs.pad: copy(center+direction*(outer-22.),str(i+1),17,tin,SMALL,.5)
		if active: pip(center+direction*(HOLE-4.),6.,COPPER,true)
	var label:Array=MAP[group[selected]]
	copy(center-Vector2(0.,75.),"KESTREL" if game.pilot.driving else "EVA   /   FIELD KIT",18,OKAY,SMALL,.5)
	copy(center-Vector2(0.,18.),label[0],30,PAPER,strong,.5)
	var lines:=wrap_text(label[1],20,255.)
	for i in lines.size():
		copy(center+Vector2(0,33+i*26),lines[i],20,SUB,null,.5)
	var hint:="Left or right stick to choose     /     A to use     /     B to close" if inputs.pad else "Point or use arrow keys     /     Click or Enter to use     /     Esc to close"
	copy(center+Vector2(0,387),hint,22,PAPER,strong,.5,true)
	if message!="":draw_note()


func _glyph(p:Vector2, key:String, c:Color) -> void:
	var width:=3.3
	match key:
		"build","cargo":
			var tip:=p-Vector2(0,29)
			line(tip,p+Vector2(27,-13),c,width)
			line(tip,p+Vector2(-27,-13),c,width)
			for sign_x:float in [-1.,1.]:
				var edge:=p+Vector2(sign_x*27.,-13.)
				line(edge,p+Vector2(0,2.),c,width)
				line(edge,edge+Vector2.DOWN*28,c,width)
				line(edge+Vector2.DOWN*28.,p+Vector2(0,30),c,width)
			line(p+Vector2.DOWN*2,p+Vector2.DOWN*30,c,width)
			line(p+Vector2(14,-20),p+Vector2(-14,-5),c,width)
		"wire":
			var points:=PackedVector2Array()
			for pt in [Vector2(7,-31),Vector2(-19,5),Vector2(-2,5),Vector2(-7,31),Vector2(19,-5),Vector2(2,-5),Vector2(7,-31)]:
				points.append(p+pt)
			draw_polyline(points,c,width,true)
		"rail":
			draw_rect(Rect2(p-Vector2(27,13),Vector2(54,26)),c,false,width)
			for i in 3:
				draw_arc(p+Vector2((i-1)*17.,0.),5.,0.,TAU,32,c,2.,true)
			chevron(p+Vector2(15,-27),Vector2.RIGHT,7.,c,2.4)
			line(p+Vector2(-15,-27),p+Vector2(15,-27),c,2.4)
		"aerial","scan":
			var top:=p-Vector2(0.,10.)
			draw_circle(top,4.,c)
			for i in 2:
				var shift:=PI*i
				for r:float in [15.,26.]:draw_arc(top,r,shift-.82,shift+.82,17,c,width,true)
			line(top,p+Vector2(-10,29),c,width)
			line(top,p+Vector2(10,29),c,width)
			line(p+Vector2(-15,29),p+Vector2(15,29),c,width)
		"atlas":
			draw_arc(p,29.,0.,TAU,48,c,2.6,true)
			var dir:=Vector2(.52,-.85)
			draw_colored_polygon(PackedVector2Array([p+dir*22.,p+dir.orthogonal()*8.,p-dir.orthogonal()*8.]),c)
			for s:float in [-1.,1.]:line(p+dir.orthogonal()*s*8.,p-dir*21.,c,2.)
		"desk":
			draw_rect(Rect2(p-Vector2(23,27),Vector2(46,54)),c,false,width)
			for i in 3:line(p+Vector2(-13,-13+i*13),p+Vector2(13,-13+i*13),c,2.65)
		"recipes":
			for v in [Vector2(-21,-16),Vector2(-21,16),Vector2(21,0)]:pip(p+v,9.,c)
			for y:float in [-16.,16.]:line(p+Vector2(-12,y),p+Vector2(12,0),c,width)
		"reclaim":
			draw_arc(p,26.,-PI*.79,PI*.77,42,c,width,true)
			chevron(p+Vector2(-20,-15),Vector2(-.66,.77),11.,c,width)
			pip(p,11.,c)
		"clock":
			draw_arc(p,27.,0.,TAU,48,c,width,true)
			line(p,p-Vector2(0,19),c,width)
			line(p,p+Vector2(14,8),c,width)
		"view":
			draw_rect(Rect2(p-Vector2(29,20),Vector2(58,40)),c,false,width)
			draw_arc(p,13.,0.,TAU,38,c,width,true)
		"lamps":
			draw_arc(p,22.,-PI*.5,PI*.5,29,c,width,true)
			line(p+Vector2.UP*22.,p+Vector2.DOWN*22.,c,width)
			for i in 3:line(p+Vector2(-7,-14+i*14),p+Vector2(-28,-11+i*14),c,width)
