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
var _grid_context:={}
var _grid_row:=0
var _grid_opened_at:=0.
var _grid_tab:=0
var _circuit:={}
var _circuit_epoch:=0
var _wiring_stamp:=[]
var _table_context:={}
var _timeline_scope:=[]
var _grid_choices:={}
var _stops:Array=[]
var _focus:=0
var _focus_id:=""
var _rects:={}
var _node_order:Array=[]
var _tp:={"supply":0,"j":0,"load":0}
var _track_pages:={"supply":[[]],"j":[[]],"load":[[]]}
var _track_active:="supply"
var _seat_rects:={}
var _reveal_pending:=""
var _links_note:=""
var _sel_sig:=""
var _focus_sig:=""

func invalidate()->void:
	_sig=[]
	_series={}

func _local(w:Node,id:int,bus:Dictionary)->Dictionary:
	if bus.members.size()!=1 or not w.hab.state.has(id) or w.works.sites.get(id,{}).get("kind") not in ["hearth","air_plant"]:return {}
	return {"charge":w.hab.state[id].charge/3600.,"capacity":w.hab.CHARGE_MAX/3600.}

func _select_grid(anchor:int)->void:
	_anchor=anchor
	_grid_row=0
	_circuit={}
	_circuit_epoch+=1
	_wiring_stamp=[]
	_cursor=0
	_plot=Rect2()
	_sel=0
	_sel_cluster=""
	_expanded.clear()
	_sel_sig=""
	_focus_sig=""
	_reveal_pending=""
	_focus=0
	_focus_id=""
	_stops.clear()
	_track_active="supply"
	for track in _tp:
		_tp[track]=0
		_cp_tp[track]=0
		_child_ix[track]=0
	invalidate()

func _live_bus(w:Node,anchor:int)->Dictionary:
	var m:Dictionary=w.net.machines.get(anchor,{})
	var bus:Dictionary=w.net.grid.networks.get(m.get("bus",0),{})
	return bus if bus.has("request") and anchor in bus.members else {}

func _line_live(w:Node,line:Dictionary)->bool:
	if not line.get("enabled",false) or line.kind!="power":return false
	for uid in [line.a,line.b]:
		var m:Dictionary=w.net.machines.get(uid,{})
		if m.is_empty() or (m.kind=="pylon" and not m.enabled):return false
	return true

func _circuit_key(w:Node,bus:Dictionary)->Dictionary:
	if bus.is_empty():return {}
	var neighbours:={}
	for uid in bus.members:
		if w.net.machines.get(uid,{}).get("bus",0)!=bus.id:return {}
		neighbours[uid]=[]
	var wires:={}
	for line in w.net.links.values():
		if line.kind!="power" or (line.a not in neighbours and line.b not in neighbours):continue
		if not _line_live(w,line):continue
		# A new connection can precede the dispatch that updates membership.
		if line.a not in neighbours or line.b not in neighbours:return {}
		wires[line.id]=Vector2i(line.a,line.b)
		neighbours[line.a].append(line.b)
		neighbours[line.b].append(line.a)
	# Likewise, an open breaker can leave the old members listed for one tick.
	var first:int=bus.members.front()
	var reached:={first:true}
	var pending:=[first]
	while not pending.is_empty():
		for uid in neighbours[pending.pop_back()]:
			if uid in reached:continue
			reached[uid]=true
			pending.append(uid)
	if reached.size()!=neighbours.size():return {}
	# Dispatch can choose a different root after a priority edit.
	return {"members":reached,"wires":wires}

func _sync_grid_row(b,live:Dictionary)->void:
	if int(b.current().get("id","0")) in live.members:return
	for i in b.rows.size():
		if int(b.rows[i].id) in live.members:
			b.selected=i
			return

func _prune_selection(w:Node,live:Dictionary)->void:
	if _sel not in live.members:_sel=0
	var clusters:=_clusters(w,live)
	if _sel_cluster not in clusters:_sel_cluster=""
	for key in _expanded.keys():
		if clusters.get(key,{}).get("ids",[]).size()<2:_expanded.erase(key)
	_sel_sig=""

func _record(b,verify_wiring:=true)->Dictionary:
	var w:Node=b.w
	var opening:Dictionary=b.context
	var tab:int=b.tab
	var row_id:=0
	if b.page=="grid":
		row_id=int(b.current().get("id","0"))
	else:
		if b.history.is_empty() or b.history.back()[0]!="grid":return {}
		var parent:Array=b.history.back()
		opening=parent[1]
		tab=int(parent[2])
		row_id=int(parent[6])
	if not is_same(opening,_grid_context):
		_grid_context=opening
		b._grid_drag=false
		_select_grid(int(opening.get("id",row_id)))
	if _anchor==0:
		_anchor=int(opening.get("id",row_id))
	if _anchor==0:
		for live in w.net.grid.networks.values():
			if live.has("request") and not live.members.is_empty():
				_anchor=int(live.members[0])
				break
	var live:=_live_bus(w,_anchor)
	if b.page=="grid":
		var opened_at:float=b.clock-b.page_time
		# Page keys and scrolling can step the book's grid rows. A tab or
		# history restore also moves the index; keep the current terminal then.
		if b.page_time>0. and tab==_grid_tab and absf(opened_at-_grid_opened_at)<.00001:
			if row_id!=_grid_row and _grid_row in live.get("members",[]) and b.rows.any(func(row):return int(row.id)==_grid_row):
				var picked:=_live_bus(w,row_id)
				if not picked.is_empty() and picked.id!=live.id:
					_select_grid(row_id)
					live=picked
		_grid_opened_at=opened_at
		_grid_tab=tab
	var tick:=floori(w.net.clock*2.)
	var stamp:=[tick,w.net.revision,live.get("id",0)]
	# Draws between dispatches can reuse the checked wiring. Actions and
	# table refreshes also check for edits made before the next dispatch.
	var circuit:=_circuit
	if verify_wiring or stamp!=_wiring_stamp:
		circuit=_circuit_key(w,live)
		_wiring_stamp=stamp
	if circuit!=_circuit:
		_circuit=circuit
		_circuit_epoch+=1
		_cursor=0
		_plot=Rect2()
		b._grid_drag=false
		invalidate()
		if not circuit.is_empty():_prune_selection(w,live)
	if circuit.is_empty():
		_cursor=0
		return {}
	if b.page=="grid":
		_sync_grid_row(b,live)
		_grid_row=int(b.current().get("id","0"))
	var horizon:=360 if tab==0 else 2160
	var local:=_local(w,_anchor,live)
	var carried:int=w.pilot.cargo.get("cell",0)
	var sig:=[live.id,w.net.revision,w.geo.revision,tick,horizon,live.request,live.shed.duplicate(),
		live.standby.duplicate(),live.discharge,live.generation,live.loss,live.served,local,carried]
	if sig!=_sig or _series.is_empty():
		if not _series.is_empty() and _series.span!=horizon:
			_plot=Rect2()
			b._grid_drag=false
		var s:Dictionary=Outlook.sample(w.net,_anchor,w.sunlight,horizon,local)
		if s.is_empty():return {}
		# The first plotted reading and its table row are the paid dispatch.
		s.generation[0]=live.generation
		s.demand[0]=live.request+live.loss
		s.losses[0]=live.loss
		s.served[0]=live.served
		s.peak=maxf(s.peak,maxf(s.generation[0],s.demand[0]))
		s.diagnosis=w.net.grid.recovery(w.net,live,carried)
		if live.shed:s.diagnosis.supply=w.net.faults.supply(w.net,live)
		_series=s
		_sig=sig
	_cursor=clampi(_cursor,0,_series.generation.size()-1)
	var snap:={"id":live.id,"members":live.members.duplicate(),"sources":live.sources.duplicate(),
		"stores":live.stores.duplicate(),"cells":live.cells.duplicate(),"request":live.request,
		"loss":live.loss,"served":live.served,"generation":live.generation,"bank_in":live.bank_in,
		"accessory":live.accessory,"shed":live.shed.duplicate(),"standby":live.standby.duplicate(),
		"deferred_kw":live.deferred_kw,"discharge":live.discharge,"diagnosis":_series.diagnosis}
	return {"bus":snap,"s":_series,"local":local,"anchor":_anchor,"tick":tick,"horizon":horizon}

static func _time(sec:float)->String:
	var t:=maxi(0,roundi(sec))
	return "+%d:%02d"%[t/60,t%60]

static func _sample_time(index:int)->String:
	return "Now" if index==0 else _time(index*SLOT)

static func _plural(name:String)->String:
	if name.ends_with("y") and name.length()>1 and name[-2].to_lower() not in "aeiou":return name.left(-1)+"ies"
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

# Use the measured horizon of this circuit, including shade that lasts
# longer than the visible six minutes. An exposed panel is not a promise
# of enough power to restart the loads.
static func _sun_window(w:Node,rec:Dictionary)->String:
	if rec.s.diagnosis.supply.reason!="Ridge shadow":return ""
	var report:Dictionary=w.daylight.forecast(w,rec.anchor)
	if report.is_empty() or report.lit*2>=report.panels:return ""
	if report.stable<0.:return "No sustained Sun this cycle"
	return "Sustained Sun in "+w.daylight.time_text(report.stable)

