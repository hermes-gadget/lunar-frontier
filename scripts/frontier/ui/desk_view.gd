extends RefCounted
## The house instrument, tool index, category rail and launcher. Transaction
## details are in desk_cards.gd. Both layers read the actual menu rows.
const S:=preload("res://scripts/frontier/ui/field_style.gd")
const Cards:=preload("res://scripts/frontier/ui/desk_cards.gd")
const Map:=preload("res://scripts/frontier/ui/desk_map.gd")
const PAGE_MARK:={
	"station":"production","plan":"plan","configure":"production","cargo":"inventory",
	"vehicle":"vehicles","template":"blueprints","shipment":"orders","control":"settings",
	"intake":"limits","drain":"pipe","inputs":"inputs","sources":"locator","selection":"build",
	"first_recipe":"config","hotbar":"favourites","haul":"haul","transfer":"swap","loads":"grid",
}
const ROW_MARK:={
	"toggle":"switch","on":"switch","switch":"switch","connect":"links","forecast":"grid",
	"limits":"limits","remove":"dismantle","mark":"pin","priority":"importance","hand":"deposit",
	"load":"deposit","cargo":"inventory","bill":"plan","price":"plan","gas":"gas","thrust":"jet",
	"hull":"pressure","air":"oxygen","supply":"deposit","supply_next":"forward","make_room":"withdraw",
	"charge":"battery","cell":"battery","dock":"power","carrier":"haul","upgrade":"service",
	"handover":"deposit","clear":"cancel","confirm":"check","undo":"back","pressure":"pressure",
	"clinic":"clinic","kit":"pack","controls":"settings","objective":"orders","return":"back",
	"recent":"recent","rename":"rename","shield":"pressure","stamp":"blueprints","template":"blueprints",
	"quick":"favourites","slot":"favourites","crew":"crew","inventory":"pack","pause":"pause",
	"first_recipe":"config","first_runs":"batch","heat":"temperature","line":"links",
}
const LINK_MARK:={"power":"power","belt":"belt","pipe":"pipe","lift":"lift"}
var map:Map

func setup(b)->void:
	map=Map.new()
	map.setup(b)

func draw(b)->void:
	b.draw_rect(Rect2(Vector2.ZERO,b.span),Color(.014,.02,.03,.53))
	var size:=Vector2(minf(1736.,b.span.x-64.),minf(1030.,b.span.y-54.)).floor()
	var shell:=Rect2((b.center-size*.5).round(),size)
	b.draw_rect(shell.grow(4.),Color(.03,.045,.045,.68))
	b.draw_rect(shell,S.BODY)
	_header(b,Rect2(shell.position,Vector2(size.x,90.)))
	var body:=shell.grow_individual(-22,-106,-22,-77)
	var foot:=Rect2(shell.position.x,shell.end.y-61.,shell.size.x,61.)
	var desk:bool=b.page=="desk"
	var building:bool=b.page=="build"
	if not desk or b.lettering.active:map.hide()
	if b.tabs.size()>1:
		if building:
			var left:=226. if body.size.x>=1580 else 207.
			_rail(b,Rect2(body.position,Vector2(left,body.size.y)))
			body=body.grow_individual(-left-15,0,0,0)
		else:
			_tabs(b,Rect2(body.position,Vector2(body.size.x,61.)))
			body=body.grow_individual(0,-75,0,0)
	if desk:_launcher(b,body)
	else:
		var pick:=floorf(body.size.x*(.39 if building else .441))
		if b.page in ["configure","first_recipe","craft","station"]:pick=floorf(body.size.x*.403)
		if b.manifest.active(b):pick=floorf(body.size.x*.533)
		var list:=Rect2(body.position,Vector2(pick,body.size.y))
		var details:=body.grow_individual(-pick-18,0,0,0)
		if b.manifest.active(b):b.manifest.draw(b,list)
		else:_list(b,list)
		b.draw_rect(details,S.METAL)
		if not b.rows.is_empty():b._card(details,b.current())
		else:_empty(b,details)
	_foot(b,foot)

