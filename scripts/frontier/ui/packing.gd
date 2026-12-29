extends RefCounted
## The packing list is a reusable shopping list. Planning and pinning are
## independent of moving stock. Only a quoted local transfer spends cargo.
const MiningKit:=preload("res://scripts/frontier/sim/mining_kit.gd")
const EXAMPLES:={
	"walk":[0,"Long EVA","Start with a full tank. Take a spare cutter cell and plan your return to a refill valve.",
		{"item/cell":1}],
	"cabin":[0,"Cabin service","Take a spare cell and two gas cartridges for the cabin. Cabin gas cannot refill your suit.",
		{"item/cell":1,"item/cartridge":2}],
	"mine":[2,"Surface outpost","A small mine with local storage. Add belt and cable materials for longer spans.",
		MiningKit.MINE],
	"gallery":[5,"Gallery survey","A borer and two banks for a short expedition. Fit a cell in each bank. Check Drive speed for heat and power. Set a batch size to save charge between cuts.",
		MiningKit.GALLERY],
	"tern":[3,"Tern freight route","Two cargo stops and one vehicle. Use local power. If you have depots at the stops, reduce the quantity on this list.",
		{"design/terminal":2,"design/depot":2,"item/hauler":1}],
	"rail":[4,"Switchback freight line","Two bulk stops and a freight train with up to 180 m of track. Supply local power. Longer lines need more track and cable.",
		{"design/station":2,"design/depot":2,"item/frame":4,"item/motor":2,"item/cable":3,"item/railstock":1}],
}

# Both the preview and the packing action use this list. The socket takes
# a single fitted reserve. A cabin gas cartridge cannot be used on foot.
static func _example(w:Node,key:String)->Array:
	if key=="walk" and w.era()>=3 and not w.pilot.emergency:
		return [0,"Long EVA","Fit the oxygen cartridge at a powered dock. Check your return route before leaving.",
			{"item/cell":1,"item/oxygen_pack":1}]
	return EXAMPLES[key]

static func _entries(n:int)->String:
	return "1 entry" if n==1 else "%d entries"%n

static func _name(w:Node,line:String)->String:
	var key:=line.get_slice("/",1)
	if line.begins_with("design/"):return w.works.cards.get(key,{}).get("name",key.capitalize())
	return w.item(key)

static func _entry(b,line:String)->void:
	var w:Node=b.w
	var parts:Dictionary=w.works.packing_parts(line)
	var key:=line.get_slice("/",1)
	var building:=line.begins_with("design/")
	var qty:int=w.pilot.packing.get(line,0)
	var mass:float=w.pilot.mass(parts)
	var group:String=w.works.cards.get(key,{}).get("category","Building") if building else w.net.items.get(key,{}).get("group","Supply").capitalize()
	var details:=("%.2f kg each"%mass)
	if building:details+="\n"+w.goods(parts)
	if qty:details+="\n\nOn the list    /    %d    ·    %.2f kg"%[qty,qty*mass]
	if not building:details+="\n\nIn your pack    /    %d"%w.pilot.cargo.get(key,0)
	details+="\n\nAdjust the quantity below, then add or remove that many. Cargo stays where it is."
	var amount:int=b.quantity()
	var label:="Add ×%d"%amount if not parts.is_empty() else ""
	b.row(line,_name(w,line),"%s   ·   %.2f kg each"%[group,mass],details,label,"Remove ×%d"%mini(qty,amount) if qty else "","× %d"%qty if qty else "",b.OKAY)

static func _trip(b)->void:
	var w:Node=b.w
	var active:bool=w.pilot.checklist.has("trip")
	var lines:Dictionary=w.pilot.checklist.trip if active else w.pilot.packing
	var units:=0
	for key in lines:units+=lines[key]
	var status:="1 entry" if lines.size()==1 else "%d entries"%lines.size()
	var info:="Track a copy for one trip. Listed builds, connections, freight and supplies count as you use them. Moving cargo keeps it on the bill."
	if active:
		status="%d left    /    %.2f kg"%[units,w.pilot.mass(w.works.packing_bill(lines))]
		info="This trip uses a separate copy. The last entry clears the pin. Your packing list stays ready for next time."
	b.row("trip","This trip" if active else "One trip",status,info,"Plan remainder" if active else "Track once","End trip" if active else "","TRACKED" if active else "",b.OKAY,{"lines":lines})

