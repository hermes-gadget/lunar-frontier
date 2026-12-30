extends RefCounted
## A horizontal bank selects the instrument. Its diagnostics remain visible
## beside the controls at every scale, including during a slider drag.
const F:=preload("res://scripts/ui/front_style.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Instrument:=preload("res://scripts/ui/settings_gauges.gd")
const Binding:=preload("res://scripts/ui/binding_plate.gd")
const ICONS:=["desk","sun","signal","helmet","access","inputs"]
const DISABLED:=Color("596564")

static func settings(b)->void:
	b.draw_rect(Rect2(Vector2.ZERO,b.span),Color("03090dbe"))
	var frame:=F.frame(b,Vector2(1804.,1012.))
	b.draw_rect(frame,D.PAPER)
	_header(b,Rect2(frame.position,Vector2(frame.size.x,96.)))
	_categories(b,Rect2(frame.position+Vector2.DOWN*96.,Vector2(frame.size.x,78.)))
	var work:=frame.grow_individual(0.,-174.,0.,-102.)
	var width:=floorf(work.size.x*.643)
	var grid:=Rect2(work.position,Vector2(width,work.size.y))
	var panel:=work.grow_individual(-width,0.,0.,0.)
	b.draw_rect(panel,F.RECESS)
	_grid(b,grid.grow_individual(-26.,-18.,-24.,-11.))
	_detail(b,panel.grow_individual(-31.,-33.,-31.,-28.))
	_footer(b,Rect2(frame.position.x+27.,frame.end.y-85.,frame.size.x-55.,68.))

static func _section(b,index:int)->String:
	var name:String=b.Options.SECTIONS[index]
	return "Accessibility" if name=="Access" else "Gameplay" if name=="Play" else "Controls" if name=="Bindings" else name

static func _header(b,r:Rect2)->void:
	var prefs=b.prefs
	var display:Vector2i=b.get_window().size
	var renderer:="OpenGL" if prefs.renderer=="gl_compatibility" else ("Forward+" if prefs.native else "Mobile")
	var source:="Safe video" if prefs.safe else "Live session"
	var note:String="%s   %d × %d    /    %s    /    VSync %s"%[source,display.x,display.y,renderer,b.Options.CHOICES.v_sync[prefs.actual_sync]]
	if prefs.actual_hdr():note+="    /    HDR"
	if prefs.data.vrr and prefs.allows("vrr") and Engine.max_fps>0:note+="    /    %d fps"%Engine.max_fps
	var status:String=b.Options.NAMES[prefs.data.preset] if b.section<=1 else ""
	match b.section:
		2:
			var muted:=0
			for channel in b.Options.AUDIO_KEYS:
				if prefs.data[channel]==0:muted+=1
			note="Live mix    /    Master  %s"%prefs.formatted("Master")
			if muted:note+="    /    %d muted"%muted
		3:
			var input:="Gamepad" if b.inputs.pad else "Keyboard and mouse"
			note=input+"    /    Autosave   "+prefs.formatted("autosave")
		4:
			var caption:String=prefs.formatted("caption_size") if prefs.data.subtitles else "Off"
			note="Interface  %s    /    Captions  %s"%[prefs.formatted("ui_scale"),caption]
		5:
			var device:="Gamepad" if b.bind_pad else "Keyboard and mouse"
			note="%s    /    %d actions"%[device,b.rows.size()]
	var changed:bool=prefs.changed()
	if changed:status+="    /    Unapplied" if status!="" else "Unapplied"
	if status!="":note+="     /    "+status
	F.header(b,r,"settings","Settings",note,changed)

static func _categories(b,r:Rect2)->void:
	b.draw_rect(r,D.LIFT)
	var count:int=b.Options.SECTIONS.size()
	var pad:bool=b.inputs.pad
	var gutter:=67.
	var width:=(r.size.x-2.*gutter)/count
	var y:=r.get_center().y
	D.key(b,Vector2(r.position.x+(11. if pad else 18.),y),"LB" if pad else "Q",true)
	D.key(b,Vector2(r.end.x-(55. if pad else 48.),y),"RB" if pad else "E",true)
	for i in count:
		var tab:=Rect2(r.position+Vector2.RIGHT*(gutter+i*width),Vector2(width,r.size.y))
		var id:="tab:"+str(i)
		b.area(tab,id)
		var active:bool=i==b.section
		var hover:bool=b.hovered==id
		if active or hover:b.draw_rect(tab,D.PAPER if active else D.STEEL)
		if active:D.rule(b,tab.position,width,D.ORANGE,6.)
		var ink:=D.INK if active else D.LIGHT
		var label:=_section(b,i)
		var symbol:=width>=213.
		var shift:=22. if symbol else 0.
		var center:=tab.get_center().x
		if symbol:
			var begin:=maxf(tab.position.x+25.,center-.5*b.measure(label,26,b.strong)-23.)
			F.mark(b,ICONS[i],Vector2(begin,y),34.,ink)
		D.fit(b,Vector2(center+shift,y),label,26,width-shift*2.-16.,ink,b.strong,.5)

static func _detail(b,r:Rect2)->void:
	var key:String=b.rows[b.selected]
	var binding:bool=b.section==5
	var available:bool=not b.binding_fixed(key,b.bind_pad) if binding else b.prefs.allows(key)
	var label:String=b.Inputs.ACTIONS[key][0] if binding else b.Options.LABELS.get(key,key)
	var status:="%02d / %02d"%[b.selected+1,b.rows.size()] if available else ("Fixed" if binding else "Unavailable")
	var p:=r.position+Vector2.DOWN*16.
	var ink:=D.SILVER if available else F.SAFETY
	F.mark(b,ICONS[b.section] if available else "lock",p+Vector2.RIGHT*16.,34.,ink)
	b.copy(p+Vector2.RIGHT*45.,status,24,ink,b.strong)
	p.y+=63.
	D.fit(b,p,label,42,r.size.x,D.LIGHT,D.TITLE)
	p.y+=56.
	var text:=_explain(b,key)
	var warning:bool=b.modal.is_empty() and not b.message.is_empty()
	if warning:text=b.message
	p.y=b.paragraph(p,text,25,r.size.x,Color("ffcf8a") if warning else D.PAPER,null,1.29)+26.
	var gauge:=Rect2(p,Vector2(r.size.x,r.end.y-p.y))
	if binding and gauge.size.y>=120.:Binding.pair(b,gauge,key)
	elif gauge.size.y>=120.:Instrument.draw(b,gauge,key)

static func _grid(b,box:Rect2)->void:
	var n:int=b.rows.size()
	var bindings:bool=b.section==5
	var header:=44. if bindings else 0.
	var available:=box.size.y-header
	b.capacity=maxi(8,floori(available/67.))
	if n<=9 and available>n*55.:b.capacity=n
	b._scroll()
	var full:bool=n>b.capacity
	var h:=available/maxi(1,mini(n,b.capacity))
	var width:=box.size.x-(57. if full else 0.)
	var grid:=Rect2(box.position+Vector2.DOWN*header,Vector2(width,available))
	if bindings:
		var p:=box.position+Vector2(19.,header*.5)
		b.copy(p,"Action",22,D.NOTE,b.strong)
		var right:=_controls(Rect2(box.position,Vector2(width,header)))
		for j in 2:
			var caption:="Gamepad" if j else "Key / mouse"
			b.copy(right.position+right.size*Vector2(.25+j*.5,.5),caption,22,D.RED if b.bind_pad==bool(j) else D.NOTE,b.strong,.5)
	for i in range(b.first,mini(n,b.first+b.capacity)):
		var cell:=Rect2(grid.position+Vector2.DOWN*h*(i-b.first),Vector2(width,h))
		_row(b,cell,b.rows[i],i)
	D.rule(b,Vector2(grid.position.x,grid.end.y),width)
	if full:b.scrollbar(Rect2(grid.end.x+9.,grid.position.y,48.,grid.size.y),b.first,b.capacity,n)

static func _controls(r:Rect2)->Rect2:
	var width:=r.size.x*.566
	return Rect2(r.end.x-width-6.,r.position.y,width,r.size.y)

# The player can resize a window or launch with overrides. Keep the
# monitor readback separate from the preferred settings in the controls.
static func _target_label(b,k:String)->String:
	var prefs=b.prefs
	if prefs.data[k]!=prefs.previous.get(k,prefs.data[k]):return "Pending"
	var win:Window=b.get_window()
	match k:
		"hdr":
			return "SDR fallback" if prefs.data.hdr and not prefs.actual_hdr() else ""
		"resolution":
			if prefs.data.window!=0 or win.size==b.Options.SIZES[prefs.data.resolution]:return ""
		"window":
			if win.mode==b.Options.MODES[prefs.data.window]:return ""
		"v_sync":
			if prefs.actual_sync==prefs.data.v_sync:return ""
		"screen":
			if win.current_screen==prefs.data.screen:return ""
		_:return ""
	return "Target"

static func _row(b,r:Rect2,k:String,i:int)->void:
	var active:bool=b.selected==i
	var bind:bool=b.section==5
	var allowed:bool=bind or b.prefs.allows(k)
	var text:=D.INK if allowed else DISABLED
	if active:
		b.draw_rect(r,D.LIGHT)
		b.draw_rect(Rect2(r.position,Vector2(7.,r.size.y)),D.ORANGE)
	elif b._pointed==i:b.draw_rect(r,D.FAINT)
	D.rule(b,r.position,r.size.x)
	var ctrl:=_controls(r)
	var title:String=b.Inputs.ACTIONS[k][0] if bind else b.Options.LABELS.get(k,k)
	if b.section==0:
		var state:=_target_label(b,k)
		if state!="":title+="   /   "+state
	var p:=Vector2(r.position.x+19.,r.get_center().y)
	if k=="preset":
		# Short title leaves room for the five names at large UI scales.
		var space:float=ctrl.position.x-p.x-b.measure(title,25,b.strong)-30.
		ctrl=ctrl.grow_individual(maxf(0.,minf(580.-ctrl.size.x,space)),0.,0.,0.)
	b.area(r,"row",i)
	D.fit(b,p,title,25,ctrl.position.x-p.x-11.,text,b.strong if active else null)
	if bind:_binding(b,ctrl,k,i)
	elif not allowed:
		F.mark(b,"lock",Vector2(ctrl.end.x-27.,p.y),27.,text)
		# Unsupported effects retain their saved preferences. Do not imply
		# that a locked effect is running on the current renderer.
		var value:String=b.prefs.formatted(k)
		if b.section==1 and not b.prefs.native:value="Bilinear" if k=="upscale" else "Forward+ only"
		if k=="antialias":value="FSR 2"
		if k=="contact" and b.prefs.native:value="Sun shadows off"
		if k=="upscale" and b.prefs.native:value="Supersampling"
		if k=="sharpen" and b.prefs.native:value="Inactive"
		if k=="deband":value="Unavailable"
		if k=="vrr":value="VSync off" if b.prefs.data.v_sync!=1 else "Refresh unknown"
		if k=="hdr":value="SDR"
		if k=="paper":value="System"
		if k in ["flare","dynamic","shutter"]:value="Inactive"
		if k=="dlss":value="Unavailable"
		if k=="frame_gen":value="Unavailable"
		if k in ["trace_bounce","trace_reflection"]:value="Sun trace off" if b.prefs.allows("sun_trace") and not b.prefs.data.sun_trace else "Unavailable"
		if k=="sun_trace":value="Sun shadows off" if b.prefs.device.rays and not b.prefs.data.shadow else "Unavailable"
		if k in ["antialias","upscale"] and b.prefs.dlss_active():
			value="DLAA" if b.prefs.data.dlss==4 else "DLSS"
		D.fit(b,Vector2(ctrl.end.x-64.,p.y),value,23,ctrl.size.x-76.,text,b.strong,1.)
	elif k=="preset":_presets(b,ctrl,i)
	elif k in b.Options.RANGES or k in b.Options.AUDIO_KEYS:_slider(b,ctrl,k,i)
	elif b.prefs.data[k] is bool:_switch(b,ctrl,i,b.prefs.data[k])
	else:
		_arrows(b,ctrl,i,active,false)
		var field:=ctrl.grow_individual(-55.,0.,-55.,0.)
		b.area(field,"cycle",i)
		if b.hovered=="cycle" and b._pointed==i:b.draw_rect(field.grow(-6.),D.FAINT)
		var pick:bool=b.offered(k).size()>2
		var mid:=field.get_center()
		if pick:
			mid.x-=10.
			b.chevron(Vector2(field.end.x-21.,mid.y),Vector2.DOWN,6.,text,2.5)
		D.fit(b,mid,b.prefs.formatted(k),24,field.size.x-(53. if pick else 12.),text,b.strong,.5)

static func _switch(b,r:Rect2,i:int,on:bool)->void:
	var mid:=Vector2(r.end.x-58.,r.get_center().y)
	# Keep the row's full height, but only the label and rocker toggle it.
	var left:float=mid.x-73.-maxf(b.measure("On",24,b.strong),b.measure("Off",24,b.strong))
	b.area(Rect2(left,r.position.y,r.end.x-left,r.size.y),"cycle",i)
	var hot:bool=b.hovered=="cycle" and b._pointed==i
	F.toggle(b,mid,on,hot,b.pressed("cycle",i))

static func _arrows(b,r:Rect2,i:int,active:bool,numeric:bool)->void:
	for side in 2:
		var id:="more" if side else "less"
		var hot:bool=b.hovered==id and b._pointed==i
		var target:=Rect2(r.position+Vector2.RIGHT*(r.size.x-55.)*side,Vector2(55.,r.size.y))
		b.area(target,id,i)
		var center:=target.get_center()
		var down:bool=b.pressed(id,i)
		if hot or active or down:
			var h:=minf(47.,r.size.y-10.)
			b.draw_rect(Rect2(center-Vector2(23.,h*.5),Vector2(46.,h)),F.SAFETY if down else D.INK if hot else D.FAINT)
		var ink:=D.LIGHT if hot and not down else D.INK
		if numeric:F.mark(b,id,center,29.,ink)
		else:b.chevron(center,Vector2.RIGHT*(1. if side else -1.),8.,ink,2.8)

static func _slider(b,r:Rect2,k:String,i:int)->void:
	_arrows(b,r,i,b.selected==i,true)
	var track:=r.grow_individual(-65.,0.,-150.,0.)
	var axis:=Rect2(track.position.x,r.get_center().y-4.,track.size.x,8.)
	b.area(track,"range",i)
	b._sizes[k]=track
	var limits:Array=b.prefs.limits(k)
	var t:=clampf(inverse_lerp(float(limits[0]),float(limits[1]),float(b.prefs.data[k])),0.,1.)
	b.draw_rect(axis,D.RULE)
	if t>0.:b.draw_rect(Rect2(axis.position,Vector2(axis.size.x*t,axis.size.y)),D.ORANGE if b.selected==i else D.STEEL)
	var grip:=Rect2(axis.position+Vector2(axis.size.x*t-9.,-15.),Vector2(18.,38.))
	if b.hovered=="range" and b._pointed==i:b.draw_rect(grip.grow(3.),D.ORANGE,false,2.)
	b.draw_rect(grip,D.RED if b._drag==k else D.INK)
	b.draw_rect(grip.grow_individual(-7.,-7.,-7.,-7.),D.LIGHT)
	b.copy(Vector2(r.end.x-102.,r.get_center().y),b.prefs.formatted(k),28,D.INK,D.TITLE,.5)

static func _presets(b,r:Rect2,index:int)->void:
	# Use one type size for the entire bank. Distribute any free space
	# as equal padding, keeping the label and its hit target together.
	var px:=24
	var remaining:float
	while true:
		remaining=r.size.x
		for j:int in b.Options.PRESETS:
			remaining-=b.measure(b.Options.NAMES[j],px,b.strong)+14.
		if remaining>=0. or px<=19:break
		px-=1
	var x:=r.position.x
	for n in b.Options.PRESETS.size():
		var j:int=b.Options.PRESETS[n]
		var w:float=b.measure(b.Options.NAMES[j],px,b.strong)+14.+remaining/b.Options.PRESETS.size()
		var cell:=Rect2(x,r.position.y,w,r.size.y)
		x+=w
		var active:bool=b.prefs.data.preset==j
		var id:="preset:"+str(j)
		b.area(cell,id,index)
		var cap:=cell.grow_individual(-2.,-8.,-2.,-8.)
		var hot:bool=b.hovered==id
		var ink:=D.LIGHT if active or hot else D.INK
		if active or hot:b.draw_rect(cap,D.STEEL if hot else D.INK)
		elif j:b.draw_rect(Rect2(cap.position,Vector2(1.5,cap.size.y)),D.RULE)
		D.fit(b,cap.get_center(),b.Options.NAMES[j],px,cap.size.x-10.,ink,b.strong,.5)

static func _binding(b,r:Rect2,k:String,index:int)->void:
	for j in 2:
		var pad:=j==1
		var id:="pad" if pad else "key"
		var cell:=Rect2(r.position+Vector2.RIGHT*r.size.x*.5*j,Vector2(r.size.x*.5,r.size.y))
		b.area(cell,id,index)
		var hot:bool=b.selected==index and b.bind_pad==pad
		var hover:bool=b._pointed==index and b.hovered==id
		var fixed:bool=b.binding_fixed(k,pad)
		var cap:=cell.grow_individual(-4.,-5.,-4.,-5.)
		var ink:=D.LIGHT if hot else DISABLED if fixed else D.INK
		var label:String=b.inputs.pad_name(k) if pad else b.inputs.key_name(k)
		if hot:b.draw_rect(cap,D.INK)
		elif j:b.draw_rect(Rect2(cell.position,Vector2(1.,r.size.y)),D.RULE)
		if hover:b.draw_rect(cap,D.ORANGE,false,2.5)
		if fixed:F.mark(b,"lock",Vector2(cap.end.x-19.,cap.get_center().y),22.,ink)
		D.fit(b,cap.get_center()-Vector2(10. if fixed else 0.,0.),label,23,cap.size.x-(48. if fixed else 12.),ink,b.strong,.5)

static func _footer(b,r:Rect2)->void:
	var descriptor:="Use for session" if b.prefs.preview or b.prefs.safe else "Apply settings"
	var binding:bool=b.section==5
	var width:=minf(r.size.x*.4,258. if binding else 288.)
	var apply:=Rect2(r.end.x-width,r.position.y,width,r.size.y)
	var span:=178. if binding else 205.
	var reset:=Rect2(apply.position-Vector2(span+12.,0.),Vector2(span,r.size.y))
	D.button(b,reset,"defaults","Reset all","Y" if b.inputs.pad else "F1")
	b.area(apply,"apply")
	F.primary(b,apply,descriptor,"apply","X")
	var p:=Vector2(r.position.x,r.get_center().y)
	var name:String=b.rows[b.selected]
	var key:="D-pad ←→" if b.inputs.pad else "←  →"
	var label:="Adjust"
	if binding:
		p.x+=D.key(b,p,key)+9.
		b.copy(p,"Device",22,D.NOTE)
		p.x+=b.measure("Device",22)+19.
		if b.binding_fixed(name,b.bind_pad):
			F.mark(b,"lock",p+Vector2.RIGHT*13.,26.,D.NOTE)
			p.x+=34.
			key=""
			label="Fixed"
		else:
			key="A" if b.inputs.pad else "Enter"
			label="Bind"
	elif not b.prefs.allows(name):
		F.mark(b,"lock",p+Vector2.RIGHT*14.,27.,D.NOTE)
		p.x+=37.
		key=""
		label="Read only"
	elif name!="preset" and b.offered(name).size()>2:
		key="A" if b.inputs.pad else "Enter"
		label="Choose"
	if key!="":p.x+=D.key(b,p,key)+12.
	D.fit(b,p,label,22,reset.position.x-p.x-8.,D.NOTE)

static func _explain(b,k:String)->String:
	var prefs=b.prefs
	if b.section==5:return Binding.explain(k,b.bind_pad)
	if b.section==2:return "Changes are audible immediately. Set the level to zero to mute this channel."
	if k=="scale":
		var area:=roundi(prefs.render_scale()**2*100.)
		if prefs.dlss_active():return "DLSS sets 3D resolution. Turn it off to resume manual scaling."
		return "3D renders about %d%% of the full pixel count. Text stays sharp."%area
	if not prefs.allows(k):
		if k=="dlss":return "Requires an RTX GPU, Forward+ and a build with NVIDIA Streamline. Saved preferences return when supported."
		if k=="frame_gen":
			if prefs.dlss_active():
				var tip:="DLSS frame generation requires Reflex and a compatible RTX GPU."
				if prefs.device.motion and not b.Options.Device.motion_failed:tip+=" Turn off DLSS to use Motion 2× on Vulkan."
				return tip
			if not b.Options.Device.MOTION_VALIDATED:return "Motion 2× is unavailable in this build. Normal rendering is active."
			if prefs.data.hdr and prefs.hdr_driver():return "Turn off the HDR display request before enabling Motion 2×."
			if b.Options.Device.motion_failed:return "The motion pass failed. Normal rendering is active for this session."
			return "Motion 2× requires Forward+ with Vulkan motion and depth buffers."
		if k in ["trace_bounce","trace_reflection"]:return "Requires ray-traced sunlight and compatible Vulkan hardware."
		if k=="sun_trace":
			if b.Options.Device.rays_failed:return "Ray tracing could not start. Standard Sun shadows are active for this session."
			if prefs.device.rays:return "Enable Sun shadows first. Shadow maps cover the distant landscape."
			return "Requires Forward+ and a Vulkan ray tracing pipeline. Standard Sun shadows remain available."
		if k in ["upscale","antialias","sharpen"] and prefs.dlss_active():
			return "DLSS handles reconstruction and antialiasing. Turn it off to resume your saved filters."
		if k=="hdr":return "Requires an HDR screen enabled in the OS and supported driver. Linux requires Wayland. This session uses SDR."
		if k=="paper":
			if OS.get_name()!="Windows":return "Your operating system sets HDR reference white."
			return "Enable HDR on a supported display to adjust reference white."
		if k=="vrr":return "Choose VSync On with a known display refresh rate. Enable variable refresh on your monitor and driver."
		if k=="dynamic":return "Use Forward+ and a 3D resolution above 50% through 100%. Turn off DLSS and frame generation first."
		if k=="shutter":return "Requires Vulkan Forward+ with frame generation off."
		if k=="flare":return "Turn on Light pulses in Access to allow lens flare."
		if k=="contact" and prefs.native:return "Enable Sun shadows to add contact detail."
		if k=="screen":return "One monitor detected. Connect other displays before starting the game."
		if k=="resolution":return "Choose Windowed to set the window size. Use 3D resolution in Graphics to change rendering cost in fullscreen."
		if k=="caption_size":return "Enable Radio subtitles to adjust caption size."
		if b.section==1 and not prefs.native:return b.Options.DESCRIPTIONS.get(k,"")
		if k=="antialias":return "FSR 2 already applies temporal antialiasing."
		if k=="upscale":return "Set 3D resolution to 100% or below to choose an upscaler."
		if k=="sharpen":return "Choose FSR below 100%, or FSR 2 at native resolution, to adjust sharpening."
	if k=="frame_gen" and prefs.dlss_active():
		return "NVIDIA DLSS Frame Generation with Reflex. Generated frames do not increase simulation speed or the rendered frame counter."
	if k=="antialias" and prefs.renderer=="gl_compatibility":
		return "This OpenGL session supports MSAA. Choose Off to reduce video memory use."
	if k=="shadow" and not prefs.native:
		return "Change directional shadow range and resolution. This renderer uses up to a 4096-pixel atlas."
	if k=="ao" and prefs.renderer=="gl_compatibility":
		return "OpenGL uses a simpler effect to shade narrow gaps around equipment and terrain."
	return b.Options.DESCRIPTIONS.get(k,"")

static func _picker(b)->void:
	var k:String=b.rows[b.selected]
	var options:Array=b.offered(k)
	var current:int=options.find(b.prefs.formatted(k))
	var cols:int=b.picker_columns(options.size())
	var n:=ceili(options.size()/float(cols))
	var palette:=k=="color_mode"
	var width:=910. if palette else maxf(717.,cols*346.+76.)
	var inner:=F.notice(b,b.Options.LABELS.get(k,k),ICONS[b.section],Vector2(width,259.+n*79.))
	var cells:=inner.grow_individual(0.,0.,0.,-92.)
	var size:=cells.size/Vector2(cols,n)
	for i in options.size():
		var origin:=cells.position+Vector2(i%cols,floori(i/float(cols)))*size
		var cell:=Rect2(origin,size)
		var id:="pick:"+str(i)
		b.area(cell,id)
		var focus:bool=b.choice==i
		var ink:=D.LIGHT if focus else D.INK
		D.rule(b,origin,size.x,D.RULE)
		if focus or b.hovered==id:b.draw_rect(cell.grow(-1.),D.INK if focus else D.FAINT)
		if i==current:F.mark(b,"checkmark",Vector2(origin.x+30.,cell.get_center().y),31.,D.MINT if focus else D.GREEN)
		if b.hovered==id:b.draw_rect(Rect2(origin,Vector2(6.,size.y)),D.ORANGE)
		if palette:
			var sample:=Rect2(cell.end.x-380.,origin.y+1.,380.,size.y-2.)
			b.draw_rect(sample,F.S.DEEP)
			Instrument.status(b,sample,i)
			D.fit(b,Vector2(origin.x+64.,cell.get_center().y),options[i],26,size.x-455.,ink,b.strong)
		else:D.fit(b,cell.get_center(),options[i],26,size.x-92.,ink,b.strong,.5)
	var foot:=inner.end.y-64.
	D.button(b,Rect2(inner.position.x,foot,218.,64.),"cancel","Cancel","B" if b.inputs.pad else "Esc")
	D.button(b,Rect2(inner.end.x-246.,foot,246.,64.),"choose","Choose","A" if b.inputs.pad else "Enter",true)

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
			var title:String=b.Inputs.ACTIONS[b.bound_to][0]
			if b.bind_pad and b.bound_to=="right":title="Inventory and rotate right"
			if b.bind_pad and b.bound_to=="left":title="Quick Build and rotate left"
			var inner:=F.notice(b,title,"inputs",Vector2(950.,408.))
			var text:="Press a gamepad button." if b.bind_pad else "Press a key or mouse button."
			var p:=inner.position+Vector2.DOWN*23.
			var space:=inner.size.x-264.
			D.fit(b,p,text,28,space,D.INK,b.strong)
			var device:String=b.inputs.pad_name(b.bound_to) if b.bind_pad else b.inputs.key_name(b.bound_to)
			D.fit(b,p+Vector2.DOWN*48.,"Current control    /    "+device,24,space,D.NOTE)
			D.fit(b,p+Vector2.DOWN*91.,"If the control is in use, the two actions swap.",23,space,D.NOTE)
			var plate:=Rect2(inner.end.x-247.,inner.position.y+17.,240.,161.)
			Binding.paint(b,plate,b.bound_to,b.bind_pad)
			D.button(b,Rect2(inner.position.x,inner.end.y-65.,254.,65.),"cancel","Cancel","Menu" if b.bind_pad else "Esc",true)
