extends RefCounted
## Telemetry recorder for the orbital desk. Calendar time belongs to the
## colony. This reader polls settled meters and never advances a simulation.
const S:=preload("res://scripts/frontier/orbit/watch_sample.gd")
const Inspection:=preload("res://scripts/frontier/orbit/watch_panel.gd")
const SAMPLE:=3.
const LOG:=32
const SAVED_CONTACTS:=128
const QUIET:=90.
const MAX_ID:=2147483647
var limits:=S.DEFAULTS.duplicate()
var muted:={}
var journal:=[]
var rows:=[]
var _known:={}
var _cursor:=0
var _elapsed:=0.
var _ready:=false
var _quiet:=0.
var _last_level:=0
var _pending:={}

func snapshot()->Dictionary:
	var contacts:={}
	for k:String in _known:
		if contacts.size()>=SAVED_CONTACTS:break
		contacts[k]=_known[k].duplicate()
	return {"limits":limits.duplicate(),"muted":muted.duplicate(),"journal":journal.duplicate(true),
		"contacts":contacts,"cursor":_cursor,"quiet":_quiet,"last":_last_level}

static func _id(value:Variant)->bool:
	return value is int and value>0 and value<=MAX_ID

static func _level(value:Variant)->bool:
	return value is int and value>=0 and value<=3

static func _time(value:Variant,top:float)->bool:
	return value is float and is_finite(value) and value>=0. and value<=top

static func _event(e:Variant)->bool:
	if not e is Dictionary or e.size()!=10:return false
	if not _id(e.get("serial")) or not _id(e.get("site")) or not _id(e.get("id")):return false
	if not e.get("kind") is String or e.kind not in S.KINDS or not _level(e.get("level")):return false
	if not _time(e.get("stamp"),1000000000000.) or not e.get("pos") is Vector3 or not e.pos.is_finite():return false
	for field:String in ["name","status","hint"]:
		if not e.get(field) is String or e[field].length()>180:return false
	return true

static func valid(saved:Variant)->bool:
	if not saved is Dictionary:return false
	if saved.is_empty():return true
	if saved.size()!=7 or not saved.get("limits") is Dictionary or saved.limits.size()!=4:return false
	if not saved.get("muted") is Dictionary or saved.muted.size()>4:return false
	for kind:String in S.KINDS:
		if not saved.limits.get(kind) is int or saved.limits[kind] not in S.LIMITS[kind]:return false
	for kind in saved.muted:
		if not kind is String or kind not in S.KINDS or not saved.muted[kind] is bool or not saved.muted[kind]:return false
	if not _level(saved.get("last")) or not _time(saved.get("quiet"),QUIET):return false
	if not saved.get("cursor") is int or saved.cursor<0 or saved.cursor>MAX_ID:return false
	if not saved.get("journal") is Array or saved.journal.size()>LOG:return false
	var serials:={}
	for e in saved.journal:
		if not _event(e) or serials.has(e.serial):return false
		serials[e.serial]=true
	if not saved.get("contacts") is Dictionary or saved.contacts.size()>SAVED_CONTACTS:return false
	for key in saved.contacts:
		if not key is String or key.length()>24 or key.get_slice("/",0) not in S.KINDS:return false
		var owner:String=key.get_slice("/",1)
		if not owner.is_valid_int() or not _id(int(owner)) or key!=S.token(key.get_slice("/",0),int(owner)):return false
		var item:Variant=saved.contacts[key]
		if not item is Array or item.size()!=3 or not item[0] is String or item[0] not in S.FLAGS:return false
		if not _time(item[1],S.MAX_WAIT) or not _level(item[2]):return false
	return true

func restore(saved:Dictionary)->void:
	limits=saved.get("limits",S.DEFAULTS).duplicate()
	muted=saved.get("muted",{}).duplicate()
	journal=saved.get("journal",[]).duplicate(true)
	_known=saved.get("contacts",{}).duplicate(true)
	_cursor=saved.get("cursor",0)
	_quiet=saved.get("quiet",0.)
	_last_level=saved.get("last",0)
	_elapsed=0.
	_ready=false
	_pending={}
	rows=[]

