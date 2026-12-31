extends "res://tests/frontier/interface.gd"
## M1 late-game slice evidence: machine face, Power instrument, Orders.
## Needs the recorded 2.0 campaign checkpoint 123 copied to quick.lfc:
##   mkdir -p "$LF_PROFILE/godot/app_userdata/Lunar Frontier 3/colonies"
##   cp dist/Lunar-Frontier-Flight-Log/checkpoints/123.lfc "$LF_PROFILE/.../colonies/quick.lfc"
## Run with LF_FRAMES set and a disposable LF_PROFILE under /tmp.
## LF_SLICE_ONLY=power|orders|machine limits the block (compact runs).
const PFace:=preload("res://scripts/frontier/ui/press_face.gd")
const CompactOrders:=preload("res://scripts/frontier/ui/orders_compact.gd")
const PIns:=preload("res://scripts/frontier/ui/power_instrument.gd")
const ProgrammeView:=preload("res://scripts/frontier/ui/programme_view.gd")

var machine:=0

func _machine()->int:
	var w=shell.world
	for uid in w.net.machines:
		if not w.works.sites.has(uid):continue
		var kind:String=w.works.sites[uid].kind
		if kind in ["press","smelter","crusher","sinter","kiln","assembler"]:
			return int(uid)
	if not w.net.machines.is_empty():return int(w.net.machines.keys()[0])
	return 0

func _open_station(id:int)->void:
	var w=shell.world
	w.book.open("station",{"id":id})
	await wait(12)

func exercise():
	await cold()
	await shell._load("quick")
	if not await settle():
		finish()
		return
	var w=shell.world
	await wait(24)
	if OS.get_environment("LF_UI_SCALE")!="":
		w.book.interface_scale=float(OS.get_environment("LF_UI_SCALE"))
	w.book.capturing=true
	var only:=OS.get_environment("LF_SLICE_ONLY")
	machine=_machine()
	if only=="" or only=="machine":
		await machine_block(w)
	if only=="" or only=="power":
		await power_block(w)
	if only=="" or only=="orders":
		await orders_block(w)
	close_leg(true,false)

func _measure_dump(label:String)->void:
	var dir:String=OS.get_environment("LF_FRAMES")
	if dir=="" or shell==null or shell.world==null:return
	var bk=shell.world.book
	var physical:Vector2i=DisplayServer.window_get_size()
	# Panel coordinates pass through its own draw scale and the root
	# viewport stretch, including any black bars.
	var xf:Transform2D=root.get_final_transform()*bk.get_global_transform_with_canvas()
	xf=xf.scaled_local(Vector2.ONE*float(bk.units))
	var sc:float=xf.x.length()
	var sy:float=xf.y.length()
	var clipped:=0
	var out_areas:Array=[]
	var rects:Array=[]
	var min_dim:=99999.
	for ar in bk.areas:
		var r:Rect2=ar.get("rect",Rect2())
		var wr:Rect2=xf*r
		if not Rect2(Vector2.ZERO,Vector2(physical)).grow(.5).encloses(wr):clipped+=1
		out_areas.append({"id":str(ar.get("id","")),"x":snappedf(wr.position.x,.1),"y":snappedf(wr.position.y,.1),"w":snappedf(wr.size.x,.1),"h":snappedf(wr.size.y,.1)})
		min_dim=minf(min_dim,minf(wr.size.x,wr.size.y))
		rects.append(wr)
	var min_gap:=99999.
	for i in rects.size():
		for j in range(i+1,rects.size()):
			var a:Rect2=rects[i]
			var c:Rect2=rects[j]
			var dx:float=maxf(a.position.x-c.end.x,c.position.x-a.end.x)
			var dy:float=maxf(a.position.y-c.end.y,c.position.y-a.end.y)
			var gap:float=maxf(dx,dy)
			if gap<min_gap:min_gap=gap
	var texts:Array=[]
	var outside:=0
	for t in bk.cap_texts:
		var tw:float=float(t.w)*sc
		var th:float=float(t.px)*sy*1.25
		var at:=xf*Vector2(float(t.x),float(t.y))
		if at.x+tw>physical.x+.5:outside+=1
		texts.append({"s":str(t.s).substr(0,120),"size":int(t.px),"px":snappedf(float(t.px)*sy,.1),"x":snappedf(at.x,.1),"y":snappedf(at.y,.1),"w":snappedf(tw,.1),"h":snappedf(th,.1)})
	var rec:Dictionary={"frame":label,"window":[physical.x,physical.y],"canvas":[int(bk.size.x),int(bk.size.y)],"ui_scale":float(bk.interface_scale),"units":sc,"page":bk.page,"tab":bk.tab,"areas":out_areas,"texts":texts,"min_target_px":snappedf(min_dim,.1),"min_gap_px":snappedf(min_gap,.1),"texts_past_right":outside,"targets_offscreen":clipped}
	var path:String=dir.path_join("measure.jsonl")
	var f:FileAccess
	if FileAccess.file_exists(path):f=FileAccess.open(path,FileAccess.READ_WRITE)
	else:f=FileAccess.open(path,FileAccess.WRITE)
	if f==null:return
	f.seek_end()
	f.store_line(JSON.stringify(rec))
	f.close()

