extends RefCounted
## One bar of ten stays in view even on the shortest construction index.
## The numbered drawing has the same clockwise positions as Quick build.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Shortcuts:=preload("res://scripts/frontier/ui/shortcuts.gd")
const Bars:=preload("res://scripts/frontier/sim/hotbars.gd")
const COUNT:=Bars.SIZE

static func _hover(b,box:Rect2,id:String,fill:=D.STEEL)->void:
	b.area(box,id)
	if b.hovered==id:b.draw_rect(box,fill)

static func _design(b,key:String,box:Rect2,ink:=D.SILVER)->void:
	if key in b.w.works.cards:D.Prints.draw(b,key,box)
	else:
		var side:=minf(box.size.x,box.size.y)*.63
		D.Marks.draw(b,"lock",Rect2(box.get_center()-Vector2.ONE*side*.5,Vector2.ONE*side),ink)

static func strip(b,r:Rect2)->void:
	var bars=b.w.pilot.bars
	b.bar_area=r
	D.rule(b,r.position,r.size.x,D.STEEL)
	var edit:=Rect2(r.position,Vector2(133. if not b.inputs.pad else 185.,60.))
	_hover(b,edit,"bar/edit")
	var p:=edit.position+Vector2(3.,30.)
	p.x+=D.key(b,p,"LS click" if b.inputs.pad else "H",true)+9.
	var digit:=D.key_pixels(b)
	b.copy(p,"Hotbars",maxi(digit,22),D.LIGHT,b.strong)
	var end:=r.end.x if b.inputs.pad else r.end.x-128.
	var arrow:=60.
	for i in 2:
		var area:=Rect2(edit.end.x if not i else end-arrow,edit.position.y,arrow,edit.size.y)
		var way:=1 if i else -1
		_hover(b,area,"bar/turn/"+str(way))
		b.chevron(area.get_center(),Vector2.RIGHT*way,7.,D.PAPER,3.)
	var box:=Rect2(edit.end.x+arrow,edit.position.y,end-edit.end.x-2.*arrow,edit.size.y)
	_hover(b,box,"bar/edit")
	D.fit(b,box.get_center(),bars.names[bars.active],25,box.size.x-4.,D.PAPER,D.TITLE,.5)
	if not b.inputs.pad:D.fit(b,Vector2(r.end.x,p.y),"Assign 1–0",maxi(digit,21),124.,D.SILVER,null,1.)
	var width:=r.size.x/COUNT
	for i in COUNT:
		var n:=(i+1)%COUNT
		var tile:=Rect2(r.position.x+width*i,r.position.y+62.,width-3.,62.)
		var id:="slot/"+str(n)
		var name:String=b.w.pilot.hotbar.get(n,"")
		b.area(tile,id)
		var focus:bool=b.hovered==id or (name!="" and name==b.current().get("id",""))
		b.draw_rect(tile,D.STEEL if focus else D.LIFT)
		if focus:D.rule(b,tile.position,tile.size.x,D.ORANGE,3.)
		var center:=tile.get_center()
		if name!="":
			_design(b,name,tile.grow(-1.))
			var corner:=Rect2(tile.position,Vector2(digit+1.,digit+2.))
			b.draw_rect(corner,D.DARK)
			center=corner.get_center()
		b.copy(center,str(n),digit,D.LIGHT if name!="" else D.SILVER,b.strong,.5)

