extends RefCounted
## Shortcuts name designs. They never own a piece, recipe or paid stock.
## Keep the selected ten slots in the existing FORMAT 2 "hotbar" field.
## Older readers can still use them, and no slot is saved twice.
const DEFAULTS:=["Field","Structures","Factory","Freight"]
const NAME_LIMIT:=16
const SIZE:=10
var names:=DEFAULTS.duplicate()
var slots:=[{},{},{},{}]
var active:=0

func select(index:int)->void:
	active=posmod(index,names.size())

func rename(value:String,index:int)->String:
	var title:=value.strip_edges()
	if not title:return "Enter a hotbar name"
	if not _printable(title):return "Use up to %d printable characters"%NAME_LIMIT
	for i in names.size():
		if i!=index and names[i].nocasecmp_to(title)==0:return "That name is already in use"
	names[index]=title
	return ""

func snapshot()->Dictionary:
	var other:={}
	for i in slots.size():
		if i!=active and not slots[i].is_empty():other[i]=slots[i].duplicate()
	return {"active":active,"names":names.duplicate(),"other":other}

func restore(pilot:Dictionary)->void:
	var data:Dictionary=pilot.get("hotbars",{})
	active=data.get("active",0)
	names=data.get("names",DEFAULTS).duplicate()
	var other:Dictionary=data.get("other",{})
	for i in slots.size():
		slots[i]=pilot.get("hotbar",{}).duplicate() if i==active else other.get(i,{}).duplicate()

static func _printable(title:String)->bool:
	if title.is_empty() or title.length()>NAME_LIMIT or title!=title.strip_edges():return false
	for i in title.length():
		if title.unicode_at(i)<32 or title.unicode_at(i)>126:return false
	return true

static func _valid_slots(row:Variant)->bool:
	if not row is Dictionary or row.size()>SIZE:return false
	for key in row:
		if not key is int or key<0 or key>=SIZE:return false
		if not row[key] is String or row[key].is_empty() or row[key].length()>128:return false
	return true

static func valid(pilot:Dictionary)->bool:
	if not _valid_slots(pilot.get("hotbar",{})):return false
	if not pilot.has("hotbars"):return true
	if not pilot.hotbars is Dictionary:return false
	var data:Dictionary=pilot.hotbars
	if not data.get("active") is int or data.active<0 or data.active>=DEFAULTS.size():return false
	if not data.get("names") is Array or data.names.size()!=DEFAULTS.size():return false
	var used:={}
	for name in data.names:
		if not name is String or not _printable(name) or used.has(name.to_lower()):return false
		used[name.to_lower()]=true
	if not data.get("other") is Dictionary or data.other.size()>=DEFAULTS.size():return false
	for key in data.other:
		if not key is int or key<0 or key>=DEFAULTS.size() or key==data.active:return false
		if not _valid_slots(data.other[key]):return false
	return true