func machine_block(w)->void:
	if machine<=0:return
	await _open_station(machine)
	if not verify(w.book.page=="station" and w.book.tab==0,"Station face opens on Operation"):return
	var m:Dictionary=w.net.machines[machine]
	# A migrated factory may have started recording during this launch.
	var origin_clock:float=w.net.clock
	var prior_seconds:=.5*float(m.get("meter",{}).get("size",0))
	await wait(10)
	if not verify(PFace.applies(w,machine),"Machine face owns the station"):return
	var face:=PFace.new()
	var token:="FRONTIER".repeat(12)
	var fragments:=PFace._wrap_readings(w.book,[token],36,350.)
	verify(fragments.size()>1 and "".join(fragments)==token,"Long identifiers survive reading pagination")
	for fragment in fragments:
		verify(w.book.measure(fragment,36,w.book.strong)<=350.,"Wrapped fragment fits")
	var interrupted:={"id":41,"progress":.98,"running":false,"made":{"frame":6}}
	face._die_spacing(interrupted)
	interrupted.progress=0.
	verify(face._die_spacing(interrupted)==26. and not face._die_closed(interrupted),"Progress reset alone cannot signal output")
	interrupted.made.frame+=1
	verify(face._die_spacing(interrupted)==10. and face._die_closed(interrupted),"Completed output closes the dies even if stock has left")
	# Registry face on a finite completed queue: the recorded state.
	if not m.jobs.is_empty():
		m.jobs.clear()
	m.limited=true
	await wait(12)
	var st:String=PFace.state_line(w,m)
	if not verify(st=="Order complete · Powered idle","Completed face state: "+st):return
	var duty:Dictionary=w.net.drive_estimate(m)
	verify(absf(duty.seconds-11.0)<.25,"Next run seconds %.2f"%duty.seconds)
	verify(absf(float(m.kw)-0.04)<.001 or not m.powered,"Drawing now %.2f"%m.kw)
	await capture("05-machine")
	# Queue a short order while the feed is empty: Waiting for <item>.
	var recipe:String=m.recipe
	var r:Dictionary=w.net.recipes[recipe]
	var input:String=r.inputs.keys()[0]
	m.stock.clear()
	var err:String=w.net.enqueue_list(machine,{recipe:2},w.era(),w.sandbox)
	verify(err=="","Enqueue accepted: "+err)
	await wait(20)
	st=PFace.state_line(w,m)
	if not verify(st=="Waiting for "+w.item(input),"Shortage state: "+st):return
	await capture("05b-machine-waiting")
	# Feed the throat: the die closes and the cycle band runs.
	m.stock[input]=int(r.inputs[input])*4
	for i in 60:
		if m.progress>0.:break
		await wait(1)
	verify(m.progress>0.,"Cycle begins once fed")
	st=PFace.state_line(w,m)
	verify(st=="Running · "+r.name,"Running state: "+st)
	await capture("05c-machine-running")
	# All four zone selections on the live face (selected outline vs separate seats).
	for zi in [1,2,3,0]:
		w.book.accept("face/zone/"+str(zi))
		await wait(4)
		await capture("05s%d-zone-selected"%zi)
	# Hold the drive at 50%: distinct labels, distinct numbers.
	w.net.set_pace(machine,50)
	await wait(40)
	var d50:Dictionary=w.net.drive_estimate(m)
	verify(absf(d50.kw-duty.kw)>.2,"50%% rated draw differs: %.2f vs %.2f"%[d50.kw,duty.kw])
	verify(absf(d50.seconds-duty.seconds)>.5,"50%% cycle time differs: %.1f vs %.1f"%[d50.seconds,duty.seconds])
	# Settled dispatch after the next tick must agree with the 50% estimate.
	if m.powered and m.running:
		verify(absf(float(m.kw)-d50.kw)<.06,"Settled draw matches the 50%% estimate: %.2f vs %.2f"%[float(m.kw),d50.kw])
	await capture("05d-machine-half")
	# Positive tray fill: retain a few product units and capture the partial tray.
	var out_k:String=str(r.outputs.keys()[0])
	# Hold export while the frame is painted so the count shown is the fixture.
	shell.get_tree().paused=true
	m.stock[out_k]=4
	w.book.queue_redraw()
	await capture("05t-tray-partial")
	verify(int(m.stock.get(out_k,0))==4,"Tray paints exactly 4 output units while export is held")
	verify("× 4" in PFace._tray_label(m,r),"Quantity visible even from the feed zone")
	w.book.accept("face/zone/2")
	w.book.queue_redraw()
	await capture("05t2-tray-selected")
	if w.book.compact_instrument():
		w.book.accept("face/page/next")
		w.book.queue_redraw()
		await capture("05t3-tray-rates")
		verify(w.book.context.face_page==1,"Output rates are on the second tray reading")
		w.book.accept("face/page/prev")
		verify(w.book.context.face_page==0,"Previous restores local stock")
	w.book.accept("face/zone/0")
	shell.get_tree().paused=false
	w.net.set_pace(machine,100)
	# Let the order finish and look at the idle face again.
	m.stock[input]=int(r.inputs[input])*8
	for i in 2200:
		if m.jobs.is_empty() and m.progress<=0.:break
		await wait(1)
	st=PFace.state_line(w,m)
	if not verify(st=="Order complete · Powered idle","Back to complete: "+st):return
	verify(absf(float(m.kw)-.04)<.001,"Completion leaves idle draw %.2f"%m.kw)
	var outs:Array=m.get("outs",[])
	var span:=minf(PFace.WINDOW,prior_seconds+float(w.net.clock)-origin_clock)
	if not verify(span>0. and span<=60.,"Meter has a positive sample interval within one minute"):return
	var win:float=w.net.clock-span
	var product:String=str(w.net.recipes[m.recipe].outputs.keys()[0])
	var inwin:=0
	for o in outs:
		if str(o[1])==product and float(o[0])>win:inwin+=int(o[2]) if o.size()>2 else 1
	verify(outs.size()>0 and str(outs[0][1])==product,"Machine history records product units (%s)"%str(outs[0] if outs.size()>0 else []))
	var meas:String=PFace._measured(w,m,product)
	var gauge:Dictionary=w.net.meter_reading(machine)
	print("PRODUCTION ",meas,"  units=",inwin,"  observed=",span)
	verify(gauge.units==inwin and inwin==2*int(r.outputs[product]),"Two actual batches counted and staged tray stock excluded")
	verify(absf(gauge.seconds-span)<.001,"Window follows elapsed dispatch time after restore")
	verify(meas=="%.1f /min · last %.1f s"%[float(inwin)*60./span,span],"Measured units rate from product history: "+meas)
	verify(PFace._measured(w,m,"__never__")=="No readings yet","No history reads No readings yet")
	var sl0:float=float(m.get("served_last",-1.))
	verify(sl0>=0.,"Circuit records the last paid interval (%.2f kW)"%sl0)
	await wait(60)
	verify(absf(float(m.get("served_last",0.))-.04)<.011 or not m.powered,"The next evaluated interval pays the idle draw (%.2f kW)"%float(m.get("served_last",0.)))
	await capture("05e-machine-complete")
	# Controller reaches the four zones then the actions; Confirm on a zone
	# only inspects and never leaves the page.
	w.book.context.face_focus=0
	w.book.context.face_zone=0
	for i in 3:
		w.book.move_focus(Vector2i.DOWN)
	verify(int(w.book.context.face_focus)==3,"D-pad reaches the fourth zone")
	w.book.accept("")
	verify(w.book.page=="station" and w.book.tab==0,"Confirm on a zone only inspects")
	await capture("05f-machine-focus-zone")
	w.book.move_focus(Vector2i.DOWN)
	verify(int(w.book.context.face_focus)==4,"D-pad reaches Recipes and orders")
	var ac:=PFace._action_count(w,m)
	verify(ac>=10,"Action focus count reaches Tools (%d)"%ac)
	for i in 5:w.book.move_focus(Vector2i.DOWN)
	verify(int(w.book.context.face_focus)==9,"D-pad reaches Pin on visor")
	await capture("05g-machine-focus-tools")
	w.book.accept("face/tool/pin")
	verify(not w.book.visible,"Pin on visor returns to the visor")
	await wait(4)
	await _open_station(machine)
	w.book.accept("face/zone/0")
	w.book.accept("")
	verify(w.book.page=="station","Confirm zone 0 stays on the face")
	w.book.accept("face/recipes")
	await wait(8)
	verify(w.book.page=="configure","Recipes and orders opens the recipe form")
	w.book.back()
	await wait(6)
	verify(w.book.page=="station" and w.book.tab==0,"Back restores the face")
	# Inspect power opens the circuit anchored on this machine (or, when the
	# grid list omits the machine itself, another terminal on its bus).
	w.book.accept("face/act/mains")
	await wait(12)
	if verify(w.book.page=="grid","Inspect power opens the Power instrument"):
		var grec:Dictionary=w.book.powerinst._record(w.book)
		var anchored:int=int(grec.get("anchor",0))
		verify(anchored==machine or (w.net.machines.has(anchored) and w.net.machines[anchored].bus==m.bus),"Inspect power anchors on machine %d or its bus (anchor %d, anchor bus %d, machine bus %d)"%[machine,anchored,w.net.machines.get(anchored,{}).get("bus",-1),m.bus])
		w.book.back()
		await wait(8)
	w.book.accept("back")
	await wait(4)

