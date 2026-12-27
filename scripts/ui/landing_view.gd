extends RefCounted
## The title and pause pages sit directly over the game. Keep the right side
## free for the terrain and leave room for a six-item menu on a resumed save.
const F:=preload("res://scripts/ui/front_style.gd")
const WORDMARK:=preload("res://assets/identity/expedition.svg")
const Programme:=preload("res://scripts/frontier/ui/programme_view.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Section:=preload("res://scripts/ui/landing_section.gd")

static func home(b)->void:
	var pause:bool=b.page=="pause"
	var latest:bool=not pause and not b.recent.is_empty()
	var w:float=b.span.x
	var h:float=b.span.y
	var x:=clampf(w*.069,89.,204.)
	if not b.reduction:x-=11.*(1.-smoothstep(0.,.24,b.page_time))
	var logo_w:=minf(701.,minf(w*.348,h*.627))
	var logo_h:=logo_w*215./774.
	var row:=clampf(h*(.063 if pause else .068),58.,78.)
	var width:=clampf(logo_w*.80,420.,557.)
	var bottom:=h-clampf(h*.072,59.,93.)
	var extra:=38. if latest else 0.
	var count:int=b._tabs.size()
	var top:=minf(h*(.406 if pause else .435),bottom-65.-row*count-extra)
	# The command column sits in the shadow of the ridge. Preserve the
	# photograph's highlights on the airlock, wheels and near-side terrain.
	var edge:=x+width*.54
	var end:=minf(w*.67,x+maxf(width,logo_w)*1.34)
	b.fade(Rect2(0.,0.,edge,h),Color("02070af4"),Color("071014c4"))
	b.fade(Rect2(edge,0.,end-edge,h),Color("071014c4"),Color("07101400"))
	b.veil(Rect2(0.,h*.18,end,h*.82),Vector2.DOWN,.65)
	if pause:
		b.fade(Rect2(0.,0.,w,h*.25),Color("04080cf2"),Color("04080c00"),true)
		b.fade(Rect2(0.,h*.63,w,h*.37),Color("04080c00"),Color("04080cef"),true)
		var origin:=Vector2(x,top-minf(h*.166,197.))
		b.badge(origin+Vector2.RIGHT*43.,43.,D.LIGHT,D.ORANGE)
		b.copy(origin+Vector2.RIGHT*112.,"Paused",84,D.LIGHT,D.TITLE)
		D.fit(b,origin+Vector2.DOWN*92.,b.readout,26,width,D.PAPER,b.strong)
	else:
		var y:=maxf(43.,top-logo_h-clampf(h*.109,72.,136.))
		# Ultrawide cropping lifts the illuminated ridge behind the wordmark.
		if w>1.94*h:b.veil(Rect2(0.,0.,end*1.34,h*.85),Vector2.ZERO,.37)
		b.draw_texture_rect(WORDMARK,Rect2(x,y,logo_w,logo_h),false)
	var labels:Dictionary=b.PAUSE if pause else b.FRONT
	for i in count:
		var id:String=b._tabs[i]
		var detail:bool=latest and i==0
		var area:=Rect2(x-53.,top,width+53.,row+(extra if detail else 0.))
		var active:bool=b._confirm_type.is_empty() and b.selected==i
		_command(b,area,id,labels[id],i,active,detail)
		top=area.end.y
	var key:=("B" if b.inputs.pad else "Esc") if pause else ("A" if b.inputs.pad else "Enter")
	var cap:=D.key(b,Vector2(x,bottom),key,true)
	b.copy(Vector2(x+cap+12.,bottom),"Resume" if pause else "Select",22,D.PAPER,b.strong)
	if not pause:b.copy(Vector2(x+minf(width,389.),bottom),"v"+b.build_version,21,D.SILVER,b.strong,1.)

static func _command(b,r:Rect2,id:String,label:String,i:int,active:bool,detail:bool)->void:
	# The marker, caption and save metadata all belong to one large target.
	b.area(r,id,i)
	var at:=Vector2(r.position.x+53.,r.get_center().y-(19. if detail else 0.))
	if active:
		var points:=PackedVector2Array()
		for p in [Vector2(-47.,-14.),Vector2(-17.,0.),Vector2(-47.,14.),Vector2(-40.,0.)]:points.append(at+p)
		b.draw_colored_polygon(points,D.ORANGE)
	D.fit(b,at,label,52 if active else 43,r.size.x-60.,D.LIGHT if active else Color("c2cccd"),D.TITLE)
	if detail:
		var slot:Dictionary=b.recent
		var text:String=slot.sector+"    /    "+("Backup" if slot.backup else b.Archive.duration(slot.seconds))
		D.fit(b,at+Vector2.DOWN*42.,text,23,r.size.x-60.,D.PAPER if active else D.SILVER,b.strong)

static func ask(b)->void:
	var action:String=b._confirm_type
	if action in ["save","load"]:
		_checkpoint(b,b._entries[b._before_dialog],action=="save")
		return
	var desc:Array=b.CONFIRM[action]
	var body:String=desc[1]
	var heading:String=desc[0]
	if action=="quit" and b.parent_page=="title":body="Close the game and return to the desktop."
	F.confirm(b,heading,body,desc[2],"yes",b.selected,"clinic" if action=="rescue" else "warning")

static func slot_action(b,slot:Dictionary,saving:bool)->String:
	var name:String=b.Archive.NAMES[slot.key]
	if saving:return ("Overwrite " if slot.exists else "Save to ")+name
	return "Load "+name+(" backup" if slot.backup else "")

# Put both colony clocks beside the decision. A save in a different district
# or era is hard to distinguish when the list is dimmed behind a prompt.
static func _checkpoint(b,slot:Dictionary,saving:bool)->void:
	var title:=slot_action(b,slot,saving)+"?"
	var inner:=F.notice(b,title,"deposit" if saving else "withdraw",Vector2(1010.,541.))
	var p:=inner.position
	var width:=inner.size.x
	var live:=p+Vector2(0.,35.)
	F.mark(b,"pause",live+Vector2.RIGHT*58.,42.,D.NOTE)
	b.copy(live+Vector2.RIGHT*136.,"Current colony",31,D.INK,D.TITLE)
	D.fit(b,Vector2(inner.end.x-12.,live.y),b.readout,26,width-369.,D.INK,b.strong,1.)
	D.rule(b,p+Vector2.DOWN*83.,width)
	var at:=p+Vector2(58.,155.)
	var label:=at+Vector2(78.,-23.)
	var heading:="In this slot"
	var note:="Unsaved changes in your current colony will be lost."
	if saving:note="The previous save is kept as a fallback if the new file is unreadable."
	if slot.valid:
		var era:=Programme.Career.ERAS.find(slot.order)
		if era>=0:Programme.patch(b,Rect2(at-Vector2.ONE*55.,Vector2.ONE*110.),era,false)
		else:F.mark(b,"moon",at,74.,D.INK)
		if slot.backup:
			heading="Backup"
			if saving:note="Only a backup is readable. Choose an empty slot to keep this copy."
		var summary:String=slot.sector+"   /   "+b.Archive.duration(slot.seconds)
		D.fit(b,Vector2(inner.end.x-12.,label.y),summary,26,width-369.,D.INK,b.strong,1.)
		var sub:=label+Vector2.DOWN*47.
		var mode:="Sandbox" if slot.creative else "Campaign"
		D.fit(b,sub,mode+"   /   "+slot.order,23,width-438.,D.NOTE)
		b.copy(Vector2(inner.end.x-12.,sub.y),slot.date,23,D.NOTE,null,1.)
	else:
		F.mark(b,"warning",at,58.,D.RED)
		heading="Unreadable file"
		b.copy(label+Vector2.DOWN*47.,"No readable checkpoint",23,D.RED)
		note="Choose an empty slot if you want to keep the existing file."
	b.copy(label,heading,31,D.INK,D.TITLE)
	D.rule(b,p+Vector2.DOWN*226.,width)
	D.fit(b,p+Vector2.DOWN*266.,note,24,width,D.NOTE)
	F.answers(b,inner,"Cancel","Overwrite" if saving else "Load backup" if slot.backup else "Load game","yes",b.selected,true)

static func credits(b)->void:
	var pages:=F.spread(b,Vector2(1450.,820.),.32)
	var left:Rect2=pages[0]
	var sheet:Rect2=pages[1]
	var half:=left.get_center()
	var width:=left.size.x*.93
	var extent:=Vector2(width,width*215./774.)
	b.badge(half-Vector2.DOWN*92.,width*.29,D.PAPER,D.ORANGE)
	b.draw_texture_rect(WORDMARK,Rect2(half+Vector2(-extent.x*.5,94.),extent),false)
	D.heading(b,sheet,"Lunar Frontier","Credits","v"+b.build_version)
	var rows:=[
		["Direction","Lunar Frontier"],
		["Design and engineering","Codex   /   Godot 4.8   /   Jolt Physics"],
		["Art and type","Original mission hardware and surfaces   /   Blender"],
		["Audio","Rook Highlands and original foley   /   Sound"]]
	var y:=sheet.position.y+169.
	var height:=(sheet.size.y-246.)/rows.size()
	for row in rows:
		b.copy(Vector2(sheet.position.x,y),row[0],32,D.INK,D.TITLE)
		D.fit(b,Vector2(sheet.position.x,y+44.),row[1],24,sheet.size.x,D.NOTE)
		y+=height
	D.rule(b,Vector2(sheet.position.x,sheet.end.y-59.),sheet.size.x)
	b.copy(Vector2(sheet.position.x,sheet.end.y-21.),"Licences are included with the game.",22,D.NOTE)

static func loading(b)->void:
	b.draw_rect(Rect2(Vector2.ZERO,b.span),D.DARK)
	if not b.landing.is_empty():
		_approach(b,b.landing)
		return
	# Fixed-region builds have no district in the polar survey.
	var width:=minf(1020.,b.span.x-158.)
	var p:Vector2=b.center-Vector2(width*.5,126.)
	b.draw_texture_rect(WORDMARK,Rect2(p,Vector2(438.,438.*215./774.)),false)
	_progress(b,p+Vector2.DOWN*203.,width)

static func _progress(b,p:Vector2,width:float)->void:
	var pct:=clampf(b.progress,0.,1.)
	D.fit(b,p,b.load_label,32,width-97.,D.PAPER,D.TITLE)
	b.copy(p+Vector2.RIGHT*width,"%d%%"%floori(pct*100.),32,D.LIGHT,D.TITLE,1.)
	D.rule(b,p+Vector2.DOWN*42.,width,D.STEEL,8.)
	if pct>0.:D.rule(b,p+Vector2.DOWN*42.,width*pct,D.ORANGE,8.)

static func _approach(b,info:Dictionary)->void:
	# Hold the actual landing cut on screen as resources stream in. A
	# restored pilot may have crossed the whole map since their arrival.
	var index:int=info.district
	var w:float=b.span.x
	var h:float=b.span.y
	var x:=clampf(w*.061,68.,233.)
	var width:=minf(w*.385,825.)
	var chart:=Rect2(w*.416,0.,w*.584,h)
	var metres:=minf(12000.,b.Profile.SCALE*chart.size.x/h)
	var pin:=_relief(b,chart,index,metres)
	b.fade(Rect2(chart.position,chart.size*Vector2(.37,1.)),D.DARK,Color(D.DARK,0.))
	var km:=1000.*chart.size.x/metres
	b.Profile.legend(b,chart,km*2.,true)
	if b.sections:Section.section_line(b,pin,km*Section.WIDTH_M/2000.,F.S.ACCENT)
	b.draw_circle(pin,40.,F.S.DEEP,true,-1.,true)
	b.draw_circle(pin,35.,F.S.ACCENT,true,-1.,true)
	b.copy(pin,"%02d"%(index+1),30,F.S.DEEP,b.strong,.5)
	var logo:=minf(width*.69,438.)
	b.draw_texture_rect(WORDMARK,Rect2(x,h*.09,logo,logo*215./774.),false)
	var mode:="Campaign" if not info.sandbox else ("Unlimited sandbox" if info.unlimited else "Sandbox")
	b.copy(Vector2(x,h*.296),mode,27,D.SILVER,b.strong)
	b.copy(Vector2(x+width,h*.296),"Seed  %06d"%info.seed,24,D.SILVER,b.strong,1.)
	D.fit(b,Vector2(x,h*.372),b.Regions.DISTRICTS[index],74,width,D.LIGHT,D.TITLE)
	D.fit(b,Vector2(x,h*.444),b.Regions.BRIEF[index],26,width,D.PAPER)
	var origin:=("Original landing" if info.restore else "Landing")+"  %02d"%(index+1)
	Section.readout(b,Rect2(x,h*.513,width,h*.239),index,origin,F.S.ACCENT)
	_progress(b,Vector2(x,h*.852),width)

static func slots(b)->void:
	var saving:bool=b.page=="save"
	var n:int=b._entries.size()
	var chosen:int=b.selected if b._confirm_type.is_empty() else b._before_dialog
	var slot:Dictionary=b._entries[chosen] if chosen>=0 and chosen<n else {}
	var pages:=F.spread(b,Vector2(1672.,967.),.33)
	var spine:Rect2=pages[0]
	var body:Rect2=pages[1]
	var count:="%02d / %02d"%[chosen+1,n] if n else ""
	var source:="Manual saves" if saving else "Colony archive"
	D.heading(b,body,source,"Save game" if saving else "Load game",count)
	_record(b,spine,slot,saving)
	var cells:=body.grow_individual(0.,-137.,0.,-96.)
	b._capacity=maxi(6,floori(cells.size.y/82.))
	if b._confirm_type.is_empty():b._scroll()
	var h:=minf(123.,cells.size.y/maxi(1,mini(n,b._capacity)))
	var scroll:bool=n>b._capacity
	var width:=cells.size.x-(52. if scroll else 0.)
	if scroll:b.scrollbar(Rect2(cells.end.x-41.,cells.position.y,41.,cells.size.y),b._top,b._capacity,n)
	if not n:b.copy(cells.position+Vector2(0.,42.),"No saved colonies found.",25,D.NOTE)
	for i in range(b._top,mini(b._top+b._capacity,n)):
		var item:Dictionary=b._entries[i]
		var box:=Rect2(cells.position+Vector2.DOWN*(i-b._top)*h,Vector2(width,h))
		b.area(box,item.key,i)
		if b.hovered==item.key and i!=chosen:b.draw_rect(box,D.FAINT)
		_row(b,box,item,i==chosen)
	if slot.is_empty():return
	if not saving and slot.valid and n<=3:
		_sector(b,cells.grow_individual(0.,-n*h-22.,0.,-14.),slot.sector)
	D.rule(b,Vector2(cells.position.x,cells.end.y),cells.size.x)
	var y:=body.end.y-65.
	var p:=Vector2(body.position.x,y+33.)
	p.x+=D.key(b,p,"↑  ↓")+11.
	b.copy(p,"Select",22,D.NOTE)
	if scroll:
		p.x+=97.
		p.x+=D.key(b,p,"LB  RB" if b.inputs.pad else "Q  E")+11.
		b.copy(p,"Page",22,D.NOTE)
	if saving or slot.valid:
		var caption:=slot_action(b,slot,saving)
		if saving and slot.exists:caption+="…"
		var size:=minf(436.,body.size.x-(345. if scroll else 175.))
		var button:=Rect2(body.end.x-size,y,size,65.)
		b.area(button,slot.key,chosen)
		F.command(b,button,caption,slot.key,true,"A" if b.inputs.pad else "Enter")

static func _row(b,r:Rect2,slot:Dictionary,active:bool)->void:
	if active:
		b.draw_rect(r,D.LIGHT)
		b.draw_rect(Rect2(r.position,Vector2(7.,r.size.y)),D.ORANGE)
	D.rule(b,r.position,r.size.x,D.RULE)
	var label:String=b.Archive.NAMES[slot.key]
	var p:=Vector2(r.position.x+22.,r.get_center().y)
	var x:=floorf(r.size.x*.252)
	var width:=r.size.x-x-203.
	if not slot.valid:
		D.fit(b,p,label,29,x-14.,D.INK,D.TITLE)
		D.fit(b,p+Vector2.RIGHT*x,"Unreadable file" if slot.exists else "Empty",23,width,D.RED if slot.exists else D.NOTE)
		if active:F.mark(b,"deposit" if not slot.exists else "warning",Vector2(r.end.x-39.,p.y),36.,D.INK)
		return
	var mode:="Sandbox" if slot.creative else "Campaign"
	if slot.backup:mode="Backup"
	D.fit(b,p-Vector2.DOWN*17.,label,29,x-15.,D.INK,D.TITLE)
	b.copy(p+Vector2.DOWN*17.,mode,21,D.RED if slot.backup else D.NOTE)
	D.fit(b,p+Vector2(x,-17.),slot.sector,27,width,D.INK,b.strong)
	D.fit(b,p+Vector2(x,17.),slot.order,22,width,D.NOTE)
	b.copy(Vector2(r.end.x-20.,p.y-17.),slot.date.left(10),23,D.INK,b.strong,1.)
	b.copy(Vector2(r.end.x-20.,p.y+17.),slot.date.right(8),21,D.NOTE,null,1.)

static func _record(b,r:Rect2,slot:Dictionary,saving:bool)->void:
	var p:=r.position+Vector2.DOWN*27.
	var name:String=b.Archive.NAMES[slot.key] if slot else "Archive"
	F.mark(b,"deposit" if saving else "withdraw",p+Vector2.RIGHT*23.,49.,D.PAPER)
	D.fit(b,p+Vector2.RIGHT*67.,name,46,r.size.x-70.,D.LIGHT,D.TITLE)
	D.rule(b,r.position+Vector2.DOWN*69.,r.size.x,D.STEEL,2.)
	if slot.is_empty():return
	var d:=minf(r.size.x*.67,r.size.y*.345)
	var center:=Vector2(r.get_center().x,r.position.y+r.size.y*.355)
	var image:=Rect2(center-Vector2.ONE*d*.5,Vector2.ONE*d)
	var detail:=Vector2(center.x,r.position.y+r.size.y*.622)
	if not slot.valid:
		# Unrecorded colonies have an unnumbered patch, never a fake era.
		var points:=PackedVector2Array()
		for i in 8:points.append(center+Vector2.from_angle((i+.5)*TAU/8.)*d*.5)
		for i in 8:b.draw_dashed_line(points[i],points[(i+1)%8],D.STEEL,3.,13.,true,true)
		if slot.exists:F.mark(b,"warning",center,d*.55,Color("ffbb89"))
		else:b.badge(center,d*.273,D.SILVER,D.ORANGE)
		b.copy(detail,"Unreadable file" if slot.exists else "Empty slot",43,D.LIGHT,D.TITLE,.5)
		var note:="Save your current expedition here." if saving else "No readable checkpoint."
		if saving and slot.exists:note="Saving here will replace the damaged file."
		b.paragraph(detail+Vector2.DOWN*55.,note,23,r.size.x,D.SILVER,null,1.28,.5)
		if saving:
			var y:=r.end.y-89.
			D.rule(b,Vector2(r.position.x,y),r.size.x,D.STEEL)
			b.copy(Vector2(center.x,y+31.),"Current colony",22,D.SILVER,null,.5)
			D.fit(b,Vector2(center.x,y+71.),b.readout,24,r.size.x,D.LIGHT,b.strong,.5)
		return
	var era:=Programme.Career.ERAS.find(slot.order)
	if era<0:F.mark(b,"moon",center,d*.72,D.PAPER)
	else:Programme.patch(b,image,era,false)
	D.fit(b,detail,slot.sector,46,r.size.x,D.LIGHT,D.TITLE,.5)
	var mode:="Sandbox" if slot.creative else "Campaign"
	D.fit(b,detail+Vector2.DOWN*49.,mode+"   /   "+slot.order,24,r.size.x,D.SILVER,null,.5)
	var line:=r.end.y-149.
	D.rule(b,Vector2(r.position.x,line),r.size.x,D.STEEL)
	b.copy(Vector2(center.x,line+32.),"Colony clock",22,D.SILVER,null,.5)
	b.copy(Vector2(center.x,line+92.),b.Archive.duration(slot.seconds),52,D.LIGHT,D.TITLE,.5)
	if slot.backup:b.copy(Vector2(center.x,r.end.y-9.),"Restoring from backup",22,Color("ffbb89"),b.strong,.5)

static func _relief(b,image:Rect2,index:int,metres:float)->Vector2:
	var data:Array=b.landings[index]
	var point:=Vector2(data[0],data[1])
	var texture:Texture2D=b.Profile.CHART
	var pixel:float=texture.get_width()/b.Profile.SCALE
	var origin:=texture.get_size()*.5+point*pixel
	var size:=image.size*(metres*pixel/image.size.x)
	var source:=Rect2((origin-size*.5).clamp(Vector2.ZERO,texture.get_size()-size),size)
	b.draw_texture_rect_region(texture,image,source)
	b.draw_rect(image,Color("07243933"))
	return image.position+(origin-source.position)*image.size/size

static func _sector(b,r:Rect2,name:String)->void:
	# Small archives leave room for the district survey. Save metadata
	# identifies the nearest district, not the pilot's exact position.
	var index:int=b.Regions.DISTRICTS.find(name)
	if index<0 or index>=b.landings.size() or r.size.y<191.:return
	var image:=r.grow_individual(0.,-52.,0.,0.)
	var metres:=10000.
	var title:="District %02d"%(index+1)
	var p:=r.position+Vector2.DOWN*19.
	b.copy(p,title,26,D.INK,D.TITLE)
	D.fit(b,Vector2(r.end.x,p.y),b.Regions.BRIEF[index],21,r.size.x-156.,D.NOTE,null,1.)
	var pin:=_relief(b,image,index,metres)
	b.draw_circle(pin,21.,D.INK,true,-1.,true)
	b.draw_circle(pin,16.,D.ORANGE,true,-1.,true)
	b.draw_circle(pin,6.,D.PAPER,true,-1.,true)
	var box:=Rect2(pin+Vector2(37.,-20.),Vector2(186.,40.))
	b.line(pin+Vector2.RIGHT*19.,box.position+Vector2.DOWN*20.,D.INK,3.)
	b.draw_rect(box,D.INK)
	b.copy(box.get_center(),"District centre",21,D.LIGHT,b.strong,.5)
	var scale:=image.size.x*2000./metres
	var bar:=Vector2(image.position.x+28.,image.end.y-29.)
	b.draw_rect(Rect2(bar-Vector2(13.,19.),Vector2(scale+94.,38.)),Color("091520e1"))
	b.line(bar,bar+Vector2.RIGHT*scale,D.PAPER,3.)
	for i in 3:
		var tick:=bar+Vector2.RIGHT*scale*i*.5
		b.line(tick-Vector2.DOWN*6.,tick+Vector2.DOWN*6.,D.PAPER,2.)
	b.copy(bar+Vector2.RIGHT*(scale+15.),"2 km",20,D.LIGHT,b.strong)
