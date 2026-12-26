extends RefCounted
## The survey log and assignments survive dismantling, moving to another
## district and power loss. No fuel is ever handled by the player.
const CONTACT:=1
const SCANNED:=2
const RECOVERED:=3
const RANGE:=235.
const READ_RANGE:=18.
const HAND_RANGE:=2.8
const POWER:=.35
const SITES:={
	"hopper":{"code":"H03","name":"Snipe","log":"The last descent","route":"snipe",
		"note":"A bent leg caught the rim. Snipe kept drilling on three feet. Its final wash caught both ice and carbon in one pass.",
		"process":"Cold trap wash"},
	"array":{"code":"R12","name":"Kite","log":"Crossed beams","route":"kite",
		"note":"One dish watched for Earth while the other followed the crawler. The team spun local rock into sleeves for the link cables.",
		"process":"Basalt loom"},
	"crawler":{"code":"C08","name":"Plover","log":"The last kilometre","route":"plover",
		"note":"The right track went slack. Plover coasted down the last slope and found a way to stretch scarce titanium into more cladding.",
		"process":"Bonded cladding"}
}
static var _sites:Dictionary={}
var logbook:Dictionary={}


static func site(key:String) -> Dictionary:
	if not _sites.has(key):
		var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://assets/relics/"+key+".json"))
		var rig:Dictionary=data.site
		var pos:=Vector2(rig.xz[0],rig.xz[1])
		var pad:Array=data.keepout_xz_m
		var stop:Array=data.anchors.Stand
		var stand:=pos+Vector2(stop[0],stop[2]).rotated(-rig.yaw)
		_sites[key]={"point":pos,"yaw":rig.yaw,"near":rig.field,"stand":stand,
			"center":pos+Vector2(pad[0],pad[1]).rotated(-rig.yaw),
			"size":Vector2(pad[2],pad[3])}
	return _sites[key]


static func reserves() -> Array:
	var result:=[]
	var id:=-10
	for key:String in SITES:
		var p:=site(key)
		var label:String=SITES[key].name
		var centre:Vector2=p.center
		var stand:Vector2=p.stand
		result.append({"position":Vector3(centre.x,0.,centre.y),"size":p.size,
			"yaw":p.yaw,"id":id,"reason":label+" survey site"})
		result.append({"position":Vector3(stand.x,0.,stand.y),"size":Vector2(2.,2.5),
			"yaw":p.yaw,"id":id-1,"reason":label+" recorder access"})
		id-=2
	return result


static func valid(data:Variant) -> bool:
	if not data is Dictionary:return false
	for k in data:
		if not k is String or not SITES.has(k):return false
		if not data[k] is int or data[k]<CONTACT or data[k]>RECOVERED:return false
	return true


func count() -> int:
	return logbook.values().count(RECOVERED)


func ready(key:String) -> bool:
	return logbook.get(key,0)==RECOVERED


func permits(route:String) -> bool:
	for key:String in SITES:
		if SITES[key].route==route:return ready(key)
	return true


func record(key:String,stage:int) -> bool:
	if not SITES.has(key) or stage not in [CONTACT,SCANNED,RECOVERED]:return false
	var prior:int=logbook.get(key,0)
	if stage<=prior or (stage==RECOVERED and prior<SCANNED):return false
	logbook[key]=stage
	return true
