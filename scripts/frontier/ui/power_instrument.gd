extends RefCounted
## 2.1 M1 Power instrument. One circuit, one sample, one timeline.
## Header -> totals band -> counted topology -> kW timeline -> kWh storage
## strip -> cursor readout and status. Tables are separate child pages.
const D:=preload("res://scripts/frontier/ui/draft.gd")
const S:=preload("res://scripts/frontier/ui/field_style.gd")
const Outlook:=preload("res://scripts/frontier/industry/outlook.gd")

const BODY:=Color("182227")
const DEEP:=Color("10181c")
const LIFTED:=Color("28373c")
const CERAMIC:=Color("ebe8dc")
const ON_CERAMIC:=Color("142126")
const COPPER:=Color("a36948")
const SELECTED:=Color("9ad9ec")
const ORANGE:=Color("ff8548")
const TEXT:=Color("f4f3e9")
const SECOND:=Color("bdcbce")
const RUN:=Color("87e2c3")
const BLUE:=Color("88bdfa")
const GOLD:=Color("ffb575")
const CAUTION:=Color("ffd08a")
const FAULT:=Color("ff8b7f")
const EDGE:=Color("33454b")
const FOCUS:=Color("fff8df")
const PANEL:=Color("131e23")
const SLOT:=8.

var _sig:=[]
var _series:={}
var _cursor:=0
var _sel:=0
var _sel_cluster:=""
var _expanded:={}
var _switch:=0
var _plot:=Rect2()
var _strip:=Rect2()
var _anchor:=0
var _last_rec:={}
var _horizon_used:=360
var _stops:Array=[]
var _focus:=0
var _focus_id:=""
var _rects:={}
var _node_order:Array=[]

func invalidate()->void:
	_sig=[]
	_series={}

func _local(w:Node,id:int,bus:Dictionary)->Dictionary:
	if bus.members.size()!=1 or not w.hab.state.has(id) or w.works.sites[id].kind not in ["hearth","air_plant"]:return {}
	return {"charge":w.hab.state[id].charge/3600.,"capacity":w.hab.CHARGE_MAX/3600.}

func _horizon(b)->int:
	return 360 if b.tab==0 else 2160

func _record(b)->Dictionary:
	var w:Node=b.w
	if b.page!="grid" and not _last_rec.is_empty():return _last_rec
	var anchor:=0
	if b.page=="grid" and not b.rows.is_empty():
		anchor=int(b.rows[clampi(b.selected,0,b.rows.size()-1)].id)
	else:
		anchor=_anchor
	if anchor<=0 or not w.net.machines.has(anchor):
		anchor=0
		for g in w.net.grid.networks.values():
			if not g.members.is_empty():
				anchor=int(g.members[0])
				break
		if anchor==0:return {}
	_anchor=anchor
	var m:Dictionary=w.net.machines.get(anchor,{})
	if m.is_empty():return {}
	var live:Dictionary=w.net.grid.networks.get(m.bus,{})
	if live.is_empty() or not live.has("request"):return {}
	if b.page=="grid":_horizon_used=360 if b.tab==0 else 2160
	var horizon:=_horizon_used
	var tick:=floori(w.net.clock*2.)
	var local:=_local(w,anchor,live)
	var sig:=[anchor,live.id,w.net.revision,w.geo.revision,tick,horizon,live.request,live.shed.duplicate(),live.standby.duplicate(),live.discharge,local]
	if sig!=_sig or _series.is_empty():
		var s:Dictionary=Outlook.sample(w.net,anchor,w.sunlight,horizon,local)
		if s.is_empty():return {}
		s.diagnosis=w.net.grid.recovery(w.net,live,w.pilot.cargo.get("cell",0))
		_series=s
		_sig=sig
	_cursor=clampi(_cursor,0,_series.generation.size()-1)
	var snap:={"id":live.id,"members":live.members.duplicate(),"sources":live.sources.duplicate(),
		"stores":live.stores.duplicate(),"cells":live.cells.duplicate(),"request":live.request,
		"loss":live.loss,"served":live.served,"generation":live.generation,"bank_in":live.bank_in,
		"accessory":live.accessory,"shed":live.shed.duplicate(),"standby":live.standby.duplicate(),
		"deferred_kw":live.deferred_kw,"discharge":live.discharge,"diagnosis":_series.diagnosis}
	var rec:={"bus":snap,"s":_series,"local":local,"anchor":anchor,"tick":tick,"horizon":horizon}
	if b.page=="grid":_last_rec=rec
	return rec

static func _time(sec:float)->String:
	var t:=maxi(0,roundi(sec))
	return "+%d:%02d"%[t/60,t%60]

static func _plural(name:String)->String:
	if name.ends_with("y"):return name.left(-1)+"ies"
	if name.ends_with("s") or name.ends_with("x") or name.ends_with("ch") or name.ends_with("sh"):return name+"es"
	return name+"s"

func _installed(w:Node,bus:Dictionary)->float:
	var total:=0.
	for uid in bus.sources:
		var m:Dictionary=w.net.machines.get(uid,{})
		if m.is_empty():continue
		total+=float(w.net.Grid.RATED.get(m.kind,0.))
	return total

func _reserve_phrase(w:Node,rec:Dictionary)->String:
	var s:Dictionary=rec.s
	var bus:Dictionary=rec.bus
	if s.capacity<=.0001:return "No storage"
	if s.reserve[0]<=.0001:return "Reserve empty"
	for i in range(1,s.reserve.size()):
		if s.reserve[i]<=.0001:return "Reserve "+w.daylight.time_text(i*SLOT)
	if bus.bank_in>.001 or bus.accessory>.001:return "Charging"
	return "No discharge"

func _canonical(w:Node,rec:Dictionary)->String:
	var s:Dictionary=rec.s
	var bus:Dictionary=rec.bus
	var gross:float=s.demand[0]
	var loss:float=bus.loss
	var net:float=gross-loss
	return "Generated %.2f kW  ·  Gross demand %.2f kW  ·  Net demand %.2f kW  ·  Line loss %.2f kW  ·  %s"%[s.generation[0],gross,net,loss,_reserve_phrase(w,rec)]

func _chip(w:Node,rec:Dictionary)->String:
	var bus:Dictionary=rec.bus
	var d:Dictionary=rec.s.get("diagnosis",{})
	if bus.request<=.001 and bus.generation<=.001:return "Idle"
	if not bus.shed.is_empty():return "Outage" if bus.served<=.001 else "Loads shed"
	var draw:float=float(d.get("draw",0.))
	if draw>.001:return "Reserve supplying %.2f kW"%draw
	if not bus.standby.is_empty():return "Automatic pause · %d held"%bus.standby.size()
	return "Demand met"

