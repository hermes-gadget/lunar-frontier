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
	var anchor:=0
	if b.page=="grid" and not b.rows.is_empty():
		anchor=int(b.rows[clampi(b.selected,0,b.rows.size()-1)].id)
	else:
		anchor=_anchor
	if anchor<=0 or not w.net.machines.has(anchor):
		# A stale grid row falls back to any member of the live networks.
		anchor=0
		for grid in w.net.grid.networks.values():
			if not grid.members.is_empty():
				anchor=int(grid.members[0])
				break
		if anchor==0:return {}
	_anchor=anchor
	var m:Dictionary=w.net.machines.get(anchor,{})
	if m.is_empty():return {}
	var bus:Dictionary=w.net.grid.networks.get(m.bus,{})
	if bus.is_empty() or not bus.has("request"):return {}
	var horizon:=_horizon(b)
	var tick:=floori(w.net.clock*2.)
	var local:=_local(w,anchor,bus)
	var sig:=[anchor,bus.id,w.net.revision,w.geo.revision,tick,horizon,bus.request,bus.shed.duplicate(),bus.standby.duplicate(),bus.discharge,local]
	if sig!=_sig or _series.is_empty():
		var s:Dictionary=Outlook.sample(w.net,anchor,w.sunlight,horizon,local)
		if s.is_empty():return {}
		s.diagnosis=w.net.grid.recovery(w.net,bus,w.pilot.cargo.get("cell",0))
		_series=s
		_sig=sig
	_cursor=clampi(_cursor,0,_series.generation.size()-1)
	return {"bus":bus,"s":_series,"local":local,"anchor":anchor,"tick":tick}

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
	if bus.request<=.001 and bus.generation<=.001:return "Idle"
	if not bus.shed.is_empty():return "Outage" if bus.served<=.001 else "Loads shed"
	var draw:float=float(rec.s.diagnosis.get("draw",0.)) if rec.s.has("diagnosis") else 0.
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
	var n:int=s.generation.size()
	if s.shortfall>=0:
		var t0:float=s.shortfall*SLOT
		var t1:float=(s.recovery*SLOT) if s.recovery>=0 else float(s.span)
		var hint:String=""
		for i in range(s.shortfall,s.reserve.size()):
			if s.reserve[i]<=.0001:
				hint="Reserve empty at "+_time(i*SLOT)
				break
		if s.recovery>=0:hint+=("  ·  " if hint!="" else "")+"Demand met from "+_time(t1)
		return ["Shortfall from %s to %s"%[_time(t0),_time(t1)],hint,CAUTION]
	var installed:=_installed(w,bus)
	var gross:float=s.demand[0]
	var sky:String=w.daylight.explain(w,rec.anchor)
	if sky.begins_with("Ridge shadow"):
		var f:Dictionary=w.daylight.forecast(w,rec.anchor)
		var ret:String=w.daylight.time_text(f.get("stable",-1.)) if not f.is_empty() else "soon"
		return ["Temporary shade · Sun returns in "+ret,"",BLUE]
	if installed>0. and installed<gross:
		return ["Installed generation below demand","",CAUTION]
	if s.capacity>0. and s.reserve[0]<=.0001 and gross>.001:
		return ["Reserve empty",str(d.action),FAULT]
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
			if _switch==i:
				b.draw_rect(box,LIFTED)
				b.draw_rect(Rect2(box.position.x,box.end.y-4.,sp,4.),ORANGE)
			D.fit(b,box.get_center(),["Network","Timeline"][i],20,sp-16.,CERAMIC if _switch==i else SECOND,b.strong,.5)
		y+=44.
		remaining=span.y-y-mrg*.6-8.
		if _switch==0:
			_topology(b,w,Rect2(left,y,right-left,remaining*.86),bus,rec)
			_status_block(b,w,left,right,span.y-mrg*.6-46.,rec)
		else:
			var split:=remaining*.52
			var py:=_timeline(b,w,Rect2(left,y,right-left,split),rec)
			py=_storage(b,w,Rect2(left,py,right-left,minf(64.,remaining*.14)),rec)
			_cursor_line(b,w,Rect2(left,py,right-left,54.),rec)
			_status_block(b,w,left,right,span.y-mrg*.6-42.,rec)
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
	if group.role=="j":return "%03d  %s"%[int(group.ids[0]),name]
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
	# Breadth-first live path from a source/storage member to the selected terminal.
	var result:={}
	if sel==0 or not w.net.machines.has(sel):return result
	var target_node:=_node_key(w,bus,sel)
	var parents:={sel:0}
	var queue:=[sel]
	var found:=0
	# Walk towards the supply side using enabled power links among members.
	while not queue.is_empty():
		var uid:int=queue.pop_front()
		if uid in bus.sources or uid in bus.cells or uid in bus.stores:
			found=uid
			break
		for line in w.net.links.values():
			if line.kind!="power" or not line.enabled:continue
			var a:int=line.a
			var b2:int=line.b
			if a!=uid and b2!=uid:continue
			var other:int=b2 if a==uid else a
			if other not in bus.members or parents.has(other):continue
			parents[other]=uid
			queue.append(other)
	if found==0:return {"ok":false,"node":target_node}
	var cur:int=found
	var ids:=[found]
	while cur!=sel:
		var nxt:int=int(parents.get(cur,0))
		if nxt==0:break
		cur=nxt
		ids.append(cur)
	for i in range(ids.size()-1):
		result[[ids[i],ids[i+1]]]=true
		result[[ids[i+1],ids[i]]]=true
	result.ok=true
	result.source=found
	result.ids=ids
	result.node=target_node
	return result

