extends RefCounted
## Settings station. Labels inspect without editing. Each physical control
## has its own mouse region and shares focus and stepping with the D-pad.
const F:=preload("res://scripts/ui/front_style.gd")
const S:=F.S
const Instrument:=preload("res://scripts/ui/settings_gauges.gd")
const ICONS:=["desk","sun","signal","helmet","access","inputs"]

static func settings(b)->void:
	var prefs=b.prefs
	b.draw_rect(Rect2(Vector2.ZERO,b.span),Color("070c10c5"))
	var renderer:="OpenGL" if prefs.renderer=="gl_compatibility" else ("Forward+" if prefs.native else "Mobile")
	var note:String=renderer+"    /    "+b.Options.NAMES[prefs.data.preset]
	if prefs.safe:note="Safe video    /    "+note
	elif prefs.preview:note="Session    /    "+note
	var frame:=F.plate(b,Vector2(1732.,1032.),"Settings","settings",note.to_upper())
	var body:=F.body(frame)
	var tabs:=Rect2(body.position,Vector2(body.size.x,63.))
	_categories(b,tabs)
	var h:=body.size.y-81.
	var width:=body.size.x*.673
	var grid:=Rect2(body.position+Vector2.DOWN*81.,Vector2(width,h))
	var right:=Rect2(grid.end.x+20.,grid.position.y,body.end.x-grid.end.x-20.,grid.size.y)
	_grid(b,grid)
	_detail(b,right)
	_footer(b,frame)

static func _categories(b,r:Rect2)->void:
	var n:int=b.Options.SECTIONS.size()
	var col:=r.size.x/n
	for i in n:
		var tab:=Rect2(r.position+Vector2.RIGHT*col*i,Vector2(col,r.size.y))
		var id:="tab:"+str(i)
		b.area(tab,id)
		var active:bool=i==b.section
		var hover:bool=b.hovered==id
		var ink:=S.DEEP if active else S.TEXT
		var rect:=tab.grow_individual(0.,0.,-3.,0.)
		b.draw_rect(rect,S.ACCENT if active else (S.RIM if hover else S.METAL))
		var label:String=b.Options.SECTIONS[i]
		var size:float=b.measure(label,25,b.strong)
		var p:=rect.get_center()-Vector2((size+44.)*.5,0.)
		F.mark(b,ICONS[i],p+Vector2(16.,0.),34.,ink)
		b.copy(p+Vector2(44.,0.),label,25,ink,b.strong)
		if hover:b.draw_rect(rect.grow(-2.),ink,false,2.)

static func _grid(b,box:Rect2)->void:
	var n:int=b.rows.size()
	var bindings:bool=b.section==5
	var header:=44. if bindings else 0.
	var available:=box.size.y-header
	b.capacity=maxi(8,floori(available/64.))
	var full:bool=n>b.capacity
	var h:=minf(93.,available/maxi(1,mini(n,b.capacity)))
	if full:h=available/b.capacity
	b._scroll()
	S.window(b,box)
	var width:=box.size.x-(50. if full else 0.)
	var grid:=Rect2(box.position+Vector2.DOWN*header,Vector2(width,available))
	if bindings:
		var p:=box.position+Vector2(24.,header*.5)
		b.copy(p,"ACTION",20,S.SECOND,b.SMALL)
		var right:=_controls(Rect2(box.position,Vector2(width,header)))
		for j in 2:
			var caption:="GAMEPAD" if j else "KEY / MOUSE"
			b.copy(right.position+right.size*Vector2(.25+j*.5,.5),caption,20,S.ACCENT if b.bind_pad==bool(j) else S.SECOND,b.SMALL,.5)
	for i in range(b.first,mini(n,b.first+b.capacity)):
		var cell:=Rect2(grid.position+Vector2.DOWN*h*(i-b.first),Vector2(width,h))
		_row(b,cell,b.rows[i],i)
	if full:b.scrollbar(Rect2(grid.end.x+3.,grid.position.y,47.,grid.size.y),b.first,b.capacity,n)

static func _controls(r:Rect2)->Rect2:
	var width:=r.size.x*.539
	return Rect2(r.end.x-width-12.,r.position.y,width,r.size.y)

