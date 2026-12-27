extends "res://scripts/ui/drawing.gd"
const Locator:=preload("res://scripts/frontier/ui/locator.gd")
const Samples:=preload("res://scripts/frontier/ui/mineral_icons.gd")
const Prints:=preload("res://scripts/frontier/ui/prints.gd")
const Marks:=preload("res://scripts/frontier/ui/marks.gd")
const CERAMIC:=Color("ebe8dc")
const GRAPHITE:=Color("151e23")
const SLATE:=Color("27373f")
const ORANGE:=Color("ff793d")
const MINT:=Color("87e2c3")
const DESCRIPTIONS:={
	"craft":"Make parts in the suit", "earth":"Cut, fill and level", "links":"Belts, pipes and power",
	"dismantle":"Reclaim a structure","blueprints":"Record and build layouts","mast":"View a site from above",
	"jet":"Switch flight pack","settings":"Adjust tools and shortcuts"}
const TOOLS:={"craft":"Craft","earth":"Excavate","links":"Connect","dismantle":"Salvage",
	"blueprints":"Designs","mast":"Survey","jet":"Flight","settings":"Kit options"}
const ORES:=["ore","basalt","silica","ice","ilmenite","sulphur","nickel","zircon"]
var w:Node
var options:=[]
var labels:=[]
var index:=0
var materials:=false
var quick:=false
var _trigger:="wheel"
var _last_slot:=0
var _cleared:=-1
var offset:=Vector2.ZERO
var pressed_at:=-1.
var seam:=false
var _stock:={}
var _stick_blocked:=false
var _moving:=false
var _pointer:=Vector2.ZERO
var _sound_time:=-1.

func begin(scan:bool)->void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	materials=scan
	quick=false
	_trigger="survey" if scan else "wheel"
	offset=Vector2.ZERO
	_moving=false
	_pointer=Vector2.ZERO
	_stick_blocked=false
	_sound_time=-1.
	pressed_at=w.elapsed
	options=[]
	labels=[]
	if scan:
		_stock={}
		for k in ORES:
			if not w.sandbox and w.era()<w.net.book.PULSE_ERA[k]:continue
			options.append(k)
			labels.append(w.item(k))
		index=maxi(0,options.find(w.pilot.preferred))
	else:
		for k in TOOLS:
			if k=="jet" and w.era()<6:continue
			options.append(k)
			labels.append(TOOLS[k])
		index=0
		show()
	w.controls.clear()
	queue_redraw()

func quick_build(direct:=false)->void:
	if direct:
		begin(false)
		_trigger="left"
	quick=true
	_cleared=-1
	materials=false
	options.clear()
	labels.clear()
	for n in range(1,11):
		var kind:String=w.pilot.hotbar.get(n%10,"")
		if kind not in w.works.cards:kind=""
		options.append(kind)
		labels.append(w.works.cards[kind].name if kind!="" else "Choose a design")
	var choice:=_last_slot
	if options[choice]=="":
		for i in 10:
			if options[i]!="":choice=i;break
	_focus(choice,true)

func _assign()->void:
	var slot:=(index+1)%10
	_last_slot=index
	dismiss()
	w.book.open("build",{"assign_slot":slot})

func dismiss()->void:
	hide()
	w.controls.clear()
	pressed_at=-1.

func _focus(next:int,stepped:=false)->void:
	if stepped:
		# A direction on the pad takes priority over an already deflected
		# right stick. Resume aiming when the player releases the stick.
		_stick_blocked=w.controls.pad and w.controls.aim().length()>.18
		offset=Vector2.ZERO
		_pointer=Vector2.ZERO
		_moving=false
	var previous:=index
	index=posmod(next,options.size())
	if index!=previous and w.elapsed-_sound_time>.07:
		_sound_time=w.elapsed
		w.audio.one("select","Interface",-9.)
		w.controls.rumble(.045,.07,.027)
	queue_redraw()

func _aim(delta:Vector2)->void:
	if delta.length()<.23:
		if _moving:queue_redraw()
		_moving=false
		_pointer=Vector2.ZERO
		return
	_pointer=delta.normalized()
	var step:=TAU/options.size()
	var angle:=Vector2.UP.angle_to(delta)
	# Ignore small perturbations across the border after a deliberate pick.
	if _moving and absf(angle_difference(index*step,angle))<step*.5+.061:return
	_moving=true
	_focus(roundi(angle/step))

func _process(_dt:float)->void:
	if pressed_at<0:return
	if materials and not visible and w.elapsed-pressed_at>.22:
		_stock=Locator.summary(w)
		show()
	if not visible:return
	if w.controls.pad:
		var stick:Vector2=w.controls.aim()
		if stick.length()<.18:_stick_blocked=false
		if not _stick_blocked:_aim(stick)
	if _moving:queue_redraw()