func _chip_ink(name:String)->Color:
	if name in ["Outage","Loads shed"]:return FAULT
	if name.begins_with("Reserve supplying"):return GOLD
	if name.begins_with("Automatic pause"):return GOLD
	return RUN

func _status(w:Node,rec:Dictionary)->Array:
	var s:Dictionary=rec.s
	var bus:Dictionary=rec.bus
	var d:Dictionary=s.diagnosis
	if not bus.shed.is_empty():
		var hint:String=str(d.action)
		if str(d.note)!="":hint+="  ·  "+str(d.note)
		return [str(d.shed),hint,FAULT]
	if s.shortfall>=0:
		var t0:float=float(s.shortfall)
		var t1:float=float(s.recovery) if s.recovery>=0 else float(s.span)
		var hint2:String=""
		for i in range(int(float(s.shortfall)/SLOT),s.reserve.size()):
			if s.reserve[i]<=.0001:
				hint2="Reserve empty at "+_time(i*SLOT)
				break
		if s.recovery>=0:hint2+=("  ·  " if hint2!="" else "")+"Demand met from "+_time(t1)
		return ["Shortfall from %s to %s"%[_time(t0),_time(t1)],hint2,CAUTION]
	var gmax:=0.
	for v in s.generation:gmax=maxf(gmax,float(v))
	var sh:=gmax*.95
	if gmax>0. and float(s.generation[0])<sh and s.deficit[0]==0 and s.reserve[0]>.0001:
		var until:=-1.
		for i in range(1,s.generation.size()):
			if float(s.generation[i])>=sh:
				until=float(i)*SLOT
				break
		if until>0.:return ["Temporary shade · Sun returns in "+w.daylight.time_text(until),"",BLUE]
		return ["Temporary shade","",BLUE]
	var installed:=_installed(w,bus)
	var gross:float=s.demand[0]
	if installed>0. and installed<gross:return ["Installed generation below demand","",CAUTION]
	if s.capacity>0. and s.reserve[0]<=.0001 and gross>.001:return ["Reserve empty",str(d.action),FAULT]
	return ["Demand met","",RUN]

func draw(b)->void:
	var w:Node=b.w
	var span:Vector2=b.span
	b.draw_rect(Rect2(Vector2.ZERO,span),Color(.01,.015,.02,.62))
	var mrg:float=clampf(span.x*.026,20.,48.)
	var left:float=mrg
	var right:float=span.x-mrg
	var top:float=mrg*.5
	var surface:=Rect2(left-16.,top-12.,(right-left)+32.,span.y-top-mrg*.6+8.)
	b.draw_rect(surface,BODY)
	b.draw_rect(Rect2(surface.position,Vector2(surface.size.x,3.)),CERAMIC)
	b.draw_rect(Rect2(surface.position,Vector2(surface.size.x,1.)),DEEP)
	var rec:Dictionary=_record(b)
	_rects={}
	var y:=top+14.
	if rec.is_empty():
		_header_static(b,left,right,y,"Grid —")
		b.copy(Vector2(left,top+150.),"Forecast unavailable",26,TEXT,b.strong)
		b.copy(Vector2(left,top+186.),"Waiting for the next grid dispatch",19,SECOND)
		return
	var bus:Dictionary=rec.bus
	var s:Dictionary=rec.s
	var phys:Vector2=Vector2(b.get_window().size)
	var compact:bool=phys.x<1120. or phys.y<640.
	y=_header(b,w,left,right,y,bus,rec)
	y=_totals(b,w,left,right,y,rec)
	var remaining:=span.y-y-mrg*.6-8.
	if compact:
		var sw:=Rect2(left,y,right-left,36.)
		var sp:float=sw.size.x*.5
		for i in 2:
			var box:=Rect2(sw.position.x+i*sp,sw.position.y,sp,36.)
			var sid:String="p/sw/"+str(i)
			b.area(box,sid)
			_rects[sid]=box
			if _switch==i:
				b.draw_rect(box,LIFTED)
				b.draw_rect(Rect2(box.position.x,box.end.y-4.,sp,4.),ORANGE)
			D.fit(b,box.get_center(),["Network","Timeline"][i],20,sp-16.,CERAMIC if _switch==i else SECOND,b.strong,.5)
		y+=44.
		remaining=span.y-y-mrg*.6-8.
		if _switch==0:
			_topology(b,w,Rect2(left,y,right-left,remaining*.86),bus,rec)
			_status_block(b,w,left,right,span.y-mrg*.6-46.,rec)
			_finish_stops(b,w,bus,["p/sw/0","p/sw/1","p/change"],["p/terminals","p/table","back"])
		else:
			var split:=remaining*.52
			var py:=_timeline(b,w,Rect2(left,y,right-left,split),rec)
			py=_storage(b,w,Rect2(left,py,right-left,minf(64.,remaining*.14)),rec)
			_cursor_line(b,w,Rect2(left,py,right-left,54.),rec)
			_status_block(b,w,left,right,span.y-mrg*.6-42.,rec)
			_finish_stops(b,w,bus,["p/sw/0","p/sw/1","p/change"],["p/cursor","p/terminals","p/table","back"],false)
		return
	var topo_h:=clampf(remaining*.30,150.,300.)
	_topology(b,w,Rect2(left,y,right-left,topo_h),bus,rec)
	y+=topo_h+8.
	var bottom_h:=96.
	var timeline_h:=maxf(120.,span.y-y-mrg*.6-8.-bottom_h-8.)
	var py:=_timeline(b,w,Rect2(left,y,right-left,timeline_h),rec)
	py=_storage(b,w,Rect2(left,py+2.,right-left,minf(70.,maxf(40.,py+2.+70.))),rec)
	var cur_y:=py+2.+minf(70.,maxf(40.,py+2.+70.-py-2.)) if false else py
	_cursor_line(b,w,Rect2(left,span.y-mrg*.6-8.-bottom_h,right-left,44.),rec)
	_status_block(b,w,left,right,span.y-mrg*.6-8.-44.,rec)
	_finish_stops(b,w,bus,["p/change"],["p/cursor","p/terminals","p/table","back"])