func _status(w:Node,rec:Dictionary)->Array:
	var s:Dictionary=rec.s
	var bus:Dictionary=rec.bus
	var d:Dictionary=s.diagnosis
	if not bus.shed.is_empty():
		var hint:String=str(d.action)
		if str(d.note)!="":hint+="  ·  "+str(d.note)
		var supply:Dictionary=d.supply
		var reason:String=supply.reason
		var window:=_sun_window(w,rec)
		if window!="":reason+="   ·   "+window
		return ["%s   ·   %.2f kW rated   ·   "%[reason,supply.peak]+str(d.shed),hint,FAULT]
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
	var rec:Dictionary=_record(b,false)
	_rects={}
	_plot=Rect2()
	var y:=top+14.
	if rec.is_empty():
		_compact=b.compact_instrument()
		_header_static(b,left,right,y,"Grid —")
		b.copy(Vector2(left,top+150.),"Forecast unavailable",26,TEXT,b.strong)
		var reason:="Waiting for the next grid dispatch"
		if _anchor!=0 and not w.net.machines.has(_anchor):
			reason="The selected terminal is no longer installed"
		b.copy(Vector2(left,top+186.),reason,19,SECOND)
		var stops:Array=["back"]
		if not w.net.grid.networks.is_empty():
			_btn(b,"p/change",Rect2(left,top+209.,222.,66.),"Change grid",24)
			stops.push_front("p/change")
		_finish_stops(b,w,{},stops,[],false)
		return
	var bus:Dictionary=rec.bus
	var compact:bool=b.compact_instrument()
	if compact:
		_compact_grid(b,w,left,right,bus,rec)
		return
	_compact=false
	# 26-spec wide geometry: fixed outer work rect (36,36,1848,1008) on the
	# 1920×1080 canvas; the wide header/totals calls above are superseded here.
	left=36.
	right=1884.
	_wide_header(b,w,left,right,bus)
	_wide_totals(b,w,left,right,rec)
	_wide_frame(b,w,left,right,bus,rec)
	_finish_stops(b,w,bus,["p/change"],["p/cursor","p/terminals","p/table","back"])



# ---------- 26-spec §5 compact Power (reference px × 2.5 = book U) ----------
var _compact:=false
var _cp_tp:={"supply":0,"j":0,"load":0}
var _child_ix:={"supply":0,"j":0,"load":0}

func _cp_pages(t:String,tracks:Dictionary)->Array:
	# One cluster per page; when a cluster is expanded its member rows page
	# one per page with Collapse pinned above (compact keeps 110-U targets).
	var pages:Array=[]
	for g in tracks.get(t,[]):
		if g.ids.size()>1 and _expanded.get(str(g.key),false):
			for uid in g.ids:pages.append({"t":"mem","g":g,"uid":int(uid)})
		else:
			pages.append({"t":"head","g":g})
	# if expanded: put Collapse at every member page conceptually (drawn via g)
	return pages

func compact_page(w:Node,bus:Dictionary,t:String,dir:int)->void:
	var tracks:=_tracks(w,bus)
	var pages:Array=_cp_pages(t,tracks)
	if pages.is_empty():return
	# Branch child: pages are the expanded group's members.
	for g in tracks.get(t,[]):
		if g.ids.size()>1 and _expanded.get(str(g.key),false):
			_child_ix[t]=clampi(int(_child_ix.get(t,0))+dir,0,g.ids.size()-1)
			_track_active=t
			return
	_cp_tp[t]=clampi(int(_cp_tp.get(t,0))+dir,0,pages.size()-1)
	_track_active=t

func page_visible(w:Node,bus:Dictionary,dir:int)->void:
	# Vertical motion visits only painted controls. Horizontal navigation
	# stays in the same column as its cluster or member changes.
	if _switch!=0:return
	if _focus_id.begins_with("p/pick/"):
		compact_page(w,bus,_track_active,dir)
		return
	if not _focus_id.begins_with("p/cluster/"):return
	activate_key(w,bus,_focus_id.substr(10))
	compact_page(w,bus,_track_active,dir)
	var pages:Array=_cp_pages(_track_active,_tracks(w,bus))
	if not pages.is_empty():
		_focus_id="p/cluster/"+str(pages[int(_cp_tp[_track_active])].g.key)

func _compact_branch(b,w:Node,bus:Dictionary,t:String,key:String,tracks:Dictionary,rec:Dictionary)->void:
	var g:Dictionary={}
	for gg in tracks.get(t,[]):
		if str(gg.key)==key:g=gg
	if g.is_empty():return
	var ids:Array=g.ids
	var ix:int=clampi(int(_child_ix.get(t,0)),0,ids.size()-1)
	_child_ix[t]=ix
	var L:=30.
	var R:=1890.
	D.fit(b,Vector2(L,604.),"%s   ·   member %d of %d"%[_cluster_label(w,g),ix+1,ids.size()],42,1400.,CERAMIC,b.strong,0.,32.)
	var cbox:=Rect2(R-240.,560.,240.,110.)
	b.area(cbox,"p/expand/"+key)
	_rects["p/expand/"+key]=cbox
	_seat_box(b,cbox,false,_focus_id=="p/expand/"+key,b.hovered==("p/expand/"+key))
	D.fit(b,cbox.get_center(),"Collapse",40,200.,TEXT,b.strong,.5,32.)
	var uid:int=int(ids[ix])
	var mm:Dictionary=w.net.machines[uid]
	var seat:=Rect2(L,690.,R-L,110.)
	b.area(seat,"p/pick/"+str(uid))
	_rects["p/pick/"+str(uid)]=seat
	_seat_box(b,seat,_sel==uid,_focus_id=="p/pick/"+str(uid),b.hovered==("p/pick/"+str(uid)))
	D.fit(b,Vector2(seat.position.x+16.,seat.position.y+42.),"%03d  %s"%[uid,_kind_name(w,mm.kind)],40,1100.,TEXT,b.strong,0.,32.)
	D.fit(b,Vector2(seat.position.x+16.,seat.position.y+88.),"%.2f kW · %s"%[mm.kw if mm.powered else 0.,("Running" if mm.running else str(mm.status))],34,1100.,SECOND, null,0.,26.)
	D.fit(b,Vector2(seat.end.x-16.,seat.position.y+62.),"%d / %d"%[ix+1,ids.size()],36,220.,SECOND,b.strong,1.,28.)
	_wide_arrow(b,"p/page/%s/0"%t,Rect2(L,820.,110.,110.),ix>0,"◀")
	_wide_arrow(b,"p/page/%s/1"%t,Rect2(L+130.,820.,110.,110.),ix+1<ids.size(),"▶")
	D.fit(b,Vector2(L+260.,884.),"%s branch"%str({"supply":"Supplies","j":"Junctions","load":"Loads"}.get(t,t)),34,900.,SECOND,b.strong,0.,26.)