func _load_grid(w)->void:
	w.book.open("grid")
	await wait(14)

func power_block(w)->void:
	await _load_grid(w)
	if not verify(w.book.page=="grid","Grid opens"):return
	var b=w.book
	var rec:Dictionary=b.powerinst._record(b)
	var compact_run:bool=w.book.compact_instrument()
	if not verify(not rec.is_empty(),"One sample record builds"):return
	var bus:Dictionary=rec.bus
	var s:Dictionary=rec.s
	var gross:float=s.demand[0]
	var net:float=gross-bus.loss
	verify(absf(gross-(net+bus.loss))<.011,"Gross = net + loss: %.2f = %.2f + %.2f"%[gross,net,bus.loss])
	verify(s.generation.size()>=2 and s.demand.size()==s.generation.size(),"Series aligned")
	verify(s.reserve.size()>=2,"Reserve series present")
	verify(s.has("served") and s.served.size()==s.generation.size(),"Served series aligned")
	verify(float(s.served[0])<=gross+.001,"Served at now never exceeds gross")
	# Every member in exactly one cluster.
	var groups:Dictionary=b.powerinst._clusters(w,bus)
	var seen:={}
	var dup:=false
	for key in groups:
		for uid in groups[key].ids:
			if seen.has(uid):dup=true
			seen[int(uid)]=true
	verify(not dup and seen.size()==bus.members.size(),"Clusters partition the %d members"%bus.members.size())
	await capture("06-power")
	# Select a load that the grid actually dispatched to this tick.
	var load_id:=0
	for uid in bus.members:
		if uid in bus.sources or uid in bus.cells or uid in bus.stores:continue
		var d0:Dictionary=w.net.grid.dispatch(int(uid))
		if not d0.is_empty():
			load_id=int(uid)
			break
	if load_id==0:
		for uid in bus.members:
			if uid in bus.sources or uid in bus.cells or uid in bus.stores:continue
			if w.net.machines[uid].kind=="pylon":continue
			load_id=int(uid)
			break
	b.accept("p/pick/"+str(load_id))
	await wait(6)
	verify(b.powerinst._sel==load_id,"Select terminal from topology")
	if not w.net.grid.dispatch(load_id).is_empty():
		var path:Dictionary=b.powerinst._path_edges(w,bus,load_id)
		var dd:Dictionary=w.net.grid.dispatch(load_id)
		verify(path.get("ok",false) and float(path.flow)>0.,"Highlighted path is the recorded dispatch")
		verify(absf(float(path.get("total",0.))-float(dd.get("total",dd.flow)))<.001,"Route total carried with flow (%.2f vs %.2f)"%[float(path.get("total",-1.)),float(dd.get("total",dd.flow))])
		verify(path.get("routes",1)==int(dd.get("routes",1)),"Route count carried")
		var chain:Array=path.get("chain",[])
		verify(chain.size()==dd.edges.size()+1 and chain.front()==dd.source and chain.back()==load_id,"Trace runs from the actual supplier to selected load")
		for i in range(1,chain.size()):
			var edge:Dictionary=w.net.links[dd.edges[dd.edges.size()-i]]
			verify(chain[i-1] in [edge.a,edge.b] and chain[i] in [edge.a,edge.b],"Every displayed segment follows its paid link")
		print("DISPATCH ",chain,"   ",path.flow," / ",path.total," kW")
	verify(b.powerinst._stops.size()>=4,"Instrument builds focus stops (%d)"%b.powerinst._stops.size())
	var f0:String=str(b.powerinst._focus_id)
	b.move_focus(Vector2i.DOWN)
	verify(b.powerinst._focus_id!=f0 or b.powerinst._stops.is_empty(),"D-pad moves focus between stops")
	b.move_focus(Vector2i.UP)
	await wait(4)
	await capture("06b-power-selected")
	# This fixture has more generators than any individual load group.
	# Exercise a real consumer and find its own page after expansion.
	var ckey:String=""
	var best:=0
	for key in groups:
		if groups[key].role=="load" and groups[key].ids.size()>best:
			best=groups[key].ids.size()
			ckey=key
	if not verify(best>=2,"A multi-member load group is available"):return
	var parent_page_before:int=int(b.powerinst._cp_tp.get("load",0))
	if ckey!="":
		if compact_run:
			# Reach the cluster's own page through the real pager so Expand is
			# a control that exists in the preceding frame.
			var b2c:Dictionary=b.powerinst._record(b).get("bus",{})
			var reachable:=false
			for ntry in 40:
				for ar in b.areas:
					if str(ar.get("id",""))=="p/expand/"+ckey:reachable=true
				if reachable:break
				b.powerinst.compact_page(w,b2c,"load",1)
				await wait(4)
			verify(reachable,"Pager reaches the cluster's page so Expand is on screen")
		parent_page_before=int(b.powerinst._cp_tp.get("load",0))
		b.accept("p/expand/"+ckey)
		await wait(6)
		verify(b.powerinst._expanded.get(ckey,false),"Cluster expands in place")
		if compact_run:
			verify(int(b.powerinst._cp_tp.get("load",0))==parent_page_before,"Child does not overwrite the parent page index")
		await wait(4)
		await capture("06c-power-expanded")
		if compact_run:
			verify(b.powerinst._stops.has("p/pick/"+str(groups[ckey].ids[0])),"Compact traversal includes the live member")
			await tap(KEY_RIGHT)
			await wait(4)
			verify(b.powerinst._child_ix.load==1,"Right checks the second member")
			await tap(KEY_ENTER)
			verify(b.powerinst._sel==groups[ckey].ids[1],"Confirm selects the second terminal")
			await tap(KEY_ESCAPE)
			verify(not b.powerinst._expanded.get(ckey,false) and b.powerinst._focus_id=="p/cluster/"+ckey,"Back restores the visible parent cluster")
			await tap(KEY_DOWN)
			await tap(KEY_ENTER)
			verify(b.powerinst._expanded.get(ckey,false),"Down and Confirm reopen Expand")
		if not compact_run:
			var lpages:Array=b.powerinst._track_pages.get("load",[[]])
			var pbefore:int=int(b.powerinst._tp.get("load",0))
			var member:int=groups[ckey].ids[0]
			var expected_page:int=lpages.find_custom(func(page):
				return page.any(func(entry):return entry.t=="mem" and int(entry.uid)==member))
			var member_stop:="p/pick/"+str(member)
			print("EXPANDED ",ckey,"  member=",member,"  page=",pbefore,"  expected=",expected_page,"  pages=",lpages.size())
			verify(lpages.size()>1 and pbefore==expected_page,"Expanded loads reveal the page with their first member")
			verify(b.powerinst._focus_id==member_stop and b.areas.any(func(area):return area.id==member_stop),"Focus and the painted first member agree after expansion")
			var step:=1 if pbefore<lpages.size()-1 else -1
			b.powerinst.page_track("load",step)
			await wait(10)
			verify(int(b.powerinst._tp.get("load",0))==pbefore+step,"Moving away from a focused member survives automatic reveal")
			b.powerinst.page_track("load",-step)
			await wait(6)
			verify(int(b.powerinst._tp.get("load",0))==pbefore,"Page back to original load group")
			verify(b.areas.any(func(area):return area.id==member_stop),"Returning restores the first available terminal")
	# Cursor stepping and plot click (on the Timeline view at both widths).
	if compact_run:
		b.accept("p/sw/1")
		await wait(6)
	b.powerinst._cursor=0
	var cur_stop:int=int(b.powerinst._stops.find("p/cursor"))
	if cur_stop>=0:
		b.powerinst._focus=cur_stop
		b.powerinst._focus_id="p/cursor"
	for i in 6:b.move_focus(Vector2i.RIGHT)
	verify(b.powerinst._cursor==6,"D-pad steps the shared cursor at the cursor stop")
	await capture("06d-power-cursor")
	var px:Vector2=b.powerinst._plot.position+Vector2(b.powerinst._plot.size.x*.5,b.powerinst._plot.size.y*.5)
	b.powerinst.set_cursor_at(px)
	var mid:int=b.powerinst._cursor
	verify(mid>0 and mid<s.generation.size()-1,"Plot click sets the cursor   %d"%mid)
	await capture("06e-power-cursor-mid")
	# Terminals table, select row -> back with selection.
	b.child("loads",{"id":b.powerinst._anchor,"table":"terminals"})
	await wait(10)
	if verify(b.page=="loads" and b.context.get("table","")=="terminals","Terminals table opens"):
		verify(b.rows.size()==bus.members.size(),"Terminals lists every member once (%d)"%b.rows.size())
		await capture("06f-power-terminals")
		var pick:int=int(b.rows[0].id)
		b.invoke(str(pick),false)
		await wait(8)
		verify(b.page=="grid","Row confirms back to the instrument")
	# Timeline table: a cursor pushed past the end must clamp before insertion.
	b.powerinst._cursor=s.generation.size()+4
	await wait(4)
	b.child("loads",{"id":b.powerinst._anchor,"table":"timeline"})
	await wait(10)
	if verify(b.page=="loads" and b.context.get("table","")=="timeline","Timeline table opens"):
		verify(b.powerinst._cursor<s.generation.size(),"Cursor clamps before table insertion (%d < %d)"%[b.powerinst._cursor,s.generation.size()])
		verify(b.rows.size()>1,"Timeline rows %d"%b.rows.size())
		verify(str(b.rows[0].name).contains("kW") and str(b.rows[0].name).contains("Served"),"Timeline row names carry units and Served")
		await capture("06g-power-table")
		b.back()
		await wait(6)
	# Change grid list, then Back.
	b.child("loads",{"id":b.powerinst._anchor,"table":"grids"})
	await wait(10)
	if verify(b.page=="loads" and b.context.get("table","")=="grids","Change grid opens"):
		await capture("06h-power-grids")
		b.back()
		await wait(6)
	verify(b.page=="grid","Back returns to the instrument")
	if b.powerinst._expanded.values().any(func(v):return v):
		var pre_contract_sel:int=int(b.powerinst._sel)
		var pre_contract_tp:int=int(b.powerinst._cp_tp.get("load",-1))
		b.back()
		await wait(5)
		verify(b.page=="grid" and not b.powerinst._expanded.values().any(func(v):return v),"Back contracts the expanded cluster before leaving")
		if compact_run:
			verify(int(b.powerinst._sel)==pre_contract_sel and int(b.powerinst._cp_tp.get("load",-1))==pre_contract_tp,"Contract preserves current parent page and selection")
	b.back()
	await wait(6)