func _topology(b,w:Node,area:Rect2,bus:Dictionary,rec:Dictionary)->void:
	b.draw_rect(area,PANEL)
	b.draw_rect(area,Color(EDGE,.6),false,1.2)
	var groups:=_clusters(w,bus)
	var keys:Array=groups.keys()
	keys.sort()
	var cols:={"src":0,"bank":0,"j":0,"load":0}
	var by_col:={}
	for key in keys:
		var g:Dictionary=groups[key]
		var col:String=str(g.role)
		if not by_col.has(col):by_col[col]=[]
		by_col[col].append(key)
	# Column order: supply (sources + banks), junctions, loads.
	var columns:=[["src","bank"],["j"],["load"]]
	# selection labels
	var sel_text:="Grid %03d  ·  %d terminals"%[bus.id,bus.members.size()]
	if _sel!=0 and w.net.machines.has(_sel):
		var sm:Dictionary=w.net.machines[_sel]
		sel_text+="   ·   Selected %03d %s"%[_sel,_kind_name(w,sm.kind)]
	elif _sel_cluster!="":
		sel_text+="   ·   Selected "+_sel_cluster.capitalize()
	b.copy(Vector2(area.position.x+10.,area.position.y+16.),sel_text,16,SECOND,b.strong)
	var path:=_path_edges(w,bus,_sel)
	if path.get("ok",false) and _sel!=0:
		var src_m:Dictionary=w.net.machines[path.source]
		var dst_m:Dictionary=w.net.machines[_sel]
		var flow:float=dst_m.kw if dst_m.powered else 0.
		var ptxt:String="Path %03d %s → %03d %s  ·  %.2f kW"%[path.source,_kind_name(w,src_m.kind),_sel,_kind_name(w,dst_m.kind),flow]
		b.copy(Vector2(area.position.x+10.,area.position.y+36.),ptxt,15,SELECTED)
	elif _sel!=0 and not path.get("ok",false):
		b.copy(Vector2(area.position.x+10.,area.position.y+36.),"No live path",15,FAULT)
	# node positions: three bands, each wrapped into as many sub-columns as fit
	var node_pos:= {}
	var node_rect:= {}
	var top:=area.position.y+52.
	var bottom:=area.end.y-10.
	var bands:=[[area.position.x+6.,area.position.x+area.size.x*.38],[area.position.x+area.size.x*.40,area.position.x+area.size.x*.62],[area.position.x+area.size.x*.64,area.end.x-6.]]
	for c in 3:
		var list:Array=[]
		for role in columns[c]:
			if by_col.has(role):list.append_array(by_col[role])
		list.sort_custom(func(a,c2):return str(groups[a].kind)<str(groups[c2].kind))
		if list.is_empty():continue
		var count:=list.size()
		var rows_max:=maxi(1,int((bottom-top)/46.))
		var sub:=ceili(float(count)/float(rows_max))
		var x0:float=bands[c][0]
		var x1:float=bands[c][1]
		var sub_w:float=(x1-x0)/float(sub)
		for i in count:
			var key:String=list[i]
			var g:Dictionary=groups[key]
			var subcol:=i/rows_max
			var row:=i%rows_max
			var rows_here:=mini(rows_max,count-subcol*rows_max)
			var x:float=x0+sub_w*subcol
			var ny:float=top+(bottom-top)*(float(row)+.5)/float(rows_here)
			node_pos[key]=Vector2(x+sub_w*.5,ny)
			var expand:bool=_expanded.get(key,false) and g.ids.size()>1
			var shown:int=g.ids.size() if expand else 0
			var h:float=40.+shown*22.
			node_rect[key]=Rect2(x+4.,ny-20.,minf(210.,sub_w-8.),h)
	# edges: every enabled power link whose ends are both members
	var edges:Array=[]
	for line in w.net.links.values():
		if line.kind!="power" or not line.enabled:continue
		if line.a not in bus.members or line.b not in bus.members:continue
		var ka:=_node_key(w,bus,line.a)
		var kb:=_node_key(w,bus,line.b)
		if ka==kb:continue
		if not node_pos.has(ka) or not node_pos.has(kb):continue
		edges.append([ka,kb,line])
	# dedupe cluster-to-cluster pairs, keep count
	var drawn:= {}
	for e in edges:
		var pair:Array=["%s|%s"%[e[0],e[1]],"%s|%s"%[e[1],e[0]]]
		if pair[1]<pair[0]:pair=[pair[1],pair[0]]
		var pk:String=pair[0]
		if drawn.has(pk):drawn[pk].n+=1
		else:drawn[pk]={"ka":e[0],"kb":e[1],"n":1,"line":e[2]}
	# path node keys
	var path_keys:={}
	if path.get("ok",false):
		var ids:Array=path.ids
		for i in ids.size():
			path_keys[_node_key(w,bus,int(ids[i]))]=true
	for pk in drawn:
		var d:Dictionary=drawn[pk]
		var pa:Vector2=node_pos[d.ka]
		var pb:Vector2=node_pos[d.kb]
		var on_path:bool=path.get("ok",false) and (path_keys.has(d.ka) and path_keys.has(d.kb))
		var is_sel:bool=_sel_cluster!="" and (d.ka==_sel_cluster or d.kb==_sel_cluster)
		if on_path:
			b.line(pa,pb,Color("0b1316"),6.)
			b.line(pa,pb,SELECTED,4.)
		elif is_sel:
			b.line(pa,pb,Color("0b1316"),5.)
			b.line(pa,pb,ORANGE,3.)
		else:
			var col:=Color(EDGE,.95) if path.get("ok",false)==false else Color(EDGE,.55)
			b.line(pa,pb,col,2.)
		# flow once on the selected path edge
		if on_path:
			var mid:Vector2=(pa+pb)*.5
			var flowl:=0.
			if _sel!=0:
				var dm:Dictionary=w.net.machines.get(_sel,{})
				flowl=dm.kw if dm.powered else 0.
			if flowl>0.:
				b.copy(mid+Vector2(-24.,-4.),"%.2f kW"%flowl,13,SELECTED,b.strong)
	# nodes
	for key in keys:
		if not node_pos.has(key):continue
		var g:Dictionary=groups[key]
		var box:Rect2=node_rect[key]
		var selected:bool=(g.role!="j" and _sel_cluster==key) or (g.role=="j" and _sel==int(g.ids[0])) or (_sel!=0 and _sel in g.ids and g.ids.size()==1)
		var hot:bool=b.hovered=="p/cluster/"+key
		b.draw_rect(box,DEEP)
		b.draw_rect(box,SELECTED if selected else (FOCUS if hot else Color(EDGE,.9)),false,2. if selected else 1.3)
		if g.ids.size()==1:
			b.area(Rect2(box.position,Vector2(box.size.x,22.)),"p/pick/"+str(int(g.ids[0])))
		else:
			b.area(Rect2(box.position,Vector2(box.size.x,22.)),"p/cluster/"+key)
		var nm:=_cluster_label(w,g)
		D.fit(b,Vector2(box.position.x+6.,box.position.y+15.),nm,14,box.size.x-12.,CERAMIC,b.strong,0.,11)
		var agg:=_cluster_agg(w,bus,g)
		D.fit(b,Vector2(box.position.x+6.,box.position.y+31.),agg,13,box.size.x-60.,SECOND)
		if g.ids.size()>1:
			var ebox:=Rect2(box.end.x-52.,box.position.y+4.,46.,20.)
			b.area(ebox,"p/expand/"+key)
			var elab:="Collapse" if _expanded.get(key,false) else "Expand"
			b.draw_rect(ebox,LIFTED if b.hovered==("p/expand/"+key) else DEEP)
			D.fit(b,ebox.get_center(),elab,11,42.,TEXT if _expanded.get(key,false) else SECOND,b.strong,.5,10)
		# expanded member rows
		if _expanded.get(key,false) and g.ids.size()>1:
			var ry:=box.position.y+40.
			for uid in g.ids:
				if ry+20.>box.end.y+2.:break
				var m:Dictionary=w.net.machines[uid]
				var row:=Rect2(box.position.x+4.,ry,box.size.x-8.,20.)
				b.area(row,"p/pick/"+str(uid))
				if _sel==uid:b.draw_rect(row,Color(SELECTED,.22))
				elif b.hovered=="p/pick/"+str(uid):b.draw_rect(row,Color(EDGE,.4))
				var txt:="%03d  %s  %.2f kW  %s"%[uid,_kind_name(w,m.kind),m.kw if m.powered or m.generation<=0. else 0.,("Running" if m.running else str(m.status))]
				D.fit(b,Vector2(row.position.x+4.,row.get_center().y),txt,12,row.size.x-8.,TEXT, null,0.,10)
				ry+=22.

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
	var storm_on:=false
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
		elif s.generation.size()>i and s.generation[i]<installed*.75 and s.capacity>0. and s.reserve[i]>.0001:
			# neutral stipple shade while demand is still served
			var sy:=origin.y
			while sy<plot.end.y:
				b.draw_rect(Rect2(x,sy,dx,1.),Color("8fa4ad33"))
				sy+=6.
			if i>0 and not (s.generation[i-1]<installed*.75):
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
	var loss:float=rec.bus.loss
	var net:float=gross-loss
	var line:String="%s  ·  Generated %.2f kW  ·  Gross demand %.2f kW  ·  Net demand %.2f kW  ·  Line loss %.2f kW  ·  Served %.2f kW  ·  Reserve %.2f / %.2f kWh"%[prefix,s.generation[ci],gross,net,loss,rec.bus.served if ci==0 else maxf(0.,gross-loss),s.reserve[ci],s.capacity]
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
		# boundary rows
		for i in range(1,n):
			if s.storm[i]!=s.storm[i-1] or s.deficit[i]!=s.deficit[i-1]:
				if i not in idxs:idxs.append(i)
		idxs.sort()
		b.heading("Timeline table","Grid %03d  ·  %d rows"%[bus.id,idxs.size()],["Rows"],false)
		for i in idxs:
			var gross:float=s.demand[i]
			var served:=maxf(0.,gross-rec.bus.loss)
			var st:="Shortfall" if s.deficit[i]==1 else "Storm" if (s.storm.size()>i and s.storm[i]==1) else "Served"
			var time:String="Now" if i==0 else _time(i*SLOT)
			var name:String="%s   Gen %.2f   Gross %.2f   Served %.2f   Res %.2f   %s"%[time,s.generation[i],gross,served,s.reserve[i],st]
			b.row(str(i),name,time,"Timeline sample",("Cursor" if i==_cursor else "Move cursor"),"",time,TEXT,{"idx":i})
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
			var sample:Dictionary=Outlook.sample(w.net,anchor,w.sunlight,360,local) if w.net.machines.has(anchor) else {}
			if sample.is_empty():continue
			var gross:float=sample.demand[0]
			var net:float=gross-bus3.loss
			var phrase:String=""
			if sample.capacity<=0.:phrase="No storage"
			elif sample.reserve[0]<=.0001:phrase="Reserve empty"
			else:
				phrase="No discharge"
				var hit:=false
				for i in range(1,sample.reserve.size()):
					if sample.reserve[i]<=.0001:
						phrase="Reserve "+w.daylight.time_text(i*SLOT)
						hit=true
						break
				if not hit and (bus3.bank_in>.001 or bus3.accessory>.001):phrase="Charging"
			var line:String="Grid %03d · %s  │  Generated %.2f kW · Gross demand %.2f kW · Net demand %.2f kW · Line loss %.2f kW · %s  │  %.0f m"%[bus3.id,_kind_name(w,w.works.sites[anchor].kind),sample.generation[0],gross,net,bus3.loss,phrase,g.near]
			b.row(str(anchor),line,"Select grid","Open this circuit in the Power forecast.","Select","","%.0f m"%g.near,TEXT,{"idx":anchor})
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
