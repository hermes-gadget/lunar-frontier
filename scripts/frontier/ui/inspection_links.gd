extends RefCounted
const Check:=preload("res://scripts/frontier/ui/machine_check.gd")
## Shortcuts only navigate to existing pages or use the normal Pin action.
## They never move cargo, spend stock or change a schedule. Every pointer shortcut has a keyboard and pad path.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const Paths:=preload("res://scripts/frontier/industry/input_trace.gd")

static func service(b,e:Dictionary)->int:
	var d=b.w.freight.transit
	if b.context.has("line"):return b.context.line
	if e.id.begins_with("line/"):return int(e.id.get_slice("/",1))
	if e.id.begins_with("stop/"):
		var uid:=int(e.id.get_slice("/",1))
		for line in d.lines.values():
			if uid in [line.a,line.b]:return line.id
	return 0

static func queue(b,e:Dictionary)->Dictionary:
	if b.page!="configure" or b.tab!=3 or not e.get("id","").begins_with("job/"):return {}
	if b.context.get("cancel","")==e.id:return {}
	if not e.has("_window"):e._window=b.w.net.queue_window(b.subject())
	return e._window

static func _homebound(b,e:Dictionary)->bool:
	if not e.id.begins_with("car/"):return false
	var car:Dictionary=b.w.freight.transit.fleet.get(int(e.id.get_slice("/",1)),{})
	return car.has("return_item") or car.get("mode")=="return" or car.get("recall",false)

static func caption(b,e:Dictionary)->String:
	if e.is_empty():return ""
	if b.page=="dispatch" and not b.context.has("stage") and not b.context.has("confirm"):
		var line:int=service(b,e)
		if not b.w.freight.transit.lines.has(line):return ""
		if e.id.begins_with("stop/"):return "Open line %03d"%line
		if e.id=="return":return "Pin pickup"
		if _homebound(b,e):return "Pin home"
		if e.id.begins_with("line/") or b.context.has("line"):return "Pin destination"
	if b.page=="configure":
		if e.details.has("release"):return "Review %02d"%(e.details.index+1)
		if e.details.get("relieves",false):return ""
		var window:=queue(b,e)
		if not window.is_empty() and not window.gap.is_empty():
			return "Review space" if window.blocked>0 else "Find missing"
	return ""

static func go(b)->bool:
	if b.page=="station" and b.tab==0:return Check.open(b)
	var e:Dictionary=b.current()
	if caption(b,e).is_empty():return false
	if b.page=="dispatch":
		var line:=service(b,e)
		if e.id.begins_with("stop/"):b.child("dispatch",{"line":line})
		else:
			var d=b.w.freight.transit
			var target:int=d.lines[line].a if _homebound(b,e) else d.lines[line].b
			d.invoke(b,"stop/"+str(target),true)
		return true
	if e.details.has("release"):
		var m:Dictionary=b.w.net.machines.get(b.subject(),{})
		var candidate:=Paths.relieve(b.w.net,m) if m else {}
		var at:int=candidate.get("helper",-1)
		if at<1 or m.jobs[at].id!=e.details.release or e.id!="job/"+str(m.jobs.front().id):
			b.tip("Queue changed. Review the current order.")
			b.rebuild()
			return true
		b.child("configure",{"id":b.subject(),"moving":e.details.release})
		return true
	var window:Dictionary=b.w.net.queue_window(b.subject())
	if window.get("order",0)!=queue(b,e).order or window.is_empty() or window.gap.is_empty():
		b.tip("Queue changed. Review the current order.")
		b.rebuild()
		return true
	if window.blocked<=0:
		b.child("inputs",{"id":b.subject(),"order":window.order})
		return true
	b.child("transfer",{"id":b.subject()})
	if b.tab!=1:b.change_tab(1-b.tab)
	for id in ["make_room","supply_next","supply"]:
		for i in b.rows.size():
			if b.rows[i].id!=id:continue
			b.choose(i)
			b._reveal()
			return true
	return true

static func controls(b,r:Rect2,e:Dictionary)->bool:
	var job:bool=b.page=="configure" and b.tab==3 and e.id.begins_with("job/")
	var label:=caption(b,e)
	if label.is_empty() and not job:return false
	var adding:bool=not label.is_empty()
	var second:bool=not e.aux.is_empty()
	var button_w:=r.size.x-9.*(int(adding)+int(second))
	var extra:=clampf(button_w*.315,175.,247.) if adding else 0.
	var main:=(button_w-extra)*(.5 if second else 1.)
	var action:=Rect2(r.position,Vector2(main,r.size.y))
	# A cancellation keeps its established binding and still requires a
	# second confirmation. Draw attention to the supply path first.
	D.button(b,action,"apply",e.verb,"A" if b.inputs.pad else "Enter",not job,e.verb.begins_with("Confirm "))
	if job:
		var cancel:bool=b.context.get("cancel","")==e.id
		b.draw_rect(Rect2(action.position,Vector2(6.,action.size.y-4.)),D.RED if cancel else D.ORANGE)
	if second:
		var alt:=Rect2(action.end.x+9.,r.position.y,main,r.size.y)
		D.button(b,alt,"aux",e.aux,"X",job and not adding)
	if adding:
		D.button(b,Rect2(r.end.x-extra,r.position.y,extra,r.size.y),"review_path",label,"RS" if b.inputs.pad else "P",job)
	return true
