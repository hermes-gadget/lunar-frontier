extends RefCounted
## Read the pending values directly. These diagrams predict field of view,
## pixel scale, levels and subtitle size without applying a new display mode.
const F:=preload("res://scripts/ui/front_style.gd")
const S:=F.S
const D:=F.D
const POLAR:=preload("res://assets/identity/inspection_freight.webp")

static func draw(b,r:Rect2,key:String)->void:
	match b.section:
		0:_monitor(b,r,key)
		1:_graphics(b,r,key)
		2:_faders(b,r)
		3:_stick(b,r)
		4:_captions(b,r)

static func _monitor(b,r:Rect2,k:String)->void:
	var mid:=r.get_center()
	var prefs=b.prefs
	if k=="fov":
		var fov:float=prefs.data.fov
		var a:=deg_to_rad(fov*.5)
		var origin:=Vector2(mid.x,r.end.y-48.)
		var radius:=minf(r.size.y-66.,r.size.x*.45)
		for i in [-1.,1.]:
			b.line(origin,origin+Vector2.UP.rotated(a*i)*radius,S.SECOND,2.)
		b.draw_arc(origin,radius,1.5*PI-a,1.5*PI+a,52,S.ACCENT,4.,true)
		b.draw_circle(origin,6.,S.SHELL)
		b.copy(origin+Vector2(0.,23.),"%d°"%roundi(fov),21,S.SHELL,b.strong,.5)
		return
	var display:Vector2i=b.get_window().size
	if prefs.data.window==0:display=b.Options.SIZES[prefs.data.resolution]
	var size:=Vector2(display)
	size*=minf((r.size.x-44.)/size.x,(r.size.y-52.)/size.y)
	var screen:=Rect2(mid-size*.5-Vector2.DOWN*10.,size)
	b.draw_rect(screen.grow(7.),D.SILVER)
	b.draw_rect(screen.grow(5.),D.INK)
	F.photo(b,screen,POLAR)
	b.fade(screen,Color("050d1700"),Color("050d17da"),true)
	b.draw_rect(Rect2(Vector2(mid.x-6.,screen.end.y+4.),Vector2(12.,14.)),S.RIM)
	b.draw_rect(Rect2(Vector2(mid.x-37.,screen.end.y+16.),Vector2(74.,4.)),S.SECOND)
	var pixels:="%d × %d"%[display.x,display.y]
	var base:=Vector2(mid.x,screen.end.y-21.)
	D.fit(b,base,pixels,26,size.x-8.,D.LIGHT,D.TITLE,.5)

static func _graphics(b,r:Rect2,key:String)->void:
	var mid:=r.get_center()
	if not b.prefs.native and not b.prefs.allows(key):
		# This limit comes from the renderer, not the quality preset.
		var current:="OpenGL" if b.prefs.renderer=="gl_compatibility" else "Mobile"
		F.mark(b,"lock",mid,39.,S.SECOND)
		for i in 2:
			var p:=mid+Vector2(r.size.x*(-.265 if i==0 else .265),-21.)
			b.copy(p,"Current" if i==0 else "Requires",21,S.SECOND,null,.5)
			b.copy(p+Vector2.DOWN*42.,current if i==0 else "Forward+",33,S.SHELL,D.TITLE,.5)
		return
	# Compare the proposed scene buffer and the full-size interface at
	# the same physical scale. The aspect ratio follows the actual window.
	var display:Vector2i=b.get_window().size
	if b.prefs.video_dirty() and b.prefs.data.window==0:display=b.Options.SIZES[b.prefs.data.resolution]
	var ratio:float=b.prefs.render_scale()
	var frame:=Vector2(display)
	var fit:=minf((r.size.y-45.)/frame.y,(r.size.x*.5-44.)/frame.x)/maxf(1.,ratio)
	mid.y-=20.
	for i in 2:
		var mult:=ratio if i==0 else 1.
		var p:=mid+Vector2.RIGHT*r.size.x*(-.265 if i==0 else .265)
		var size:=frame*fit*mult
		var face:=Rect2(p-size*.5,size)
		var ink:=S.ACCENT if i==0 else S.SHELL
		b.draw_rect(face.grow(2.5),ink)
		F.photo(b,face,POLAR)
		var label:="3D" if i==0 else "UI"
		var reading:="%s  %d × %d"%[label,roundi(frame.x*mult),roundi(frame.y*mult)]
		S.fit(b,Vector2(p.x,r.end.y-15.),reading,21,r.size.x*.47,ink,b.strong,.5)
	F.mark(b,"forward",mid,31.,S.SECOND)

