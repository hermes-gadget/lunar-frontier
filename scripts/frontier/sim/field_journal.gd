extends RefCounted
## The pilot stores only heard calls, links to real field finds and explicit
## trail markers. Field transcripts are already authoritative in Specimens.
const Radio:=preload("res://scripts/audio/watch_channel.gd")
const Survey:=preload("res://scripts/frontier/geo/survey.gd")
const Sounding:=preload("res://scripts/frontier/geo/sounding.gd")
const Supply:=preload("res://scripts/frontier/sim/supply.gd")
const ATTACHMENTS:={
	"survey_industry":["A second harmonic","crystal","Fit the crystal to a working machine to speed up its cycle."],
	"survey_water":["Tracks in the cold trap","log","Recover the recorder and transcribe its survey notes."],
	"inez_seals":["Grains in the seal","inclusion","Install the inclusion on a waste-producing line for a better yield."],
	"sam_water":["A buried probe","instrument","Bring the instrument to a powered lab to research another method."],
	"survey_port":["The return signal","crystal","Use the crystal to increase output at a bottleneck."],
	"noor_welcome":["An unfinished traverse","log","Recover the record and read the crew’s last observation."],
}
const NAME_LIMIT:=24
const RADIUS:=54.
const TAGS:=["Leads","Logs","Radio","Markers"]
const LEADS:=0
const LOGS:=1
const RADIO:=2
const MARKERS:=3
var heard:={}
var markers:={}
var next_id:=1

func snapshot()->Dictionary:
	return {"heard":heard.duplicate(),"markers":markers.duplicate(true),"next_id":next_id}

func restore(data:Dictionary)->void:
	heard=data.get("heard",{}).duplicate()
	markers=data.get("markers",{}).duplicate(true)
	next_id=data.get("next_id",1)

static func _name(value:Variant)->bool:
	if not value is String or value.is_empty() or value.length()>NAME_LIMIT or value.strip_edges()!=value:return false
	for i in value.length():
		if value.unicode_at(i)<32 or value.unicode_at(i)>126:return false
	return true

static func _inside(pos:Variant)->bool:
	return pos is Vector3 and pos.is_finite() and maxf(absf(pos.x),absf(pos.z))<=8000. and absf(pos.y)<12000.

static func valid(data:Variant)->bool:
	if not data is Dictionary or not data.get("next_id") is int or data.next_id<1 or data.next_id>=2147483647:return false
	if not data.get("heard") is Dictionary or not data.get("markers") is Dictionary:return false
	var linked:={}
	for call_id in data.heard:
		var serial:Variant=data.heard[call_id]
		if not call_id is String or call_id not in Radio.LINES or not serial is String:return false
		if serial=="":continue
		if call_id not in ATTACHMENTS or linked.has(serial):return false
		var item:String=ATTACHMENTS[call_id][1]
		var n:=int(serial.get_slice("_",1))
		if n<0 or n>=Survey.FIELD[item] or serial!="%s_%03d"%[item,n]:return false
		linked[serial]=true
	for id in data.markers:
		if not id is int or id<1 or id>=data.next_id:return false
		var p:Variant=data.markers[id]
		if not p is Dictionary or p.size()!=3 or not is_same(p.get("marker"),id):return false
		if not _name(p.get("name")) or not _inside(p.get("pos")):return false
	return true

func receive(w:Node,call_id:String)->bool:
	if call_id in heard or call_id not in Radio.LINES:return false
	heard[call_id]=""
	if call_id not in ATTACHMENTS:return false
	var claimed:={}
	for serial in heard.values():claimed[serial]=true
	for note in w.ops.collection.notes.values():claimed[note.target]=true
	var item:String=ATTACHMENTS[call_id][1]
	var finds:Array=w.geo.nearest(item,w.geo.spawn,Survey.FIELD[item],"rare",claimed)
	if finds.is_empty():return false
	var chosen:Dictionary=finds.front()
	# Keep the first outing accessible on foot. Later calls may point into
	# a named lava tube where the field record actually lies.
	if call_id=="survey_industry":
		for site in finds:
			if site.depth<1.:
				chosen=site
				break
	heard[call_id]=chosen.id
	return true

func reconcile(w:Node)->void:
	# Pre-journal profiles retain played radio keys. Unheard queued calls
	# stay hidden until playback begins.
	for call_id in w.channel.played:receive(w,call_id)
	if w.channel.current!="":receive(w,w.channel.current)

func mark(pos:Vector3,label:String)->String:
	if not _inside(pos):return "Choose a point inside the survey area"
	if not _name(label):return "Enter a marker name"
	markers[next_id]={"marker":next_id,"name":label,"pos":pos}
	next_id+=1
	return ""

func rename(pilot:RefCounted,id:int,label:String)->String:
	if not markers.has(id):return "Marker no longer present"
	if not _name(label):return "Enter a marker name"
	markers[id].name=label
	if is_same(pilot.pin.get("marker"),id):pilot.pin.name=label
	return ""