func _header(b,r:Rect2)->void:
	var p:=r.position
	b.draw_rect(r,S.SHELL)
	b.draw_rect(Rect2(p,Vector2(91,r.size.y)),S.ACCENT)
	S.stamp(b,Rect2(p+Vector2(19,18),Vector2.ONE*53),PAGE_MARK.get(b.page,b.page),S.DEEP)
	var back:=Rect2(r.end.x-175,p.y+17,151,56)
	S.button(b,back,"Back","back","B" if b.inputs.pad else "Esc")
	var end:=back.position.x-20.
	if b.searchable:
		var q:=Rect2(end-342.,back.position.y,334.,56.)
		_searchbox(b,q)
		end=q.position.x-20.
	var label:Vector2=p+Vector2(25.+91.,29.)
	var width:float=end-label.x
	var heading:String=b.title
	var size:=39
	var principal:Font=b.DISPLAY
	# Site names can include non-Latin text outside the display alphabet.
	if b.page in ["station","transfer","vehicle"] or b.measure(heading.to_upper(),size,principal)>width:
		size=33
		principal=b.strong
	else:heading=heading.to_upper()
	S.fit(b,label,heading,size,width,S.DEEP,principal)
	S.fit(b,label+Vector2(0,36),b.section,20,width,S.PRINT,b.strong)
	if width>b.measure(heading,size,principal)+137.:
		S.hatch(b,Rect2(end-87.,p.y+13,78.,15.),Color(S.PRINT,.32))
	S.screw(b,r.position+Vector2(8,8))
	S.screw(b,r.position+Vector2(8,r.size.y-8))
	S.screw(b,r.end-Vector2(8,r.size.y-8))
	S.screw(b,r.end-Vector2(8,8))

func _searchbox(b,r:Rect2)->void:
	b.area(r,"search")
	var live:bool=b.searching or not b.query.is_empty()
	b.draw_rect(r,S.DEEP if live else S.KEY)
	S.Marks.draw(b,"search",Rect2(r.position+Vector2(13,13),Vector2.ONE*30),S.ACCENT if live else S.SHELL)
	var text:String=b.query+("▏" if b.searching else "")
	if text=="":text="Search all designs" if b.page=="build" else "Search"
	var x:=r.end.x-51.
	var start:=Vector2(r.position.x+56,r.get_center().y)
	if live:
		while b.measure(text,22)>x-start.x and text.length()>1:text=text.substr(1)
		b.copy(start,text,22,S.TEXT)
		if b.query!="":
			var clear:=Rect2(x,r.position.y,51.,r.size.y)
			b.area(clear,"clear_search")
			S.Marks.draw(b,"close",Rect2(clear.get_center()-Vector2.ONE*14,Vector2.ONE*28),S.ACCENT if b.hovered=="clear_search" else S.SHELL)
	else:
		S.fit(b,start,text,21,x-start.x,S.TEXT)
		S.keycap(b,Vector2(x+6,r.get_center().y),"Y" if b.inputs.pad else "/")
	if b.hovered=="search" or b.searching:b.draw_rect(r,S.ACCENT,false,3.)

func _tabs(b,r:Rect2)->void:
	b.tab_area=r
	var n:int=b.tabs.size()
	var capacity:=mini(n,maxi(3,floori((r.size.x-126.)/178.)))
	var first:=clampi(b.tab-capacity/2,0,n-capacity)
	var cell:=(r.size.x-128.)/capacity
	var left:=r.position.x+64.
	for i in range(first,first+capacity):
		var id:="tab/"+str(i)
		var box:=Rect2(left+(i-first)*cell,r.position.y,cell-2.,r.size.y)
		b.area(box,id)
		var live:bool=b.tab==i
		var base:Color=S.SHELL if live else S.KEY if b.hovered==id else S.METAL
		b.draw_rect(box,base)
		var mark:String=b.tabs[i].to_lower()
		var label:String=b.tabs[i]
		var icon:bool=mark in S.Marks.IDS and box.size.x>b.measure(label,22,b.strong)+75
		var active_color:Color=S.DEEP if live else S.TEXT
		if icon:
			var start:=box.get_center()-Vector2(.5*(b.measure(label,22,b.strong)+40.),16.)
			S.Marks.draw(b,mark,Rect2(start,Vector2.ONE*32),active_color if live else S.SECOND)
		S.fit(b,box.get_center()+Vector2(20 if icon else 0,0),label,22,box.size.x-(54 if icon else 18),active_color,b.strong,.5)
		if live:b.draw_rect(Rect2(box.position,Vector2(box.size.x,5)),S.ACCENT)
		elif b.hovered==id:b.draw_rect(box,S.ACCENT,false,2.)
	for dir in [-1,1]:
		var cap:=Rect2(r.position.x if dir<0 else r.end.x-60.,r.position.y,60,r.size.y)
		var id:="prev_tab" if dir<0 else "next_tab"
		b.area(cap,id)
		b.draw_rect(cap,S.KEY if b.hovered==id else S.DEEP)
		var hint:String=("LB" if dir<0 else "RB") if b.inputs.pad else ("Q" if dir<0 else "E")
		b.copy(cap.get_center()+Vector2(0,-11),hint,17,S.SECOND,b.SMALL,.5)
		b.chevron(cap.get_center()+Vector2(0,10),Vector2(dir,0),8.,S.ACCENT,2.35)

