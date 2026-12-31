extends RefCounted
## The watch has no plant, station, transfer or timetable commands. A
## detail follows the measured site, even after the physical row vanished.
const S:=preload("res://scripts/frontier/orbit/watch_sample.gd")
const D:=preload("res://scripts/frontier/ui/draft.gd")
const RangeText:=preload("res://scripts/frontier/geo/sounding.gd")
const TABS:=["Watch","Towns","Grid","Plants","Rail","Log","Setup"]
const STATES:=["Reading","Caution","Fault","Urgent"]
const INK:=[Color("a7cfc3"),Color("e5d094"),Color("ffb068"),Color("ff9269")]
const NOTES:={
	"town":"Warn below the selected remaining crew time. Air interruptions and shelter orders always appear immediately. Old colony protection is shown separately.",
	"power":"Warn only when a circuit is drawing down its bank. Unserved loads appear immediately, whatever the setting.",
	"factory":"Warn after a continuous output blockage or a queue waiting for input. Thermal trips and overheating appear immediately.",
	"rail":"Warn after a sustained freight, signal or power hold. Timetable and passenger stops are excluded."
}

static func _when(t:float)->String:
	var time:=floori(t)
	return "%d:%02d:%02d"%[floori(time/3600.),floori(time/60.)%60,time%60]

static func _value(kind:String,n:int)->String:
	if kind=="town":return "%d min"%floori(n/60.)
	if kind=="power":return "%d%%"%n
	return "%d s"%n

static func _detail(watch,b,q:Dictionary,historical:=false)->void:
	var id:=S.token(q.kind,q.id)
	var group:String=S.TITLES[q.kind]
	var status:String=q.status
	if historical:
		id="event/"+str(q.serial)
		group+="    /    "+_when(q.stamp)
	elif watch.muted.has(q.kind):group+="    /    Muted"
	var tag:String=STATES[q.level] if q.level else "Closed" if historical else q.value
	var desc:String=q.get("note","")
	if desc:desc+="\n\n"
	desc+=q.hint
	var primary:="Live reading" if historical else "View group" if b.tab==0 else "Alert setup"
	var other:="Alert setup" if b.tab in [0,5] else "Log"
	b.row(id,q.name,status,desc,primary,other,tag,INK[q.level],
		{"contact":q,"historical":historical,"group":group})

static func _settings(watch,b)->void:
	for kind:String in S.KINDS:
		var muted:bool=watch.muted.has(kind)
		var n:int=watch.limits[kind]
		var group:String=S.TITLES[kind]
		b.row("limit/"+kind,S.LABELS[kind],group+"   /   Alert threshold",NOTES[kind],"Higher","Lower",_value(kind,n),b.TEXT,{"setting":kind})
		var note:="Alerts still appear in Watch and Log. Muting only silences the station notice. Unmuting applies to new failures."
		b.row("mute/"+kind,group+" notices","Station intercom",note,"Enable" if muted else "Mute","","Muted" if muted else "On",INK[1] if muted else INK[0])

static func populate(watch,b)->void:
	b.heading("Surface watch",watch.summary(),TABS,false)
	if b.tab==6:
		_settings(watch,b)
		return
	if b.tab==5:
		for event:Dictionary in watch.journal:_detail(watch,b,event,true)
		if not b.rows:b.row("status","No events yet","Cairn   /   Mission control","The last 32 changes and clearances appear here. The log retains the site coordinates at measurement.","Watch")
		return
	var kind:String=S.KINDS[b.tab-1] if b.tab>0 else ""
	for q:Dictionary in watch.rows:
		if kind and q.kind!=kind:continue
		if not kind and not q.level:continue
		_detail(watch,b,q)
	if not kind:
		var heading:="No active alerts" if not b.rows else "All readings"
		var note:="Readings refresh every three lunar simulation seconds aboard Cairn. Check a group to inspect normal operations."
		b.row("overview",heading,watch.summary(),note,"Alert setup","Log","",INK[0],{"overview":true})
	elif not b.rows:
		var text:String={"town":"No occupied Hearths.","power":"No active circuits.","factory":"No production methods selected.","rail":"No rail services commissioned."}[kind]
		b.row("status",S.TITLES[kind],"No telemetry",text,"Watch")

static func _open(b,tab:int,focus:="")->void:
	b.change_tab(tab-b.tab)
	if focus:
		for i in b.rows.size():
			if b.rows[i].id==focus:
				b.choose(i)
				b._reveal()
				return
		b.tip("That reading is no longer active.")

static func invoke(watch,b,id:String,aux:bool)->void:
	var e:Dictionary=b.current()
	if id!=e.get("id"):return
	if id=="overview":_open(b,5 if aux else 6)
	elif id=="status":_open(b,0)
	elif id.begins_with("limit/"):
		var kind:=id.get_slice("/",1)
		watch.tune(kind,-1 if aux else 1)
		watch.refresh(b.w.orbit)
		b.rebuild()
	elif id.begins_with("mute/"):
		watch.silence(id.get_slice("/",1))
		b.rebuild()
	elif e.details.has("contact"):
		var q:Dictionary=e.details.contact
		if b.tab in [0,5]:
			if aux:_open(b,6,"limit/"+q.kind)
			else:_open(b,S.KINDS.find(q.kind)+1,S.token(q.kind,q.id))
		elif aux:_open(b,5)
		else:_open(b,6,"limit/"+q.kind)

