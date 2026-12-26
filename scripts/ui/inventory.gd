extends "res://scripts/ui/navigator.gd"
## The panel reads the actual pack, cassette rack and nearby receivers.
## Selection is keyed by product. No preview owns any units of cargo.
const Yard:=preload("res://scripts/sim/yard.gd")
const Catalog:=preload("res://scripts/sim/catalog.gd")
const Line:=preload("res://scripts/sim/production.gd")
const Book:=preload("res://scripts/sim/process_book.gd")
const ROVER:=-1
const COLS:=4
const PAGE:=12
const ICONS:=["industry/ore","industry/cassette","industry/ice","metals/silica","metals/ilmenite",
	"volatiles/water","volatiles/oxygen","volatiles/hydrogen","metals/titanium","metals/glass",
	"metals/lenses","metals/valves","cargo/cast","cargo/electronics","cargo/cable",
	"cargo/refractory","cargo/reservoir","cargo/dewar"]
var sheet:Texture2D
var game:Node
var yard:Yard
var partner:=0
var stores:Array[int]=[]
var side:=0
var product:=""
var amount:=1
var lists:=[[],[]]
var page:=[0,0]
var panels:=[Rect2(),Rect2()]
var _drag:=""
var _drag_partner:=0
var _start:=Vector2.ZERO
var _mass_sort:=false
var _return:Control
var _refresh:=0.
var _receipt:=""
var _guard_until:=0.


func setup(world:Node) -> void:
	game=world
	yard=game.yard
	attach(game.inputs,game.audio)
	process_mode=Node.PROCESS_MODE_PAUSABLE
	hide()


func open() -> void:
	_return=game.panel if game.panel==game.desk else null
	game.show_panel(self)
	if not sheet and DisplayServer.get_name()!="headless":
		sheet=load("res://assets/identity/cargo.png")
	interface_scale=game.visor.interface_scale
	_drag=""
	message=""
	_guard_until=0.
	clear_page()
	refill()
	show()
	effect("submit")


func back() -> void:
	_drag=""
	if _return and is_instance_valid(_return):
		game.show_panel(_return)
		_return.show()
		_return.refill()
		_return=null
	else:game.close_panel()
	effect("back")


func near() -> Array[int]:
	var options:Array[int]=[]
	var feet:Vector3=game.actor.position
	if game.pilot.unlocked and game.pilot.rover.speed_mps<=.5 and feet.distance_to(game.pilot.rover.position)<=Yard.TAILGATE_RADIUS:
		options.append(ROVER)
	if game.pilot.driving:return options
	for source in [yard.units,yard.caches]:
		for id:int in source:
			var u:Dictionary=source[id]
			if u.position.distance_to(feet)>Yard.PACK_RADIUS or u.has("owner"):continue
			if u.get("kind","") in ["overpass","junction"]:continue
			if u.stock.is_empty() and u.get("kind","") not in ["depot","dispatch"]:
				# An empty standalone tool may still accept its first batch.
				if not yard.units.has(id) or not yard.pack.keys().any(func(k):return Line.accepts(u,k)):continue
			options.append(id)
	return options


func store() -> Dictionary:
	return yard.units.get(partner,yard.caches.get(partner,{}))


func stock(at:int) -> Dictionary:
	if at==0:
		var pack:=yard.pack.duplicate()
		if yard.frames>0:pack.frame=yard.frames
		return pack
	if partner==ROVER:return yard.truck
	return store().get("stock",{})


func title() -> String:
	if partner==ROVER:return "Kestrel S6"
	if partner==0:return "Nearby storage"
	var u:=store()
	return "%s  %02d"%[Catalog.noun(u.kind) if u.has("kind") else "Returned stock",partner]


func refill() -> void:
	var prior:=partner
	stores=near()
	if partner not in stores:partner=stores.front() if stores else 0
	if prior!=partner:
		page[1]=0
		_drag=""
		if side==1:product=""
	for i in 2:
		var hold:=stock(i)
		var goods:=hold.keys()
		goods.sort_custom(func(a:String,b:String)->bool:
			if _mass_sort:
				var ma:float=hold[a]*Catalog.CARGO[a].kg
				var mb:float=hold[b]*Catalog.CARGO[b].kg
				if ma!=mb:return ma>mb
			return Catalog.noun(a)<Catalog.noun(b))
		lists[i]=goods
		page[i]=mini(page[i],maxi(0,(goods.size()-1)/PAGE))
	if product not in lists[side]:
		if lists[side].is_empty():side=1-side
		product=lists[side][page[side]*PAGE] if not lists[side].is_empty() else ""
		amount=1
	if product!="":
		page[side]=lists[side].find(product)/PAGE
		amount=clampi(amount,1,stock(side).get(product,1))
	queue_redraw()


