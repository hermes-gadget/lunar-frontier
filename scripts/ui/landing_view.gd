extends RefCounted
## The title and pause pages sit directly over the game. Keep the right side
## free for the terrain and leave room for a six-item menu on a resumed save.
const F:=preload("res://scripts/ui/front_style.gd")
const S:=F.S
const WORDMARK:=preload("res://assets/identity/expedition.svg")
const Programme:=preload("res://scripts/frontier/ui/programme_view.gd")
const SYMBOLS:={"continue":"play","new":"locator","load":"withdraw","settings":"settings",
	"credits":"crew","quit":"switch","resume":"play","save":"deposit","rescue":"clinic","title":"home"}

static func home(b)->void:
	var pause:bool=b.page=="pause"
	var w:float=b.span.x
	var h:float=b.span.y
	var x:float=clampf(w*.066,73.,187.)
	if not b.reduction:x-=14.*(1.-smoothstep(0.,.24,b.page_time))
	var logo_w:=minf(minf(w*.331,649.),h*.608)
	var logo_h:=logo_w*215./774.
	var width:=minf(501.,maxf(386.,logo_w*.82))
	var count:int=b._tabs.size()
	var row:=minf(74.,h*.068)
	var bottom:=h-clampf(h*.067,58.,84.)
	var start:=minf(h*.436,bottom-86.-row*count)
	var latest:bool=not pause and not b.recent.is_empty()
	if latest:start-=12.
	var cut:=minf(x+maxf(width,logo_w)*1.43,w*.67)
	# Smooth falloff over bright regolith. The parallax plate stays visible
	# beyond the left third, even on a 4:3 screen.
	var edge:=x+logo_w
	b.fade(Rect2(0.,0.,edge,h),Color("03080bec"),Color("03080b80"))
	b.fade(Rect2(edge,0.,cut-edge,h),Color("03080b80"),Color("03080b00"))
	b.veil(Rect2(0.,h*.11,cut,h*.89),Vector2.DOWN,.77)
	if pause:
		b.fade(Rect2(0.,0.,w,h*.25),Color("04080ce8"),Color("04080c00"),true)
		b.fade(Rect2(0.,h*.63,w,h*.37),Color("04080c00"),Color("04080cef"),true)
	var title_top:=maxf(44.,start-logo_h-clampf(h*.096,60.,126.))
	if pause:
		var p:=Vector2(x,start-minf(175.,h*.157))
		b.badge(p+Vector2(41,0),41.,S.TEXT,S.ACCENT)
		b.copy(p+Vector2(107,0),"PAUSED",54,S.TEXT,b.DISPLAY)
		S.fit(b,p+Vector2(0,76),b.readout,26,width,S.SECOND,b.strong)
	else:
		b.draw_texture_rect(WORDMARK,Rect2(x,title_top,logo_w,logo_h),false)
	var labels:Dictionary=b.PAUSE if pause else b.FRONT
	for i in count:
		var id:String=b._tabs[i]
		var extra:=33. if latest and i==0 else 0.
		var r:=Rect2(x,start,width,row+extra)
		var hot:bool=b._confirm_type.is_empty() and b.selected==i
		_command(b,r,id,labels[id],i,hot,extra>0.)
		start=r.end.y
	if pause:
		S.hint(b,Vector2(x,bottom),"B" if b.inputs.pad else "Esc","Resume")
	else:
		b.copy(Vector2(x,bottom),"V "+b.build_version,19,S.MUTED,b.SMALL)
		var p:=Vector2(x+width,bottom)
		var key:="A" if b.inputs.pad else "Enter"
		p.x-=S.key_size(b,key)+11.+b.measure("Select",19)
		S.hint(b,p,key,"Select")

static func _command(b,r:Rect2,id:String,label:String,i:int,active:bool,detail:bool)->void:
	b.area(r,id,i)
	var face:=S.DEEP if active else S.TEXT
	var target:=r.grow_individual(0.,2.,0.,-2.)
	var mid:=r.get_center()
	if active:
		S.paint(b,target,S.ACCENT,16.)
		b.chevron(Vector2(r.end.x-34.,mid.y),Vector2.RIGHT,11.,face,3.8)
	var base:=r.position.x
	F.mark(b,SYMBOLS[id],Vector2(base+39.,mid.y),35.,face if active else S.SECOND)
	var p:=Vector2(base+76.,mid.y)
	S.fit(b,p-Vector2(0.,14. if detail else 0.),label,30,r.size.x-137.,face,b.strong)
	if detail:
		var slot:Dictionary=b.recent
		var text:String=slot.sector+"   /   "+b.Archive.duration(slot.seconds)
		if slot.backup:text=slot.sector+"   /   Backup"
		S.fit(b,p+Vector2(0,22.),text,21,r.size.x-126.,S.DEEP if active else S.SECOND)