func _rail(b,r:Rect2)->void:
	b.tab_area=r
	b.draw_rect(r,S.DEEP)
	var step:float=r.size.y/b.tabs.size()
	for i in b.tabs.size():
		var key:="tab/"+str(i)
		var label:String=b.tabs[i]
		var box:=Rect2(r.position.x,r.position.y+i*step,r.size.x,step-1.)
		var active:bool=b.tab==i and b.query.is_empty()
		b.area(box,key)
		if active:b.draw_rect(box,S.ACCENT)
		elif b.hovered==key:b.draw_rect(box,S.KEY)
		var at:=Vector2(box.position.x+14,box.get_center().y)
		var ink:Color=S.DEEP if active else S.TEXT
		S.stamp(b,Rect2(at-Vector2(0,15),Vector2.ONE*30),label.to_lower(),ink if active else S.SECOND)
		S.fit(b,at+Vector2(44,0),label,21,box.size.x-65.,ink,b.strong if active else b.typeface)
		if i<b.tabs.size()-1:S.rule(b,Vector2(box.position.x+10,box.end.y),box.size.x-20.,Color(S.RIM,.45))

func _launcher(b,r:Rect2)->void:
	b.capacity=21
	b.top=0
	var split:=r.size.x*.607
	var area:=Rect2(r.position,Vector2(split,r.size.y))
	var info:=r.grow_individual(-split-18,0,0,0)
	var count:int=b.rows.size()
	b.draw_rect(info,S.METAL)
	if not count:
		_empty(b,info)
		return
	var n:=ceili(count*.5)
	var columns:=2 if count>1 else 1
	var spacing:=(area.size.x+10.)/columns
	var slot:=floorf(area.size.y/maxi(9,n))
	for i in count:
		var item:Dictionary=b.rows[i]
		var col:=i/n
		var box:=Rect2(area.position.x+col*spacing,area.position.y+i%n*slot,spacing-10.,slot-3.)
		var active:bool=b.selected==i
		var id:String="row/"+item.id
		b.area(box,id,i)
		_focus(b,box,active,b.hovered==id)
		var ink:Color=S.DEEP if active else S.TEXT
		var secondary:Color=S.PRINT if active else S.MUTED
		var d:=minf(46.,slot-18.)
		var p:=Vector2(box.position.x+19,box.get_center().y)
		S.stamp(b,Rect2(p-Vector2(0,d*.5),Vector2.ONE*d),item.id,ink if active else S.SHELL)
		var x:=box.position.x+d+38.
		var max_width:=box.end.x-x-30.
		S.fit(b,Vector2(x,p.y-13.),item.name,23,max_width,ink,b.strong)
		S.fit(b,Vector2(x,p.y+14.),item.note,19,max_width,secondary)
		if active or b.hovered==id:b.chevron(Vector2(box.end.x-18,p.y),Vector2.RIGHT,7.,S.DARK_ACCENT if active else S.ACCENT,2.5)
	Cards.desk(b,info,b.current(),map)