static func _bearing(b,r:Rect2,q:Dictionary)->void:
	var delta:Vector3=q.pos-b.w.orbit.home
	var theta:=atan2(delta.x,-delta.z)
	var d:=Vector2(sin(theta),-cos(theta))
	var radius:=minf(r.size.x*.109,r.size.y*.35)
	var c:=Vector2(r.end.x-radius-24.,r.get_center().y)
	b.draw_arc(c,radius,0.,TAU,54,D.SILVER,1.6,true)
	for i in 16:
		var n:=Vector2.from_angle(TAU*i/16.)
		b.draw_line(c+n*radius,c+n*(radius-(8. if i%4==0 else 4.)),D.SILVER,1.6)
	if Vector2(delta.x,delta.z).length()>.25:
		var side:=d.orthogonal()*radius*.135
		b.draw_colored_polygon(PackedVector2Array([c+d*radius*.74,c+side,c-d*radius*.28,c-side]),D.ORANGE)
	else:b.draw_circle(c,6.,D.MINT)
	var p:=r.position+Vector2(21.,r.size.y*.23)
	var wide:=c.x-radius-p.x-16.
	var marker:="Site %03d   /   East %+.0f m    North %+.0f m"%[q.site,q.pos.x,-q.pos.z]
	D.fit(b,p,marker,21,wide,D.SILVER,b.strong)
	D.fit(b,p+Vector2.DOWN*r.size.y*.27,q.status,28,wide,INK[q.level],D.TITLE)
	var line:="From launch pad    "+RangeText.distance(delta.length())
	if Vector2(delta.x,delta.z).length()>.25:line+="   /   %03d°"%posmod(roundi(rad_to_deg(theta)),360)
	D.fit(b,p+Vector2.DOWN*r.size.y*.53,line,21,wide,D.LIGHT,b.strong)

static func _overview(watch,b,r:Rect2)->void:
	var y:=r.position.y
	var step:=r.size.y/4.
	for kind:String in S.KINDS:
		var count:=0
		var alerts:=0
		for row:Dictionary in watch.rows:
			if row.kind!=kind:continue
			count+=1
			if row.level:alerts+=1
		var pos:=Vector2(r.position.x+22.,y+step*.5)
		D.fit(b,pos,S.TITLES[kind],22,r.size.x*.2,D.LIGHT,b.strong)
		var bar:=Rect2(pos.x+r.size.x*.22,pos.y-5.,r.size.x*.39,10.)
		b.draw_rect(bar,D.STEEL)
		if count:
			b.draw_rect(bar,D.MINT)
			if alerts:
				bar.size.x*=float(alerts)/count
				b.draw_rect(bar,D.ORANGE)
		var label:="%d / %d flagged"%[alerts,count] if count else "No data"
		D.fit(b,Vector2(r.end.x-22.,pos.y),label,22,r.size.x*.31,D.LIGHT,b.strong,1.)
		y+=step

static func _threshold(watch,b,r:Rect2,kind:String)->void:
	var options:Array=S.LIMITS[kind]
	var span:=(r.size.x-40.)/options.size()
	for i in options.size():
		var slot:=Rect2(r.position.x+20.+span*i,r.position.y+20.,span-7.,r.size.y-40.)
		var on:bool=options[i]==watch.limits[kind]
		b.draw_rect(slot,D.MINT if on else D.LIFT)
		D.fit(b,slot.get_center(),_value(kind,options[i]),22,slot.size.x-6.,D.INK if on else D.LIGHT,b.strong,.5)

static func draw(watch,b,r:Rect2,e:Dictionary)->void:
	if e.is_empty():return
	var data:Dictionary=e.details
	var q:Dictionary=data.get("contact",{})
	var ink:=D.RED if q.get("level",0) else D.NOTE
	D.heading(b,r,data.get("group",e.note),e.name,e.readout,ink)
	var body:=r.grow_individual(0.,-138.,0.,0.)
	if body.size.y>270. and (q or data.has("overview") or data.has("setting")):
		var h:=clampf(body.size.y*.42,141.,213.)
		var slate:=Rect2(body.position,Vector2(body.size.x,h))
		b.draw_rect(slate,D.DARK)
		if q:
			_bearing(b,slate,q)
			if q.get("fill",-1.)>=0.:
				var bar:=Rect2(slate.position.x,slate.end.y-7.,slate.size.x,7.)
				b.draw_rect(bar,D.STEEL)
				bar.size.x*=clampf(q.fill,0.,1.)
				b.draw_rect(bar,INK[q.level])
		elif data.has("setting"):_threshold(watch,b,slate,data.setting)
		else:_overview(watch,b,slate)
		body=body.grow_individual(0.,-h-24.,0.,0.)
	D.note(b,body,e.description,24,D.INK)