static func ask(b)->void:
	var action:String=b._confirm_type
	var desc:Array=b.CONFIRM[action]
	var body:String=desc[1]
	var heading:String=desc[0]
	if action=="save":heading="Overwrite %s?"%b.Archive.NAMES[b._arg]
	if action=="load":heading="Load %s?"%b.Archive.NAMES[b._arg]
	if action=="quit" and b.parent_page=="title":body="Close the game and return to the desktop."
	F.confirm(b,heading,body,desc[2],"yes",b.selected,"clinic" if action=="rescue" else "warning")

static func credits(b)->void:
	var r:=F.plate(b,Vector2(1172,783),"Credits","crew","V "+b.build_version)
	var frame:=F.body(r)
	var p:=frame.position+Vector2(26,64)
	var lines:=[
		["DIRECTION","Lunar Frontier"],
		["DESIGN AND ENGINEERING","Codex   /   Godot 4.8   /   Jolt Physics"],
		["ART AND TYPE","Original mission hardware and surfaces   /   Blender"],
		["AUDIO","Rook Highlands and original foley   /   Sound"]]
	var h:=frame.size.y/lines.size()
	for row in lines:
		b.copy(p-Vector2(0,24),row[0],20,S.ACCENT,b.SMALL)
		b.copy(p+Vector2(0,20),row[1],29,S.TEXT,b.strong)
		p.y+=h
	var p2:=Vector2(frame.end.x-143,frame.position.y+146.)
	b.badge(p2,86.,S.SHELL,S.ACCENT)
	F.back(b,r,0)
	b.copy(Vector2(frame.end.x,r.end.y-F.FOOT*.5),"Licences are included with the game.",22,S.SECOND,null,1.)

static func loading(b)->void:
	b.draw_rect(Rect2(Vector2.ZERO,b.span),S.DEEP)
	var w:float=minf(1050.,b.span.x-150.)
	var p:Vector2=b.center-Vector2(w*.5,90.)
	b.draw_texture_rect(WORDMARK,Rect2(p,Vector2(411.,411.*215./774.)),false)
	var pct:=clampf(b.progress,0.,1.)
	S.fit(b,p+Vector2(0.,196.),b.load_label,26,w-152.,S.TEXT,b.strong)
	b.copy(p+Vector2(w,196.),"%d%%"%floori(pct*100.),24,S.SHELL,b.SMALL,1.)
	var rail:=Rect2(p+Vector2(0.,238.),Vector2(w,16.))
	b.draw_rect(rail.grow(3.),S.RIM)
	S.band(b,rail,pct,S.ACCENT,40)

static func slots(b)->void:
	var saving:bool=b.page=="save"
	var r:=F.plate(b,Vector2(1478,922),"Save game" if saving else "Load game","deposit" if saving else "withdraw","COLONY ARCHIVE")
	var cells:=F.body(r)
	var right:=clampf(cells.size.x*.341,363.,483.)
	var summary:=Rect2(cells.end-Vector2(right,cells.size.y),Vector2(right,cells.size.y))
	var n:int=b._entries.size()
	var width:=cells.size.x-right-24.
	b._capacity=maxi(6,floori(cells.size.y/86.))
	if b._confirm_type.is_empty():b._scroll()
	var h:float=minf(120.,cells.size.y/maxi(1,mini(n,b._capacity)))
	var chosen:int=b.selected if b._confirm_type.is_empty() else b._before_dialog
	S.window(b,Rect2(cells.position,Vector2(width,cells.size.y)))
	var total:int=mini(b._top+b._capacity,n)
	var scroll:bool=n>b._capacity
	if scroll:
		width-=48.
		b.scrollbar(Rect2(cells.position.x+width,cells.position.y,48.,h*b._capacity),b._top,b._capacity,n)
	if not n:b.copy(cells.position+Vector2(24,50),"No saved colonies found.",25,S.SECOND)
	for i in range(b._top,total):
		var slot:Dictionary=b._entries[i]
		var box:=Rect2(cells.position+Vector2.DOWN*(i-b._top)*h,Vector2(width,h))
		b.area(box,slot.key,i)
		_row(b,box,slot,i==chosen)
	if chosen>=0 and chosen<n:
		var slot:Dictionary=b._entries[chosen]
		_selected(b,summary,slot,saving)
		if saving or slot.valid:
			var caption:="Load game"
			if saving:caption="Overwrite…" if slot.exists else "Save game"
			elif slot.backup:caption="Load backup"
			F.button(b,F.right(r,305.),caption,slot.key,chosen,false,"A" if b.inputs.pad else "Enter",true)
	F.back(b,r)
	if scroll:S.hint(b,Vector2(r.position.x+261.,r.end.y-F.FOOT*.5),"LB / RB" if b.inputs.pad else "Q / E","Page")