static func entries(b,r:Rect2)->void:
	b.capacity=COUNT
	b.top=0
	var h:=r.size.y/COUNT
	for i in b.rows.size():
		var e:Dictionary=b.rows[i]
		var id:="row/"+str(e.id)
		var rect:=Rect2(r.position+Vector2.DOWN*i*h,Vector2(r.size.x,h))
		b.area(rect,id,i)
		var focus:bool=b.selected==i
		if i:D.rule(b,rect.position,r.size.x,Color("293a40"))
		if focus or b.hovered==id:b.draw_rect(rect,D.LIFT if focus else D.STEEL)
		if focus:b.draw_rect(Rect2(rect.position,Vector2(6.,h)),D.ORANGE)
		var p:=Vector2(rect.position.x+22.,rect.get_center().y)
		D.key(b,p,str(e.details.slot),true)
		var side:=minf(h-6.,86.)
		var mark:=Rect2(p+Vector2(48.,-side*.5),Vector2.ONE*side)
		var filled:bool=not e.details.prior.is_empty()
		if filled:_design(b,e.details.prior,mark)
		else:D.Marks.draw(b,"more",mark.grow(-side*.27),D.SILVER if focus else D.STEEL)
		var x:=mark.end.x+14.
		var ink:=D.LIGHT if filled or focus else D.SILVER
		if e.details.prior in b.w.works.cards and not e.details.available:
			D.Marks.draw(b,"lock",Rect2(x,p.y-13.,26.,26.),D.SILVER)
			x+=34.
		D.fit(b,Vector2(x,p.y),e.name,27,rect.end.x-x-9.,ink,D.TITLE)

static func tabs(b,r:Rect2)->void:
	var bars=b.w.pilot.bars
	b.bar_area=r
	var span:float=(r.size.x+9.)/bars.names.size()
	for i in bars.names.size():
		var tab:=Rect2(r.position+Vector2.RIGHT*span*i,Vector2(span-9.,r.size.y))
		var active:bool=i==bars.active
		if active:b.draw_rect(tab,D.FAINT)
		_hover(b,tab,"bar/select/"+str(i),D.LIGHT)
		D.rule(b,tab.position,tab.size.x,D.ORANGE if active else D.RULE,5. if active else 1.7)
		D.fit(b,tab.position+Vector2(tab.size.x*.5,32.),bars.names[i],25,tab.size.x-16.,D.INK,D.TITLE,.5)
		var width:=(tab.size.x-24.)/COUNT
		for slot in COUNT:
			var ink:=D.GREEN if (slot+1)%COUNT in bars.slots[i] else D.RULE
			D.rule(b,tab.position+Vector2(12.+slot*width,tab.size.y-19.),width-3.,ink,7.)

static func dial(b,mid:Vector2,radius:float,slots:Dictionary,index:int,prefix:="bar/focus/")->void:
	var angle:=TAU/COUNT
	var side:=radius*.387
	b.draw_circle(mid,radius,D.DARK,true,-1.,true)
	for i in COUNT:
		var heading:=Vector2.UP.rotated(angle*i)
		var at:=mid+heading*radius*.725
		var active:=i==index
		var slot:=(i+1)%COUNT
		var key:String=slots.get(slot,"")
		var button:=Rect2(at-Vector2.ONE*side*.5,Vector2.ONE*side)
		var id:=prefix+str(i)
		b.area(button.grow(-radius*.043),id)
		var hot:bool=b.hovered==id
		var start:=heading.angle()-angle*.49
		if active or hot:
			var arc:=PackedVector2Array([mid])
			for j in 11:arc.append(mid+Vector2.from_angle(start+angle*.098*j)*radius)
			b.draw_colored_polygon(arc,D.ORANGE if active else D.STEEL)
		if key:_design(b,key,button,D.DARK if active else D.SILVER)
		else:D.Marks.draw(b,"more",button.grow(-side*.267),D.DARK if active else D.SILVER)
		var ray:=heading.rotated(-angle*.5)
		b.line(mid,mid+ray*radius,D.STEEL,2.)
		b.copy(mid+heading*(radius+17.),str(slot),22,D.RED if active else D.NOTE,b.strong,.5)
	b.draw_circle(mid,radius*.456,D.PAPER,true,-1.,true)
	b.copy(mid-Vector2.DOWN*22.,"SLOT",19,D.NOTE,D.TITLE,.5)
	b.copy(mid+Vector2.DOWN*13.,str((index+1)%COUNT),49,D.INK,D.TITLE,.5)