func _compact_grid(b,w:Node,left:float,right:float,bus:Dictionary,rec:Dictionary)->void:
	_compact=true
	var L:=30.
	var R:=1890.
	# Row 1 y30–140: ID, count, Back.
	D.fit(b,Vector2(L+10.,88.),"Grid %03d"%bus.id,60,520.,CERAMIC,D.TITLE,0.,44.)
	D.fit(b,Vector2(L+560.,90.),"%d terminals"%bus.members.size(),36,420.,SECOND,b.strong,0.,28.)
	var back:=Rect2(R-200.,30.,200.,110.)
	b.area(back,"back")
	_rects["back"]=back
	b.draw_rect(back,LIFTED if b.hovered=="back" else DEEP)
	b.draw_rect(back,Color(EDGE,.9),false,1.5)
	D.fit(b,back.get_center(),"Back",44,160.,TEXT,b.strong,.5,34.)
	D.fit(b,Vector2(R-240.,74.),_chip(w,rec),36,600.,_chip_ink(_chip(w,rec)),b.strong,1.,28.)
	# Row 2 y160–270: horizon tabs + view switches, 110 U high.
	# At 960×540, layout stops growing once it reaches the minimum
	# canvas size. Enlarge readings within their own reserved space.
	var scale:=clampf(float(b.interface_scale),1.,1.25)
	var sw_items:Array=[["tab/0","Next 6 minutes",406.],["tab/1","Full cycle",312.],["p/sw/0","Network",316.],["p/sw/1","Timeline",316.]]
	var sx:=L
	for it in sw_items:
		var id:String=str(it[0])
		if id=="tab/0" or id=="p/sw/0":
			if id=="p/sw/0":
				b.draw_rect(Rect2(sx+12.,176.,2.,78.),EDGE)
				sx+=58.
			var group:="Range" if id=="tab/0" else "View"
			D.fit(b,Vector2(sx,215.),group,roundi(32.*scale),166.,SECOND,b.strong)
			sx+=180.
		var box:=Rect2(sx,160.,float(it[2]),110.)
		b.area(box,id)
		_rects[id]=box
		var on:bool=(id.begins_with("tab/") and b.tab==int(id.get_slice("/",1))) or (id.begins_with("p/sw/") and _switch==int(id.get_slice("/",2)))
		if on:
			b.draw_rect(box,LIFTED)
			b.draw_rect(Rect2(box.position.x,box.end.y-5.,box.size.x,5.),ORANGE)
		elif b.hovered==id:b.draw_rect(box,Color(EDGE,.7))
		D.fit(b,box.get_center(),str(it[1]),roundi(40.*scale),float(it[2])-24.,CERAMIC if on else SECOND,b.strong,.5,32.)
		sx+=float(it[2])+20.
	# Row 3 y290–455: canonical totals (two readable lines).
	D.fit(b,Vector2(L,330.),_canonical(w,rec).rsplit("  ·  ",true,1)[0],40,R-L,TEXT,b.strong,0.,28.)
	var reserve:="Reserve %.0f%%  ·  %s"%[s_pct(rec),_reserve_phrase(w,rec)]
	if bus.shed:
		var window:=_sun_window(w,rec)
		if window!="":reserve+="  ·  "+window
	D.fit(b,Vector2(L,392.),reserve,roundi(36.*scale),R-L,SECOND,null,0.,28.)
	var path:=_path_edges(w,bus,_sel)
	if path.ok:
		_route(b,w,Rect2(L,418.,R-L,126.),path,true)
	elif _sel in bus.members:
		D.fit(b,Vector2(L,478.),"Selected "+_selected_terminal(w,rec),38,R-L,SELECTED,b.strong)
	elif _sel_cluster!="":
		var group:Dictionary=_clusters(w,bus).get(_sel_cluster,{})
		if group:D.fit(b,Vector2(L,478.),"Selected   "+_cluster_label(w,group),38,R-L,SELECTED,b.strong)
	else:
		var hint:="Select a load to trace its supply"
		if bus.shed:hint=rec.s.diagnosis.supply.reason+"   ·   "+rec.s.diagnosis.shed
		D.fit(b,Vector2(L,478.),hint,roundi(38.*scale),R-L,SECOND,b.strong)
	# Instrument y600–930.
	if _switch==0:
		var tracks:=_tracks(w,bus)
		var child_track:=""
		var child_key:=""
		for tt in ["supply","j","load"]:
			for gg in tracks.get(tt,[]):
				if gg.ids.size()>1 and _expanded.get(str(gg.key),false):
					child_track=tt
					child_key=str(gg.key)
					break
			if child_key!="":break
		if child_key!="":
			_compact_branch(b,w,bus,child_track,child_key,tracks,rec)
		# A selection reveals each endpoint once. Paging away is deliberate,
		# and a child view owns its own index until the operator returns.
		var signature:="compact/%s/%s"%[bus.id,_sel]
		if child_key=="" and signature!=_sel_sig:
			_sel_sig=signature
			var anchors:Dictionary={}
			if path.ok:
				anchors.supply=path.source
				for uid:int in path.chain:
					var node:=_node_for(w,bus,uid)
					if node.begins_with("j"):anchors.j=uid
			if _sel in bus.members:
				var role:=_node_for(w,bus,_sel)
				anchors["j" if role.begins_with("j") else "load" if role=="load" else "supply"]=_sel
			for track in anchors:
				for i in tracks[track].size():
					if anchors[track] in tracks[track][i].ids:_cp_tp[track]=i
		var cols:Array=[["supply",610.,"Supplies"],["j",450.,"Junctions"],["load",680.,"Loads"]]
		var x:=L
		for c in (cols if child_key=="" else []):
			var t:String=str(c[0])
			var cw:float=float(c[1])
			var pages:Array=_cp_pages(t,tracks)
			_cp_tp[t]=clampi(int(_cp_tp.get(t,0)),0,maxi(0,pages.size()-1))
			var page:Dictionary=pages[int(_cp_tp[t])] if not pages.is_empty() else {}
			# range is drawn inside the seat's top-right corner (no separate row)
			var seat:=Rect2(x,560.,cw,110.)
			if not page.is_empty():
				var g:Dictionary=page.g
				var key:String=str(g.key)
				var expanded:bool=g.ids.size()>1 and _expanded.get(key,false)
				if page.t=="mem":
					var uid:int=int(page.uid)
					var mm:Dictionary=w.net.machines[uid]
					b.area(seat,"p/pick/"+str(uid))
					_rects["p/pick/"+str(uid)]=seat
					_seat_box(b,seat,_sel==uid,_focus_id=="p/pick/"+str(uid),b.hovered==("p/pick/"+str(uid)))
					D.fit(b,Vector2(seat.position.x+14.,seat.position.y+36.),"%03d  %s"%[uid,_kind_name(w,mm.kind)],36,cw-28.,TEXT,b.strong,0.,28.)
					D.fit(b,Vector2(seat.position.x+14.,seat.position.y+84.),"%.2f kW · %s"%[mm.kw if mm.powered else 0.,("Running" if mm.running else str(mm.status))],32,cw-170.,SECOND, null,0.,24.)
					D.fit(b,Vector2(seat.end.x-14.,seat.position.y+84.),"%d / %d"%[g.ids.find(uid)+1,g.ids.size()],30,140.,SECOND,b.strong,1.,24.)
				else:
					b.area(seat,"p/cluster/"+key)
					_rects["p/cluster/"+key]=seat
					var single:bool=g.ids.size()<=1
					_seat_box(b,seat,(_sel_cluster==key) or (single and _sel==int(g.ids[0])),_focus_id=="p/cluster/"+key,b.hovered==("p/cluster/"+key))
					D.fit(b,Vector2(seat.position.x+14.,seat.position.y+36.),_cluster_label(w,g),36,cw-28.,CERAMIC,b.strong,0.,28.)
					D.fit(b,Vector2(seat.end.x-14.,seat.position.y+84.),"%d / %d"%[int(_cp_tp[t])+1,maxi(1,pages.size())],30,140.,SECOND,b.strong,1.,24.)
					var agg2:=_cluster_agg(w,bus,g)
					if _sel!=0 and _sel in g.ids and not single and not expanded:
						agg2+=" · > %03d"%_sel
					D.fit(b,Vector2(seat.position.x+14.,seat.position.y+84.),agg2,32,cw-170.,SELECTED if (_sel in g.ids) else SECOND, null,0.,24.)
				# Expand / Collapse control, 110 high, full column width.
				if g.ids.size()>1:
					var ebox:=Rect2(x,690.,cw,110.)
					b.area(ebox,"p/expand/"+key)
					_rects["p/expand/"+key]=ebox
					var ef:bool=_focus_id=="p/expand/"+key
					_seat_box(b,ebox,false,ef,b.hovered==("p/expand/"+key))
					D.fit(b,ebox.get_center(),"Collapse" if expanded else "Expand %d"%g.ids.size(),40,cw-24.,TEXT,b.strong,.5,32.)
			# pager row y874–984? keep inside 930: arrows 110 at y820? Place at y810.
			var pv:=Rect2(x,820.,110.,110.)
			var nx:=Rect2(x+130.,820.,110.,110.)
			_wide_arrow(b,"p/page/%s/0"%t,pv,int(_cp_tp[t])>0,"◀")
			_wide_arrow(b,"p/page/%s/1"%t,nx,int(_cp_tp[t])+1<pages.size(),"▶")
			x+=cw+60.
	else:
		_timeline(b,w,Rect2(L,600.,R-L,240.),rec)
		var s:Dictionary=rec.s
		var ci:=clampi(_cursor,0,maxi(0,_samples_count(s)-1))
		var stamp:=_sample_time(ci) if ci==0 else "Forecast "+_sample_time(ci)
		var values:="%s  ·  gen %.2f kW  ·  gross %.2f kW  ·  reserve %.2f kWh"%[stamp,s.generation[ci],s.demand[ci],s.reserve[ci]]
		D.fit(b,Vector2(L,880.),values,roundi(34.*scale),R-L,SECOND,b.strong,0.,28.)
	# Actions y940–1050: Change grid, Terminals, Timeline table.
	var acts:Array=[["p/change","Change grid",600.],["p/terminals","Terminals (%d)"%bus.members.size(),600.],["p/table","Timeline table",600.]]
	var ax:=L
	for it in acts:
		var box:=Rect2(ax,950.,float(it[2]),110.)
		b.area(box,str(it[0]))
		_rects[str(it[0])]=box
		var hot2:bool=b.hovered==str(it[0])
		b.draw_rect(box,LIFTED if hot2 else DEEP)
		b.draw_rect(box,Color(EDGE,.9) if not hot2 else FOCUS,false,1.6)
		D.fit(b,box.get_center(),str(it[1]),roundi(40.*scale),float(it[2])-24.,TEXT if hot2 else SECOND,b.strong,.5,32.)
		ax+=float(it[2])+20.
	# Compact columns paint one node or member each. Traverse precisely the
	# controls the player can see, never the items on a hidden branch.
	var seats:Array=["p/sw/0","p/sw/1"]
	for key:String in _rects:
		if key.begins_with("p/cluster/") or key.begins_with("p/expand/") or key.begins_with("p/pick/") or key=="p/cursor":
			seats.append(key)
	_finish_stops(b,w,bus,seats,["p/change","p/terminals","p/table","back"],false)

func s_pct(rec:Dictionary)->float:
	var s:Dictionary=rec.get("s",{})
	if float(s.get("capacity",0.))<=0.:return 0.
	return 100.*float(s.reserve[0])/float(s.capacity)


# ---------- 26-spec wide reflow ----------
var _whelp_set:=""

func _btn(b,id:String,box:Rect2,label:String,size:=27,on:=false)->void:
	b.area(box,id)
	_rects[id]=box
	var hot:bool=b.hovered==id
	b.draw_rect(box,LIFTED if (on or hot) else DEEP)
	if hot:b.draw_rect(box,Color(EDGE,.9),false,1.4)
	if on:b.draw_rect(Rect2(box.position.x,box.end.y-4.,box.size.x,4.),ORANGE)
	D.fit(b,Vector2(box.position.x+12.,box.get_center().y),label,size,box.size.x-24.,TEXT if (on or hot) else SECOND,b.strong,0.,18.)