func accept()->void:
	var key:String=options[index]
	if quick:
		if key=="" or w.works.cards[key].era>w.era():_assign()
		else:
			_last_slot=index
			dismiss()
			w.work.select("place",key)
		return
	dismiss()
	if materials:
		w.pilot.preferred=key
		w.scan()
	else:w.tool_command(key)

func feed(event:InputEvent)->void:
	if w.controls.released(event,_trigger):
		if quick and index==_cleared:dismiss()
		else:accept()
		return
	if w.controls.pressed(event,"back"):
		dismiss()
		return
	if not visible:return
	if (event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F) or (event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_Y):
		if materials:
			var key:String=options[index]
			dismiss()
			w.book.open("sources",{"item":key})
		elif quick:_assign()
		else:quick_build()
		return
	if quick and ((event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_DELETE) or (event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_X)):
		w.pilot.hotbar.erase((index+1)%10)
		_cleared=index
		options[index]=""
		labels[index]="Choose a design"
		queue_redraw()
		return
	if event is InputEventMouseMotion:
		offset=(offset+event.relative/maxf(.5,units)).limit_length(108.)
		_aim(offset/60.)
		queue_redraw()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP:_focus(index-1,true)
		elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:_focus(index+1,true)
		elif event.button_index==MOUSE_BUTTON_LEFT:accept()
	if event is InputEventKey and event.pressed and not event.echo:
		if quick and event.keycode==KEY_0:_focus(9,true)
		elif event.keycode>=KEY_1 and event.keycode<KEY_1+mini(9,options.size()):_focus(event.keycode-KEY_1,true)
		elif event.keycode in [KEY_RIGHT,KEY_DOWN]:_focus(index+1,true)
		elif event.keycode in [KEY_LEFT,KEY_UP]:_focus(index-1,true)
		elif event.keycode==KEY_TAB and materials:_toggle_seam()
		elif event.keycode in [KEY_ENTER,KEY_KP_ENTER]:accept()
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index in [JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_DOWN]:_focus(index+1,true)
		elif event.button_index in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_UP]:_focus(index-1,true)
		elif event.button_index==JOY_BUTTON_X and materials:_toggle_seam()
		elif event.button_index==JOY_BUTTON_A:accept()

func _toggle_seam()->void:
	seam=not seam
	w.audio.one("select","Interface",-6.)
	queue_redraw()

func _sector(i:int,step:float)->void:
	var a:=step*i-PI*.5
	var d:=Vector2.from_angle(a)
	var picked:=index==i
	var left:=a-step*.5+.008
	var right:=a+step*.5-.008
	var back:=CERAMIC if picked else SLATE
	var ink:=GRAPHITE if picked else CERAMIC
	# Leave a narrow separation between adjacent sectors.
	var ring:=PackedVector2Array()
	var n:=ceili(step*38)
	for j in n+1:ring.append(center+Vector2.from_angle(lerpf(left,right,float(j)/n))*334.)
	for j in n+1:ring.append(center+Vector2.from_angle(lerpf(right,left,float(j)/n))*143.)
	draw_colored_polygon(ring,back)
	draw_arc(center,333,left,right,n,Color("69777d") if not picked else ORANGE,3.,true)
	if picked:
		draw_arc(center,342,left,right,n,ORANGE,10.,true)
		draw_arc(center,146,left,right,n,ORANGE,7.,true)
	var at:=center+d*241.
	if quick:
		var tile:=Rect2(at-Vector2.ONE*53.,Vector2.ONE*106.)
		if options[i]=="":Marks.draw(self,"more",tile.grow(-30.),Color(ink,.42))
		else:Prints.draw(self,options[i],tile)
		var tag:=center+d*351.
		draw_circle(tag,16.,ORANGE if picked else GRAPHITE,true,-1,true)
		copy(tag,str((i+1)%10),19,ink,strong,.5)
		return
	var wide:=options.size()<6
	# Give long captions on the two lower diagonals room at the rim.
	if materials and d.y>.25 and d.y<.96:
		at.y-=9.
		if absf(d.x)>.82:at.x-=signf(d.x)*18.
	var img:float=(140. if wide else 115.) if materials else 80.
	var above:=22. if materials else 21.
	var box:=Rect2(at-Vector2(img*.5,img*.5+above),Vector2.ONE*img)
	if materials and wide and d.y>.25 and absf(d.x)>.82:box.position.x+=signf(d.x)*14.
	if materials:Samples.draw(self,options[i],box)
	else:Marks.draw(self,options[i],box,ink)
	var pixels:=25 if wide else 22
	var label_at:=at+Vector2(0.,(64. if wide else 49.) if materials else 40.)
	while pixels>17 and not _fits(label_at-center,d,step,pixels,labels[i]):pixels-=1
	copy(label_at,labels[i],pixels,ink,strong,.5)
	if not w.controls.pad:
		var number:=center+d*351.
		draw_circle(number,16.,ORANGE if picked else GRAPHITE,true,-1,true)
		copy(number,str(i+1),19,ink,strong,.5)