static func _row(b,r:Rect2,k:String,i:int)->void:
	var active:bool=b.selected==i
	var bind:bool=b.section==5
	var allowed:bool=bind or b.prefs.allows(k)
	var text:=S.DEEP if active else (S.TEXT if allowed else S.MUTED)
	if active:
		b.draw_rect(r,S.FOCUS)
		b.draw_rect(Rect2(r.position,Vector2(7.,r.size.y)),S.STRIPE)
	else:S.rule(b,r.position,r.size.x,S.METAL)
	var ctrl:=_controls(r)
	var title:String=b.Inputs.ACTIONS[k][0] if bind else b.Options.LABELS.get(k,k)
	var p:=Vector2(r.position.x+23.,r.get_center().y)
	b.area(r,"row",i)
	S.fit(b,p,title,24,ctrl.position.x-p.x-12.,text,b.strong if active else b.typeface)
	if bind:
		_binding(b,ctrl,k,i)
	elif not allowed:
		F.mark(b,"lock",Vector2(ctrl.end.x-29.,p.y),30.,text)
		S.fit(b,Vector2(ctrl.end.x-65.,p.y),b.prefs.formatted(k),22,ctrl.size.x-80.,text,b.strong,1.)
	elif k=="preset":
		_presets(b,ctrl,i)
	elif k in b.Options.RANGES or k in b.Options.AUDIO_KEYS:
		_slider(b,ctrl,k,i,text)
	elif b.prefs.data[k] is bool:
		b.area(ctrl,"cycle",i)
		F.toggle(b,ctrl.grow_individual(0.,0.,-13.,0.),b.prefs.data[k],text)
	else:
		_arrows(b,ctrl,i,active,false)
		var field:=ctrl.grow_individual(-60.,0.,-60.,0.)
		b.area(field,"cycle",i)
		var hover:bool=b.hovered=="cycle" and b._pointed==i
		if hover:b.draw_rect(field.grow(-3.),text,false,2.)
		var pick:bool=b.offered(k).size()>2
		var mid:=field.get_center()
		if pick:
			mid.x-=11.
			b.chevron(Vector2(field.end.x-20.,mid.y),Vector2.DOWN,6.,text,2.2)
		S.fit(b,mid,b.prefs.formatted(k),23,field.size.x-(51. if pick else 12.),text,b.strong,.5)

static func _arrows(b,r:Rect2,i:int,active:bool,numeric:bool)->void:
	for side in 2:
		var id:="more" if side else "less"
		var hot:bool=b.hovered==id and b._pointed==i
		var target:=Rect2(r.position+Vector2.RIGHT*(r.size.x-60.)*side,Vector2(60.,r.size.y))
		b.area(target,id,i)
		if hot or active:
			b.draw_rect(target.grow(-6.),S.ACCENT if hot else S.KEY)
		var ink:=S.DEEP if hot else (S.TEXT if active else S.SECOND)
		if numeric:F.mark(b,id,target.get_center(),30.,ink)
		else:b.chevron(target.get_center(),Vector2.RIGHT*(1. if side else -1.),8.,ink,2.8)

static func _slider(b,r:Rect2,k:String,i:int,ink:Color)->void:
	var active:bool=b.selected==i
	_arrows(b,r,i,active,true)
	var track:=r.grow_individual(-70.,0.,-157.,0.)
	var axis:=Rect2(track.position.x,r.get_center().y-5.,track.size.x,10.)
	b.area(track,"range",i)
	b._sizes[k]=track
	var limits:Array=b.prefs.limits(k)
	var t:=inverse_lerp(float(limits[0]),float(limits[1]),float(b.prefs.data[k]))
	var selected:=S.STRIPE if active else S.SECOND
	b.draw_rect(axis,S.EDGE if active else S.KEY)
	if t>0.:b.draw_rect(Rect2(axis.position,Vector2(axis.size.x*t,axis.size.y)),selected)
	var knob:=Rect2(axis.position+Vector2(axis.size.x*t-8.,-12.),Vector2(16.,34.))
	b.draw_rect(knob,S.DEEP if active else S.SHELL)
	b.draw_rect(knob.grow_individual(-6.,-6.,-6.,-6.),S.EDGE if active else S.KEY)
	b.copy(Vector2(r.end.x-107.,r.get_center().y),b.prefs.formatted(k),22,ink,b.strong,.5)

static func _presets(b,r:Rect2,index:int)->void:
	for j in 4:
		var cell:=Rect2(r.position+Vector2.RIGHT*r.size.x*.25*j,Vector2(r.size.x*.25,r.size.y))
		var active:bool=b.prefs.data.preset==j
		var id:="preset:"+str(j)
		b.area(cell,id,index)
		var cap:=cell.grow_individual(-2.,-8.,-2.,-8.)
		var ink:=S.DEEP if active else S.TEXT
		b.draw_rect(cap,S.ACCENT if active else S.KEY)
		if b.hovered==id:b.draw_rect(cap.grow(-2.),ink,false,2.)
		S.fit(b,cap.get_center(),b.Options.NAMES[j],22,cap.size.x-12.,ink,b.strong,.5)