static func _row(b,r:Rect2,slot:Dictionary,active:bool)->void:
	if active:
		b.draw_rect(r,S.FOCUS)
		b.draw_rect(Rect2(r.position,Vector2(8.,r.size.y)),S.STRIPE)
	else:S.rule(b,r.position,r.size.x,S.METAL)
	var p:=Vector2(r.position.x+24.,r.get_center().y)
	var w:=r.size.x
	var colour:=S.DEEP if active else S.TEXT
	var soft:=S.PRINT if active else S.SECOND
	var label:String=b.Archive.NAMES[slot.key]
	if not slot.valid:
		b.copy(p,label,25,colour,b.strong)
		var bad:=S.DARK_ACCENT if active else S.FAULT
		b.copy(p+Vector2(208.,0.),"Unreadable file" if slot.exists else "Empty",23,bad if slot.exists else soft)
		return
	var mode:="Sandbox" if slot.creative else "Campaign"
	if slot.backup:mode="Backup"
	b.copy(p-Vector2(0.,15.),label,23,colour,b.strong)
	b.copy(p+Vector2(0.,16.),mode,20,S.DARK_ACCENT if active else (S.LACK if slot.backup else soft))
	var x:=clampf(w*.245,170.,214.)
	S.fit(b,p+Vector2(x,-15.),slot.sector,25,w-x-225.,colour,b.strong)
	S.fit(b,p+Vector2(x,16.),slot.order,21,w-x-225.,soft)
	b.copy(Vector2(r.end.x-22.,p.y-15.),slot.date.left(10),21,colour,b.SMALL,1.)
	b.copy(Vector2(r.end.x-22.,p.y+16.),slot.date.right(8),20,soft,b.SMALL,1.)

static func _selected(b,r:Rect2,slot:Dictionary,saving:bool)->void:
	b.draw_rect(r,S.METAL)
	var mid:=r.get_center()
	var w:=r.size.x-44.
	var d:=minf(r.size.y*.346,229.)
	var p:=Vector2(mid.x,r.position.y+38.)
	b.copy(p,b.Archive.NAMES[slot.key].to_upper(),22,S.SECOND,b.SMALL,.5)
	var image:=Rect2(p+Vector2(-d*.5,39.),Vector2.ONE*d)
	var detail:=p+Vector2(0,d+91.)
	if not slot.valid:
		F.mark(b,"warning" if slot.exists else "deposit",image.get_center(),d*.66,S.LACK if slot.exists else S.MUTED)
		b.copy(detail,"Unreadable file" if slot.exists else "Empty slot",31,S.TEXT,b.strong,.5)
		var note:="Save your current expedition here." if saving else "No readable checkpoint."
		if saving and slot.exists:note="Saving here will replace the damaged file."
		b.paragraph(detail+Vector2(0,58.),note,23,w,S.SECOND,null,1.3,.5)
		return
	var era:=Programme.Career.ERAS.find(slot.order)
	if era<0:F.mark(b,"moon",image.get_center(),d*.72,S.SHELL)
	else:Programme.patch(b,image,era,false)
	S.fit(b,detail,slot.sector,33,w,S.TEXT,b.strong,.5)
	var mode:="Sandbox" if slot.creative else "Campaign"
	S.fit(b,detail+Vector2.DOWN*45.,mode+"   /   "+slot.order,22,w,S.SECOND,null,.5)
	S.rule(b,Vector2(r.position.x+22.,detail.y+88.),w,S.RIM)
	b.copy(detail+Vector2.DOWN*127.,"COLONY CLOCK",20,S.MUTED,b.SMALL,.5)
	b.copy(detail+Vector2.DOWN*172.,b.Archive.duration(slot.seconds),34,S.SHELL,b.DISPLAY,.5)
	if slot.backup:b.copy(Vector2(mid.x,r.end.y-33.),"Restoring from backup",22,S.LACK,b.strong,.5)