func _finish_stops(b,w:Node,bus:Dictionary,pre:Array,post:Array,include_nodes:=true)->void:
	var stops:Array=[]
	stops.append_array(pre)
	var groups:=_clusters(w,bus)
	if include_nodes:
		for key in _node_order:
			var g:Dictionary=groups.get(key,{})
			if g.is_empty():continue
			if g.ids.size()>1:
				stops.append("p/cluster/"+str(key))
				stops.append("p/expand/"+str(key))
				if _expanded.get(key,false):
					for uid in g.ids:stops.append("p/pick/"+str(int(uid)))
			else:stops.append("p/pick/"+str(int(g.ids[0])))
	stops.append_array(post)
	var want:=_focus_id
	_stops=stops
	var idx:=_stops.find(want)
	if idx>=0:_focus=idx
	else:_focus=clampi(_focus,0,maxi(0,_stops.size()-1))
	_focus_id=str(_stops[_focus]) if not _stops.is_empty() else ""
	_draw_focus(b)

func _draw_focus(b)->void:
	if _focus_id=="" or not _rects.has(_focus_id):return
	var box:Rect2=_rects[_focus_id]
	b.draw_rect(box.grow(3.),Color("0b1316"),false,3.)
	b.draw_rect(box.grow(1.5),FOCUS,false,2.)
	var key:String="A" if b.inputs.pad else "Enter"
	var verbs:= {"p/change":"Change grid","p/terminals":"Open terminal list","p/table":"Open timeline table","back":"Back","p/cursor":"Step forecast","p/sw/0":"Show network","p/sw/1":"Show timeline"}
	var verb:String=str(verbs.get(_focus_id,""))
	if verb!="":D.fit(b,Vector2(b.span.x*.026+4.,b.span.y-b.span.x*.026*.62-4.),"D-pad  Focus  \u00b7  %s  %s"%[key,verb],13,600.,SECOND,null,0.,11)

func _header_static(b,left:float,right:float,y:float,title:String)->void:
	b.copy(Vector2(left,y+10.),"POWER FORECAST",14,SECOND,b.strong)
	D.fit(b,Vector2(left,y+44.),title,36,right-left-120.,CERAMIC,D.TITLE)
	var back:=Rect2(right-112.,y+6.,112.,40.)
	b.area(back,"back")
	if b.hovered=="back":b.draw_rect(back,LIFTED)
	D.key(b,Vector2(back.position.x+10.,back.get_center().y),"Esc",true)
	b.copy(Vector2(back.position.x+56.,back.get_center().y),"Back",20,TEXT if b.hovered=="back" else SECOND,b.strong)
	D.rule(b,Vector2(left,y+70.),right-left,EDGE,1.5)

func _header(b,w:Node,left:float,right:float,y:float,bus:Dictionary,rec:Dictionary)->float:
	b.copy(Vector2(left,y+8.),"POWER FORECAST",14,SECOND,b.strong)
	var title:String="Grid %03d"%bus.id
	D.fit(b,Vector2(left,y+42.),title,36,300.,CERAMIC,D.TITLE)
	var tw:float=b.measure(title,36,D.TITLE)
	var count:String="%d terminal%s"%[bus.members.size(),"" if bus.members.size()==1 else "s"]
	b.copy(Vector2(left+tw+18.,y+42.),count,19,SECOND)
	var back:=Rect2(right-112.,y+4.,112.,40.)
	b.area(back,"back")
	_rects["back"]=back
	if b.hovered=="back":b.draw_rect(back,LIFTED)
	D.key(b,Vector2(back.position.x+10.,back.get_center().y),"Esc",true)
	b.copy(Vector2(back.position.x+56.,back.get_center().y),"Back",20,TEXT if b.hovered=="back" else SECOND,b.strong)
	# status chip
	var chip:=_chip(w,rec)
	var cink:=_chip_ink(chip)
	var cw:float=maxf(96.,b.measure(chip,17,b.strong)+30.)
	var chip_box:=Rect2(right-112.-12.-cw,y+8.,cw,32.)
	b.draw_rect(chip_box,PANEL)
	b.draw_rect(chip_box,cink,false,1.8)
	D.fit(b,chip_box.get_center(),chip,17,cw-12.,cink,b.strong,.5,13)
	# horizon tabs and actions
	var ty:=y+56.
	var tx:=left
	for i in b.tabs.size():
		var label:String=str(b.tabs[i])
		label=label.replace("   ·   ","  ·  ")
		var pw:float=b.measure(label,19,D.TITLE)+30.
		var box:=Rect2(tx,ty,pw,38.)
		var tid:String="tab/"+str(i)
		b.area(box,tid)
		if b.tab==i:
			b.draw_rect(box,LIFTED)
			b.draw_rect(Rect2(box.position.x,box.end.y-3.,pw,3.),ORANGE)
		elif b.hovered==tid:b.draw_rect(box,Color(EDGE,.6))
		D.fit(b,box.get_center(),label,19,pw-12.,CERAMIC if b.tab==i else SECOND,D.TITLE,.5,14)
		tx+=pw+6.
	var links:=[["p/change","Change grid"],["p/terminals","Terminals (%d)"%bus.members.size()],["p/table","Timeline table"]]
	var lx:=right
	for k in range(links.size()-1,-1,-1):
		var lab:String=links[k][1]
		var lw:float=b.measure(lab,18,b.strong)+6.
		var box:=Rect2(lx-lw,ty+4.,lw,30.)
		var lid:String=links[k][0]
		b.area(box,lid)
		_rects[lid]=box
		var hot:bool=b.hovered==lid
		D.fit(b,Vector2(lx,ty+19.),lab,18,lw,TEXT if hot else SECOND,b.strong,1.,14)
		b.draw_rect(Rect2(lx-lw,ty+30.,lw,2.),ORANGE if hot else Color(EDGE,.9))
		lx-=lw+20.
	D.rule(b,Vector2(left,ty+48.),right-left,EDGE,1.5)
	return ty+60.