func _event_at(q:Dictionary,now:float,clear:bool)->Dictionary:
	_cursor=1 if _cursor>=MAX_ID else _cursor+1
	return {"serial":_cursor,"kind":q.kind,"id":q.id,"site":q.site,"name":q.name.left(120),
		"pos":q.pos,"stamp":now,"status":("Cleared   ·   "+q.status if clear else q.status).left(160),
		"hint":q.hint.left(180),"level":0 if clear else q.level}

func _sample(o,span:float)->void:
	var current:={}
	var events:=[]
	var now:float=o.w.elapsed
	rows=S.collect(o.w,limits,_known,span)
	for q:Dictionary in rows:
		var token:=S.token(q.kind,q.id)
		var old:Array=_known.get(token,["",0.,0])
		if q.code:current[token]=[q.code,q.delay,q.level]
		if q.level and (old[2]!=q.level or old[0]!=q.code):
			if events.size()<LOG:events.append(_event_at(q,now,false))
			# Coalesce simultaneous events. A new pressure failure can
			# supersede a delayed low-reserve bulletin.
			if not muted.has(q.kind) and q.level>_pending.get("level",0):
				_pending={"token":token,"kind":q.kind,"level":q.level,"code":q.code,"at":now}
		elif not q.level and old[2] and events.size()<LOG:events.append(_event_at(q,now,true))
	_known=current
	if events:
		journal=events+journal
		if journal.size()>LOG:journal.resize(LOG)
	_ready=true

func tick(o,dt:float)->void:
	if o.where!="orbit":
		if _ready:
			_ready=false
			_elapsed=0.
			_pending={}
			rows=[]
		return
	if dt<=0. or not is_finite(dt):return
	_quiet=maxf(0.,_quiet-dt)
	_elapsed+=dt
	if not _ready or _elapsed>=SAMPLE:
		_sample(o,_elapsed if _ready else 0.)
		_elapsed=0.
	if not _pending:return
	var event:Dictionary=_pending
	var now:float=o.w.elapsed
	if muted.has(event.kind) or not _known.has(event.token) or now-event.at>45.:
		_pending={}
		return
	var last:Array=_known[event.token]
	if last[0]!=event.code or last[2]!=event.level:
		_pending={}
		return
	if o._time>0. or o.w.book.visible:return
	if _quiet>0. and (event.level!=3 or _last_level==3):return
	for row:Dictionary in rows:
		if S.token(row.kind,row.id)!=event.token:continue
		if o._advance>0. and event.level==3:o.advance_stop()
		o._notice=("Surface   /   "+row.name).left(47)
		o._detail=row.status.left(58)
		o._time=6.
		_quiet=QUIET
		_last_level=row.level
		break
	_pending={}

func summary()->String:
	if not _ready:return "Towns, power, production and rail"
	var count:=0
	for row:Dictionary in rows:
		if row.level:count+=1
	return "%d active alerts    /    %d readings"%[count,rows.size()]

func tune(kind:String,direction:int)->void:
	if kind not in S.KINDS:return
	var options:Array=S.LIMITS[kind]
	var index:=options.find(limits[kind])
	limits[kind]=options[clampi(index+signi(direction),0,options.size()-1)]

func silence(kind:String)->void:
	if kind not in S.KINDS:return
	if muted.has(kind):muted.erase(kind)
	else:
		muted[kind]=true
		if _pending.get("kind")==kind:_pending={}

func refresh(o)->void:
	if o.where=="orbit":
		_sample(o,0.)
		_pending={}

func populate(b)->void:
	if b.w.orbit.where!="orbit":
		b.heading("Surface watch","Cairn",[],false)
		b.row("return","Station link required","Local operations","Read the surface watch from the orbital station.","Back")
		return
	if not _ready:_sample(b.w.orbit,0.)
	_pending={}
	Inspection.populate(self,b)

func invoke(b,id:String,aux:bool)->void:
	if id=="return":b.back()
	elif b.w.orbit.where=="orbit":Inspection.invoke(self,b,id,aux)

func draw(b,r:Rect2,e:Dictionary)->void:
	Inspection.draw(self,b,r,e)