func _focus(b,r:Rect2,active:bool,hover:bool)->void:
	if active:
		S.paint(b,r,S.SHELL)
		b.draw_rect(Rect2(r.position,Vector2(7,r.size.y)),S.ACCENT)
	elif hover:
		b.draw_rect(r,S.KEY)
		b.draw_rect(r,S.ACCENT,false,2.)
	else:b.draw_rect(r,S.METAL)

func _empty(b,r:Rect2)->void:
	var m:=r.get_center()
	S.Marks.draw(b,"search",Rect2(m-Vector2(35,104),Vector2.ONE*70),S.MUTED)
	var blank:bool=b.query==""
	var title:="Nothing here yet" if blank else "No matches"
	var note:="Choose another category." if blank else "Try a shorter name or clear the search."
	b.copy(m,title,30,S.TEXT,b.strong,.5)
	b.copy(m+Vector2(0,45),note,21,S.SECOND,b.typeface,.5)

func _list(b,r:Rect2)->void:
	var key:String=b.page
	var product:bool=key in ["inventory","craft","transfer","configure","first_recipe","catalog","build","sources","locator","packing","filter"]
	var build:bool=key=="build"
	var gap:=19.
	b.draw_rect(r,S.DEEP)
	var inset:=r.grow(-6.)
	if key in ["inventory","craft","transfer"]:
		b.manifest.mass(b,inset)
		inset=inset.grow_individual(0,-78,0,0)
	if build and not b.context.has("assign_slot"):
		_slots(b,Rect2(inset.position.x+10,inset.end.y-130.,inset.size.x-20.,123.))
		inset=inset.grow_individual(0,0,0,-138.)
	var min_height:=85. if build else 77. if product else 70.
	var cap:=maxi(5,floori(inset.size.y/min_height))
	b.capacity=cap
	b._reveal()
	var rh:=inset.size.y/cap
	var bar:bool=b.rows.size()>b.capacity
	var left:float=inset.size.x-(gap+4 if bar else 0)
	for i in range(b.top,mini(b.rows.size(),b.top+b.capacity)):
		var entry:Dictionary=b.rows[i]
		var box:=Rect2(inset.position.x,inset.position.y+(i-b.top)*rh,left,rh-2.)
		var id:String="row/"+entry.id
		var active:bool=i==b.selected
		var hot:bool=b.hovered==id
		b.area(box,id,i)
		_focus(b,box,active,hot)
		_entry(b,box,entry,active,hot)
	if key=="dispatch" and b.rows and not bar:
		var used:float=rh*b.rows.size()+16.
		Cards.Freight.alignment(b,inset.grow_individual(0,-used,0,0))
	b.scrollbar(Rect2(inset.end.x-gap,inset.position.y,gap,inset.size.y),b.top,b.capacity,b.rows.size())
	if b.rows.is_empty():
		var p:=inset.position+Vector2(15,31)
		b.copy(p,"No entries",22,S.SECOND,b.strong)

func _slots(b,r:Rect2)->void:
	var total:=r.size.x/10.
	var label:="Quick access"
	if not b.inputs.pad:label+="    ·    Assign with 1–0"
	else:label+="    ·    Hold D-left in EVA"
	S.fit(b,r.position+Vector2(0,21),label,20,r.size.x,S.SECOND,b.strong)
	for i in range(10):
		var n:=(i+1)%10
		var key:String=b.w.pilot.hotbar.get(n,"")
		var tile:=Rect2(r.position.x+i*total,r.position.y+44.,total-3.,r.size.y-46.)
		var id:="slot/"+str(n)
		b.area(tile,id)
		b.draw_rect(tile,S.KEY if b.hovered==id else S.METAL)
		if b.hovered==id or (key and key==b.current().get("id","")):b.draw_rect(tile,S.ACCENT,false,2.)
		b.copy(Vector2(tile.get_center().x,tile.end.y-14.),str(n),18,S.SECOND,b.SMALL,.5)
		var area:=tile.grow_individual(-2,-2,-2,-25)
		if key!="":S.Prints.draw(b,key,area)
		else:S.Marks.draw(b,"more",Rect2(area.get_center()-Vector2.ONE*10,Vector2.ONE*20),S.RIM)