static func _binding(b,r:Rect2,k:String,index:int)->void:
	for j in 2:
		var pad:=j==1
		var id:="pad" if pad else "key"
		var cell:=Rect2(r.position+Vector2.RIGHT*r.size.x*.5*j,Vector2(r.size.x*.5,r.size.y))
		b.area(cell,id,index)
		var hot:bool=(b.selected==index and b.bind_pad==pad) or (b._pointed==index and b.hovered==id)
		var fixed:bool=k=="pause" or (pad and b.inputs.buttons[k]<0)
		var cap:=cell.grow_individual(-4.,-6.,-4.,-6.)
		var ink:=S.DEEP if hot else (S.MUTED if fixed else S.TEXT)
		var label:String=b.inputs.pad_name(k) if pad else b.inputs.key_name(k)
		b.draw_rect(cap,S.ACCENT if hot else S.METAL)
		if fixed:F.mark(b,"lock",Vector2(cap.end.x-23.,cap.get_center().y),21.,ink)
		S.fit(b,cap.get_center()-Vector2(8. if fixed else 0.,0.),label,22,cap.size.x-(46. if fixed else 12.),ink,b.strong,.5)

static func _footer(b,r:Rect2)->void:
	F.back(b,r)
	var descriptor:="Use for session" if b.prefs.preview or b.prefs.safe else "Apply settings"
	var apply:=F.right(r,289.)
	var defaults:=Rect2(apply.position-Vector2(234.,0.),Vector2(221.,apply.size.y))
	F.button(b,defaults,"Reset all","defaults",-1,false,"Y" if b.inputs.pad else "F1")
	F.button(b,apply,descriptor,"apply",-1,false,"X",true)
	var p:=Vector2(r.position.x+254.,r.end.y-F.FOOT*.5)
	p.x+=S.hint(b,p,"LB / RB" if b.inputs.pad else "Q / E","Category")
	if p.x<defaults.position.x-193.:
		S.hint(b,p,"D-pad" if b.inputs.pad else "← →","Change")

static func _detail(b,r:Rect2)->void:
	var prefs=b.prefs
	var key:String=b.rows[b.selected]
	var bind:bool=b.section==5
	var text:String=b.Inputs.ACTIONS[key][0] if bind else b.Options.LABELS.get(key,key)
	var available:bool=bind or prefs.allows(key)
	var margin:=22.
	var w:=r.size.x-2.*margin
	var p:=r.position+Vector2(margin,33.)
	b.draw_rect(r,S.METAL)
	var count:="%02d / %02d"%[b.selected+1,b.rows.size()]
	b.copy(p,count,20,S.SECOND,b.SMALL)
	if not available:b.copy(Vector2(r.end.x-margin,p.y),"UNAVAILABLE",20,S.LACK,b.SMALL,1.)
	elif prefs.changed():b.copy(Vector2(r.end.x-margin,p.y),"UNAPPLIED",20,S.LACK,b.SMALL,1.)
	p.y+=46.
	S.fit(b,p,text,30,w,S.TEXT,b.strong)
	p.y+=52.
	var body:=_explain(b,key)
	var warning:bool=b.modal.is_empty() and not b.message.is_empty()
	if warning:body=b.message
	p.y=b.paragraph(p,body,22,w,S.LACK if warning else S.SECOND,b.strong if warning else null,1.26)+13.
	var status:=Vector2(p.x,r.end.y-104.)
	var height:=status.y-p.y-16.
	if height>=119.:
		var instrument:=Rect2(p,Vector2(w,minf(273.,height)))
		instrument.position.y+=(height-instrument.size.y)*.5
		Instrument.draw(b,instrument,key)
	S.rule(b,status,w)
	var display:Vector2i=b.get_window().size
	b.copy(status+Vector2(0,29.),"CURRENT DISPLAY",19,S.SECOND,b.SMALL)
	var spec:="%d × %d    /    VSync %s"%[display.x,display.y,b.Options.CHOICES.v_sync[prefs.actual_sync]]
	S.fit(b,status+Vector2(0,66.),spec,22,w,S.TEXT,b.strong)