static func _keymap(b,r:Rect2)->void:
	var pad:bool=b.inputs.pad
	var rows:=[["LS click" if pad else "1–0","In Construction"],[Shortcuts.dial_key(b.inputs),"Quick build"],[Shortcuts.turn_key(b.inputs),"Change bar"]]
	for i in rows.size():
		var p:=r.position+Vector2.DOWN*r.size.y*(.19+.31*i)
		if i:D.rule(b,p-Vector2.DOWN*r.size.y*.155,r.size.x)
		var shift:=maxf(111.,D.key(b,p,rows[i][0])+10.)
		D.fit(b,p+Vector2.RIGHT*shift,rows[i][1],24,r.size.x-shift-3.,D.NOTE,b.strong)

static func _picture(b,r:Rect2,e:Dictionary)->void:
	var saved:String=e.details.prior
	var hand:String=e.details.candidate
	var source:bool=not hand.is_empty() and hand!=saved
	var title:="From catalogue" if b.context.has("kind") else "In hand"
	var shown:=hand if source else saved
	var center:=r.position+Vector2(r.size.x*.227,r.size.y*.49)
	var right:=r.grow_individual(-r.size.x*.55,0,0,0)
	dial(b,center,minf(r.size.x*.194,r.size.y*.49-28.),b.w.pilot.hotbar,b.selected)
	if shown:
		_design(b,shown,right,D.NOTE)
		b.chevron(r.get_center(),Vector2.LEFT if source else Vector2.RIGHT,16.,D.ORANGE,5.)
	else:_keymap(b,right)
	var caption:=Vector2(center.x,r.end.y+34.)
	D.fit(b,caption,e.name,29,r.size.x*.468,D.INK if saved else D.NOTE,D.TITLE,.5)
	if source:title+="    /    "+b.w.works.cards[shown].name
	elif saved:title="Saved design" if e.details.available else "Unavailable"
	else:title="Field controls"
	D.fit(b,Vector2(right.get_center().x,caption.y),title,26,right.size.x,D.NOTE,D.TITLE,.5)

static func draw(b,r:Rect2,e:Dictionary)->void:
	var bars=b.w.pilot.bars
	var filled:bool=not e.details.prior.is_empty()
	var title:String=bars.names[bars.active]
	var label:="Hotbar %d of %d    /    %d assigned"%[bars.active+1,bars.names.size(),b.w.pilot.hotbar.size()]
	D.heading(b,r,label,title)
	D.button(b,Rect2(r.end.x-179.,r.position.y+75.,179.,50.),"bar/rename","Rename","Y" if b.inputs.pad else "R")
	tabs(b,Rect2(r.position.x,r.position.y+142.,r.size.x,76.))
	_picture(b,r.grow_individual(0,-240.,0,-234.),e)
	D.rule(b,Vector2(r.position.x,r.end.y-169.),r.size.x,D.RULE)
	var text:="Assign a design to recall it from the field. You can change this shortcut at any time."
	if filled:text="Equip the saved design to start a new projection. No materials are spent until you place it."
	if filled and not e.details.available:text="This design is unavailable here. Choose another design or clear the shortcut."
	if e.details.candidate and e.details.candidate!=e.details.prior:
		text="Assigning keeps your projection in hand." if not b.context.has("kind") else "Assign this design and return to Construction."
		if filled:text+=" The previous shortcut will be replaced."
	elif b.page=="hotbar" and b.context.has("kind"):
		text="This design is already in this slot. Keep it and return to Construction."
	if filled:D.button(b,Rect2(r.end.x-228.,r.end.y-156.,228.,61.),"bar/clear","Clear slot","RS click" if b.inputs.pad else "Del")
	D.note(b,Rect2(r.position.x,r.end.y-153.,r.size.x-(241. if filled else 0.),83.),text,23,D.NOTE)
	D.actions(b,Rect2(r.position.x,r.end.y-63.,r.size.x,63.),e)