func _totals(b,w:Node,left:float,right:float,y:float,rec:Dictionary)->float:
	var s:Dictionary=rec.s
	var bus:Dictionary=rec.bus
	var line:=_canonical(w,rec)
	D.fit(b,Vector2(left,y+8.),line,17,right-left,TEXT,b.strong,0.,14)
	y+=24.
	var mx:=left+12.
	D.fit(b,Vector2(mx,y+4.),"Generation",16,160.,SECOND)
	b.copy(Vector2(mx,y+30.),"%.2f kW"%s.generation[0],30,RUN,D.TITLE)
	var cx:=left+(right-left)*.14
	D.fit(b,Vector2(cx,y+4.),"Gross demand",16,160.,SECOND)
	b.copy(Vector2(cx,y+30.),"%.2f kW"%s.demand[0],30,GOLD,D.TITLE)
	var rx:=left+(right-left)*.28
	D.fit(b,Vector2(rx,y+4.),"Reserve",16,120.,SECOND)
	var reserve_txt:="—"
	if s.capacity>0.:reserve_txt="%.0f%%"%(100.*s.reserve[0]/s.capacity)
	b.copy(Vector2(rx,y+30.),reserve_txt,30,BLUE if s.capacity>0. else SECOND,D.TITLE)
	b.copy(Vector2(rx+110.,y+32.),_reserve_phrase(w,rec),17,SECOND)
	b.copy(Vector2(left+(right-left)*.46,y+30.),"Served %.2f kW   ·   Bank draw %.2f / %.2f kW   ·   Headroom %+.2f kW"%[bus.served,s.diagnosis.get("draw",0.),s.diagnosis.get("rating",0.),s.diagnosis.get("margin",0.)],17,SECOND)
	return y+70.

# ---------- topology ----------
func _node_for(w:Node,bus:Dictionary,uid:int)->String:
	if uid in bus.sources or uid in bus.cells:return "src"
	if uid in bus.stores:return "bank"
	var m:Dictionary=w.net.machines.get(uid,{})
	if m.get("kind","")=="pylon":return "j:"+str(uid)
	return "load"

func _node_key(w:Node,bus:Dictionary,uid:int)->String:
	var m:Dictionary=w.net.machines.get(uid,{})
	if m.is_empty():return ""
	if m.kind=="pylon":return "j:"+str(uid)
	var role:=_node_for(w,bus,uid)
	return role+":%s"%m.kind

func _clusters(w:Node,bus:Dictionary)->Dictionary:
	var groups:={}
	for uid in bus.members:
		var m:Dictionary=w.net.machines.get(uid,{})
		if m.is_empty():continue
		var key:=_node_key(w,bus,uid)
		if not groups.has(key):groups[key]={"key":key,"kind":m.kind,"ids":[],"role":_node_for(w,bus,uid)}
		groups[key].ids.append(int(uid))
	for key in groups:
		groups[key].ids.sort()
	return groups

static func _kind_name(w:Node,kind:String)->String:
	if kind=="pylon":return "Step-up substation"
	if w.works.cards.has(kind):return w.works.cards[kind].name
	if w.net.cards.has(kind):return w.net.cards[kind].name
	return kind.capitalize()

func _cluster_label(w:Node,group:Dictionary)->String:
	var name:=_kind_name(w,group.kind)
	if str(group.role).begins_with("j"):return "%03d  %s"%[int(group.ids[0]),name]
	return "%s × %d"%[_plural(name),group.ids.size()]

func _cluster_agg(w:Node,bus:Dictionary,group:Dictionary)->String:
	var total:=0.
	var stored:=0.
	var capacity:=0.
	var faults:=0
	for uid in group.ids:
		var m:Dictionary=w.net.machines[uid]
		if group.role=="bank":
			stored+=m.charge
			capacity+=float(w.net.Grid.STORAGE.get(m.kind,[1.4])[0])
		elif group.role=="src":total+=m.generation
		else:total+=m.kw
		if m.tripped or not m.enabled or (group.role=="load" and uid in bus.shed):faults+=1
	var text:=""
	if group.role=="bank":text="%.2f / %.2f kWh"%[stored,capacity]
	elif group.role=="j":text="Live" if faults==0 else "1 fault"
	elif group.role=="src":text="%.2f kW"%total
	else:text="%.2f kW"%total
	if faults>0 and group.role!="j":text+="  ·  %d fault%s"%[faults,"" if faults==1 else "s"]
	return text

func _path_edges(w:Node,bus:Dictionary,sel:int)->Dictionary:
	# The route(s) grid dispatch actually used for this terminal on the last
	# evaluation; never a graph-connectivity guess.
	var result:= {"ok":false,"node":"","edges":{},"source":0,"flow":0.,"routes":0}
	if sel==0:return result
	result.node=_node_key(w,bus,sel)
	var grid=w.net.grid
	if not grid.has_method("dispatch"):return result
	var d:Dictionary=grid.dispatch(sel)
	if d.is_empty() or float(d.get("flow",0.))<=.00001:return result
	var set:={}
	for eid in d.edges:set[int(eid)]=true
	result.ok=true
	result.edges=set
	result.source=int(d.source)
	result.flow=float(d.flow)
	result.routes=int(d.get("routes",1))
	return result

