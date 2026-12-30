extends RefCounted
## The title and pause pages sit directly over the game. Keep the right side
## free for the terrain and leave room for a six-item menu on a resumed save.
const F:=preload("res://scripts/ui/front_style.gd")
const WORDMARK:=preload("res://assets/identity/expedition.svg")
const Programme:=preload("res://scripts/frontier/ui/programme_view.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Section:=preload("res://scripts/ui/landing_section.gd")

const SYMBOL:={"continue":"recent","new":"locator","load":"withdraw","settings":"settings",
	"credits":"crew","quit":"stop","resume":"play","save":"deposit","rescue":"clinic","title":"home"}

static func home(b)->void:
	var pause:bool=b.page=="pause"
	var latest:bool=not pause and not b.recent.is_empty()
	var w:float=b.span.x
	var h:float=b.span.y
	var x:=clampf(w*.061,68.,190.)
	var logo_w:=minf(701.,minf(w*.357,h*.624))
	var width:=clampf(logo_w*.82,488.,565.)
	var row:=clampf(h*(.073 if pause else .077),64.,86.)
	var bottom:=h-clampf(h*.069,54.,91.)
	var top:=minf(h*(.271 if pause else .424),bottom-73.-row*b._tabs.size()-(37. if latest else 0.)-25.)
	if pause:
		# Leave the right-hand view of the actual parked world unobstructed.
		x=minf(x,96.)
		var edge:=x*2.+width
		b.draw_rect(Rect2(0.,0.,edge,h),Color("101d23f3"))
		b.fade(Rect2(edge,0.,118.,h),Color("04080c85"),Color("04080c00"))
		var p:=Vector2(x,top-144.)
		F.mark(b,"pause",p+Vector2.RIGHT*33.,70.,F.SAFETY)
		b.copy(p+Vector2.RIGHT*89.,"Paused",80,D.LIGHT,D.TITLE)
		D.fit(b,p+Vector2.DOWN*76.,b.readout,27,width,D.PAPER,b.strong)
		D.rule(b,Vector2(x,top-22.),width,D.STEEL)
	else:
		var edge:=x+width*.49
		var end:=minf(w*.67,x+maxf(width,logo_w)*1.34)
		b.fade(Rect2(0.,0.,edge,h),Color("02070af4"),Color("071014d9"))
		b.fade(Rect2(edge,0.,end-edge,h),Color("071014d9"),Color("07101400"))
		b.veil(Rect2(0.,h*.18,end,h*.82),Vector2.DOWN,.71)
		if w>1.94*h:b.veil(Rect2(0.,0.,end*1.34,h*.85),Vector2.ZERO,.37)
		var logo_h:=logo_w*215./774.
		var y:=maxf(34.,top-logo_h-clampf(h*.102,67.,126.))
		b.draw_texture_rect(WORDMARK,Rect2(x,y,logo_w,logo_h),false)
	var labels:Dictionary=b.PAUSE if pause else b.FRONT
	for i in b._tabs.size():
		var id:String=b._tabs[i]
		if id==("rescue" if pause else "settings"):
			D.rule(b,Vector2(x,top+12.),width,D.STEEL)
			top+=25.
		var detail:bool=latest and i==0
		var area:=Rect2(x,top,width,row+(37. if detail else 0.))
		_command(b,area,id,labels[id],i,detail)
		top=area.end.y
	if pause:
		var cap:=D.key(b,Vector2(x,bottom),"B" if b.inputs.pad else "Esc",true)
		b.copy(Vector2(x+cap+12.,bottom),"Resume",24,D.PAPER,b.strong)
		if b.allow_photo:
			var plate:=Rect2(x+width-245.,bottom-29.,245.,58.)
			b.area(plate,"photo")
			var hot:bool=b.hovered=="photo"
			b.draw_rect(plate,D.LIFT if hot else D.INK)
			b.draw_rect(plate,F.SAFETY if hot else D.STEEL,false,2.)
			var start:=Vector2(plate.position.x+17.,bottom)
			var key:=D.key(b,start,"Y" if b.inputs.pad else "F12",true)
			D.fit(b,start+Vector2.RIGHT*(key+13.),"Photo mode",24,200.-key,D.LIGHT,b.strong)
	else:
		b.copy(Vector2(x,bottom),"v"+b.build_version,23,D.SILVER,b.strong)

static func _command(b,r:Rect2,id:String,label:String,i:int,detail:bool)->void:
	b.area(r,id,i)
	var active:bool=b.selected==i
	var hot:bool=b.hovered==id
	var ink:=D.INK if active else D.LIGHT
	var at:=Vector2(r.position.x+73.,r.get_center().y-(18. if detail else 0.))
	if active:
		b.draw_rect(r.grow_individual(0.,-3.,0.,-3.),D.LIGHT)
		b.draw_rect(Rect2(r.position+Vector2.DOWN*3.,Vector2(10.,r.size.y-6.)),D.ORANGE)
		var key:="A" if b.inputs.pad else "Enter"
		var width:=maxf(37.,b.measure(key,22,b.strong)+20.)
		var cap:=Rect2(r.end.x-width-17.,at.y-18.,width,36.)
		b.draw_rect(cap,D.INK)
		b.copy(cap.get_center(),key,22,D.LIGHT,b.strong,.5)
	elif hot:b.draw_rect(r.grow_individual(0.,-3.,0.,-3.),D.LIFT)
	F.mark(b,SYMBOL[id],Vector2(r.position.x+41.,at.y),36.,ink if active else F.SAFETY if hot else D.SILVER)
	D.fit(b,at,label,42,r.size.x-169.,ink,D.TITLE)
	if detail:
		var slot:Dictionary=b.recent
		var text:String=slot.sector+"    /    "+("Backup" if slot.backup else b.Archive.duration(slot.seconds))
		D.fit(b,at+Vector2.DOWN*41.,text,24,r.size.x-86.,D.NOTE if active else D.SILVER,b.strong)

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
	var frame:=F.frame(b,Vector2(1630.,953.))
	b.draw_rect(frame,D.PAPER)
	var note:String="Current colony    /    "+b.readout if saving else "Newest first"
	F.header(b,Rect2(frame.position,Vector2(frame.size.x,107.)),"deposit" if saving else "withdraw",
			"Save game" if saving else "Load game",note)
	var cells:=frame.grow_individual(-32.,-171.,-32.,-117.)
	b._capacity=maxi(6,floori(cells.size.y/84.))
	if b._confirm_type.is_empty():b._scroll()
	var h:=minf(114.,cells.size.y/maxi(1,mini(n,b._capacity)))
	var scroll:bool=n>b._capacity
	var width:=cells.size.x-(60. if scroll else 0.)
	if scroll:b.scrollbar(Rect2(cells.end.x-48.,cells.position.y,48.,cells.size.y),b._top,b._capacity,n)
	var headings:=["Checkpoint","District","Mode and era","Elapsed","Saved"]
	for j in headings.size():
		var p:=cells.position+Vector2(_column(width,j),-31.)
		b.copy(p,headings[j],24,D.NOTE,b.strong)
	if not n:
		b.copy(cells.position+Vector2(0.,42.),"No saved colonies found.",26,D.NOTE)
		return
	for i in range(b._top,mini(b._top+b._capacity,n)):
		var item:Dictionary=b._entries[i]
		var box:=Rect2(cells.position+Vector2.DOWN*(i-b._top)*h,Vector2(width,h))
		b.area(box,item.key,i)
		_row(b,box,item,i==chosen)
	if slot.is_empty():return
	if not saving and slot.valid and n<=3:
		_sector(b,cells.grow_individual(0.,-n*h-22.,0.,-14.),slot.sector)
	D.rule(b,Vector2(cells.position.x,cells.end.y),cells.size.x)
	var p:=Vector2(cells.position.x,cells.end.y+58.)
	p.x+=D.key(b,p,"↑  ↓")+11.
	b.copy(p,"Select",24,D.NOTE)
	if scroll:
		p.x+=113.
		p.x+=D.key(b,p,"LB  RB" if b.inputs.pad else "Q  E")+11.
		b.copy(p,"Page",24,D.NOTE)
	if saving or slot.valid:
		var caption:=slot_action(b,slot,saving)
		if (saving and slot.exists) or (not saving and b.parent_page=="pause"):caption+="…"
		var button:=Rect2(cells.end+Vector2(-472.,23.),Vector2(472.,70.))
		b.area(button,slot.key,chosen)
		F.primary(b,button,caption,slot.key,"A" if b.inputs.pad else "Enter")
	else:b.copy(Vector2(cells.end.x,p.y),"Expedition ended" if slot.get("ended",false) else "No readable checkpoint",25,D.RED,b.strong,1.)

static func _column(width:float,i:int)->float:
	return floorf(25.+(width-46.)*[0.,.198,.44,.694,.844][i])

static func _row(b,r:Rect2,slot:Dictionary,active:bool)->void:
	if active:
		b.draw_rect(r,D.LIGHT)
		b.draw_rect(Rect2(r.position,Vector2(8.,r.size.y)),D.ORANGE)
	elif b.hovered==slot.key:b.draw_rect(r,D.FAINT)
	D.rule(b,r.position,r.size.x,D.RULE)
	var label:String=b.Archive.NAMES[slot.key]
	var y:=r.get_center().y
	var x:Array=[]
	for i in 5:x.append(r.position.x+_column(r.size.x,i))
	var name:=Vector2(x[0],y)
	var p:=Vector2(x[1],y)
	var backup:bool=slot.valid and slot.backup
	D.fit(b,name-Vector2.DOWN*(15. if backup else 0.),label,32,x[1]-x[0]-16.,D.INK,D.TITLE)
	if backup:b.copy(name+Vector2.DOWN*18.,"Backup",22,D.RED,b.strong)
	if not slot.valid:
		F.mark(b,"warning" if slot.exists else "deposit",p+Vector2.RIGHT*16.,33.,D.RED if slot.exists else D.NOTE)
		b.copy(p+Vector2.RIGHT*49.,"Expedition ended" if slot.get("ended",false) else "Unreadable file" if slot.exists else "Empty",25,D.RED if slot.exists else D.NOTE)
		return
	D.fit(b,p,slot.sector,26,x[2]-x[1]-16.,D.INK,b.strong)
	var era:=Programme.Career.ERAS.find(slot.order)
	var at:=Vector2(x[2]+31.,y)
	if era<0:F.mark(b,"moon",at,44.,D.INK)
	else:Programme.patch(b,Rect2(at-Vector2.ONE*32.,Vector2.ONE*64.),era,false)
	at.x+=47.
	b.copy(at-Vector2.DOWN*16.,"Sandbox" if slot.creative else "Campaign",24,D.INK,b.strong)
	D.fit(b,at+Vector2.DOWN*17.,slot.order,23,x[3]-at.x-13.,D.NOTE)
	D.fit(b,Vector2(x[3],y),b.Archive.duration(slot.seconds),26,x[4]-x[3]-15.,D.INK,b.strong)
	b.copy(Vector2(x[4],y-16.),slot.date.left(10),23,D.INK,b.strong)
	b.copy(Vector2(x[4],y+17.),slot.date.right(8),23,D.NOTE)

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

static func incident(b)->void:
	var d:Dictionary=b.incident
	b.draw_rect(Rect2(Vector2.ZERO,b.span),Color("080e13d9"))
	var frame:=F.frame(b,Vector2(1120,682))
	b.draw_rect(frame,F.RECESS)
	b.draw_rect(Rect2(frame.position,Vector2(11,frame.size.y)),F.SAFETY)
	var origin:=frame.position+Vector2(62,63)
	var width:=frame.size.x-124.
	var title:="No qualified recovery site" if d.fatal else "Emergency return"
	b.copy(origin,"EVA    /    "+("EXPEDITION ENDED" if d.fatal else "INCIDENT  %02d"%d.count),24,F.SAFETY,b.strong)
	D.fit(b,origin+Vector2(0,80),title,71,width,D.LIGHT,D.TITLE)
	D.fit(b,origin+Vector2(0,148),d.cause+"    /    "+d.sector,31,width,D.PAPER,b.strong)
	D.rule(b,origin+Vector2.DOWN*192.,width,D.STEEL)
	var note:String
	if d.fatal:
		note="No home had passed the oxygen and backup power tests. This expedition has ended. A new landing uses the same terrain and fresh supplies."
		if not d.stored:note="This run ended. The archive could not record the result. Check your save folder and available disk space."
	else:
		note=d.destination+"    /    50 health    /    15 min of oxygen."
		if d.case:note+="  Your pack is in marked recovery case %03d. Open the map to locate it."%d.case
		else:note+="  Your pack was empty."
	b.paragraph(origin+Vector2.DOWN*234.,note,30,width,D.PAPER,null,1.28)
	var p:=origin+Vector2.DOWN*395.
	for pair in [["ELAPSED",b.Archive.duration(d.seconds)],["DISTANCE","%.2f km"%(d.travel*.001)],["SURVEY",str(d.seed)]]:
		b.copy(p,pair[0],21,D.SILVER,b.strong)
		b.copy(p+Vector2.DOWN*46.,pair[1],35,D.LIGHT,D.TITLE)
		p.x+=width/3.
	var bar:=Rect2(origin.x,frame.end.y-124.,width,73.)
	var main:=Rect2(bar.position,Vector2(width*.55,73.))
	b.area(main,b._tabs[0],0)
	F.primary(b,main,"Land again" if d.fatal else "Return to work",b._tabs[0],"A" if b.inputs.pad else "Enter")
	if d.fatal:
		F.action(b,Rect2(bar.position+Vector2.RIGHT*(width*.59),Vector2(width*.41,73.)),"Return to title","title","")