static func _list(b,total:Dictionary)->void:
	var w:Node=b.w
	var lines:Dictionary=w.pilot.packing
	if lines.is_empty():
		b.row("empty","Start a list","Buildings and loose supplies","Pick a building or add loose supplies for the trip. You can also adapt one of the examples. The list stays with this save.","Buildings","Examples")
		if w.pilot.checklist.has("trip"):
			_trip(b)
			b.stores.collect_row(b)
			b.stores.collect_row(b,true)
		return
	var kg:float=w.pilot.mass(total)
	var pack:float=w.pilot.load_limit-w.pilot.reserved_kg
	var status:="Fits an empty pack" if kg<=pack else "Split the load or bring Kestrel"
	var note:="%.2f kg   ·   "%kg+status
	var details:="Track on visor keeps the full bill for repeat loads. For a checklist that shrinks as you build, choose One trip."
	var pinned:bool=w.pilot.checklist.has("packing")
	b.row("price","Expedition supplies",note,details,"Plan parts","Stop tracking" if pinned else "Track on visor","TRACKED" if pinned else "",b.OKAY,{"lines":lines})
	_trip(b)
	var active:bool=w.pilot.checklist.has("trip")
	b.stores.collect_row(b,false,not active)
	b.stores.collect_row(b,true,not active)
	for line in lines:_entry(b,line)
	var hint:="Clear the reusable list. Your current trip and cargo stay intact." if active else "Remove every entry and stop tracking this list. No items will move."
	b.row("clear","Clear list","Keep all cargo",hint,"Confirm clear" if b.context.get("clear_list",false) else "Clear")

static func populate(b)->void:
	var w:Node=b.w
	var total:Dictionary=w.works.packing_bill(w.pilot.packing)
	b.heading("Packing list","%s    /    %.2f kg"%[_entries(w.pilot.packing.size()),w.pilot.mass(total)],["Your list","Buildings","Supplies","Examples"])
	if b.tab==0:
		_list(b,total)
		return
	if b.tab==3:
		for key in EXAMPLES:
			var info:Array=_example(w,key)
			if info[0]>w.era():continue
			var combined:=MiningKit.merge(w.pilot.packing,info[3])
			var done:bool=combined==w.pilot.packing
			var kg:float=w.pilot.mass(w.works.packing_bill(info[3]))
			var details:={"lines":info[3],"after":w.pilot.mass(w.works.packing_bill(combined))}
			b.row("example/"+key,info[1],"%.2f kg   ·   %s"%[kg,_entries(info[3].size())],info[2],"Open list" if done else "Add to list","","LISTED" if done else "",b.OKAY,details)
		return
	var entries:=[]
	if b.tab==1:
		for key in w.works.cards:
			var c:Dictionary=w.works.cards[key]
			if c.era<=w.era() and not c.cost.is_empty():entries.append("design/"+key)
	else:
		for key in w.net.items:
			if not w.net.items[key].fluid and not w.ops.is_rare(key):entries.append("item/"+key)
	entries.sort_custom(func(x,y):return _name(w,x)<_name(w,y))
	for line in entries:_entry(b,line)

static func change(w:Node,line:String,delta:int)->String:
	var list:Dictionary=w.pilot.packing
	var limit:=100 if line.begins_with("design/") else 9999
	var count:=clampi(list.get(line,0)+delta,0,limit)
	if count and w.works.packing_parts(line).is_empty():return "Only solid cargo can go on the list"
	if count:list[line]=count
	else:list.erase(line)
	if list.is_empty() and w.pilot.checklist.has("packing"):w.pilot.checklist={}
	return _name(w,line)+"   ·   %d on list"%count

static func invoke(b,id:String,aux:bool)->void:
	var w:Node=b.w
	if id!="clear":b.context.erase("clear_list")
	match id:
		"empty":b.change_tab(-1 if aux else 1)
		"trip":
			if w.pilot.checklist.has("trip"):
				if aux:
					w.pilot.checklist={}
					b.tip("Trip ended. Packing list kept.")
				else:b.child("plan",w.pilot.checklist.duplicate(true))
			elif not aux and not w.pilot.packing.is_empty():
				w.pilot.checklist={"trip":w.pilot.packing.duplicate()}
				b.tip("Field trip pinned. Reusable list kept.")
		"price":
			if not aux:b.child("plan",{"packing":true})
			elif w.pilot.checklist.has("packing"):
				w.pilot.checklist={}
				b.tip("Tracking stopped")
			else:
				w.pilot.checklist={"packing":true}
				b.tip("Packing list on visor")
		"collect","stow":b.stores.invoke(b,id,aux)
		"clear":
			if not b.context.get("clear_list",false):
				b.context.clear_list=true
				b.tip("Select again to clear the list")
				return
			w.pilot.packing={}
			if w.pilot.checklist.has("packing"):w.pilot.checklist={}
			b.context.erase("clear_list")
			b.tip("List cleared   ·   cargo unchanged")
		_:
			if id.begins_with("example/"):
				var spec:Dictionary=_example(w,id.get_slice("/",1))[3]
				w.pilot.packing=MiningKit.merge(w.pilot.packing,spec)
				b.change_tab(1)
			else:b.tip(change(w,id,b.quantity()*(-1 if aux else 1)))