func _fits(at:Vector2,d:Vector2,step:float,px:int,label:String)->bool:
	var half:=Vector2(measure(label,px,strong)*.5,px*.55)
	if (at.abs()+half).length()>323.:return false
	if (at.abs()-half).max(Vector2.ZERO).length()<150.:return false
	for n in [d.rotated(PI*.5-step*.5),d.rotated(step*.5-PI*.5)]:
		if at.dot(n)-half.dot(n.abs())<6.:return false
	return true

func _readout()->void:
	var k:String=options[index]
	draw_circle(center,136.,GRAPHITE,true,-1,true)
	draw_arc(center,130.,0.,TAU,112,Color("52646c"),1.4,true)
	if quick:
		Marks.draw(self,"build",Rect2(center-Vector2(20,110),Vector2(40,40)),ORANGE)
		copy(center-Vector2(0,51),"SLOT  "+str((index+1)%10),20,ORANGE,SMALL,.5)
		var rows:=wrap_text(labels[index],24,210,strong)
		paragraph(center+Vector2(0,4-14*(rows.size()-1)),labels[index],24,210.,CERAMIC,strong,1.17,.5)
		var state:="Assign" if k=="" else ("Replace" if w.works.cards[k].era>w.era() else "Equip")
		copy(center+Vector2(0,78),state,20,MINT,strong,.5)
		return
	var sensor:="seam" if seam else "scanner"
	Marks.draw(self,sensor if materials else "tools",Rect2(center-Vector2(21,102),Vector2(42,42)),ORANGE)
	copy(center-Vector2(0,40),"SEAMS ONLY" if materials and seam else ("ALL DEPOSITS" if materials else "FIELD KIT"),19,ORANGE,SMALL,.5)
	var px:=29
	while px>21 and measure(labels[index],px,strong)>227:px-=1
	copy(center-Vector2(0,5),labels[index],px,CERAMIC,strong,.5)
	line(center+Vector2(-85,23),center+Vector2(85,23),Color("54646b"),1.)
	if materials:
		var cargo:Dictionary=_stock.get(k,{})
		var label:="No stored stock" if cargo.is_empty() else "%d stored   ·   %s"%[cargo.qty,distance_text(cargo.nearest)]
		copy(center+Vector2(0,47),"%d in pack"%w.pilot.cargo.get(k,0),20,MINT,strong,.5)
		copy(center+Vector2(0,75),label,17 if measure(label,19)>195 else 19,CERAMIC,null,.5)
	else:
		var hint:String=DESCRIPTIONS[k]
		var lines:=wrap_text(hint,20,188.)
		paragraph(center+Vector2(0,61-12*(lines.size()-1)),hint,20,188.,TEXT,null,1.18,.5)
	var ray:=_pointer if _moving else Vector2.UP.rotated(index*TAU/options.size())
	var side:=ray.orthogonal()*10.
	draw_colored_polygon(PackedVector2Array([center+ray*153.,center+ray*127.-side,center+ray*127.+side]),ORANGE)

func _controls()->void:
	var pad:bool=w.controls.pad
	var actions:=[[w.controls.hint(_trigger),"Release to scan" if materials else "Release to use"]]
	if materials:
		actions.append(["X" if pad else "Tab","All deposits" if seam else "Seams only"])
		actions.append(["Y" if pad else "F","Find stock"])
	elif quick:
		actions.append(["Y" if pad else "F","Assign"])
		actions.append(["X" if pad else "Del","Clear slot"])
	else:
		actions.append(["Y" if pad else "F","Quick build"])
	actions.append([w.controls.hint("back"),"Cancel"])
	var width:=-28.
	for pair in actions:width+=tag_width(pair[0],19)+measure(pair[1],21,strong)+39.
	var p:=center+Vector2(-width*.5,417)
	var rect:=Rect2(p-Vector2(24.,29.),Vector2(width+48.,58.))
	draw_rect(rect,GRAPHITE)
	for pair in actions:
		p.x+=keycap(p,pair[0],19,GRAPHITE,CERAMIC)+11.
		copy(p,pair[1],21,CERAMIC,strong)
		p.x+=measure(pair[1],21,strong)+28.

func _draw()->void:
	if not w or options.is_empty():return
	layout(Vector2(1170.,964.))
	draw_rect(Rect2(Vector2.ZERO,span),Color(.015,.022,.027,.48))
	center.y-=24.
	draw_circle(center,370.,Color("10171bec"),true,-1,true)
	draw_circle(center,346.,GRAPHITE,true,-1,true)
	draw_arc(center,368.5,0,TAU,144,Color("69777d"),2.,true)
	var step:=TAU/options.size()
	for i in options.size()*10:
		if i%10 in [0,1,9]:continue
		var ray:=Vector2.UP.rotated(step*.1*i)
		var major:=i%10==5
		line(center+ray*(351. if major else 356.),center+ray*361.,CERAMIC if major else Color("809099"),2.)
	for i in options.size():_sector(i,step)
	_readout()
	_controls()