func _topology(b,w:Node,area:Rect2,bus:Dictionary,rec:Dictionary)->void:
	b.draw_rect(area,PANEL)
	b.draw_rect(area,Color(EDGE,.6),false,1.2)
	var groups:=_clusters(w,bus)
	var keys:Array=groups.keys()
	keys.sort()
	var by_col:={}
	for key in keys:
		var g:Dictionary=groups[key]
		var col:String=str(g.role)
		if col.begins_with("j"):col="j"
		if not by_col.has(col):by_col[col]=[]
		by_col[col].append(key)
	var columns:=[["src","bank"],["j"],["load"]]
	var sel_text:="Grid %03d  ·  %d terminals"%[bus.id,bus.members.size()]
	if _sel!=0 and w.net.machines.has(_sel):
		sel_text+="   ·   Selected %03d %s"%[_sel,_kind_name(w,w.net.machines[_sel].kind)]
	elif _sel_cluster!="":sel_text+="   ·   Selected "+_sel_cluster.capitalize()
	b.copy(Vector2(area.position.x+10.,area.position.y+16.),sel_text,16,SECOND,b.strong)
	var path:=_path_edges(w,bus,_sel)
	if path.get("ok",false) and _sel!=0:
		var src_m:Dictionary=w.net.machines[path.source]
		var dst_m:Dictionary=w.net.machines[_sel]
		var ptxt:String="Committed route %03d %s → %03d %s  ·  %.2f kW"%[path.source,_kind_name(w,src_m.kind),_sel,_kind_name(w,dst_m.kind),float(path.flow)]
		if float(path.get("total",path.flow))>float(path.flow)+.01:ptxt+="   ·   terminal total %.2f kW"%float(path.total)
		b.copy(Vector2(area.position.x+10.,area.position.y+36.),ptxt,15,SELECTED,b.strong)
	elif _sel!=0:
		b.copy(Vector2(area.position.x+10.,area.position.y+36.),"No live dispatch to %03d %s"%[_sel,_kind_name(w,w.net.machines[_sel].kind)],15,FAULT)
	# Stacked placement per band with each node's real height (expanded nodes take
	# room rather than painting over neighbours). Sub-columns are added as needed.
	var node_pos:={}
	var node_rect:={}
	var node_order:Array=[]
	var top:=area.position.y+52.
	var bottom:=area.end.y-10.
	var max_h:float=maxf(40.,bottom-top)
	var bands:=[[area.position.x+6.,area.position.x+area.size.x*.30],[area.position.x+area.size.x*.32,area.position.x+area.size.x*.46],[area.position.x+area.size.x*.48,area.end.x-6.]]
	for c in 3:
		var list:Array=[]
		for role in columns[c]:
			if by_col.has(role):list.append_array(by_col[role])
		list.sort_custom(func(a,c2):return str(groups[a].kind)<str(groups[c2].kind))
		if list.is_empty():continue
		var places:Array=[]
		var sc:=0
		var y:=top
		for key in list:
			var g:Dictionary=groups[key]
			var expanded:bool=_expanded.get(key,false) and g.ids.size()>1
			var h:float=46.
			if expanded:h+=float(g.ids.size())*20.+4.
			h=minf(h,max_h)
			if y+h>bottom+0.5 and y>top+0.5:
				sc+=1
				y=top
			places.append([key,sc,y,h])
			y+=h+5.
		var subcols:=sc+1
		var x0:float=bands[c][0]
		var x1:float=bands[c][1]
		var sub_w:float=(x1-x0)/float(subcols)
		for pl in places:
			var key:String=pl[0]
			var x:float=x0+sub_w*int(pl[1])
			node_rect[key]=Rect2(x+3.,float(pl[2]),sub_w-6.,float(pl[3]))
			node_pos[key]=node_rect[key].get_center()
			node_order.append(key)
	# every enabled power link whose ends are both members (internal links counted)
	var internal:=0
	var edges:Array=[]
	for line in w.net.links.values():
		if line.kind!="power" or not line.enabled:continue
		if line.a not in bus.members or line.b not in bus.members:continue
		var ka:=_node_key(w,bus,line.a)
		var kb:=_node_key(w,bus,line.b)
		if ka==kb:
			internal+=1
			continue
		if node_rect.has(ka) and node_rect.has(kb):edges.append([ka,kb,line])
	var has_path:bool=path.get("ok",false) and _sel!=0
	for e in edges:
		var pa:Vector2=node_pos[e[0]]
		var pb:Vector2=node_pos[e[1]]
		var line=e[2]
		var on_path:bool=has_path and path.edges.has(int(line.id))
		var is_sel:bool=_sel_cluster!="" and (e[0]==_sel_cluster or e[1]==_sel_cluster)
		if on_path:
			b.line(pa,pb,Color("0b1316"),6.5)
			b.line(pa,pb,SELECTED,4.)
		elif is_sel:
			b.line(pa,pb,Color("0b1316"),5.)
			b.line(pa,pb,ORANGE,3.)
		else:
			b.line(pa,pb,Color(EDGE,.9 if not has_path else .38),2.)
	if internal>0:D.fit(b,Vector2(area.end.x-150.,area.position.y+8.),"%d internal links"%internal,12,140.,SECOND,b.strong,1.,10)
	# nodes
	for key in node_order:
		var g:Dictionary=groups[key]
		var box:Rect2=node_rect[key]
		var expanded:bool=_expanded.get(key,false) and g.ids.size()>1
		var holds_sel:bool=_sel!=0 and _sel in g.ids
		var selected:bool=(g.role!="j" and _sel_cluster==key) or (g.role=="j" and _sel==int(g.ids[0])) or (_sel!=0 and _sel in g.ids and g.ids.size()==1)
		var hot:bool=b.hovered=="p/cluster/"+key
		var focus_here:bool=_focus_id==("p/cluster/"+key) or _focus_id==("p/pick/"+str(int(g.ids[0])))
		b.draw_rect(box,DEEP)
		b.draw_rect(box,SELECTED if selected else (FOCUS if (hot or focus_here) else Color(EDGE,.9)),false,2. if (selected or focus_here) else 1.3)
		if g.ids.size()==1:
			b.area(box,"p/pick/"+str(int(g.ids[0])))
		elif expanded:
			b.area(Rect2(box.position,Vector2(box.size.x,42.)),"p/cluster/"+key)
		else:
			b.area(box,"p/cluster/"+key)
		var nm:=_cluster_label(w,g)
		D.fit(b,Vector2(box.position.x+6.,box.position.y+15.),nm,13,box.size.x-10.,CERAMIC,b.strong,0.,9)
		var agg:=_cluster_agg(w,bus,g)
		D.fit(b,Vector2(box.position.x+6.,box.position.y+30.),agg,12,box.size.x-(56. if g.ids.size()>1 else 10.),SECOND, null,0.,9)
		if g.ids.size()>1:
			var ebox:=Rect2(box.end.x-52.,box.position.y+2.,46.,20.)
			b.area(ebox,"p/expand/"+key)
			var elab:="Collapse" if _expanded.get(key,false) else "Expand"
			b.draw_rect(ebox,LIFTED if b.hovered==("p/expand/"+key) else DEEP)
			D.fit(b,ebox.get_center(),elab,10,42.,TEXT if _expanded.get(key,false) else SECOND,b.strong,.5,8)
		if holds_sel and not expanded and g.ids.size()>1:
			var sm2:Dictionary=w.net.machines[_sel]
			D.fit(b,Vector2(box.position.x+6.,box.position.y+42.),"> %03d %s"%[_sel,_kind_name(w,sm2.kind)],12,box.size.x-10.,SELECTED,b.strong,0.,10)
		if expanded:
			var rows_y:=box.position.y+44.
			var avail:float=maxf(1.,box.end.y-rows_y-2.)
			var narrow:bool=box.size.x<210.
			var rh:float=minf(28. if narrow else 20.,avail/float(maxi(1,g.ids.size())))
			var rf:float=12. if rh>=17. else 10.
			for uid in g.ids:
				var row:=Rect2(box.position.x+3.,rows_y,box.size.x-6.,rh)
				b.area(row,"p/pick/"+str(uid))
				if _sel==uid:b.draw_rect(row,Color(SELECTED,.25))
				elif b.hovered==("p/pick/"+str(uid)):b.draw_rect(row,Color(EDGE,.5))
				var m:Dictionary=w.net.machines[uid]
				var kw:float=m.kw if m.powered or m.generation<=0. else 0.
				var state_txt:String="Running" if m.running else str(m.status)
				if narrow and rh>=22.:
					D.fit(b,Vector2(row.position.x+4.,row.position.y+rh*.32),"%03d  %s"%[uid,_kind_name(w,m.kind)],11,row.size.x-8.,TEXT, null,0.,9.)
					D.fit(b,Vector2(row.position.x+4.,row.position.y+rh*.74),"%.2f kW  ·  %s"%[kw,state_txt],10,row.size.x-8.,SECOND, null,0.,8.)
				else:
					var txt:="%03d  %s  %.2f kW  %s"%[uid,_kind_name(w,m.kind),kw,state_txt]
					D.fit(b,Vector2(row.position.x+4.,row.get_center().y),txt,rf,row.size.x-8.,TEXT, null,0.,8.)
				rows_y+=rh
	# flow label beside the selected terminal
	if has_path and node_rect.has(_node_key(w,bus,_sel)):
		var srect:Rect2=node_rect[_node_key(w,bus,_sel)]
		b.copy(Vector2(srect.position.x+4.,srect.position.y-5.),"%.2f kW"%float(path.flow),13,SELECTED,b.strong)
	_node_order=node_order