func _wide_header(b,w:Node,left:float,right:float,bus:Dictionary)->void:
	var y:=36.
	var h:=66.
	D.fit(b,Vector2(left+12.,y+38.),"Grid %03d"%bus.id,36,260.,CERAMIC,D.TITLE,0.,30.)
	var count:String="%d terminal%s"%[bus.members.size(),"" if bus.members.size()==1 else "s"]
	D.fit(b,Vector2(left+300.,y+42.),count,24,200.,SECOND,b.strong,0.,20.)
	var x:=left+524.
	var labels:Array=["Next 6 minutes","Full cycle"]
	var widths:Array=[288.,222.]
	for i in labels.size():
		var tid:String="tab/"+str(i)
		var box:=Rect2(x,y,float(widths[i]),h)
		b.area(box,tid)
		_rects[tid]=box
		if b.tab==i:
			b.draw_rect(box,LIFTED)
			b.draw_rect(Rect2(box.position.x,box.end.y-4.,box.size.x,4.),ORANGE)
		elif b.hovered==tid:b.draw_rect(box,Color(EDGE,.7))
		D.fit(b,box.get_center(),str(labels[i]),24,float(widths[i])-24.,CERAMIC if b.tab==i else SECOND,b.strong,.5,20.)
		x+=float(widths[i])+12.
	var items:=[["p/change","Change grid",222],["p/terminals","Terminals (%d)"%bus.members.size(),222],["p/table","Timeline table",222],["back","Back",120]]
	for it in items:
		var bw:float=float(it[2])
		_btn(b,it[0],Rect2(x,y,bw,h),it[1],24,false)
		x+=bw+12.

func _wide_totals(b,w:Node,left:float,right:float,rec:Dictionary)->void:
	var s:Dictionary=rec.s
	var y:=116.
	var ww:=456.
	var vals:=[["Generation","%.2f kW"%s.generation[0],RUN],["Gross demand","%.2f kW"%s.demand[0],GOLD],["Reserve",("—" if s.capacity<=0. else "%.0f%%"%(100.*s.reserve[0]/s.capacity)),BLUE]]
	for i in vals.size():
		var x:=left+i*(ww+12.)
		b.draw_rect(Rect2(x,y,ww,54.),PANEL)
		b.draw_rect(Rect2(x,y,ww,54.),Color(EDGE,.6),false,1.2)
		D.fit(b,Vector2(x+14.,y+19.),vals[i][0],21,ww-24.,SECOND, null,0.,18.)
		D.fit(b,Vector2(x+ww-14.,y+34.),vals[i][1],30,ww*.55,vals[i][2],D.TITLE,1.,26.)
	var chip:=_chip(w,rec)
	var cink:=_chip_ink(chip)
	var cx:=left+3*(ww+12.)
	b.draw_rect(Rect2(cx,y,444.,54.),PANEL)
	b.draw_rect(Rect2(cx,y,444.,54.),cink,false,2.)
	D.fit(b,Vector2(cx+222.,y+34.),chip,27,400.,cink,b.strong,.5,20.)

func _wide_frame(b,w:Node,left:float,right:float,bus:Dictionary,rec:Dictionary)->void:
	_topology(b,w,Rect2(left,260.,right-left,258.),bus,rec)
	_caption_wide(b,w,left,right,bus,rec)
	_timeline(b,w,Rect2(left,554.,right-left,298.),rec)
	_cursor_line(b,w,Rect2(left,888.,right-left,66.),rec)
	_status_block(b,w,left,right,966.,rec)

func _caption_wide(b,w:Node,left:float,right:float,bus:Dictionary,rec:Dictionary)->void:
	var y:=182.
	var tname:String=str({"supply":"Supplies","j":"Junctions","load":"Loads"}.get(_track_active,"Track"))
	var n:Array=_track_pages.get(_track_active,[[]])
	var pages_n:int=maxi(1,n.size())
	var cur:int=clampi(int(_tp.get(_track_active,0)),0,pages_n-1)
	var range_line:String="%s  ·  page %d / %d"%[tname,cur+1,pages_n]
	var pg_items:Array=n[cur] if pages_n>0 else []
	if not pg_items.is_empty() and pg_items[0].t=="head" and pg_items[0].get("exp",false):
		var gg:Dictionary=pg_items[0].g
		var ci0:int=int(pg_items[0].get("ci",0))
		var total:int=gg.ids.size()
		var lo:int=ci0*2+1
		var hi:int=mini(total,ci0*2+2)
		range_line="%s  ·  %d–%d of %d" % [_cluster_label(w,gg),lo,hi,total]
	if _links_note!="":range_line+="  ·  "+_links_note
	D.fit(b,Vector2(right-170.,y+32.),range_line,22,492.,SECOND,b.strong,1.,20.)
	_wide_arrow(b,"p/page/%s/0"%_track_active,Rect2(right-144.,y,66.,66.),cur>0,"◀")
	_wide_arrow(b,"p/page/%s/1"%_track_active,Rect2(right-66.,y,66.,66.),cur<pages_n-1,"▶")
	var path:=_path_edges(w,bus,_sel)
	if path.ok:
		_route(b,w,Rect2(left,y-4.,right-left-684.,76.),path,false)
		return
	var label:="Grid %03d  ·  %d terminals"%[bus.id,bus.members.size()]
	if _sel in bus.members:
		label+="   ·   "+_selected_terminal(w,rec)
	elif _sel_cluster!="":
		var group:Dictionary=_clusters(w,bus).get(_sel_cluster,{})
		if group:label+="   ·   "+_cluster_label(w,group)
	D.fit(b,Vector2(left,y+32.),label,26,right-left-684.,CERAMIC,b.strong,0.,22.)

## Keep the actual dispatch visible even while browsing a different page
## or a cluster's members. Endpoints are independent of the pager seats.
func _route(b,w:Node,r:Rect2,path:Dictionary,compact:bool)->void:
	var a:=Vector2(r.position.x+r.size.x*.30,r.get_center().y)
	var z:=Vector2(r.end.x-r.size.x*.30,a.y)
	var px:=36 if compact else 23
	var weight:=5. if compact else 3.
	var spread:=39. if compact else 25.
	var col_width:=r.size.x*.28
	b.draw_rect(r,PANEL)
	b.line(a,z,SELECTED,weight)
	b.draw_circle(a,weight*2.,SELECTED)
	b.draw_colored_polygon(PackedVector2Array([z+Vector2.RIGHT*weight,z+Vector2(-3.,-2.5)*weight,z+Vector2(-3.,2.5)*weight]),SELECTED)
	var first:Dictionary=w.net.machines[path.source]
	var last:Dictionary=w.net.machines[_sel]
	var left:=Vector2(a.x-4.*weight,a.y)
	var right:=Vector2(z.x+4.*weight,a.y)
	D.fit(b,left,"%03d  %s"%[first.id,_kind_name(w,first.kind)],px,col_width,SELECTED,b.strong,1.,px-6)
	D.fit(b,right,"%03d  %s"%[last.id,_kind_name(w,last.kind)],px,col_width,SELECTED,b.strong,0.,px-6)
	var rate:="%.2f kW"%path.flow
	if path.routes>1:rate+="   ·   total %.2f kW"%path.total
	var middle:=r.get_center()
	D.fit(b,middle-Vector2.DOWN*spread,rate,px,z.x-a.x,TEXT,b.strong,.5,px-4)
	var n:int=path.chain.size()-2
	if n<=5:
		for i in n:
			var point:=a.lerp(z,(i+1.)/(n+1.))
			b.draw_circle(point,weight*2.4,SELECTED)
			b.draw_circle(point,weight*1.35,DEEP)
			D.fit(b,point+Vector2.DOWN*spread,"%03d"%path.chain[i+1],px-3,(z.x-a.x)/(n+1),TEXT,b.strong,.5,px-6)
	else:
		D.fit(b,middle+Vector2.DOWN*spread,"%d intermediate terminals"%n,px-3,z.x-a.x,TEXT,b.strong,.5,px-6)
	if n==0:
		D.fit(b,middle+Vector2.DOWN*spread,"Line %03d"%path.edges.keys().front(),px-3,z.x-a.x,SECOND,b.strong,.5,px-6)

func _wide_arrow(b,id:String,box:Rect2,enabled:bool,glyph:String)->void:
	if enabled:b.area(box,id)
	_rects[id]=box
	if _focus_id==id:
		b.draw_rect(box.grow(3.),Color("0b1316"),false,3.)
		b.draw_rect(box.grow(1.5),FOCUS,false,2.)
	var hot:bool=b.hovered==id
	b.draw_rect(box,LIFTED if (enabled and hot) else DEEP)
	b.draw_rect(box,Color(EDGE,.9) if enabled else Color(EDGE,.4),false,1.4)
	D.fit(b,box.get_center(),glyph,30,56.,TEXT if enabled else Color(SECOND,.35),null,.5,20.)

func _tracks(w:Node,bus:Dictionary)->Dictionary:
	var groups:=_clusters(w,bus)
	var out:={"supply":[],"j":[],"load":[]}
	var keys:Array=groups.keys()
	keys.sort()
	for key in keys:
		var g:Dictionary=groups[key]
		var r:String=str(g.role)
		var t:String="j" if r.begins_with("j") else ("load" if r=="load" else "supply")
		out[t].append(g)
	for t in out:
		out[t].sort_custom(func(a,c):return str(a.kind)<str(c.kind) or (str(a.kind)==str(c.kind) and int(a.ids[0])<int(c.ids[0])))
	return out