func update_nav(dt:float) -> void:
	super.update_nav(dt)
	_refresh-=dt
	if _refresh<=0.:
		_refresh=.20
		refill()


func pick(which:int,item:String) -> void:
	if item not in lists[which]:return
	if product!=item or side!=which:
		_guard_until=0.
		amount=1
	side=which
	product=item
	page[side]=lists[side].find(item)/PAGE
	effect()
	queue_redraw()


func move_focus(d:Vector2i) -> void:
	if product=="":return
	var i:int=lists[side].find(product)
	var j:=i+COLS*d.y+d.x
	var dest:=side
	if d.x and ((side==0 and d.x==1 and (i%COLS==COLS-1 or j>=lists[side].size())) or (side==1 and d.x<0 and i%COLS==0)):
		dest=1-side
		j=page[dest]*PAGE+(i%PAGE)/COLS*COLS+(COLS-1 if dest==0 else 0)
	if lists[dest].is_empty():return
	pick(dest,lists[dest][clampi(j,0,lists[dest].size()-1)])


func change_tab(by:int) -> void:
	if stores.size()<=1:return
	_guard_until=0.
	partner=stores[posmod(stores.find(partner)+by,stores.size())]
	page[1]=0
	if side==1:product=""
	amount=1
	_drag=""
	refill()
	effect()


func turn(which:int,by:int) -> void:
	if lists[which].size()<=PAGE:return
	var to:=clampi(page[which]+by,0,(lists[which].size()-1)/PAGE)
	pick(which,lists[which][to*PAGE])


func quantity(by:int) -> void:
	_guard_until=0.
	var total:int=stock(side).get(product,0)
	if not total:return
	if by:amount=clampi(amount+by,1,total)
	else:amount=1 if amount==total else total
	effect()


func fits() -> int:
	if product=="" or not partner:return 0
	var n:int=stock(side).get(product,0)
	if side==1:
		if product=="frame":return n
		return mini(n,yard.payload_room(product,false))
	if partner==ROVER:return mini(n,yard.payload_room(product,true))
	if not yard.units.has(partner):return 0
	return mini(n,Line.room(yard.units[partner],product))


func destination_note(n:int) -> String:
	if not partner:return ""
	if n==0:
		if side==1 or partner==ROVER:
			var room:float=Yard.PACK_LIMIT-Line.mass(yard.pack) if side==1 else Yard.TRUCK_LIMIT-Line.mass(yard.truck)
			return "One needs %.1f kg   /   %.1f kg free"%[Catalog.CARGO[product].kg,maxf(room,0.)]
		if not yard.units.has(partner):return "Returned stock is for collection only."
		if not Line.accepts(yard.units[partner],product):return "No inlet for this material."
		return "No free slots at this receiver."
	if n<amount:return "Room for %d. %d will stay here."%[n,amount-n]
	if product=="frame" and side==1:return "Transfers to the frame rack."
	var mass:float=Catalog.CARGO[product].kg*amount
	return "Selected load     %.1f kg"%mass


func transfer(all:=false) -> void:
	if product=="" or clock<_guard_until:return
	if not partner or partner not in near():
		tip("Approach a depot or park within 8 m of Kestrel.")
		refill()
		return
	var item:=product
	var origin:=side
	var store_id:=partner
	var destination:=title() if side==0 else ("Frame rack" if item=="frame" else "Field pack")
	var n:int=stock(side).get(product,0) if all else amount
	var p:Vector3=game.actor.position
	var vehicle:Vector3=game.pilot.rover.position
	var moved:=0
	if partner==ROVER:moved=yard.tailgate(product,p,vehicle,side==0,n)
	elif side==1:moved=yard.take(partner,product,p,vehicle,false,n)
	else:moved=yard.put(partner,product,p,vehicle,false,n)
	if moved<=0:
		tip(yard.last_error)
		effect("back")
	else:
		var amount_label:=str(moved) if n==moved else "%d of %d"%[moved,n]
		_receipt="Moved %s   ·   %s   →   %s"%[amount_label,Catalog.noun(item),destination]
		tip(_receipt,2.4)
		effect("submit")
	refill()
	# Repeating on the same stack is useful. When that stack empties, an
	# extra confirm must not move a different product or undo the transfer.
	if moved>0 and (side!=origin or product!=item or partner!=store_id):
		_guard_until=clock+.35