func orders_block(w)->void:
	var b=w.book
	b.open("orders",{"id":0})
	await wait(14)
	if not verify(b.page=="orders","Orders opens"):return
	var objectives:=0
	var tool:=-1
	var group:=-1
	for i in b.rows.size():
		var e:Dictionary=b.rows[i]
		if e.details.get("group",false):group=i
		elif e.details.get("tool",false):tool=i
		elif e.readout in ["OPEN","DONE","OPTIONAL","PARTIAL"]:objectives+=1
	verify(group<0,"Group heading is drawn, not a row")
	verify(tool==objectives,"Compare tool follows the objective rows")
	verify(b.rows[tool].verb=="Compare" and b.rows[tool].readout=="","Tool row reads Compare with no status")
	verify(b.rows[tool].details.tool,"Tool row flagged as a tool")
	var checks:Array=w.career.checks(w)
	var done:=0
	for c in checks:
		if c.done:done+=1
	verify(objectives==checks.size(),"Objective rows == checks (%d)"%objectives)
	if not verify(b.current().readout=="OPEN","Fresh entry selects the first unfinished objective: "+str(b.current().name)):return
	for element in b.rows:
		if element.readout=="OPEN":
			verify(b.current().id==element.id,"Fresh entry selects the earliest open entry")
			break
	if b.current().id!="flight/mars":
		if not verify(b.current().id.begins_with("crew/") and b.current().details.get("fault",{}).has("home"),"Only an interrupted crew watch precedes the last flight"):return
		b.close()
		b.open("orders",{"pick":"flight/mars"})
		await wait(5)
	if not verify(b.current().name=="Supply the Mars transfer","Inspect the third flight"):return
	var flight:Dictionary=w.port.flight_status()
	verify(CompactOrders.confirm_target(b,b.current())=="next/primary","Enter follows the highlighted flight action")
	verify(b.current().verb==("Review launch" if flight.ready else "Flight checks"),"Offer the first hold before authorisation")
	await capture("07-orders")
	# Enter directly opens the advertised action. Right visits alternatives.
	var stops:Array=ProgrammeView.next_stops(b,b.current())
	verify(stops.size()>=3 and stops[0]=="next/primary" and stops[stops.size()-1]=="next/plate","Lane stops primary..plate (%d)"%stops.size())
	var rlist:Array=ProgrammeView.next_routes(b,b.current())
	verify(rlist.any(func(rt):return rt.id=="pack"),"Mars lane includes Pack")
	verify(not rlist.any(func(rt):return rt.id=="craft"),"Mars lane omits Craft (no field frame default)")
	b.accept("")
	await wait(3)
	if not flight.ready:
		if not verify(b.page=="port" and b.context.get("checklist",false),"Held flight opens its checklist"):return
		verify(not b.current().details.get("go",true) and not w.port.in_flight(),"Select a failed check without launching")
		b.back()
		await wait(3)
		if not verify(b.page=="orders" and b.current().id=="flight/mars" and b.current().aux=="Review launch","Review stays reachable from the held order"):return
		b.accept("aux")
		await wait(3)
	if not verify(b.page=="port" and b.current().get("id")=="launch" and not w.port.in_flight(),"Open launch review without launching"):return
	b.back()
	await wait(3)
	verify(b.page=="orders" and b.current().id=="flight/mars" and b.detail_focus==-1,"Back restores the selected objective")
	b.move_focus(Vector2i.RIGHT)
	verify(b.detail_focus==0,"Right enters the lane on the selected row")
	if b.compact_instrument():
		b.move_focus(Vector2i.RIGHT)
		verify(CompactOrders.confirm_target(b,b.current())=="next/aux","Keep the hint on the active secondary button")
		await capture("07a-orders-aux")
		b.move_focus(Vector2i.LEFT)
	b.move_focus(Vector2i.LEFT)
	verify(b.detail_focus==-1,"Left from the first stop returns to the same row")
	b.move_focus(Vector2i.DOWN)
	verify(b.detail_focus==-1 and b.current().details.get("tool",false),"Down from the last objective reaches Haul directly")
	b.move_focus(Vector2i.UP)
	verify(b.detail_focus==-1 and b.current().name=="Supply the Mars transfer","Up returns to the objective row")
	# Deliberate tool row: detail keeps the objective count header, lane is Compare.
	b.choose(tool)
	await wait(6)
	verify(b.current().details.get("tool",false),"Tool row selected deliberately")
	verify(ProgrammeView.next_stops(b,b.current())==["next/compare"],"Tool lane only compares")
	verify(CompactOrders.confirm_target(b,b.current())=="next/compare","Index default visibly compares Haul")
	await capture("07b-orders-tool-focus")
	b.move_focus(Vector2i.RIGHT)
	verify(b.detail_focus==0,"Right enters the Compare stop on the tool row")
	# Haul row is one hit: no nested compare/ child target.
	var corders:bool=w.book.compact_instrument()
	if corders:
		b.accept("oc/index")
		await wait(5)
	var extra_hits:=0
	var has_row:=false
	for ar in b.areas:
		var aid:String=str(ar.get("id",""))
		if aid.begins_with("compare/"):extra_hits+=1
		if aid=="row/"+str(b.rows[tool].id) or aid=="oc/row/"+str(b.rows[tool].id):has_row=true
	verify(extra_hits==0 and has_row,"Haul row exposes one hit only")
	if corders:
		b.accept("oc/detail")
		await wait(5)
	b.accept("")
	await wait(10)
	if verify(b.page=="haul","Compare opens Haul estimate"):
		await capture("07c-orders-haul")
		b.back()
		await wait(8)
	verify(b.page=="orders" and b.current().details.get("tool",false),"Back returns to the tool row")
	# Deliberate selection of a completed objective is preserved across tabs.
	var done_row:=-1
	for i in b.rows.size():
		if b.rows[i].readout=="DONE":done_row=i;break
	if done_row>=0:
		b.choose(done_row)
		await wait(6)
		verify(b.current().readout=="DONE","Completed objective deliberately selected")
		await capture("07d-orders-completed")
		b.change_tab(1)
		await wait(6)
		b.change_tab(-1)
		await wait(6)
		verify(b.current().readout=="DONE","Tab round-trip restores the deliberate selection")
		# Single click on the tool row opens once (no double click needed).
		b.choose(tool)
		await wait(4)
		b.accept("row/haul")
		await wait(8)
		verify(b.page=="haul","Single click on Compare row opens Haul estimate")
		b.back()
		await wait(6)
		verify(b.page=="orders","Back returns to Orders after single-click open")
	# Reopen fresh: the default unfinished objective returns.
	b.close()
	await wait(4)
	b.open("orders")
	await wait(12)
	verify(b.current().readout=="OPEN","Reopen applies the fresh default")
	# Explicit link selects that objective.
	var first_obj_id:String=str(b.rows[0].id)
	b.close()
	await wait(4)
	b.open("orders",{"id":first_obj_id})
	await wait(10)
	verify(b.current().id==first_obj_id,"Explicit id selects the linked row")
	b.close()
	await wait(4)
	b.open("orders")
	await wait(12)
	verify(b.current().readout=="OPEN","Fresh default restored after linked entry")
	# On migrated colonies, a missing life-support proof can end the
	# watch while we read. The first open objective may now be the crew.
	b.close()
	b.open("orders",{"pick":"flight/mars"})
	await wait(5)
	if not verify(b.current().id=="flight/mars","Re-enter the flight objective after the shift changes"):return
	stops=ProgrammeView.next_stops(b,b.current())
	# Next-step lane routes resolve to real pages and return.
	var target_route:="pack"
	b.accept("next/"+target_route)
	await wait(10)
	verify(b.page=="inventory","Next step Pack route opens Pack")
	b.back()
	await wait(8)
	if not verify(b.page=="orders" and b.current().id=="flight/mars","Back restores the same flight from Pack"):return
	verify(b.current().details.has("primary") and b.detail_focus==-1,"Lane returns to the selected objective")
	var build_stop:int=stops.find("next/build")
	if build_stop>=0 and b.detail_focus==-1:
		b.detail_focus=build_stop
		b.move_focus(Vector2i.LEFT)
		verify(b.detail_focus==-1,"Left at the first route (Build) returns to the index")
		var pack_stop:int=stops.find("next/pack")
		if pack_stop>build_stop:
			b.detail_focus=pack_stop
			b.move_focus(Vector2i.LEFT)
			verify(b.detail_focus==build_stop,"Left from Pack moves to its route sibling Build")
	b.detail_focus=stops.find("next/build")
	b.accept("")
	await wait(10)
	verify(b.page=="build" and b.current().id=="pad","Next step Build route opens the pad design")
	b.back()
	await wait(8)
	# Custom (non-Objectives.row) crew row carries a lane primary that invokes its verb.
	var crew_idx:=-1
	for i in b.rows.size():
		if str(b.rows[i].id).begins_with("crew/") and b.rows[i].details.has("primary"):
			crew_idx=i
			break
	if crew_idx>=0:
		b.choose(crew_idx)
		var district:int=b.current().details.get("fault",{}).get("home",0)
		if b.current().readout=="DONE" and not b.compact_instrument():
			verify(ProgrammeView.next_stops(b,b.current()).is_empty(),"Completed wide objectives omit the action lane")
			b.close()
			return
		var cstops:Array=ProgrammeView.next_stops(b,b.current())
		verify(cstops.size()>0 and cstops[0]=="next/primary","Custom crew row exposes a primary stop")
		b.detail_focus=0
		b.accept("")
		await wait(8)
		if district:
			verify(b.page=="district" and b.subject()==district,"Open the affected district when a crew posting fails")
			b.back()
		else:
			verify(b.page=="orders" and b.tab==4,"Lane primary invokes the crew row verb (Crew tab)")
			b.change_tab(-4)
		await wait(6)
	b.close()
	await wait(4)