# ---------- timeline ----------
func _samples_count(s:Dictionary)->int:
	return s.generation.size()

func _timeline(b,w:Node,area:Rect2,rec:Dictionary)->float:
	var s:Dictionary=rec.s
	var n:=_samples_count(s)
	if n<2:return area.position.y+area.size.y
	# Reserve readout/status block sits below; allocate the plot from the top.
	var plot:=Rect2(area.position.x+46.,area.position.y+26.,area.size.x-58.,maxf(60.,area.size.y-98.))
	_plot=plot
	_rects["p/cursor"]=plot
	var peak:=maxf(2.,ceilf(s.peak*1.12))
	var origin:=plot.position
	var dx:=plot.size.x/float(n-1)
	var dy:=plot.size.y/peak
	# legend
	D.fit(b,Vector2(area.position.x,area.position.y+12.),"Generation ● solid    Gross demand ■ dashed",15,area.size.x-210.,SECOND)
	var fy:=Rect2(area.end.x-190.,area.position.y+2.,190.,20.)
	D.fit(b,fy.get_center(),"Forecast · steady demand",13,186.,SECOND,b.strong,.5,11)
	# bands: storm, shade, deficit
	var installed:=maxf(1.,_installed(w,rec.bus))
	var gmax:=0.
	for v in s.generation:gmax=maxf(gmax,float(v))
	var sh:=gmax*.95
	for i in range(n-1):
		var x:=origin.x+i*dx
		var col:=Rect2(x,origin.y,dx+0.5,plot.size.y)
		if s.storm.size()>i and s.storm[i]:
			b.draw_rect(col,Color("eb995e22"))
			if i>0 and not s.storm[i-1]:
				b.line(Vector2(x,origin.y),Vector2(x,plot.end.y),Color("d79356"),1.6)
				b.copy(Vector2(x+4.,origin.y-14.),"Particle storm",13,Color("d79356"),b.strong)
			if i+1<n and not s.storm[i+1]:
				b.line(Vector2(x+dx,origin.y),Vector2(x+dx,plot.end.y),Color("d79356"),1.6)
				b.copy(Vector2(x+dx+4.,origin.y-14.),"Storm ends",13,Color("d79356"),b.strong)
		if s.deficit.size()>i and s.deficit[i]:
			# red diagonal hatch
			var yy:=origin.y
			while yy<plot.end.y:
				b.line(Vector2(x,yy),Vector2(x+dx,minf(plot.end.y,yy+dx)),Color("e15d5499"),1.5)
				yy+=9.
			b.draw_rect(col,Color("e15d5422"))
			if i>0 and not s.deficit[i-1]:
				b.line(Vector2(x,origin.y),Vector2(x,plot.end.y),FAULT,1.8)
				b.copy(Vector2(x+4.,origin.y+13.),"Shortfall",13,FAULT,b.strong)
		elif s.generation.size()>i and float(s.generation[i])<sh and s.deficit.size()>i and s.deficit[i]==0 and s.reserve[i]>.0001:
			# neutral stipple shade while demand is still served
			var sy:=origin.y
			while sy<plot.end.y:
				b.draw_rect(Rect2(x,sy,dx,1.),Color("8fa4ad33"))
				sy+=6.
			if i>0 and not (float(s.generation[i-1])<sh):
				b.copy(Vector2(x+4.,origin.y-14.),"Shade",13,Color(SECOND))
	# axes
	for gi in 3:
		var gy:=plot.end.y-plot.size.y*.5*gi
		b.draw_rect(Rect2(origin.x,gy,plot.size.x,1.),Color("4b697c66"))
		S.fit(b,Vector2(origin.x-8.,gy),"%.1f kW"%(peak*.5*gi),13,50.,SECOND,null,1.,11)
	# x labels
	for i in 5:
		var x:=origin.x+plot.size.x*.25*i
		b.draw_rect(Rect2(x,origin.y,1.,plot.size.y),Color("40606d44"))
		var sec:=int(s.span*i/4)
		var cap:="Now" if i==0 else _time(sec)
		D.fit(b,Vector2(x,plot.end.y+15.),cap,13,80.,SECOND,null,(0. if i==0 else 1. if i==4 else .5),11)
	# generation line + circle markers
	var gen_line:=PackedVector2Array()
	var dem_line:=PackedVector2Array()
	for i in n:
		var x:=origin.x+i*dx
		gen_line.append(Vector2(x,plot.end.y-minf(s.generation[i],peak)*dy))
		dem_line.append(Vector2(x,plot.end.y-minf(s.demand[i],peak)*dy))
	b.draw_polyline(gen_line,RUN,2.2,true)
	for i in n:
		if n<=60 or i%4==0:b.draw_circle(gen_line[i],2.4,RUN,true,-1.,true)
	# demand dashed: draw segments
	for i in n-1:
		b.draw_dashed_line(dem_line[i],dem_line[i+1],GOLD,2.,4.)
	for i in n:
		if n<=60 or i%4==0:b.draw_rect(Rect2(dem_line[i]-Vector2(2.4,2.4),Vector2(4.8,4.8)),GOLD)
	# cursor
	var ci:=clampi(_cursor,0,n-1)
	var cxp:=origin.x+ci*dx
	b.draw_rect(Rect2(cxp-1.,origin.y-4.,2.,plot.size.y+8.),Color("0b1316"))
	b.draw_rect(Rect2(cxp-.75,origin.y-4.,1.5,plot.size.y+8.),FOCUS)
	b.area(Rect2(origin,plot.size),"p/plot")
	# storage strip
	var strip:=Rect2(plot.position.x,plot.end.y+26.,plot.size.x,44.)
	_strip=strip
	if s.capacity>0.:
		b.draw_rect(Rect2(strip.position,strip.size),Color(PANEL,.7))
		b.draw_rect(Rect2(strip.position.x,strip.end.y,strip.size.x,1.),Color(EDGE,.8))
		var cap_y:=strip.size.y
		var curve:=PackedVector2Array()
		for i in n:
			var cy:float=strip.end.y-((float(s.reserve[i])/float(s.capacity))*cap_y)
			curve.append(Vector2(origin.x+i*dx,cy))
		# fill only where the forecast decreases reserve
		for i in n-1:
			if s.reserve[i+1]<s.reserve[i]-.0001:
				var x0:=origin.x+i*dx
				b.draw_rect(Rect2(x0,curve[i].y,dx,strip.end.y-curve[i].y),Color(BLUE,.22))
		b.draw_polyline(curve,BLUE,2.,true)
		for i in n:
			if n<=60 or i%4==0:
				var p:=curve[i]
				b.draw_colored_polygon(PackedVector2Array([p+Vector2(0,-3.2),p+Vector2(3.2,0),p+Vector2(0,3.2),p+Vector2(-3.2,0)]),BLUE)
		b.line(Vector2(cxp,strip.position.y-4.),Vector2(cxp,strip.end.y+4.),FOCUS,1.5)
		b.copy(Vector2(area.position.x,strip.position.y+10.),"Reserve",12,SECOND)
		b.copy(Vector2(area.position.x,strip.position.y+28.),"kWh",12,SECOND)
		b.copy(Vector2(strip.end.x-70.,strip.end.y+10.),"%.1f kWh"%s.capacity,12,SECOND)
	else:
		b.copy(Vector2(area.position.x,strip.position.y+20.),"No storage",15,SECOND)
	_strip=strip
	return strip.end.y