func remove(pilot:RefCounted,id:int)->String:
	if not markers.erase(id):return "Marker no longer present"
	if is_same(pilot.pin.get("marker"),id):pilot.pin={}
	return ""

func fixture(w:Node,id:int,kind:String)->Dictionary:
	var q:={"kind":kind,"marker":id,"error":"","cost":{},"part":{},"receipt":{}}
	if not markers.has(id) or kind not in ["sign","lamp"]:
		q.error="Choose a marker and a sign or light"
		return q
	var tag:Dictionary=markers[id]
	q.cost=w.works.cards[kind].cost.duplicate()
	var delta:Vector3=w.actor.position-tag.pos
	if delta.length()>Supply.RADIUS:
		q.error="Move within 22 m of the marker"
		return q
	var turn:=posmod(roundi(atan2(-delta.x,-delta.z)/(PI*.5)),4)
	q.part={"kind":kind,"pos":tag.pos,"yaw":turn,"color":0,"label":tag.name}
	var offer:Dictionary=w.works.proposal([q.part])
	q.error=offer.error
	if q.error=="":
		q.receipt=offer.receipt
		if offer.receipt.missing:q.error="Need "+w.goods(offer.receipt.missing)
	return q

func install(w:Node,shown:Dictionary)->String:
	if not shown.get("marker") is int or not shown.get("kind") is String:return "Choose a marker"
	var q:=fixture(w,shown.marker,shown.kind)
	if q.error:return q.error
	if q!=shown:return "Site changed. Check placement again."
	return w.works.place([q.part])

static func _row(key:String,title:String,source:String,text:String,pin:Dictionary={},done:=false)->Dictionary:
	return {"key":key,"title":title,"source":source,"text":text,"pin":pin,"done":done,"radius":0.}

func _lead(w:Node,call_id:String)->Dictionary:
	var target:Dictionary=w.geo.survey.catalog.get(heard[call_id],{})
	if not target:return {}
	# One coarse search square, never a free exact rare-resource scan.
	var at:Vector3=target.anchor.snapped(Vector3(64.,.25,64.))
	var offset:Vector3=target.pos-at
	var data:Array=ATTACHMENTS[call_id]
	var title:String=data[0]
	var cave:String=target.name.get_slice(" · ",0) if target.depth>1. else ""
	var clue:="From the centre, follow bearing %03d° on the surface. "%Sounding.bearing(offset)
	if cave:clue="Enter %s. From the search centre, follow bearing %03d°. "%[cave,Sounding.bearing(offset)]
	var pin:={"name":title+" · search area","pos":at,"lead":call_id}
	var row:=_row(call_id,title,Radio.TITLES[call_id.get_slice("_",0)],clue+data[2],pin,target.amount==0)
	row.radius=RADIUS
	row.item=w.item(target.item)
	row.cave=cave
	return row

func pages(w:Node,query:="")->Array:
	var result:=[[],[],[],[]]
	for id in heard:
		var lead:=_lead(w,id) if heard[id]!="" else {}
		var speaker:String=Radio.TITLES[id.get_slice("_",0)]
		var text:String=Radio.LINES[id]
		if lead:
			lead.transcript=text
			result[LEADS].push_front(lead)
		var call_row:=_row(id,lead.get("title",text.left(38)),speaker,text,lead.get("pin",{}),lead.get("done",false))
		call_row.radius=lead.get("radius",0.)
		result[RADIO].push_front(call_row)
	var collection=w.ops.collection
	for entry in collection.Investigations.reports(w,collection):
		result[LEADS].push_front(entry)
		var call:=_row(entry.key,entry.title,entry.source,entry.transcript,entry.pin,entry.done)
		call.analysed=entry.analysed
		result[RADIO].push_front(call)
	var records:Dictionary=w.ops.collection.notes
	for id in records:
		var note:Dictionary=records[id]
		var find:Dictionary=w.geo.survey.catalog.get(note.target,{})
		if not find:continue
		var row:=_row(id,note.title,find.name,note.text,find.duplicate(),find.amount==0)
		result[LOGS].push_front(row)
	for id in w.ops.fragments:
		if w.ops.fragments[id]!="log":continue
		var log_row:=_row(id,"Field record %02d"%(int(id.get_slice("_",1))+1),"In pack","Transcribe this recorder to archive its text and locate the survey signal. The recorder leaves your pack.")
		log_row.unread=true
		result[LOGS].push_front(log_row)
	for id in markers:
		var p:Dictionary=markers[id]
		var where:="E %+.0f    N %+.0f    Height %+.1f m"%[p.pos.x,-p.pos.z,p.pos.y]
		result[MARKERS].push_front(_row(str(id),p.name,where,"A free digital marker. Stand nearby to fit a physical sign or light.",p.duplicate()))
	var terms:=query.to_lower().split(" ",false)
	if not terms.is_empty():
		for i in result.size():
			result[i]=result[i].filter(func(r):
				var entry:=" ".join([r.title,r.source,r.text,r.get("item",""),r.get("transcript","")]).to_lower()
				for term in terms:
					if not entry.contains(term):return false
				return true)
	return result