func secondary() -> void:
	if product=="":return
	var recipes:=Book.sources(product)
	if recipes.is_empty():recipes=Book.uses(product)
	if recipes.is_empty():
		tip("This item has no associated recipe.")
		return
	_drag=""
	game.open_recipe(0,recipes[0])


func accept(id:="",_p:=Vector2.ZERO) -> void:
	if id.begins_with("slot/"):
		var parts:=id.split("/")
		pick(int(parts[1]),parts[2])
		return
	match id:
		"close":back()
		"left":change_tab(-1)
		"right":change_tab(1)
		"less":quantity(-1)
		"more":quantity(1)
		"all":quantity(0)
		"recipe":secondary()
		"sort":
			_mass_sort=not _mass_sort
			refill()
		"p0","p1":turn(int(id[1]),-1)
		"n0","n1":turn(int(id[1]),1)
		"","move":transfer()


func intercept(ev:InputEvent) -> bool:
	if close_shortcut(ev,"inventory"):
		back()
		return true
	if ev is InputEventKey and ev.pressed:
		match ev.keycode:
			KEY_MINUS,KEY_BRACKETLEFT:quantity(-1)
			KEY_EQUAL,KEY_BRACKETRIGHT:quantity(1)
			KEY_F:quantity(0)
			KEY_T:
				if not ev.echo:accept("sort")
			_:return false
		return true
	if ev is InputEventJoypadButton and ev.pressed:
		match ev.button_index:
			JOY_BUTTON_Y:quantity(0)
			JOY_BUTTON_LEFT_STICK:quantity(-1)
			JOY_BUTTON_RIGHT_STICK:quantity(1)
			JOY_BUTTON_BACK:accept("sort")
			_:return false
		return true
	if ev is InputEventMouseMotion:
		pointer=ev.position/units
		hovered=hit(pointer).get("id","")
		queue_redraw()
		return true
	if ev is InputEventMouseButton:
		pointer=ev.position/units
		if ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and ev.pressed:
			var pane:=0 if panels[0].has_point(pointer) else 1
			turn(pane,1 if ev.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
			return true
		if ev.button_index==MOUSE_BUTTON_LEFT:
			if ev.pressed:
				var id:String=hit(pointer).get("id","")
				if id=="":return true
				accept(id)
				if id.begins_with("slot/"):
					# A live process may have consumed the clicked stack.
					if id!="slot/%d/%s"%[side,product]:return true
					if ev.shift_pressed or ev.double_click:transfer(true)
					else:
						_drag=product
						_drag_partner=partner
						_start=pointer
			else:
				if _drag!="" and _drag==product and partner==_drag_partner and panels[1-side].has_point(pointer):transfer()
				_drag=""
			return true
	return false


func _chip(rect:Rect2,text:String,id:String,primary:=false,enabled:=true) -> void:
	var armed:=enabled and hovered==id
	var bg:=PAPER if armed else COPPER
	if not primary:bg=Color("285064") if armed else Color("193345")
	if not enabled:bg=NAVY
	draw_rect(rect,bg)
	if enabled:area(rect,id)
	var ink:=INK if primary else PAPER
	copy(rect.get_center(),text,22,ink if enabled else FAINT,strong,.5)


func _icon(at:Vector2,item:String,extent:float) -> void:
	if not sheet:return
	var index:=ICONS.find(Catalog.CARGO[item].art)
	if index<0:return
	var uv:=Rect2(Vector2(index%5,index/5)*192.,Vector2(192.,192.))
	var tint:=Color("b8bbdf") if item=="basalt" else Color.WHITE
	draw_texture_rect_region(sheet,Rect2(at-Vector2.ONE*extent*.5,Vector2.ONE*extent),uv,tint)


func _slot(row:Rect2,pane:int,k:String,n:int) -> void:
	if k=="":
		draw_rect(row,Color(.055,.102,.14,.68))
		draw_rect(row,Color(BORDER,.16),false,1.6)
		return
	var ref_id:="slot/%d/%s"%[pane,k]
	var active:bool=side==pane and product==k
	var tint:Color=Catalog.CARGO[k].tone
	var glow:Color=COPPER if active else PAPER if hovered==ref_id else Color(tint,.32)
	draw_rect(row,Color("284359") if active else Color("142a3b"))
	draw_rect(row,glow,false,3. if active else 1.6)
	area(row,ref_id)
	var p:=row.position
	_icon(p+Vector2(64,44),k,82.)
	var label:=str(n)
	var w:=measure(label,22,SMALL)+17.
	var tag:=Rect2(Vector2(row.end.x-w-7.,p.y+8.),Vector2(w,29))
	draw_rect(tag,INK)
	copy(tag.get_center(),label,22,PAPER,SMALL,.5)
	var name_of_item:=Catalog.noun(k)
	var text_size:=20 if measure(name_of_item,20,strong)<=row.size.x-12. else 18
	if measure(name_of_item,text_size,strong)>row.size.x-9.:
		var lines:=wrap_text(name_of_item,17,row.size.x-8.,strong)
		for j in mini(2,lines.size()):
			copy(Vector2(row.get_center().x,p.y+91+j*18),lines[j],17,TEXT,strong,.5)
	else:copy(Vector2(row.get_center().x,p.y+101),name_of_item,text_size,TEXT,strong,.5)


func _grid(p:Vector2,i:int) -> void:
	var rect:=Rect2(p,Vector2(626,560))
	panels[i]=rect
	draw_rect(rect,Color("0b1924"))
	draw_rect(rect,COPPER if i==side and product!="" else BORDER,false,1.6)
	var hold:=stock(i)
	var ratio:=0.
	var count:=""
	if i==0 or partner==ROVER:
		var weight:=Line.mass(yard.pack if i==0 else yard.truck)
		var limit:=Yard.PACK_LIMIT if i==0 else Yard.TRUCK_LIMIT
		ratio=weight/limit
		count="%.0f / %.0f kg"%[weight,limit]
	elif partner:
		var capacity:=Line.capacity(store()) if yard.units.has(partner) else 0
		var filled:=Line.count(hold)
		ratio=float(filled)/maxi(1,capacity) if capacity else 0.
		count=("%d / %d cases"%[filled,capacity]) if capacity else ("%d cases"%filled)
	clipped(p+Vector2(22,35),"Field pack" if i==0 else title(),29,388.,PAPER,strong)
	copy(p+Vector2(601,35),count,22,PAPER,SMALL,1.)
	draw_rect(Rect2(p+Vector2(22,64),Vector2(582,6)),NAVY)
	draw_rect(Rect2(p+Vector2(22,64),Vector2(582.*minf(1.,ratio),6)),OKAY if ratio<.85 else WARN)
	for j in PAGE:
		var key:int=page[i]*PAGE+j
		var item:String=lists[i][key] if key<lists[i].size() else ""
		var at:=p+Vector2(22+(j%COLS)*148,87+(j/COLS)*130)
		_slot(Rect2(at,Vector2(138,120)),i,item,hold.get(item,0))
	if hold.is_empty():
		var mid:=p+Vector2(313,279)
		draw_rect(Rect2(mid-Vector2(300,67),Vector2(600,132)),Color("0b1924"))
		if i==1 and not partner:
			copy(mid-Vector2.DOWN*22,"No storage in reach",28,PAPER,strong,.5)
			copy(mid+Vector2.DOWN*20,"Stand within 10 m of a depot or 8 m of Kestrel.",21,SUB,null,.5)
		else:
			copy(mid-Vector2.DOWN*19,"No cargo",27,PAPER,strong,.5)
			copy(mid+Vector2.DOWN*20,"Select an item in the other hold to transfer it.",20,SUB,null,.5)
	var note:="Frame rack    /    %d onboard"%yard.frames if i==0 else ""
	if i==1 and partner:
		note="Hold %d of %d"%[stores.find(partner)+1,stores.size()]
		if yard.jobs.has(partner) and not yard.jobs[partner].completed:note+="   /   Live order"
	clipped(p+Vector2(23,518),note,20,355.,SUB)
	if lists[i].size()>PAGE:
		_chip(Rect2(p+Vector2(396,494),Vector2(55,47)),"‹","p"+str(i),false,page[i]>0)
		copy(p+Vector2(500,518),"%d / %d"%[page[i]+1,ceili(lists[i].size()/float(PAGE))],19,TEXT,SMALL,.5)
		_chip(Rect2(p+Vector2(549,494),Vector2(55,47)),"›","n"+str(i),false,(page[i]+1)*PAGE<lists[i].size())


func _draw() -> void:
	if not game:return
	layout(Vector2(1400.,976.))
	areas.clear()
	draw_rect(Rect2(Vector2.ZERO,span),Color(.004,.01,.02,.65))
	var a:=center-Vector2(671,452)
	draw_rect(Rect2(a,Vector2(1342,904)),Color("08131d"))
	draw_rect(Rect2(a,Vector2(1342,904)),BORDER,false,1.5)
	draw_rect(Rect2(a,Vector2(126,5)),COPPER)
	copy(a+Vector2(34,39),"FIELD EQUIPMENT    /    CARGO",20,COPPER,SMALL)
	copy(a+Vector2(32,87),"Player inventory",41,PAPER,strong)
	_chip(Rect2(a+Vector2(497,45),Vector2(220,56)),("View" if inputs.pad else "T")+"   Sort by "+("name" if _mass_sort else "mass"),"sort")
	_chip(Rect2(a+Vector2(742,45),Vector2(178,56)),"LB   Previous" if inputs.pad else "Q   Previous","left",false,stores.size()>1)
	_chip(Rect2(a+Vector2(928,45),Vector2(178,56)),"RB   Next" if inputs.pad else "E   Next","right",false,stores.size()>1)
	_chip(Rect2(a+Vector2(1147,45),Vector2(163,56)),"B   Back" if inputs.pad else "Esc   Back","close")
	_grid(a+Vector2(32,129),0)
	_grid(a+Vector2(684,129),1)
	var p:=a+Vector2(33,714)
	if product!="":
		var row:Dictionary=Catalog.CARGO[product]
		_icon(p+Vector2(56,53),product,102.)
		clipped(p+Vector2(119,24),Catalog.noun(product),28,403.,PAPER,strong)
		var weight:="%.1f kg each"%row.kg
		if product=="frame" and side==0:weight="Portable frame rack"
		var n:int=stock(side).get(product,0)
		copy(p+Vector2(119,65),"%d available    /    %s"%[n,weight],20,row.tone)
		_chip(Rect2(p+Vector2(535,0),Vector2(57,62)),"−","less",false,amount>1)
		copy(p+Vector2(647,31),str(amount),27,PAPER,SMALL,.5)
		_chip(Rect2(p+Vector2(700,0),Vector2(57,62)),"+","more",false,amount<n)
		_chip(Rect2(p+Vector2(769,0),Vector2(127,62)),("Y" if inputs.pad else "F")+("   One" if amount==n else "   All"),"all",false,n>1)
		var limit:=fits()
		var count:=" "+str(mini(amount,limit)) if limit>0 else ""
		var action:=("A" if inputs.pad else "Enter")+("    Store"+count+" →" if side==0 else "    ← Take"+count)
		_chip(Rect2(p+Vector2(922,0),Vector2(353,62)),action,"move",true,limit>0)
		var warning:=limit<amount and (message=="" or message!=_receipt)
		clipped(p+Vector2(535,87),destination_note(limit),20,507.,WARN if warning else SUB)
		_chip(Rect2(p+Vector2(1052,88),Vector2(223,52)),"X   Recipes","recipe")
	var help:="D-pad selects    /    Click LS or RS to set quantity    /    Y selects all or one" if inputs.pad else "Select an item to move it. Drag across to transfer. Shift-click moves the stack."
	var tone:=TEXT if message.is_empty() else (OKAY if message==_receipt else WARN)
	clipped(p+Vector2(6,128),message if message else help,22,1020.,tone)
	if _drag!="" and pointer.distance_to(_start)>7.:
		draw_circle(pointer,42.,DARK)
		_icon(pointer,_drag,72.)