static func _faders(b,r:Rect2)->void:
	var mix:Array=b.Options.AUDIO_KEYS
	var body:=r.grow_individual(-16.,-18.,-16.,-41.)
	var width:=body.size.x/mix.size()
	var icons:=["signal","earth","desk","helmet","vehicles","production","mast"]
	for i in mix.size():
		var x:=body.position.x+(i+.5)*width
		var val:float=b.prefs.data[mix[i]]*.01
		var ink:=S.ACCENT if i==b.selected else S.SECOND
		for j in 10:
			var p:=Vector2(x-width*.29,body.end.y-(j+1)*body.size.y*.1)
			var cell:=Rect2(p,Vector2(width*.58,body.size.y*.1-2.))
			b.draw_rect(cell,S.KEY)
			var fill:=clampf(val*10.-j,0.,1.)
			if fill>0.:b.draw_rect(cell.grow_individual(0.,-cell.size.y*(1.-fill),0.,0.),ink)
		F.mark(b,icons[i],Vector2(x,r.end.y-21.),25.,ink)

static func _stick(b,r:Rect2)->void:
	var mid:=r.get_center()-Vector2(0.,18.)
	var size:=(r.size.y-58.)*.5
	var fraction:float=b.prefs.data.deadzone*.01
	b.draw_circle(mid,size,S.METAL,true,-1.,true)
	b.draw_circle(mid,size,S.SECOND,false,2.,true)
	for i in 16:
		var a:=Vector2.UP.rotated(TAU*i/16.)
		b.line(mid+a*(size-9.),mid+a*size,S.SECOND,1.5)
	b.draw_circle(mid,size*fraction,S.ACCENT,true,-1.,true)
	b.draw_circle(mid,2.,S.DEEP)
	var text:="Stick dead zone   /   %d%%"%int(b.prefs.data.deadzone)
	S.fit(b,Vector2(mid.x,r.end.y-23.),text,21,r.size.x-12.,S.TEXT,b.strong,.5)

static func status(b,r:Rect2,mode:int)->void:
	var ok:Color=[S.READY,Color("6cc5ff"),Color("a8f6c1")][mode]
	var warn:Color=[Color("ff8549"),Color("ffc45c"),Color("dcacff")][mode]
	var p:=r.get_center()-Vector2(r.size.x*.25+45.,0.)
	F.mark(b,"checkmark",p,29.,ok)
	b.copy(p+Vector2.RIGHT*24.,"Online",22,ok,b.strong)
	p.x+=r.size.x*.5
	F.mark(b,"warning",p,29.,warn)
	b.copy(p+Vector2.RIGHT*24.,"Low air",22,warn,b.strong)

static func _captions(b,r:Rect2)->void:
	var data:Dictionary=b.prefs.data
	F.photo(b,r,POLAR)
	var shade:=Color("10181d") if data.contrast else Color("10181de8")
	var hud:=Rect2(r.position+Vector2(16.,8.),Vector2(r.size.x-32.,clampf(r.size.y*.31,41.,54.)))
	S.paint(b,hud,shade,11.)
	status(b,hud,data.color_mode)
	var label:="Airlock ready." if data.subtitles else "Subtitles off"
	var px:=roundi(21.*data.caption_size*.01) if data.subtitles else 21
	var size:=Vector2(b.measure(label,px)+44.,px*1.22+16.)
	var caption:=Rect2(r.end-Vector2((r.size.x+size.x)*.5,size.y+8.),size)
	S.paint(b,caption,Color("010306") if data.contrast else b.DARK,8.)
	b.copy(caption.get_center(),label,px,b.PAPER if data.subtitles else S.MUTED,null,.5)