func _entry(b,r:Rect2,e:Dictionary,active:bool,hot:bool)->void:
	var key:String=e.id
	var ink:Color=S.DEEP if active else S.TEXT
	var secondary:Color=S.PRINT if active else S.MUTED
	var status:Color=S.lamps(b,e,active)
	var at:=Vector2(r.position.x+14.,r.get_center().y)
	var k:=_picture(b,key)
	if b.page=="orders" and b.tab==0 and e.readout in ["OPEN","DONE"]:k=["mark","checkmark" if e.readout=="DONE" else "orders"]
	elif b.page=="orders" and b.tab in [2,3] and key.is_valid_int():k=["mark",Cards.Programme.BADGES[int(key)]]
	elif b.page=="plan" and b.tab==3:
		k=["design",key] if key in b.w.works.cards else ["mark","craft"]
	if not k.is_empty():
		var d:=minf(r.size.y-10.,81.)
		if k[0]=="mark":d=minf(37.,d)
		var box:=Rect2(at.x,at.y-d*.5,d,d)
		if k[0]!="mark":
			if active:
				S.paint(b,box,S.PRINT,5.)
			else:b.draw_rect(box,Color(S.DEEP,.42))
			if k[0]=="item":S.Parts.draw(b,k[1],box.grow(-1))
			else:
				var locked:bool=e.readout.begins_with("ERA") and b.page=="build"
				S.Prints.draw(b,k[1],box.grow(-2),Color(1.,1.,1.,.64) if locked and not active else Color.WHITE)
		else:S.Marks.draw(b,k[1],box,ink if active else S.SECOND)
		at.x+=d+14.
	var max_width:=r.end.x-at.x-15.
	var info:String=e.readout
	if info=="›":info=""
	if b.page=="build":
		if info=="PLAN":info="Parts"
		elif info=="READY":info="Ready"
		elif info.begins_with("ERA"):info="Era "+info.right(2)
	var state_size:=20
	var tw:=minf(max_width*.47,b.measure(info,state_size,b.strong)) if info!="" else 0.
	var main:=Vector2(at.x,at.y-13. if e.note!="" else at.y)
	var title_width:=max_width-tw-14. if tw else max_width
	S.fit(b,main,e.name,23,title_width,ink,b.strong)
	if info!="":
		var p:=Vector2(r.end.x-15.,main.y)
		S.fit(b,p,info,state_size,tw,status,b.strong,1.,17)
	var note:String=e.note
	if b.page=="build" and e.id in b.w.works.cards:
		var card:Dictionary=b.w.works.cards[e.id]
		note="%.1f × %.1f m"%[card.size.x,card.size.z]
		if e.readout.begins_with("ERA"):note=e.note
		elif card.get("kw",0.)>0.:note+="    %.2f kW"%card.kw
	S.fit(b,at+Vector2(0,15),note,19,max_width,secondary)
	if hot and active:
		b.draw_rect(Rect2(r.position,Vector2(r.size.x,2.)),S.ACCENT)

func _picture(b,id:String)->Array:
	var page:String=b.page
	var w:Node=b.w
	var path:=id.get_slice("/",0)
	var tail:=id.get_slice("/",1)
	if page=="research":
		var tech:=Cards.Research.picture(b,id)
		if tech:return tech
	if page=="dispatch":
		var illustration:=Cards.Freight.picture(b,id)
		if illustration:return illustration
	if page=="port":
		if id.begins_with("stock_"):return ["item",id.trim_prefix("stock_")]
		return ["mark",{"select":"pin","launch":"port","auto":"repeat","load":"deposit","crew":"crew","facility":"service"}.get(id,"play" if id.begins_with("replay_") else "port")]
	if page=="build" and id in w.works.cards:return ["design",id]
	if path=="design" and tail in w.works.cards:return ["design",tail]
	if path in ["stack","item","part","scan","need","ore","cost","stock","plan"] and tail in w.net.items:return ["item",tail]
	if (page in ["configure","catalog","craft","first_recipe"] or (page=="plan" and b.tab==2)) and id in w.net.recipes:return ["item",S.product(w,id)]
	if page=="configure" and path=="job":
		var offset:int=w.net.order_index(b.subject(),int(tail))
		if offset>=0:return ["item",S.product(w,w.net.machines[b.subject()].jobs[offset].recipe)]
	if page in ["sites","grid","loads"] and id.is_valid_int() and int(id) in w.works.sites:return ["design",w.works.sites[int(id)].kind]
	if page in ["filter","locator","limits","inventory","sources","plan"] and id in w.net.items:return ["item",id]
	if page=="links" and id in LINK_MARK:return ["mark",id]
	if path in ROW_MARK:return ["mark",ROW_MARK[path]]
	if path in S.Marks.IDS:return ["mark",path]
	if page=="reference":return ["mark","reference"]
	if page=="shift":return ["mark","shift"]
	if page=="research":return ["mark","research"]
	return []