func _pages_for(groups:Array)->Array:
	var pages:Array=[]
	var cur:Array=[]
	for g in groups:
		if g.ids.size()>1 and _expanded.get(g.key,false):
			if not cur.is_empty():
				pages.append(cur)
				cur=[]
			var n:Array=g.ids
			var chunks:=ceili(float(n.size())/2.)
			for ci in chunks:
				var pg:Array=[{"t":"head","g":g,"exp":true,"ci":ci}]
				for mi in range(ci*2,mini((ci+1)*2,n.size())):
					pg.append({"t":"mem","uid":int(n[mi])})
				pages.append(pg)
		else:
			cur.append({"t":"head","g":g,"exp":false,"ci":0})
			if cur.size()>=3:
				pages.append(cur)
				cur=[]
	if not cur.is_empty():pages.append(cur)
	if pages.is_empty():pages=[[]]
	return pages

func _track_x(t:String,left:float)->Array:
	if t=="supply":return [left,600.]
	if t=="j":return [left+672.,360.]
	return [left+1104.,744.]

func _reveal_uid(w:Node,bus:Dictionary,uid:int,tracks:Dictionary)->void:
	var key:=_node_key(w,bus,uid)
	var t:String="load"
	for tt in ["supply","j","load"]:
		for g in tracks[tt]:
			if str(g.key)==key:t=tt
	var pages:Array=_track_pages.get(t,[[]])
	# exact member rows first, so an expanded group reveals the member's page
	for pi in pages.size():
		for item in pages[pi]:
			if item.t=="mem" and int(item.uid)==uid:
				_tp[t]=pi
				_track_active=t
				return
	for pi in pages.size():
		for item in pages[pi]:
			if item.t=="head" and str(item.g.key)==key:
				_tp[t]=pi
				_track_active=t
				return

func _reveal_key(w:Node,bus:Dictionary,key:String,tracks:Dictionary)->void:
	for t in ["supply","j","load"]:
		var pages:Array=_track_pages.get(t,[[]])
		# An expanded group's header repeats on every member page: if the
		# current page already shows the key, keep it instead of jumping to page 0.
		var curp:int=clampi(int(_tp.get(t,0)),0,pages.size()-1)
		for item in pages[curp]:
			if item.t=="head" and str(item.g.key)==key:
				_track_active=t
				return
		for pi in pages.size():
			for item in pages[pi]:
				if item.t=="head" and str(item.g.key)==key:
					_tp[t]=pi
					_track_active=t
					return

func _reveal_focus(w:Node,bus:Dictionary)->void:
	if _focus_id=="" or _track_pages.is_empty():return
	var tracks:=_tracks(w,bus)
	if _focus_id.begins_with("p/cluster/") or _focus_id.begins_with("p/expand/"):
		_reveal_key(w,bus,_focus_id.substr(_focus_id.rfind("/")+1),tracks)
	elif _focus_id.begins_with("p/pick/"):
		_reveal_uid(w,bus,int(_focus_id.substr(7)),tracks)

func _topology(b,w:Node,area:Rect2,bus:Dictionary,rec:Dictionary)->void:
	var tracks:=_tracks(w,bus)
	for t in ["supply","j","load"]:
		_track_pages[t]=_pages_for(tracks[t])
		_tp[t]=clampi(int(_tp.get(t,0)),0,_track_pages[t].size()-1)
	if _reveal_pending!="":
		_reveal_key(w,bus,_reveal_pending,tracks)
		_reveal_pending=""
	var node_focus:bool=_focus_id.begins_with("p/cluster/") or _focus_id.begins_with("p/pick/") or _focus_id.begins_with("p/expand/")
	var fsig:String=_focus_id if node_focus else ""
	var ssig:String="%d|%s"%[_sel,_sel_cluster]
	var focus_fresh:bool=fsig!=_focus_sig
	var sel_fresh:bool=ssig!=_sel_sig
	_focus_sig=fsig
	_sel_sig=ssig
	if focus_fresh and node_focus:_reveal_focus(w,bus)
	if sel_fresh:
		var selected_path:=_path_edges(w,bus,_sel)
		if selected_path.ok:
			var active:=_track_active
			_reveal_uid(w,bus,selected_path.source,tracks)
			_track_active=active
	if sel_fresh and not node_focus:
		if _sel!=0:_reveal_uid(w,bus,_sel,tracks)
		elif _sel_cluster!="":_reveal_key(w,bus,_sel_cluster,tracks)
	_seat_rects={}
	var xs_cache:={"supply":_track_x("supply",area.position.x),"j":_track_x("j",area.position.x),"load":_track_x("load",area.position.x)}
	for t in ["supply","j","load"]:
		var xs:Array=xs_cache[t]
		var pg:Array=_track_pages[t][int(_tp[t])]
		for i in pg.size():
			var item:Dictionary=pg[i]
			var y:=area.position.y+i*90.
			if item.t=="head":
				var g:Dictionary=item.g
				var key:String=str(g.key)
				var ew:float=0.
				if g.ids.size()>1:ew=228. if t=="supply" else (264. if t=="load" else 120.)
				var hw:float=float(xs[1])-(ew+12. if ew>0. else 0.)
				_seat_rects["c:"+key]=Rect2(float(xs[0]),y,hw,78.)
				if ew>0.:_seat_rects["e:"+key]=Rect2(float(xs[0])+hw+12.,y,ew,78.)
			else:
				_seat_rects["m:"+str(int(item.uid))]=Rect2(float(xs[0]),y,float(xs[1]),78.)
	# In route view only the numbered dispatch chain represents a flow.
	# Wires between collapsed rows would cross unrelated machines.
	var path:=_path_edges(w,bus,_sel)
	var has_path:bool=path.get("ok",false) and _sel!=0
	var vis_links:=0
	var all_links:=0
	for line in w.net.links.values():
		if has_path:break
		if line.kind!="power" or not line.enabled:continue
		if line.a not in bus.members or line.b not in bus.members:continue
		all_links+=1
		var ra:=_seat_for(w,bus,line.a)
		var rb:=_seat_for(w,bus,line.b)
		if ra.size==Vector2.ZERO or rb.size==Vector2.ZERO:continue
		if ra.position==rb.position:continue
		vis_links+=1
		var leftr:Rect2=ra if ra.position.x<=rb.position.x else rb
		var rightr:Rect2=rb if ra.position.x<=rb.position.x else ra
		var pa:=Vector2(leftr.end.x,leftr.get_center().y)
		var pb:=Vector2(rightr.position.x,rightr.get_center().y)
		var is_sel:bool=_sel_cluster!="" and (_node_key(w,bus,line.a)==_sel_cluster or _node_key(w,bus,line.b)==_sel_cluster)
		var col:=Color(EDGE,.55)
		var width:=2.
		if is_sel:col=ORANGE;width=4.
		_wire(b,pa,pb,col,width,area)
	# seats
	for t in ["supply","j","load"]:
		var pg:Array=_track_pages[t][int(_tp[t])]
		for i in pg.size():
			var item:Dictionary=pg[i]
			if item.t=="head":
				var g:Dictionary=item.g
				var key:String=str(g.key)
				var hrect:Rect2=_seat_rects["c:"+key]
				var source:bool=has_path and path.source in g.ids
				var consumer:bool=has_path and _sel in g.ids
				var selected:bool=source or consumer or _sel_cluster==key or (_sel!=0 and _sel in g.ids and g.ids.size()==1)
				var focus_here:bool=_focus_id==("p/cluster/"+key)
				b.area(hrect,"p/cluster/"+key)
				_rects["p/cluster/"+key]=hrect
				_seat_box(b,hrect,selected,focus_here,b.hovered==("p/cluster/"+key))
				var nm:=_cluster_label(w,g)
				D.fit(b,Vector2(hrect.position.x+14.,hrect.position.y+29.),nm,24,hrect.size.x-24.,CERAMIC,b.strong,0.,20.)
				var agg:=_cluster_agg(w,bus,g)
				var agg_col:=SECOND
				if source or consumer:
					agg=("Source %03d"%path.source if source else "Load %03d"%_sel)+"   ·   "+agg
					agg_col=SELECTED
				elif _sel!=0 and _sel in g.ids and g.ids.size()>1 and not _expanded.get(key,false):
					agg=agg+"  ·  > %03d  %s"%[_sel,_kind_name(w,w.net.machines[_sel].kind)]
					agg_col=SELECTED
				D.fit(b,Vector2(hrect.position.x+14.,hrect.position.y+61.),agg,21,hrect.size.x-24.,agg_col, null,0.,18.)
				if g.ids.size()>1 and _seat_rects.has("e:"+key):
					var er:Rect2=_seat_rects["e:"+key]
					var efocus:bool=_focus_id==("p/expand/"+key)
					b.area(er,"p/expand/"+key)
					_rects["p/expand/"+key]=er
					_seat_box(b,er,false,efocus,b.hovered==("p/expand/"+key))
					D.fit(b,er.get_center(),("Collapse" if _expanded.get(key,false) else "Expand %d"%g.ids.size()),24,er.size.x-24.,TEXT,b.strong,.5,20.)
			else:
				var uid:int=int(item.uid)
				var rr:Rect2=_seat_rects["m:"+str(uid)]
				var m:Dictionary=w.net.machines[uid]
				var fh2:bool=_focus_id==("p/pick/"+str(uid))
				var sl:bool=_sel==uid or has_path and path.source==uid
				b.area(rr,"p/pick/"+str(uid))
				_rects["p/pick/"+str(uid)]=rr
				_seat_box(b,rr,sl,fh2,b.hovered==("p/pick/"+str(uid)))
				var kw:float=m.kw if m.powered or m.generation<=0. else 0.
				D.fit(b,Vector2(rr.position.x+14.,rr.position.y+29.),"%03d  %s"%[uid,_kind_name(w,m.kind)],24,rr.size.x-24.,TEXT,b.strong,0.,20.)
				D.fit(b,Vector2(rr.position.x+14.,rr.position.y+61.),"%.2f kW  ·  %s"%[kw,("Running" if m.running else str(m.status))],21,rr.size.x-24.,SECOND, null,0.,18.)
	_links_note="%d of %d member links"%[vis_links,all_links] if all_links>0 else ""
	if has_path:_links_note="%d line%s in route"%[path.edges.size(),"" if path.edges.size()==1 else "s"]