func _storage(b,w:Node,area:Rect2,rec:Dictionary)->float:
	var s:Dictionary=rec.s
	if s.capacity<=0.:return area.position.y
	return _strip.end.y

func _cursor_line(b,w:Node,area:Rect2,rec:Dictionary)->void:
	var s:Dictionary=rec.s
	var n:=_samples_count(s)
	var ci:=clampi(_cursor,0,n-1)
	var prefix:="Now" if ci==0 else "Forecast "+_time(ci*SLOT)
	var gross:float=s.demand[ci]
	var loss:float=float(s.losses[ci]) if s.has("losses") else rec.bus.loss
	var net:float=gross-loss
	var served:float=float(s.served[ci]) if s.has("served") else maxf(0.,gross-loss)
	var line:String="%s  ·  Generated %.2f kW  ·  Gross demand %.2f kW  ·  Net demand %.2f kW  ·  Line loss %.2f kW  ·  Served %.2f kW  ·  Reserve %.2f / %.2f kWh"%[prefix,s.generation[ci],gross,net,loss,served,s.reserve[ci],s.capacity]
	b.draw_rect(Rect2(area.position.x,area.position.y,area.size.x,36.),DEEP)
	D.fit(b,Vector2(area.position.x+10.,area.position.y+18.),line,15,area.size.x-150.,TEXT,b.strong,0.,12)
	var pw:=Rect2(area.end.x-118.,area.position.y+4.,56.,28.)
	var nw:=Rect2(area.end.x-58.,area.position.y+4.,56.,28.)
	for pair in [[pw,"p/prev","◀"], [nw,"p/next","▶"]]:
		var box:Rect2=pair[0]
		b.area(box,pair[1])
		b.draw_rect(box,LIFTED if b.hovered==pair[1] else PANEL)
		b.copy(box.get_center(),pair[2],16,SECOND,b.strong,.5)

func _status_block(b,w:Node,left:float,right:float,y:float,rec:Dictionary)->void:
	var res:=_status(w,rec)
	var line:String=res[0]
	var hint:String=res[1]
	var ink:Color=res[2]
	D.rule(b,Vector2(left,y),right-left,EDGE,1.2)
	D.fit(b,Vector2(left,y+22.),line,21,right-left,ink,b.strong,0.,15)
	if hint!="":
		D.fit(b,Vector2(left,y+48.),hint,16,right-left,SECOND, null,0.,13)

