extends RefCounted
## A stack has a stable row ID even as the quantities inside it change.
## Queue, relief and collection operations are separate from the cargo grid.
const S:=preload("res://scripts/frontier/ui/field_style.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Art:=preload("res://scripts/frontier/ui/studies.gd")
const Minerals:=preload("res://scripts/frontier/ui/mineral_icons.gd")
const PURPOSE:={
	"ore":"Iron-rich ore for frames, wiring and plates.",
	"basalt":"Dense aggregate for sintered tiles and seals.",
	"silica":"Glass feedstock for solar arrays and pressure seals.",
	"frame":"Carries structural loads in buildings and machinery.",
	"plate":"Clads structures and supports conveyor runs.",
	"seal":"Seals seams around pressurised panels and fittings.",
	"tiles":"Insulates the shell and equipment against heat.",
	"wire":"Connects electrical terminals and powers machinery.",
	"glass":"Protects solar cells and optical equipment.",
	"cartridge":"Charges the cabin during commissioning. Suit oxygen comes from a station or a supplied Hearth.",
	"suit_pack":"A component of the Traverse EVA tank. Build the tank in Connected Settlements. Fit it at a powered dock.",
	"oxygen_pack":"A five-minute reserve. Fit it to the emergency socket at a powered oxygen station or Hearth.",
	"ration":"One of your emergency meals. Eat it indoors to restore full health.",
	"produce":"Fresh greenhouse food. Eat it indoors for 35 health or prepare a meal at a galley.",
	"meal":"A prepared meal restores full health in a breathable room.",
	"tank_mk2":"Fit at a powered dock for 22½ minutes of walking oxygen.",
	"tank_mk3":"Fit at a powered dock for 30 minutes of walking oxygen.",
	"oxy_housing":"The oxygen station’s insulated electrolyser casing.",
	"life_kit":"Load the rack at Hearth or supply it by belt. Each kit supports one specialist for 30 minutes.",
	"cell":"Restores suit charge or powers a pressure test.",
	"regulator":"Controls gas pressure inside a new habitat.",
	"liner":"Forms the airtight inner skin of Hearth.",
}
const GROUPS:=["All","Samples","Parts","Field kit","Fluids"]
const ORDER:=["Name","Mass","Count"]
const OPERATION:={
	"supply":["deposit","All orders"],"supply_next":["forward","Next order"],
	"make_room":["withdraw","Make room"],"collect":["collect","Collect list"],
}
const RACK_LABELS:=["Sealed","In use","Incoming","Free"]
const SLOT_LABELS:=["Stored","Batch hold","Incoming","Free"]
const SLOT_INKS:=[S.READY,S.LACK,Color("9cd8f8"),S.MUTED]
var columns:=5
var depth:=3
var start:=0
var stacks:=0
var cells:Array=[]
var counts:Array[int]=[]
var cycle:Array[int]=[]
var _index:={}
var _axis:=0
var _order_axis:=0

func active(b)->bool:
	return b.page=="transfer" or (b.page=="inventory" and b.tab==0)

# Only reorder the visible stacks. The work-order actions above and below
# the grid keep their places, and a selection follows the material ID.
func sorted_keys(b,stock:Dictionary)->Array:
	var keys:=stock.keys()
	var mode:int=b.context.get("sort",0)
	var values:={}
	for key in keys:
		var amount:float=stock[key]
		values[key]=amount*b.w.net.items[key].kg if mode==1 else (amount if mode==2 else 0.)
	keys.sort_custom(func(a,c):
		if values[a]!=values[c]:return values[a]>values[c]
		return b.w.item(a)<b.w.item(c))
	return keys

func _sort(b,direction:int)->void:
	b.context.sort=posmod(b.context.get("sort",0)+direction,ORDER.size())
	b.rebuild()
	b.effect()

static func _group(w:Node,key:String)->int:
	var item:Dictionary=w.net.items[key]
	if key in Minerals.INDEX:return 1
	if item.group=="field":return 3
	return 4 if item.fluid else 2

static func family_label(w:Node,key:String)->String:
	return GROUPS[_group(w,key)]

func prepare()->void:
	counts=[0,0,0,0,0]

func includes(b,key:String)->bool:
	var group:=_group(b.w,key)
	counts[group]+=1
	counts[0]+=1
	var mask:int=b.context.get("family",0)
	return not mask or mask==group

func arrange(b)->void:
	columns=5 if b.span.x>=1670. or b.span.x<1. else 4
	start=0
	stacks=0
	for item in b.rows:
		if item.id.begins_with("stack/"):stacks+=1
		elif not stacks:start+=1
	var lower:int=b.rows.size()-start-stacks
	# Down follows the column. At its bottom, move to the next column's
	# head. Repeating one direction reaches every stack, even on scant
	# loads and ragged final rows. Left and right traverse the visual rows.
	cells=[]
	cycle.clear()
	if start:cells.append(range(start))
	for i in range(start,start+stacks,columns):
		cells.append(range(i,mini(start+stacks,i+columns)))
	if lower:cells.append(range(start+stacks,b.rows.size()))
	for x in columns:
		for line in cells:
			if x<line.size():cycle.append(line[x])
	reveal(b)

func reveal(b)->void:
	if not stacks:
		b.top=0
		return
	var total:=ceili(float(stacks)/columns)
	var first:int=maxi(0,b.top-start)/columns
	var pick:int=clampi(b.selected-start,0,stacks-1)/columns
	first=clampi(first,maxi(0,pick-depth+1),mini(pick,maxi(0,total-depth)))
	b.top=start+first*columns
	b.capacity=depth*columns

func move(b,dir:Vector2i)->void:
	if cycle.is_empty():return
	if dir.x and cycle.size()==1 and b.has_amount():
		b.adjust(dir.x)
	elif dir.x:
		b.choose(posmod(b.selected+dir.x,cycle.size()))
	elif dir.y:
		b.choose(cycle[posmod(cycle.find(b.selected)+dir.y,cycle.size())])
	reveal(b)

func page(b,delta:int)->void:
	if cycle.is_empty():return
	b.choose(clampi(b.selected+delta*depth*columns,0,b.rows.size()-1))
	reveal(b)

func pan(b,row:int)->void:
	if not stacks:return
	var offset:int=clampi(b.selected-b.top,0,b.capacity-1)
	b.top=start+row*columns
	b.choose(clampi(b.top+offset,start,start+stacks-1))
	reveal(b)

func _filter(b,group:int)->void:
	if group==b.context.get("family",0):return
	b.context.family=group
	b.top=0
	b.selected=0
	b.message=""
	b._reset_detail()
	b.rebuild(false)
	b.effect()

func _next_filter(b,direction:int)->void:
	if counts.is_empty():return
	var current:int=b.context.get("family",0)
	for i in range(1,GROUPS.size()):
		var n:=posmod(current+direction*i,GROUPS.size())
		if n==0 or counts[n]:
			_filter(b,n)
			return

func handle(b,e:InputEvent)->bool:
	if e is InputEventKey and e.pressed:
		var key:Key=e.keycode if e.keycode!=KEY_NONE else e.physical_keycode
		match key:
			KEY_Z:
				if not e.echo:_sort(b,-1 if e.shift_pressed else 1)
				return true
			KEY_F:
				if not e.echo:_next_filter(b,-1 if e.shift_pressed else 1)
				return true
			KEY_U:
				if b.page=="inventory" and not e.echo:_inspect(b)
				return true
			KEY_MINUS,KEY_LEFT,KEY_KP_SUBTRACT,KEY_EQUAL,KEY_PLUS,KEY_RIGHT,KEY_KP_ADD:
				if b.has_amount():
					var d:=-1 if key in [KEY_MINUS,KEY_LEFT,KEY_KP_SUBTRACT] else 1
					b.adjust(d*10 if e.shift_pressed else d)
				return true
			KEY_ENTER,KEY_KP_ENTER:
				if e.shift_pressed and b.page=="transfer":
					if not e.echo:_quick(b)
					return true
	if e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_LEFT_STICK:
		if b.page=="inventory":_inspect(b)
		else:_quick(b)
		return true
	if e is InputEventJoypadMotion and e.axis==JOY_AXIS_RIGHT_X:
		var x:=signi(roundi(e.axis_value)) if absf(e.axis_value)>.66 else 0
		if x and x!=_axis and not _order_axis:_next_filter(b,x)
		_axis=x
		return true
	if e is InputEventJoypadMotion and e.axis==JOY_AXIS_RIGHT_Y and b.note_count<=1:
		var y:=signi(roundi(e.axis_value)) if absf(e.axis_value)>.66 else 0
		if y and y!=_order_axis and not _axis:_sort(b,y)
		_order_axis=y
		return true
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and e.shift_pressed and b.page=="transfer":
		var pick:Dictionary=b.hit(e.position/b.units)
		if not pick.get("id","").begins_with("row/stack/"):return false
		if pick.i>=b.rows.size() or "row/"+b.rows[pick.i].id!=pick.id:
			b.tip("Stock changed. Choose the item again.")
			return true
		b.choose(pick.i)
		if not e.double_click:_quick(b)
		return true
	return false

func control(b,key:String)->bool:
	if key.begins_with("family/"):
		_filter(b,int(key.get_slice("/",1)))
	elif key=="sort":_sort(b,1)
	elif key=="use_index":_inspect(b)
	elif key=="quick":_quick(b)
	else:return false
	return true

func _uses(w:Node,key:String)->Dictionary:
	if key not in _index:
		var products:=[]
		var designs:=[]
		for recipe in w.net.recipes.values():
			if key in recipe.inputs:products.append(recipe.id)
		for id in w.works.cards:
			if key in w.works.cards[id].cost:designs.append(id)
		_index[key]={"products":products,"designs":designs}
	var found:Dictionary=_index[key]
	var products:=[]
	for id in found.products:
		var r:Dictionary=w.net.recipes[id]
		if r.era<=w.era() and (not r.alternate or w.sandbox or w.net.learned.get(id,false)):products.append(id)
	var unlocked:Array=[]
	for id in found.designs:
		if w.works.cards[id].era<=w.era():unlocked.append(id)
	return {"products":products,"designs":unlocked}

func purpose(w:Node,key:String)->String:
	if key in PURPOSE:return PURPOSE[key]
	var uses:=_uses(w,key)
	if not uses.products.is_empty():return "Ingredient for "+w.net.recipes[uses.products[0]].name.to_lower()+"."
	if not uses.designs.is_empty():return "Construction part for "+w.works.cards[uses.designs[0]].name+"."
	if w.ops.is_rare(key):return "Take this find to a lab or compatible machine."
	return "No unlocked uses yet."

func _inspect(b)->void:
	var key:String=b.current().get("id","")
	if not key.begins_with("stack/"):return
	key=key.trim_prefix("stack/")
	var data:=_uses(b.w,key)
	if not data.products.is_empty():b.child("catalog",{"ingredient":key,"unlocked_only":true})
	elif not data.designs.is_empty():b.child("build",{"ingredient":key})
	elif key in ["cell","cartridge"]:b.change_tab(1)
	else:b.tip("No recipes for "+b.w.item(key))

func _quick(b)->void:
	if b.page!="transfer":return
	var id:String=b.current().get("id","")
	if not id.begins_with("stack/"):return
	# Recheck the live stack against orders before a shortcut can spend
	# stock. Quick moves may take surplus only. An explicit amount remains
	# available if the operator really wants to override a reservation.
	b.rebuild()
	var row:Dictionary=b.current()
	if row.get("id","")!=id:
		b.tip("Stock changed. Review the remaining stacks.")
		return
	if not row.verb.begins_with("Move"):
		b.tip("Queue a batch before loading." if row.get("details",{}).has("batch") else "Review this item before transferring.")
		return
	var offer:=projected(b,row)
	if offer.get("disabled",false):
		b.tip(offer.get("blocked","Review this item before transferring."))
		return
	var key:=id.trim_prefix("stack/")
	var source:int=b.subject() if b.tab==0 else 1
	var count:int=b.w.ops.stock(source).get(key,0)
	var free:int=row.get("room",{}).get("free",count)
	if free<=0:
		b.tip("All units reserved. Set an amount to take them manually.")
		return
	if b.tab==1 and b.subject() in b.w.net.machines:
		var space:Dictionary=b.w.ops.depot_room(b.subject(),key,free)
		if not space.is_empty():free=mini(free,space.room)
		if not free:
			b.tip("Storage full. Review intake limits.")
			return
	var saved:Dictionary=b.context
	var amount:int=b.quantity()
	saved.n=free
	b.effect("submit")
	b.invoke(id,false)
	saved.n=amount
	if b.visible:b.rebuild()

# Take still lists the entire hold, including spent returns. In Store the
# hand-carry destination is the rack. An opened kit still occupies one bay.
func receiving_slots(w:Node,id:int,take:bool)->Dictionary:
	if id not in w.net.machines:return {}
	var m:Dictionary=w.net.machines[id]
	if w.net.Holds.owns(m):return w.net.Holds.ledger(w.net,id)
	if take or m.get("site_kind","")!="hearth":return w.net.manual_buffer(id)
	return {"rack":true,"capacity":w.districts.RACK,"stored":m.stock.get("life_kit",0),
		"processing":m.get("opened_kits",0),"incoming":w.net.incoming(id).get("life_kit",0),
		"free":w.net.manual_space(id,"life_kit")}

func draw(b,r:Rect2)->void:
	var inner:=r
	var outgoing:bool=b.page=="transfer"
	var slots:Dictionary=receiving_slots(b.w,b.subject(),b.tab==0) if outgoing else {}
	if outgoing:_holds(b,Rect2(inner.position,Vector2(inner.size.x,77)),slots)
	else:mass(b,Rect2(inner.position,Vector2(inner.size.x,77)))
	inner=inner.grow_individual(0,-79.,0,0)
	if not slots.is_empty():inner=inner.grow_individual(0,-39.,0,0)
	_filters(b,Rect2(inner.position,Vector2(inner.size.x,60.)))
	inner=inner.grow_individual(0,-70.,0,0)
	if start:
		_operations(b,Rect2(inner.position,Vector2(inner.size.x,78.)),range(start))
		inner=inner.grow_individual(0,-90.,0,0)
	if b.rows.size()>start+stacks:
		_operations(b,Rect2(inner.position.x,inner.end.y-76.,inner.size.x,76.),range(start+stacks,b.rows.size()))
		inner=inner.grow_individual(0,0,0,-88.)
	depth=maxi(2,floori((inner.size.y+8.)/146.))
	b.capacity=columns*depth
	reveal(b)
	var total:=ceili(float(stacks)/columns)
	if total>depth:
		var rail:float=b.rail_width(20.)
		var strip:=Rect2(inner.end.x-rail,inner.position.y,rail,inner.size.y)
		b.scrollbar(strip,maxi(0,b.top-start)/columns,depth,total)
		inner=inner.grow_individual(0,0,-rail-9.,0)
	var step:=(inner.size+Vector2.ONE*7.)/Vector2(columns,depth)
	var pack:Dictionary=b.w.ops.stock(1)
	var local:Dictionary=b.w.ops.stock(b.subject()) if outgoing else {}
	for i in b.capacity:
		var at:=inner.position+Vector2(i%columns,i/columns)*step
		var box:=Rect2(at,step-Vector2.ONE*7.)
		if b.top+i>=start+stacks:
			if stacks:
				# Free space reads as an empty bed, never as a slot waiting for a part.
				b.draw_rect(box,Color("11191d"))
				continue
			continue
		_tile(b,box,b.top+i,pack,local,outgoing)
	if not stacks:
		var at:=inner.get_center()
		S.Marks.draw(b,"pack",Rect2(at-Vector2(36,109),Vector2.ONE*72.),S.MUTED)
		var note:="No matches" if b.query!="" or b.context.get("family",0) else "Empty hold" if outgoing and b.tab==0 else "Pack empty"
		if note=="Empty hold":
			if slots:note="Nothing ready to take"
			elif b.subject() in b.w.hab.drawers.holds:note="Drawer empty"
		b.copy(at,note,28,S.TEXT,b.strong,.5)
		if b.context.get("family",0):
			S.button(b,Rect2(at+Vector2(-109,36),Vector2(218,51)),"Show all","family/0")

func _filters(b,r:Rect2)->void:
	var sorter:=Rect2(r.end.x-127.,r.position.y,127.,r.size.y)
	var method:int=b.context.get("sort",0)
	b.area(sorter,"sort")
	b.draw_rect(sorter,S.RIM if b.hovered=="sort" else S.KEY)
	S.Marks.draw(b,"swap",Rect2(sorter.position+Vector2(11.,(r.size.y-27.)*.5),Vector2.ONE*27.),S.READY)
	b.copy(sorter.get_center()+Vector2(15.,0),ORDER[method],20,S.TEXT,b.strong,.5)
	r=r.grow_individual(0,0,-134.,0)
	var n:=GROUPS.size() if counts[4] or b.context.get("family",0)==4 else GROUPS.size()-1
	var step:=r.size.x/n
	for i in n:
		var box:=Rect2(r.position.x+step*i,r.position.y,step-3.,r.size.y)
		var key:="family/"+str(i)
		var active_filter:bool=b.context.get("family",0)==i
		if counts[i] or active_filter or i==0:b.area(box,key)
		var inside:=D.PAPER if active_filter else D.STEEL if b.hovered==key else D.LIFT
		var ink:=S.DEEP if active_filter else S.TEXT if counts[i] else S.MUTED
		b.draw_rect(box,inside)
		var label:String=GROUPS[i]+"   "+str(counts[i])
		S.fit(b,box.get_center(),label,20,box.size.x-11.,ink,b.strong,.5)
		if active_filter:b.draw_rect(Rect2(box.position,Vector2(box.size.x,4.)),S.ACCENT)

func _operations(b,r:Rect2,order:Array)->void:
	if order.is_empty():return
	var step:=(r.size.x+6.)/order.size()
	for j in order.size():
		var index:int=order[j]
		var box:=Rect2(r.position.x+step*j,r.position.y,step-6.,r.size.y)
		var entry:Dictionary=b.rows[index]
		var item:Array=OPERATION.get(entry.id,["collect",entry.name])
		var key:String="row/"+entry.id
		var chosen:bool=b.selected==index
		b.area(box,key,index)
		b.draw_rect(box,D.PAPER if chosen else D.STEEL if b.hovered==key else D.LIFT)
		if chosen:b.draw_rect(Rect2(box.position,Vector2(6,box.size.y)),S.ACCENT)
		elif b.hovered==key:b.draw_rect(box,S.ACCENT,false,2.)
		var color:=S.DEEP if chosen else S.TEXT
		var p:=Vector2(box.position.x+14,box.get_center().y)
		S.Marks.draw(b,item[0],Rect2(p-Vector2(0,19),Vector2.ONE*38),color)
		var width:=box.size.x-74.
		S.fit(b,p+Vector2(48,-13),item[1],21,width,color,b.strong)
		var desc:String=entry.readout
		if entry.id=="make_room":desc=entry.note.get_slice("·",0)
		S.fit(b,p+Vector2(48,14),desc,19,width,S.lamps(b,entry,chosen),b.strong)

func _tile(b,box:Rect2,index:int,pack:Dictionary,hold:Dictionary,both:bool)->void:
	var e:Dictionary=b.rows[index]
	var key:String=e.id.trim_prefix("stack/")
	var id:String="row/"+e.id
	var sel:bool=index==b.selected
	var hot:bool=b.hovered==id
	var take:bool=both and b.tab==0
	var qty:int=(hold if take else pack).get(key,0)
	var other:int=(pack if take else hold).get(key,0)
	var tile:=D.PAPER if sel else D.STEEL if hot else D.LIFT
	b.area(box,id,index)
	b.draw_rect(box,tile)
	b.draw_rect(Rect2(box.position,Vector2(box.size.x,3.)),D.ORANGE if sel else D.LIFT)
	if sel:b.draw_rect(box,D.ORANGE,false,3.)
	elif hot:b.draw_rect(box,S.FOCUS,false,2.)
	var ink:=S.DEEP if sel else S.TEXT
	var sub:=S.PRINT if sel else S.SECOND
	# The name is the essential cue when shapes or colours are similar.
	# Keep two readable rows before borrowing space from the drawing.
	var px:=22
	var lines:PackedStringArray=b.wrap_text(e.name,px,box.size.x-13.,b.strong)
	while px>18 and lines.size()>2:
		px-=1
		lines=b.wrap_text(e.name,px,box.size.x-13.,b.strong)
	if lines.size()>2:lines=PackedStringArray([lines[0]," ".join(lines.slice(1))])
	var pitch:=float(px+2)
	var y:=box.end.y-21. if lines.size()==1 else box.end.y-18.-pitch
	var end:=y-pitch*.55
	var label_h:=box.end.y-end+4.
	b.draw_rect(Rect2(box.position.x+4,end-2,box.size.x-8,label_h-6.),Color(tile.lerp(S.DEEP,.13)))
	for line in mini(2,lines.size()):
		S.fit(b,Vector2(box.get_center().x,y),lines[line],px,box.size.x-11.,ink,b.strong,.5,17)
		y+=pitch
	var value:=str(qty)
	var amount_px:=maxi(23,D.key_pixels(b))
	var right:float=b.measure(value,amount_px,D.TITLE)+15.
	var badge:=Rect2(box.end.x-right-8.,box.position.y+8.,right,29.)
	var at:=Vector2(box.position.x+8,badge.get_center().y)
	if both:
		S.Marks.draw(b,"pack" if take else "inventory",Rect2(at-Vector2(0,12),Vector2.ONE*24.),sub)
		S.fit(b,at+Vector2(29,0),str(other),18,badge.position.x-at.x-31.,sub,b.strong)
	var reserved:bool=e.get("room",{}).get("free",qty)<qty
	var image:=box.grow_individual(-6.,-26.,-6.,-label_h+2.)
	if image.size.y>80.:image=image.grow_individual(0,7.,0,0)
	Art.specimen(b,key,image.get_center(),minf(image.size.x,image.size.y))
	b.draw_rect(badge,D.PAPER if sel else D.LIFT)
	b.copy(badge.get_center(),value,amount_px,ink,D.TITLE,.5)
	if e.details.get("goal",0)>0:_job_flag(b,at,S.DARK_ACCENT if sel else S.ACCENT)
	if reserved:
		var lock:=Rect2(box.position.x+8.,end-33.,28.,28.)
		b.draw_rect(lock,S.DEEP)
		S.Marks.draw(b,"lock",lock.grow(-3.),S.LACK)

func _holds(b,r:Rect2,slots:Dictionary)->void:
	var w:Node=b.w
	var subject:int=b.subject()
	var span:=floorf(r.size.x*.48)
	var local:=Rect2(r.position,Vector2(span,r.size.y))
	var pack:=Rect2(r.end.x-span,r.position.y,span,r.size.y)
	var at:=Vector2(local.position.x+5.,local.position.y+19.)
	S.Marks.draw(b,"inventory",Rect2(at-Vector2(0,16),Vector2.ONE*34.),S.SECOND)
	var name:="Hold"
	var ratio:=0.
	var note:=""
	if not slots.is_empty():
		name="Kit rack" if slots.get("rack",false) else "Storage"
		note="%d / %d free"%[slots.free,slots.capacity]
		ratio=1.-float(slots.free)/maxi(slots.capacity,1)
	elif subject in w.hab.drawers.holds:
		var limit:int=w.hab.drawers.CAPACITY
		var used:int=limit-w.hab.drawers.space(subject)
		name="Drawer"
		note="%d / %d slots"%[used,limit]
		ratio=float(used)/limit
	elif subject==w.freight.vehicle:
		name="Rover"
		var weight:float=w.pilot.mass(w.freight.cargo)
		note="%.1f / %.0f kg"%[weight,w.freight.capacity()]
		ratio=weight/maxf(1.,w.freight.capacity())
	else:
		name="Case"
		note="%.1f kg"%w.pilot.mass(w.ops.stock(subject))
	var width:float=span-77.-b.measure(note,20,b.strong)
	S.fit(b,at+Vector2(47,1),name,21,width,S.TEXT,b.strong)
	b.copy(Vector2(local.end.x-7.,at.y+1),note,20,S.LACK if ratio>=.9 else S.TEXT,b.strong,1.)
	var rail:=Rect2(at.x,at.y+27,span-13.,11.)
	if slots:_slots(b,rail,r.size.x-10.,slots)
	else:S.band(b,rail,ratio,S.LACK if ratio>=.9 else S.READY,12 if subject in w.hab.drawers.holds else 16)
	var arrow:=Rect2(r.get_center()-Vector2(17,18),Vector2.ONE*34.)
	S.Marks.draw(b,"forward" if b.tab==0 else "back",arrow,S.ACCENT)
	mass(b,pack)

# The machine holds space for the larger of the charged inputs and
# expected output. Only a stored parcel can appear as a stack below.
func _slots(b,rail:Rect2,width:float,slots:Dictionary)->void:
	var labels:=RACK_LABELS if slots.get("rack",false) else SLOT_LABELS
	var figures:=[slots.stored,slots.processing,slots.incoming,slots.free]
	var scale:=rail.size.x/maxi(slots.capacity,1)
	var step:=width*.25
	var x:=rail.position.x
	b.draw_rect(rail,S.DEEP)
	for i in figures.size():
		var p:=rail.position+Vector2(step*i,39.)
		var ink:Color=SLOT_INKS[i]
		var label:String=labels[i]+"   "+str(figures[i])
		var swatch:=Rect2(p-Vector2(0,6),Vector2.ONE*12.)
		if i==3:b.draw_rect(swatch,ink,false,2.)
		else:b.draw_rect(swatch,ink)
		S.fit(b,p+Vector2.RIGHT*21.,label,20,step-27.,S.TEXT if figures[i] else S.MUTED,b.strong)
		if i==3 or not figures[i]:continue
		var w:=minf(rail.end.x-x,scale*figures[i])
		if w>0.:b.draw_rect(Rect2(x,rail.position.y,w,rail.size.y),ink)
		x+=w
	var ticks:int=slots.capacity if slots.capacity<=24 else 16
	for j in range(1,ticks):
		b.draw_rect(Rect2(rail.position.x+rail.size.x*j/ticks,rail.position.y,1.75,rail.size.y),S.METAL)

func _job_flag(b,at:Vector2,ink:Color)->void:
	b.draw_colored_polygon(PackedVector2Array([at+Vector2(0,-13),at+Vector2(19,-13),at+Vector2(19,11),at+Vector2(9,4),at+Vector2(0,11)]),ink)

func _suit_readout(b,r:Rect2,key:String)->void:
	var cell:=key=="cell"
	var pilot=b.w.pilot
	var ratio:=clampf(pilot.charge if cell else pilot.oxygen_fraction(),0.,1.)
	var full:bool=pilot.charge>.999 if cell else pilot.oxygen_fraction()>.999
	var at:=r.position+Vector2(0.,22.)
	var name:="Suit charge" if cell else "Suit oxygen"
	D.fit(b,at,name,25,r.size.x*.61,D.INK,b.strong)
	D.fit(b,at+Vector2.RIGHT*r.size.x,"%d%%"%roundi(100.*ratio),27,r.size.x*.35,D.INK,D.TITLE,1.)
	var rail:=Rect2(r.position+Vector2.DOWN*49.,Vector2(r.size.x,12.))
	b.draw_rect(rail,D.FAINT)
	rail.size.x*=ratio
	b.draw_rect(rail,D.GREEN if ratio>.30 else D.RED)
	if r.size.y>=106.:
		var note:="Suit full   ·   Keep as a spare" if full else ("Equipment   /   Fit cell" if cell else "Equipment   /   Emergency socket")
		D.fit(b,r.position+Vector2.DOWN*87.,note,22,r.size.x,D.NOTE,b.strong)

func recipes(b,r:Rect2,key:String)->void:
	if r.size.y<75.:return
	var uses:=_uses(b.w,key)
	var parts:bool=not uses.products.is_empty()
	var list:Array=uses.products if parts else uses.designs
	if not list and key not in ["cartridge","cell"]:return
	var line:=r.position+Vector2(0,30)
	var heading:="Used in" if parts else "Construction" if list else "Field equipment"
	D.fit(b,line,heading,29,r.size.x-248.,D.INK,D.TITLE)
	var label:="View all %d"%list.size() if list else "Equipment"
	var button:=Rect2(r.end.x-212.,r.position.y,212.,60.)
	D.button(b,button,"use_index",label,"LS" if b.inputs.pad else "U")
	D.rule(b,r.position+Vector2(0,61.),r.size.x)
	if not list and r.size.y>=142.:
		_suit_readout(b,r.grow_individual(0,-70.,0,0),key)
		return
	if r.size.y<143.:return
	var n:=mini(4,list.size())
	var span:=r.size.x/4.
	for i in n:
		var p:=Vector2(r.position.x+span*(i+.5),r.position.y+69.)
		var h:=minf(span-13.,r.size.y-125.)
		var box:=Rect2(p.x-h*.5,p.y,h,h)
		var id:String=list[i]
		var label_text:String
		if parts:
			var product:=S.product(b.w,id)
			Art.specimen(b,product,box.get_center(),box.size.y)
			label_text=b.w.item(product)
		else:
			S.Prints.draw(b,id,box)
			label_text=b.w.works.cards[id].name
		var lines:PackedStringArray=b.wrap_text(label_text,18,span-8.)
		for j in mini(lines.size(),2):
			D.fit(b,Vector2(p.x,box.end.y+16.+j*21.),lines[j],19,span-5.,D.INK,b.strong,.5,16)

func mass(b,r:Rect2)->void:
	var pilot=b.w.pilot
	var kg:float=pilot.load_kg()
	var limit:float=pilot.load_limit
	var value:=kg/limit
	var strong:Color=S.LACK if value>.91 else S.TEXT
	var p:=r.position+Vector2(15,20)
	S.Marks.draw(b,"pack",Rect2(p-Vector2(0,17),Vector2.ONE*35),S.SECOND)
	b.copy(p+Vector2(47,1),"Carried",22,S.TEXT,b.strong)
	var total:="%.1f / %.0f kg"%[kg,limit]
	var end:=Vector2(r.end.x-14,p.y+1.)
	b.copy(end,total,22,strong,b.strong,1.)
	if pilot.reserved_kg>.001 and r.size.x>500.:
		var n:="%.1f kg reserved"%pilot.reserved_kg
		S.fit(b,p+Vector2(121,2),n,18,r.size.x-182.-b.measure(total,22,b.strong),S.LACK)
	elif b.page=="inventory" and b.tab==0:
		var spare:float=end.x-p.x-210.-b.measure(total,22,b.strong)
		if spare>=120.:
			for row in b.rows:
				if row.details.get("goal",0)<=0:continue
				_job_flag(b,p+Vector2(170,1),S.ACCENT)
				S.fit(b,p+Vector2(199,1),row.details.get("job","Current job"),21,spare,S.TEXT,b.strong)
				break
	var rail:=Rect2(p.x,p.y+26,r.size.x-29.,11.)
	b.draw_rect(rail,S.KEY)
	var held:float=pilot.reserved_kg
	var carried:float=clampf((kg-held)/limit,0.,1.)*rail.size.x
	b.draw_rect(Rect2(rail.position,Vector2(carried,11)),S.READY if value<.91 else S.LACK)
	if held>.001:
		var width:=minf(rail.size.x-carried,rail.size.x*held/limit)
		b.draw_rect(Rect2(rail.position.x+carried,rail.position.y,width,11),S.ACCENT)
	for i in range(1,20):
		b.draw_rect(Rect2(rail.position.x+i*rail.size.x/20.,rail.position.y,2.,rail.size.y),S.DEEP)


# Preview exactly the free space the transaction will check. Commands still
# go through the normal handler, including its fresh reach and stock tests.
func projected(b,entry:Dictionary,quantity:=-1)->Dictionary:
	if b.page!="transfer" or not entry.verb.begins_with("Move"):return entry
	var w:Node=b.w
	var key:String=entry.id.trim_prefix("stack/")
	var id:int=b.subject()
	var take:bool=b.tab==0
	var count:int=w.ops.stock(id if take else 1).get(key,0)
	var space:=count
	var reason:=""
	if take:
		space=w.pilot.room(key)
		reason="Pack full"
	elif id in w.hab.drawers.holds:
		space=w.hab.drawers.space(id)
		reason="Drawer full"
	elif id==w.freight.vehicle:
		var kg:float=w.freight.capacity()-w.pilot.mass(w.freight.cargo)
		space=maxi(0,floori((kg+.0001)/maxf(.01,w.net.items[key].kg)))
		reason="Rover full"
	elif id in w.net.machines:
		space=w.net.manual_space(id,key)
		if space==0:reason=w.ops.intake_reason(id,key)
	if not w.ops.within_reach(id):
		space=0
		reason="Out of reach"
	var requested:int=mini(count,b.quantity() if quantity<0 else quantity)
	var moved:=mini(space,requested)
	var free:=mini(space,entry.get("room",{}).get("free",count))
	var e:=entry.duplicate()
	e.move=moved
	e.spare=free
	e.verb="Move   ×%d"%moved if moved>0 else reason
	e.disabled=moved==0
	if not moved:e.blocked=reason
	elif requested>moved:e.blocked="Only %d of %d fit."%[moved,requested]
	return e