func _seat_box(b,box:Rect2,selected:bool,focused:bool,hot:bool)->void:
	b.draw_rect(box,DEEP)
	if selected:b.draw_rect(box,Color(SELECTED,.16))
	b.draw_rect(box,SELECTED if selected else (FOCUS if focused else (Color(EDGE,.9) if hot else Color(EDGE,.7))),false,2.5 if (focused or selected) else 1.3)

func _seat_for(w:Node,bus:Dictionary,uid:int)->Rect2:
	if _seat_rects.has("m:"+str(uid)):return _seat_rects["m:"+str(uid)]
	var key:=_node_key(w,bus,uid)
	if _seat_rects.has("c:"+key):return _seat_rects["c:"+key]
	return Rect2()

func _wire(b,pa:Vector2,pb:Vector2,col:Color,width:float,area:Rect2)->void:
	var mid:float=(pa.x+pb.x)*.5
	mid=clampf(mid,area.position.x+8.,area.end.x-8.)
	b.line(pa,Vector2(mid,pa.y),col,width)
	b.line(Vector2(mid,pa.y),Vector2(mid,pb.y),col,width)
	b.line(Vector2(mid,pb.y),pb,col,width)

func _finish_stops(b,w:Node,bus:Dictionary,pre:Array,post:Array,include_nodes:=true)->void:
	var stops:Array=[]
	stops.append_array(pre)
	if include_nodes:
		var tracks:=_tracks(w,bus)
		for t in ["supply","j","load"]:
			for g in tracks[t]:
				if g.ids.size()>1:
					stops.append("p/cluster/"+str(g.key))
					stops.append("p/expand/"+str(g.key))
					if _expanded.get(g.key,false):
						for uid in g.ids:stops.append("p/pick/"+str(int(uid)))
				else:
					stops.append("p/cluster/"+str(g.key))
	stops.append_array(post)
	var want:=_focus_id
	_stops=stops
	var idx:=_stops.find(want)
	if idx>=0:_focus=idx
	else:_focus=clampi(_focus,0,maxi(0,_stops.size()-1))
	_focus_id=str(_stops[_focus]) if not _stops.is_empty() else ""
	if include_nodes and _focus_id!="":
		_reveal_focus(w,bus)
		# A paged track must not hide the ring: if the focused node is on another
		# page, move focus to the first visible node stop (never fire it).
		if _focus_id.begins_with("p/cluster/") or _focus_id.begins_with("p/expand/") or _focus_id.begins_with("p/pick/"):
			var vis_nodes:Array=[]
			for t in ["supply","j","load"]:
				var pg2:Array=_track_pages.get(t,[[]])[clampi(int(_tp.get(t,0)),0,_track_pages.get(t,[[]]).size()-1)]
				for it in pg2:
					if it.t=="head":
						var ky:String=str(it.g.key)
						vis_nodes.append("p/cluster/"+ky)
						if it.g.ids.size()>1:vis_nodes.append("p/expand/"+ky)
					else:vis_nodes.append("p/pick/"+str(int(it.uid)))
			if not vis_nodes.has(_focus_id) and not vis_nodes.is_empty():
				_focus_id=str(vis_nodes[0])
				var ni:=_stops.find(_focus_id)
				if ni>=0:_focus=ni
	_draw_focus(b)

func _draw_focus(b)->void:
	if _focus_id=="" or not _rects.has(_focus_id):return
	var box:Rect2=_rects[_focus_id]
	b.draw_rect(box.grow(3.),Color("0b1316"),false,3.)
	b.draw_rect(box.grow(1.5),FOCUS,false,2.)
	var key:String="A" if b.inputs.pad else "Enter"
	var verbs:= {"p/change":"Change grid","p/terminals":"Open terminal list","p/table":"Open timeline table","back":"Back","p/cursor":"Step forecast","p/sw/0":"Show network","p/sw/1":"Show timeline"}
	var verb:String=str(verbs.get(_focus_id,""))
	if _focus_id.begins_with("p/cluster/") or _focus_id.begins_with("p/pick/"):verb="Select   ·   ← → Page"
	if _focus_id.begins_with("p/expand/"):verb="Collapse" if _expanded.get(_focus_id.substr(9),false) else "Expand"
	if verb!="":
		var hint:="← →  "+verb if _focus_id=="p/cursor" else "%s  %s"%[key,verb]
		if _compact:
			D.fit(b,Vector2(30.,132.),"%s  Focus  ·  %s"%["D-pad" if b.inputs.pad else "Arrows",hint],28,1500.,SECOND,null,0.,22.)
		else:
			D.fit(b,Vector2(b.span.x*.026+4.,b.span.y-b.span.x*.026*.62-4.),"%s  Focus  ·  %s"%["D-pad" if b.inputs.pad else "Arrows",hint],18,600.,SECOND,null,0.,15)

func _header_static(b,left:float,right:float,y:float,title:String)->void:
	b.copy(Vector2(left,y+10.),"POWER FORECAST",14,SECOND,b.strong)
	D.fit(b,Vector2(left,y+44.),title,36,right-left-120.,CERAMIC,D.TITLE)
	var back:=Rect2(right-112.,y+6.,112.,40.)
	b.area(back,"back")
	_rects["back"]=back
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
	for uid in bus.get("members",[]):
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
	if group.ids.size()<=1:return "%03d  %s"%[int(group.ids[0]),name]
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

func _selected_terminal(w:Node,rec:Dictionary)->String:
	var m:Dictionary=w.net.machines[_sel]
	var role:=_node_for(w,rec.bus,_sel)
	var state:="No live feed"
	match role:
		"src":state="Generating %.2f kW"%m.generation if m.generation>.001 else "No generation"
		"bank":state="Stored %.2f kWh"%m.charge
		_:
			if role.begins_with("j"):state="Junction" if m.enabled else "Breaker open"
			elif rec.local.get("charge",0.)>.001:state="Cabin reserve"
			elif _sel in rec.bus.standby:state="Automatic pause"
	return "%03d  %s   ·   %s"%[_sel,_kind_name(w,m.kind),state]

func _path_edges(w:Node,bus:Dictionary,sel:int)->Dictionary:
	# The route(s) grid dispatch actually used for this terminal on the last
	# evaluation; never a graph-connectivity guess.
	var result:= {"ok":false,"node":"","edges":{},"source":0,"flow":0.,"total":0.,"routes":0}
	if sel==0 or sel not in bus.members:return result
	result.node=_node_key(w,bus,sel)
	var grid=w.net.grid
	if not grid.has_method("dispatch"):return result
	var d:Dictionary=grid.dispatch(sel)
	if d.is_empty() or float(d.get("flow",0.))<=.00001:return result
	# Grid stores feeder links from the load back to its source. Validate
	# every edge against the current bus before drawing the ordered line.
	var chain:Array[int]=[sel]
	var edges:={}
	for eid in d.edges:
		var link:Dictionary=w.net.links.get(eid,{})
		if not _line_live(w,link) or link.a not in bus.members or link.b not in bus.members:return result
		var cursor:int=chain.back()
		if cursor!=link.a and cursor!=link.b:return result
		chain.append(link.b if cursor==link.a else link.a)
		edges[int(eid)]=true
	if edges.is_empty() or chain.back()!=d.source or d.source not in bus.members:return result
	chain.reverse()
	result.ok=true
	result.edges=edges
	result.chain=chain
	result.source=int(d.source)
	result.flow=float(d.flow)
	result.total=float(d.get("total",d.flow))
	result.routes=int(d.get("routes",1))
	return result

# ---------- timeline ----------
func _samples_count(s:Dictionary)->int:
	return s.generation.size()

