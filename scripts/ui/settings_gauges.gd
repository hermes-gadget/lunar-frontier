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
		1:_pixels(b,r)
		2:_faders(b,r)
		3:_stick(b,r)
		4:_captions(b,r)
		5:_binding(b,r,key)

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

static func _pixels(b,r:Rect2)->void:
	var value:int=b.prefs.data.scale
	var ratio:=value*.01
	var size:=minf((r.size.y-66.)/maxf(1.,ratio),(r.size.x-80.)/(1.+ratio))
	var p:=r.get_center()+Vector2(size*(ratio-1.)*.5,-17.)
	var a:=p-Vector2(size*ratio*.5+25.,0.)
	var z:=p+Vector2(size*.5+25.,0.)
	for i in 2:
		var side:=size*(value*.01 if i==0 else 1.)
		var rect:=Rect2((a if i==0 else z)-Vector2.ONE*side*.5,Vector2.ONE*side)
		b.draw_rect(rect,S.METAL)
		var ink:=S.ACCENT if i==0 else S.SHELL
		for j in 9:
			var x:=side*j/8.
			var colour:=ink if j in [0,8] else Color(ink,.42)
			b.line(rect.position+Vector2(x,0.),rect.position+Vector2(x,side),colour,1.6)
			b.line(rect.position+Vector2(0.,x),rect.position+Vector2(side,x),colour,1.6)
	F.mark(b,"forward",p,29.,S.SECOND)
	var pct:=roundi(value*value*.01)
	S.fit(b,Vector2(p.x,r.end.y-23.),"%d%% scale   /   %d%% pixels"%[value,pct],20,r.size.x-20.,S.SECOND,b.strong,.5)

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

static func _captions(b,r:Rect2)->void:
	var data:Dictionary=b.prefs.data
	var ok:Color=[S.READY,Color("6cc5ff"),Color("a8f6c1")][data.color_mode]
	var warn:Color=[Color("ff8549"),Color("ffc45c"),Color("dcacff")][data.color_mode]
	var p:=r.position+Vector2(20.,30.)
	if data.contrast:b.draw_rect(r.grow(-2.),Color.BLACK)
	F.mark(b,"checkmark",p+Vector2(13.,0.),28.,ok)
	b.copy(p+Vector2(38.,0.),"Online",21,ok,b.strong)
	p.x=r.end.x-141.
	F.mark(b,"warning",p+Vector2(13.,0.),28.,warn)
	b.copy(p+Vector2(38.,0.),"Low air",21,warn,b.strong)
	var label:="Airlock ready." if data.subtitles else "Subtitles off"
	var px:=roundi(26.*data.caption_size*.01) if data.subtitles else 22
	var mid:=Vector2(r.get_center().x,r.get_center().y+20.)
	S.fit(b,mid,label,px,r.size.x-16.,S.SHELL if data.subtitles else S.MUTED,b.strong,.5)

static func _binding(b,r:Rect2,k:String)->void:
	for i in 2:
		var centre:=r.position+r.size*Vector2(.25+i*.5,.5)
		var hot:bool=b.bind_pad==bool(i)
		var cap:=Rect2(centre-Vector2(r.size.x*.208,39.),Vector2(r.size.x*.416,62.))
		var label:String=b.inputs.pad_name(k) if i else b.inputs.key_name(k)
		b.draw_rect(cap,S.SHELL if hot else S.KEY)
		b.draw_rect(Rect2(cap.position.x,cap.end.y-5.,cap.size.x,5.),S.EDGE if hot else S.RIM)
		S.fit(b,cap.get_center()-Vector2(0,2.),label,27,cap.size.x-13.,S.DEEP if hot else S.TEXT,b.strong,.5)
		b.copy(centre+Vector2.DOWN*42.,"Gamepad" if i else "Key / Mouse",19,S.SECOND,null,.5)