# ---------- subpages (terminals / timeline table / change grid) ----------
func populate_table(b)->void:
	var w:Node=b.w
	var rec:Dictionary=_record(b)
	if rec.is_empty():return
	var bus:Dictionary=rec.bus
	var s:Dictionary=rec.s
	var table:String=b.context.get("table","")
	if table=="terminals":
		var names:=["All","Loads","Sources","Banks"]
		var all:Array=[]
		for uid in bus.members:all.append(int(uid))
		var ordered:Array=[]
		for role in ["source","bank","junction","load"]:
			var part:Array=[]
			for uid in all:
				var r:=_node_for(w,bus,uid)
				var match_role:bool=(role=="junction" and r.begins_with("j")) or (role=="load" and r=="load") or (role=="source" and r=="src") or (role=="bank" and r=="bank")
				if match_role:part.append(uid)
			part.sort()
			ordered.append_array(part)
		var shown:Array=[]
		for uid in ordered:
			var m:Dictionary=w.net.machines[uid]
			var src:bool=uid in bus.sources or uid in bus.cells
			var bank:bool=uid in bus.stores
			if b.tab==1 and (src or bank or m.kind=="pylon"):continue
			if b.tab==2 and not src:continue
			if b.tab==3 and not bank:continue
			shown.append(uid)
		b.heading("Grid %03d  ·  Terminals"%bus.id,"%d of %d shown"%[shown.size(),ordered.size()],names,false)
		for uid in shown:
			var m:Dictionary=w.net.machines[uid]
			var src:bool=uid in bus.sources or uid in bus.cells
			var bank:bool=uid in bus.stores
			var name:String="%03d  ·  %s"%[uid,_kind_name(w,m.kind)]
			var state:String=str(m.status)
			var detail:=""
			var reading:=""
			if src:
				detail="Source\nGenerating %.2f kW"%m.generation
				reading="%.2f kW"%m.generation
			elif bank:
				detail="Bank\nStored %.2f / %.2f kWh"%[m.charge,float(w.net.Grid.STORAGE.get(m.kind,[1.4])[0])]
				reading="%.2f kWh"%m.charge
			elif m.kind=="pylon":
				detail="Junction\nLive"
				reading="Live"
			else:
				detail="Load\nPriority %d\nRequested %.2f kW\nServed %.2f kW\nState %s"%[m.priority,m.kw,(m.kw if m.powered else 0.),state]
				reading="%.2f kW"%m.kw
			b.row(str(uid),name,state,detail,"Select","",reading,TEXT,{"idx":uid})
		if shown.is_empty():
			b.row("clear","No matching terminals","Clear filters","No member of this grid matches the selected filter.","Clear filters")
		return
	if table=="timeline":
		var n:=_samples_count(s)
		var idxs:Array=[]
		var step:=60 if s.span<=360 else 360
		var t:=0
		while t<=int(s.span):
			idxs.append(clampi(int(round(t/SLOT)),0,n-1))
			t+=step
		# boundary rows: storm, shortfall and shade transitions
		var gmax:=0.
		for v in s.generation:gmax=maxf(gmax,float(v))
		var shade_t:Array=[]
		for i in range(n):
			shade_t.append(gmax>0. and float(s.generation[i])<gmax*.95 and (s.deficit.size()<=i or s.deficit[i]==0) and float(s.reserve[i])>.0001)
		for i in range(1,n):
			if s.storm[i]!=s.storm[i-1] or s.deficit[i]!=s.deficit[i-1] or shade_t[i]!=shade_t[i-1]:
				if i not in idxs:idxs.append(i)
		if _cursor not in idxs:idxs.append(_cursor)
		idxs.sort()
		b.heading("Timeline table","Grid %03d  ·  %d rows"%[bus.id,idxs.size()],["Rows"],false)
		for i in idxs:
			var gross:float=s.demand[i]
			var loss_i:float=float(s.losses[i]) if s.has("losses") else rec.bus.loss
			var served:float=float(s.served[i]) if s.has("served") else maxf(0.,gross-loss_i)
			var state_short:="Shortfall" if s.deficit[i]==1 else "Storm" if (s.storm.size()>i and s.storm[i]==1) else "Shade" if shade_t[i] else "Served"
			var state_long:="Shortfall: demand exceeds generation and storage" if state_short=="Shortfall" else "Storm: solar output is reduced" if state_short=="Storm" else "Shade: generation is below the unobstructed peak while demand is served" if state_short=="Shade" else "Demand met from generation and storage"
			var time:String="Now" if i==0 else _time(i*SLOT)
			var name:String="%s   Gen %.2f kW   Gross %.2f kW   Served %.2f kW"%[time,s.generation[i],gross,served]
			var detail:String="At %s\nGenerated %.2f kW · Gross demand %.2f kW\nLine loss %.2f kW · Net demand %.2f kW\nServed %.2f kW · Reserve %.2f / %.2f kWh\n%s"%[time,s.generation[i],gross,loss_i,gross-loss_i,served,s.reserve[i],s.capacity,state_long]
			if i==_cursor:detail+="\nThis sample is on the cursor."
			b.row(str(i),name,time,detail,("Move cursor" if i!=_cursor else "Cursor here"),"",state_short,TEXT,{"idx":i})
		if n<2:
			b.row("none","No readings for this horizon","Back","No samples were recorded for this horizon.","Back")
		return
	if table=="grids":
		b.heading("Change grid","Electrical islands",[],false)
		var list:Array=[]
		for bus2 in w.net.grid.networks.values():
			if not bus2.has("generation"):continue
			var nearest:=INF
			var site:=0
			for uid in bus2.members:
				if uid not in w.works.sites:continue
				var dist:float=w.actor.position.distance_to(w.works.sites[uid].pos)
				if dist<nearest:
					nearest=dist
					site=uid
			if site!=0:list.append({"site":site,"near":nearest,"bus":bus2})
		list.sort_custom(func(a,c):return a.near<c.near)
		for g in list:
			var bus3:Dictionary=g.bus
			var anchor:int=int(g.site)
			var saved_anchor:=_anchor
			var local:=_local(w,anchor,bus3)
			var sample:Dictionary=Outlook.sample(w.net,anchor,w.sunlight,_horizon_used,local) if w.net.machines.has(anchor) else {}
			if sample.is_empty():continue
			var gross:float=sample.demand[0]
			var net:float=gross-bus3.loss
			var snap:={"bank_in":bus3.bank_in,"accessory":bus3.accessory}
			var phrase:=_reserve_phrase(w,{"bus":snap,"s":sample})
			var label:String="Grid %03d · %s"%[bus3.id,_kind_name(w,w.works.sites[anchor].kind)]
			var note:String="Generated %.2f kW · Net %.2f kW · %s"%[sample.generation[0],net,phrase]
			var detail2:String="Grid %03d · %s, %.0f m away\nGenerated %.2f kW · Gross demand %.2f kW\nNet demand %.2f kW · Line loss %.2f kW\n%s"%[bus3.id,_kind_name(w,w.works.sites[anchor].kind),g.near,sample.generation[0],gross,net,bus3.loss,phrase]
			b.row(str(anchor),label,note,detail2,"Select","","%.0f m"%g.near,TEXT,{"idx":anchor})
		return

func invoke_table(b,id:String,aux:bool)->void:
	var table:String=b.context.get("table","")
	if table=="terminals":
		if id=="clear":
			b.tab=0
			b.change_tab(0)
			b.rebuild()
			return
		var uid:=int(id)
		if uid in b.w.net.machines:
			_sel=uid
			_sel_cluster=""
			b.back()
		return
	if table=="timeline":
		if id=="none":
			b.back()
			return
		var idx:=int(id)
		_cursor=clampi(idx,0,999999)
		b.back()
		return
	if table=="grids":
		var anchor:=int(id)
		b.back()
		for i in b.rows.size():
			if b.rows[i].id==str(anchor):
				b.choose(i)
				b._reveal()
				break

func set_cursor_at(point:Vector2)->void:
	var n:int=0
	if not _series.is_empty():n=_series.generation.size()
	if n<2 or _plot.size.x<=0.:return
	var f:=clampf((point.x-_plot.position.x)/_plot.size.x,0.,1.)
	_cursor=clampi(roundi(f*(n-1)),0,n-1)