func _timeline(b,w:Node,area:Rect2,rec:Dictionary)->float:
	var s:Dictionary=rec.s
	var n:=_samples_count(s)
	if n<2:return area.position.y+area.size.y
	# Legends and time stamps have dedicated rows. A 540-line window
	# still has room for a 13 px legend and an unobscured trace.
	var plot:=Rect2(area.position.x+170.,area.position.y+55.,area.size.x-182.,area.size.y-133.)
	_plot=plot
	_rects["p/cursor"]=plot
	var peak:=maxf(2.,ceilf(s.peak*1.12))
	var origin:=plot.position
	var dx:=plot.size.x/float(n-1)
	var dy:=plot.size.y/peak
	var y:=area.position.y+13.
	var keys:=[["Generation",RUN],["Gross demand",GOLD],["Shade",SECOND],["Solar event",Color("ffba76")],["Shortfall",FAULT]]
	var key_x:=area.position.x
	for i in keys.size():
		var key:Array=keys[i]
		var ink:Color=key[1]
		var a:=Vector2(key_x,y)
		if i==0:
			b.line(a,a+Vector2.RIGHT*38.,ink,3.)
			b.draw_circle(a+Vector2.RIGHT*19.,5.,ink)
		elif i==1:
			b.draw_dashed_line(a,a+Vector2.RIGHT*38.,ink,3.,7.)
			b.draw_rect(Rect2(key_x+14.,y-5.,10.,10.),ink)
		elif i==2:
			for row in [-1,0,1]:b.line(a+Vector2(0,row*7),a+Vector2(34,row*7),ink,2.)
		elif i==3:b.draw_rect(Rect2(key_x+7.,y-10.,21.,20.),ink)
		else:
			for tick in 3:b.line(a+Vector2(tick*10.,8.),a+Vector2(tick*10.+10.,-8.),ink,3.)
		b.copy(a+Vector2.RIGHT*51.,key[0],26,ink,b.strong)
		key_x+=102.+b.measure(key[0],26,b.strong)
	D.fit(b,Vector2(area.end.x-8.,y),"Forecast · steady demand",26,area.end.x-key_x-8.,SECOND,b.strong,1.,24)
	# bands: storm, shade, deficit
	var gmax:=0.
	for v in s.generation:gmax=maxf(gmax,float(v))
	var sh:=gmax*.95
	for i in range(n-1):
		var x:=origin.x+i*dx
		var col:=Rect2(x,origin.y,dx+0.5,plot.size.y)
		if s.storm.size()>i and s.storm[i]:
			b.draw_rect(col,Color("eb995e55"))
			if i>0 and not s.storm[i-1]:
				b.line(Vector2(x,origin.y),Vector2(x,plot.end.y),Color("d79356"),1.6)
			if i+1<n and not s.storm[i+1]:
				b.line(Vector2(x+dx,origin.y),Vector2(x+dx,plot.end.y),Color("d79356"),1.6)
		if s.deficit.size()>i and s.deficit[i]:
			# red diagonal hatch
			var yy:=origin.y
			while yy<plot.end.y:
				b.line(Vector2(x,yy),Vector2(x+dx,minf(plot.end.y,yy+dx)),Color("e15d5499"),1.5)
				yy+=9.
			b.draw_rect(col,Color("e15d5422"))
			if i>0 and not s.deficit[i-1]:
				b.line(Vector2(x,origin.y),Vector2(x,plot.end.y),FAULT,1.8)
		elif s.generation.size()>i and float(s.generation[i])<sh and s.deficit.size()>i and s.deficit[i]==0 and s.reserve[i]>.0001:
			# neutral stipple shade while demand is still served
			var sy:=origin.y
			while sy<plot.end.y:
				b.draw_rect(Rect2(x,sy,dx,1.),Color("8fa4ad65"))
				sy+=6.
	# axes
	for gi in 3:
		var gy:=plot.end.y-plot.size.y*.5*gi
		b.draw_rect(Rect2(origin.x,gy,plot.size.x,1.),Color("4b697c66"))
		D.fit(b,Vector2(origin.x-10.,gy),"%.1f kW"%(peak*.5*gi),25,153.,SECOND,null,1.,22.)
	# x gridlines now; labels are drawn after traces with backing seats so a
	# low line or the cursor cannot overpaint them.
	for i in 5:
		var x:=origin.x+plot.size.x*.25*i
		b.draw_rect(Rect2(x,origin.y,1.,plot.size.y),Color("40606d44"))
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
	# x labels over the traces, each on its own dark seat
	for i in 5:
		var lx:=origin.x+plot.size.x*.25*i
		var sec:=int(s.span*i/4)
		var lcap:="Now" if i==0 else _time(sec)
		var align:=0. if i==0 else 1. if i==4 else .5
		D.fit(b,Vector2(lx,plot.end.y+20.),lcap,25,158.,SECOND,null,align,22)
	var strip:=Rect2(plot.position.x,plot.end.y+41.,plot.size.x,52.)
	_strip=strip
	_plot=Rect2(plot.position.x,plot.position.y,plot.size.x,strip.end.y-plot.position.y)
	_rects["p/cursor"]=_plot
	b.area(Rect2(plot.position.x,plot.position.y,plot.size.x,strip.end.y-plot.position.y),"p/plot")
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
		b.copy(Vector2(area.position.x+2.,strip.position.y+24.),"Reserve",25,SECOND)
		b.draw_rect(Rect2(strip.end.x-196.,strip.position.y+8.,192.,36.),Color("10181cdd"))
		D.fit(b,Vector2(strip.end.x-10.,strip.position.y+26.),"%.1f kWh"%s.capacity,25,180.,SECOND,null,1.,21)
	else:
		b.copy(Vector2(area.position.x,strip.position.y+23.),"No storage",25,SECOND)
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
	var prefix:=_sample_time(ci) if ci==0 else "Forecast "+_sample_time(ci)
	var gross:float=s.demand[ci]
	var loss:float=float(s.losses[ci]) if s.has("losses") else rec.bus.loss
	var net:float=gross-loss
	var served:float=float(s.served[ci]) if s.has("served") else maxf(0.,gross-loss)
	var line1:String="%s  ·  Generated %.2f kW  ·  Gross demand %.2f kW"%[prefix,s.generation[ci],gross]
	var line2:String="Net %.2f kW  ·  Line loss %.2f kW  ·  Served %.2f kW  ·  Reserve %.2f / %.2f kWh"%[net,loss,served,s.reserve[ci],s.capacity]
	var wide:bool=area.size.y>=60.
	b.draw_rect(Rect2(area.position.x,area.position.y,area.size.x,area.size.y if wide else 36.),DEEP)
	if wide:
		if ci==0:
			line1="Now   ·   Net demand %.2f kW   ·   Line loss %.2f kW"%[net,loss]
			line2="Reserve %.2f / %.2f kWh   ·   "%[s.reserve[0],s.capacity]+_reserve_phrase(w,rec)
		D.fit(b,Vector2(area.position.x+12.,area.position.y+22.),line1,27,area.size.x-330.,TEXT,b.strong,0.,22.)
		D.fit(b,Vector2(area.position.x+12.,area.position.y+50.),line2,21,area.size.x-330.,SECOND, null,0.,18.)
		var pw:=Rect2(area.end.x-144.,area.position.y,66.,66.)
		var nw:=Rect2(area.end.x-66.,area.position.y,66.,66.)
		for pair in [[pw,"p/prev","◀"], [nw,"p/next","▶"]]:
			var box:Rect2=pair[0]
			b.area(box,pair[1])
			b.draw_rect(box,LIFTED if b.hovered==pair[1] else PANEL)
			b.draw_rect(box,Color(EDGE,.9),false,1.2)
			D.fit(b,box.get_center(),pair[2],30,56.,SECOND,b.strong,.5,20.)
		return
	D.fit(b,Vector2(area.position.x+10.,area.position.y+18.),line1+"  ·  Net %.2f kW  ·  Loss %.2f kW  ·  Served %.2f kW  ·  Res %.2f kWh"%[net,loss,served,s.reserve[ci]],15,area.size.x-150.,TEXT,b.strong,0.,12)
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
	var s2:Dictionary=rec.get("s",{})
	if not s2.is_empty():
		var diag:Dictionary=s2.get("diagnosis",{})
		var extra:String="Served %.2f kW  ·  Bank draw %.2f / %.2f kW  ·  Headroom %+.2f kW"%[rec.bus.served,diag.get("draw",0.),diag.get("rating",0.),diag.get("margin",0.)]
		hint=extra+("  ·  "+hint if hint!="" else "")
	D.rule(b,Vector2(left,y),right-left,EDGE,1.2)
	D.fit(b,Vector2(left,y+22.),line,21,right-left,ink,b.strong,0.,15)
	if hint!="":
		D.fit(b,Vector2(left,y+48.),hint,18,right-left,SECOND, null,0.,14)