static func _explain(b,k:String)->String:
	var prefs=b.prefs
	if b.section==5:
		if k=="pause":return "Esc and Menu stay assigned to Pause so you can always return."
		if b.bind_pad and b.inputs.buttons[k]<0:return "This input uses a fixed stick direction or analogue trigger. Its keyboard binding can still change."
		return "Choose a key or gamepad button to reassign. If another action uses it, the two actions swap controls."
	if b.section==2:return "Changes are audible immediately. Set the level to zero to mute this channel."
	if not prefs.allows(k):
		if k=="screen":return "One monitor detected. Connect other displays before starting the game."
		if k=="resolution":return "Choose Windowed to set the window size. Use 3D resolution in Graphics to change rendering cost in fullscreen."
		if k=="caption_size":return "Enable Radio subtitles to adjust caption size."
		if k in ["contact","reflection","indirect","upscale","ao","sharpen","deband"] and not prefs.native:
			return "This setting requires the Forward+ renderer."
		if k=="antialias":return "FSR 2 already applies temporal antialiasing."
		if k=="sharpen":return "Choose FSR with 3D resolution below 100% to adjust sharpening."
	if k=="antialias" and prefs.renderer=="gl_compatibility":
		return "This OpenGL session supports MSAA. Choose Off to reduce video memory use."
	return b.Options.DESCRIPTIONS.get(k,"")

static func _picker(b)->void:
	b.areas.clear()
	b.draw_rect(Rect2(Vector2.ZERO,b.span),Color("03070bd5"))
	var k:String=b.rows[b.selected]
	var options:Array=b.offered(k)
	var current:int=options.find(b.prefs.formatted(k))
	var cols:int=b.picker_columns(options.size())
	var n:=ceili(options.size()/float(cols))
	var width:=maxf(738.,cols*318.+48.)
	var height:=F.HEADER+F.FOOT+42.+n*92.
	var frame:=F.plate(b,Vector2(width,height),b.Options.LABELS.get(k,k),ICONS[b.section])
	var cells:=F.body(frame)
	var size:=cells.size/Vector2(cols,n)
	for i in options.size():
		var origin:=cells.position+Vector2(i%cols,floori(i/float(cols)))*size
		var cell:=Rect2(origin,size)
		var rect:=cell.grow(-4.)
		var id:="pick:"+str(i)
		b.area(cell,id)
		var focus:bool=b.choice==i
		var ink:=S.DEEP if focus else S.TEXT
		b.draw_rect(rect,S.FOCUS if focus else S.KEY)
		if focus:b.draw_rect(Rect2(rect.position,Vector2(7.,rect.size.y)),S.STRIPE)
		if i==current:F.mark(b,"checkmark",Vector2(rect.position.x+29.,rect.get_center().y),32.,S.DARK_ACCENT if focus else S.ACCENT)
		if b.hovered==id:b.draw_rect(rect.grow(-2.),ink,false,2.5)
		S.fit(b,rect.get_center(),options[i],25,rect.size.x-92.,ink,b.strong,.5)
	F.button(b,F.left(frame,218.),"Cancel","cancel",-1,false,"B" if b.inputs.pad else "Esc")
	F.button(b,F.right(frame,246.),"Choose","choose",-1,false,"A" if b.inputs.pad else "Enter",true)

static func dialog(b)->void:
	match b.modal:
		"picker":_picker(b)
		"discard":
			F.confirm(b,"Discard changes?","Restore the previous settings and control assignments.","Discard","ok",b.choice)
		"defaults":
			F.confirm(b,"Restore all defaults?","Reset display, graphics, audio and controls. Apply to keep the defaults.","Reset all","ok",b.choice,"rotate")
		"video":
			var note:="The previous mode will return in %d seconds."%ceili(b.prefs.trial_remaining)
			F.confirm(b,"Keep this display mode?",note,"Keep display","ok",b.choice,"desk","Revert")
		"bind":
			b.areas.clear()
			b.draw_rect(Rect2(Vector2.ZERO,b.span),Color("03070bd5"))
			var r:=F.plate(b,Vector2(850.,353.),b.Inputs.ACTIONS[b.bound_to][0],"inputs")
			var text:="Press a gamepad button." if b.bind_pad else "Press a key or mouse button."
			var p:=r.position+Vector2(34.,F.HEADER+51.)
			b.copy(p,text,29,S.TEXT,b.strong)
			var device:String=b.inputs.pad_name(b.bound_to) if b.bind_pad else b.inputs.key_name(b.bound_to)
			b.copy(p+Vector2.DOWN*61.,"Current control    /    "+device,24,S.SECOND)
			F.button(b,F.left(r,233.),"Cancel","cancel",-1,false,"Menu" if b.bind_pad else "Esc")