func _foot(b,r:Rect2)->void:
	b.draw_rect(r,S.DEEP)
	S.rule(b,r.position,r.size.x)
	var p:=r.position+Vector2(22,30)
	var count:="%02d / %02d"%[b.selected+1,b.rows.size()] if b.rows else "—"
	b.copy(p,count,19,S.ACCENT,b.SMALL)
	p.x+=maxf(116.,b.measure(count,19,b.SMALL)+27.)
	if b.message!="" and not b.searching:
		b.draw_rect(Rect2(p.x,p.y-15,4.,30.),S.ACCENT)
		S.fit(b,p+Vector2(18,0),b.message,22,r.end.x-p.x-48.,S.TEXT,b.strong)
		return
	if b.searching:
		var hint:="Search every design" if b.page=="build" else "Search this category"
		if b.inputs.pad:hint="Choose a letter    [ "+b.LETTERS[b._pad_keys]+" ]    A   Add    X   Delete    Y   Done"
		else:hint+="        Enter   Finish typing        Esc   Clear"
		S.fit(b,p,hint,21,r.end.x-p.x-30.,S.SECOND)
		return
	if b.context.has("help"):
		S.fit(b,p,b.context.help,20,r.end.x-p.x-30.,S.SECOND)
		return
	var pad:bool=b.inputs.pad
	var hints:=[]
	if b.amount_edit:hints=[["0–9","Quantity"],["Enter","Set amount"],["Esc","Undo"]]
	elif b.manifest.active(b):
		hints=[["D-pad" if pad else "WASD","Select"],["LB RB" if pad else "Q E","Category"],
			["RS ← →" if pad else "F","Filter"],["RS ↑ ↓" if pad else "Z","Sort"]]
		if b.has_amount():
			hints.append(["LT RT" if pad else "← →","Quantity"])
			hints.append(["RS" if pad else "Ctrl A","All"])
			if b.page=="transfer":hints.append(["LS" if pad else "Shift click","Move spare"])
			elif not pad:hints.append(["0–9","Type amount"])
	else:
		hints.append(["D-pad" if pad else "WASD" if b.page=="desk" else "↑ ↓","Select"])
		if b.tabs.size()>1:hints.append(["LB RB" if pad else "Q E","Category"])
		if b.has_amount():
			hints.append(["← →","Quantity"])
			hints.append(["LT RT" if pad else "Shift ← →","±10"])
			if not pad:hints.append(["0–9","Type amount"])
			if b.page in ["inventory","transfer"]:hints.append(["RS" if pad else "Ctrl A","All"])
		elif b.page=="build":
			hints.append(["LT RT" if pad else "Z R","Rotate"])
			if not pad and not b.context.has("assign_slot"):hints.append(["1–0","Assign slot"])
		elif b.page=="blueprints" and b.current().get("id","").is_valid_int():hints.append(["RS" if pad else "P","Plan"])
		elif b.rows.size()>b.capacity:hints.append(["LT RT" if pad else "PgUp Dn","Page"])
		if not pad and b.page not in ["desk","earth","links"]:hints.append(["2× click","Use"])
	for pair in hints:
		var width:float=S.key_size(b,pair[0])+39.+b.measure(pair[1],19)
		if p.x+width>r.end.x-24.:break
		p.x+=S.hint(b,p,pair[0],pair[1])
	S.screw(b,r.end-Vector2(13,13),false)

func card(b,r:Rect2,e:Dictionary)->void:
	Cards.draw(b,r,e)