# ---------- subpages (terminals / timeline table / change grid) ----------
func populate_table(b)->void:
	var w:Node=b.w
	var first_open:=not is_same(b.context,_table_context)
	if first_open:_table_context=b.context
	var table:String=b.context.get("table","")
	if table=="grids":
		_populate_grids(b,first_open)
		return
	var rec:Dictionary=_record(b)
	if table=="timeline":
		var scope:Array=[] if rec.is_empty() else [_circuit_epoch,rec.horizon]
		if first_open:_timeline_scope=scope
		if scope.is_empty() or scope!=_timeline_scope:
			b.heading("Timeline table","Forecast unavailable",[],false)
			b.row("back","Review the grid again","Circuit changed","Return to the grid and reopen the timeline table for current readings.","Back")
			return
	if rec.is_empty():
		b.heading("Terminals","Forecast unavailable",[],false)
		b.row("back","Waiting for grid dispatch","Terminals unavailable","Return to the grid to review the selected circuit.","Back")
		return
	var bus:Dictionary=rec.bus
	var s:Dictionary=rec.s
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
			if first_open and uid==_sel:b.selected=b.rows.size()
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
				detail="Load\nPriority %d\nRequested %.2f kW\nServed %.2f kW\nState %s"%[m.priority,m.kw,m.get("served_last",0.),state]
				if m.get("hold_reason","")!="":
					detail+="\nAutomatic pause · "+str(m.hold_reason).capitalize()+" · Service → Automatic loads"
				reading="%.2f kW"%m.kw
			b.row(str(uid),name,state,detail,"Select","",reading,TEXT,{"idx":uid})
		if shown.is_empty():
			b.row("clear","No matching terminals","Clear filters","No member of this grid matches the selected filter.","Clear filters")
		return
	if table=="timeline":
		var n:=_samples_count(s)
		_cursor=clampi(_cursor,0,maxi(0,n-1))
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
			if first_open and i==_cursor:b.selected=b.rows.size()
			var gross:float=s.demand[i]
			var loss_i:float=float(s.losses[i]) if s.has("losses") else rec.bus.loss
			var served:float=float(s.served[i]) if s.has("served") else maxf(0.,gross-loss_i)
			var shortfall:bool=not bus.shed.is_empty() if i==0 else s.deficit[i]==1
			var state_short:="Shortfall" if shortfall else "Storm" if (s.storm.size()>i and s.storm[i]==1) else "Shade" if shade_t[i] else "Stable"
			var state_long:="Shortfall: demand exceeds generation and storage" if state_short=="Shortfall" else "Storm: solar output is reduced" if state_short=="Storm" else "Shade: generation is below the unobstructed peak while demand is served" if state_short=="Shade" else "Demand met from generation and storage"
			var time:=_sample_time(i)
			var name:String="%s   ·   Served %.2f kW"%[time,served]
			var load_note:="Gen %.2f kW   ·   Gross %.2f kW"%[s.generation[i],gross]
			var detail:String="Generated %.2f kW · Gross demand %.2f kW\nLine loss %.2f kW · Net demand %.2f kW\nServed %.2f kW · Reserve %.2f / %.2f kWh\n%s"%[s.generation[i],gross,loss_i,gross-loss_i,served,s.reserve[i],s.capacity,state_long]
			if i==_cursor:detail+="\nThis sample is on the cursor."
			b.row("forecast_sample/"+str(i),name,load_note,detail,("Move cursor" if i!=_cursor else "Cursor here"),"",state_short,TEXT,{"idx":i})
		if n<2:
			b.row("none","No readings for this horizon","Back","No samples were recorded for this horizon.","Back")
		return

func _populate_grids(b,first_open:bool)->void:
	var w:Node=b.w
	var tab:int=b.history.back()[2] if not b.history.is_empty() else 0
	var horizon:=360 if tab==0 else 2160
	b.heading("Change grid","Electrical islands",[],false)
	_grid_choices.clear()
	var nearest_sites:Array=[]
	for bus in w.net.grid.networks.values():
		if not bus.has("generation"):continue
		var nearest:=INF
		var site:=0
		for uid in bus.members:
			if uid not in w.works.sites or uid not in w.net.machines:continue
			var dist:float=w.actor.position.distance_to(w.works.sites[uid].pos)
			if dist<nearest:
				nearest=dist
				site=uid
		if site!=0:nearest_sites.append({"site":site,"near":nearest,"bus":bus})
	nearest_sites.sort_custom(func(a,c):return a.near<c.near)
	for entry in nearest_sites:
		var bus:Dictionary=entry.bus
		var anchor:int=entry.site
		var circuit:=_circuit_key(w,bus)
		if circuit.is_empty():continue
		var local:=_local(w,anchor,bus)
		var sample:Dictionary=Outlook.sample(w.net,anchor,w.sunlight,horizon,local)
		if sample.is_empty():continue
		var phrase:=_reserve_phrase(w,{"bus":bus,"s":sample})
		var name:=_kind_name(w,w.works.sites[anchor].kind)
		var label:="Grid %03d · %s"%[bus.id,name]
		var note:="Generated %.2f kW · Net %.2f kW · %s"%[bus.generation,bus.request,phrase]
		var details:="Grid %03d · %s, %.0f m away\nGenerated %.2f kW · Gross demand %.2f kW\nNet demand %.2f kW · Line loss %.2f kW\n%s"%[bus.id,name,entry.near,bus.generation,bus.request+bus.loss,bus.request,bus.loss,phrase]
		if first_open and _anchor in bus.members:b.selected=b.rows.size()
		b.row(str(anchor),label,note,details,"Select","","%.0f m"%entry.near,TEXT,{"idx":anchor})
		_grid_choices[anchor]=circuit

func invoke_table(b,id:String,aux:bool)->void:
	var table:String=b.context.get("table","")
	if id=="back":
		b.back()
		return
	if table=="terminals":
		if id=="clear":
			b.tab=0
			b.change_tab(0)
			b.rebuild()
			return
		var uid:=int(id)
		var live_bus:Dictionary=_record(b).get("bus",{})
		if uid in live_bus.get("members",[]):
			_sel=uid
			_sel_cluster=""
			_sel_sig=""
			b.back()
			activate_uid(b.w,live_bus,uid)
			var key:=_node_key(b.w,live_bus,uid)
			_focus_id="p/cluster/"+key
			if _compact:
				_switch=0
				var groups:Array=_tracks(b.w,live_bus).get(_track_active,[])
				for i in groups.size():
					var g:Dictionary=groups[i]
					if g.key!=key:continue
					_expanded.clear()
					_cp_tp[_track_active]=i
					if g.ids.size()>1:
						_expanded[key]=true
						_child_ix[_track_active]=g.ids.find(uid)
						_focus_id="p/pick/"+str(uid)
					break
			elif _expanded.get(key,false):
				_focus_id="p/pick/"+str(uid)
		else:b.tip("Terminal left the selected grid")
		return
	if table=="timeline":
		if id=="none":
			b.back()
			return
		if not id.begins_with("forecast_sample/"):return
		var sample_id:=id.trim_prefix("forecast_sample/")
		if not sample_id.is_valid_int():return
		var idx:=int(sample_id)
		var rec:=_record(b)
		if rec.is_empty() or _timeline_scope!=[_circuit_epoch,rec.horizon]:
			b.rebuild()
			return
		if idx<0 or idx>=_samples_count(rec.s):return
		_cursor=idx
		b.back()
		return
	if table=="grids":
		var anchor:=int(id)
		var circuit:=_circuit_key(b.w,_live_bus(b.w,anchor))
		if circuit.is_empty() or circuit!=_grid_choices.get(anchor,{}):
			b.tip("Grid changed. Choose it again.")
			b.rebuild()
			return
		b.back()
		if b.page=="grid" and circuit!=_circuit:
			b._grid_drag=false
			_select_grid(anchor)
			_sync_grid_row(b,_live_bus(b.w,anchor))

func set_cursor_at(point:Vector2)->void:
	var n:int=0
	if not _series.is_empty():n=_series.generation.size()
	if n<2 or _plot.size.x<=0.:return
	var f:=clampf((point.x-_plot.position.x)/_plot.size.x,0.,1.)
	_cursor=clampi(roundi(f*(n-1)),0,n-1)


func toggle_expand(w:Node,bus:Dictionary,key:String)->void:
	if bus.is_empty() or _clusters(w,bus).get(key,{}).get("ids",[]).size()<2:return
	if _expanded.get(key,false):
		_expanded[key]=false
		activate_key(w,bus,key)
		_focus_id="p/cluster/"+key
		if _compact:
			var pages:=_cp_pages(_track_active,_tracks(w,bus))
			for i in pages.size():
				if str(pages[i].g.key)==key:
					_cp_tp[_track_active]=i
					break
		return
	var tracks:=_tracks(w,bus)
	for t in ["supply","j","load"]:
		var hit:=false
		for g in tracks[t]:
			if str(g.key)==key:hit=true;break
		if hit:
			for g in tracks[t]:
				if str(g.key)!=key and _expanded.has(str(g.key)):_expanded[str(g.key)]=false
			_track_active=t
			break
	_expanded[key]=true
	_reveal_pending=key
	# Compact: open the branch child on member one.
	var tracks2:=_tracks(w,bus)
	for t2 in ["supply","j","load"]:
		for g in tracks2[t2]:
			if str(g.key)==key:
				_child_ix[t2]=0
				if _compact and not g.ids.is_empty():_focus_id="p/pick/"+str(g.ids[0])
				break

func page_track(t:String,step:int)->void:
	var pages:Array=_track_pages.get(t,[[]])
	if pages.is_empty():return
	_track_active=t
	var oldp:int=int(_tp.get(t,0))
	_tp[t]=clampi(oldp+step,0,pages.size()-1)
	if int(_tp[t])==oldp:return
	# Keep the ring on a seat that is actually painted on the new page, so a
	# following reveal cannot snap the track back to the old member.
	if _focus_id.begins_with("p/cluster/") or _focus_id.begins_with("p/expand/") or _focus_id.begins_with("p/pick/"):
		var first:=""
		for it in pages[int(_tp[t])]:
			first=("p/cluster/"+str(it.g.key)) if it.t=="head" else ("p/pick/"+str(int(it.uid)))
			break
		if first!="":
			_focus_id=first
			var ix:=_stops.find(first)
			if ix>=0:_focus=ix


func activate_key(w:Node,bus:Dictionary,key:String)->void:
	var tracks:=_tracks(w,bus)
	for t in ["supply","j","load"]:
		for g in tracks.get(t,[]):
			if str(g.key)==key:
				_track_active=t
				return

func activate_uid(w:Node,bus:Dictionary,uid:int)->void:
	if uid not in bus.members:
		_sel=0
		return
	var key:=_node_key(w,bus,uid)
	activate_key(w,bus,key)
