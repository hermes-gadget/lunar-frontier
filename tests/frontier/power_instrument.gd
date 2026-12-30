extends SceneTree
## The real book and electrical dispatch with two synthetic circuits.
## No world scene, colony, or rendering is needed.
const Book:=preload("res://scripts/frontier/ui/book.gd")

class World extends Node:
	var net:=preload("res://scripts/frontier/industry/network.gd").new()
	var daylight:=preload("res://scripts/frontier/industry/daylight.gd").new()
	var geo:={"revision":0}
	var works:={"sites":{},"cards":net.cards}
	var hab:={"state":{}}
	var pilot:={"cargo":{}}
	var actor:={"position":Vector3.ZERO}
	var light:=1.

	func sector()->String:
		return "Test district"

	func set_pointer(_show:bool)->void:
		pass

	func sunlight(_point:Vector3,_offset:=0.)->float:
		return light

	func site(id:int,kind:String,x:float,kw:=0.)->void:
		var pos:=Vector3(x,0,0)
		net.add(id,kind,pos,0.)
		net.machines[id].kw=kw
		works.sites[id]={"kind":kind,"pos":pos}

	func dispatch()->void:
		net.clock+=.5
		net.grid.evaluate(net,.5,light)

var checks:=0
var failures:=0

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func select_row(b:Book,id:String)->void:
	var i:=b.rows.find_custom(func(row):return row.id==id)
	check(i>=0,"Missing row "+id)
	if i>=0:
		b.choose(i)
		b.accept("")

func diagram(w:World,b:Book,bus:Dictionary,path:Dictionary)->void:
	var p=b.powerinst
	var src:=Rect2(48,660,570,110)
	var mid:=Rect2(738,660,440,110)
	var load_seat:=Rect2(1298,660,570,110)
	var area:=Rect2(48,534,1824,400)
	var load_key:String=p._node_key(w,bus,14)
	p._seat_rects={
		"c:"+p._node_key(w,bus,11):src,
		"c:"+p._node_key(w,bus,12):mid,
		"c:"+load_key:load_seat,
	}
	var selected:int=p._sel
	p._sel=0
	var links:Array=p._diagram_links(w,bus,p._path_edges(w,bus,0))
	p._sel=selected
	check(links.size()==2 and "3 cables" in p._links_note,"Two physical feeds into one group share a cable bundle")
	check(links.all(func(link):return link.rank==0),"Unselected cables have no flow arrows")
	links=p._diagram_links(w,bus,path)
	check(links.size()==2 and links.all(func(link):return link.rank==2),"Both legs of the paid dispatch are highlighted")
	check(links.any(func(link):return link.a==mid and link.z==load_seat),"The arrow follows power flow on a cable installed from load to junction")
	p._expanded[load_key]=true
	p._seat_rects["m:13"]=load_seat
	links=p._diagram_links(w,bus,path)
	check("2 of 3" in p._links_note and links.size()==2,"Off-page cables count without connecting to a different member")
	check(links.filter(func(link):return link.rank==2).size()==1,"An off-page load never gives its sibling a flow arrow")
	w.net.machines[12].enabled=false
	check(p._diagram_links(w,bus,path).is_empty(),"Opening the breaker removes every cable attached to it")
	w.net.machines[12].enabled=true
	p._expanded.clear()
	p._seat_rects.clear()
	var bypass:PackedVector2Array=p._wire_points(src,load_seat,area,true)
	check(bypass.size()==6 and bypass[2].y>mid.end.y and bypass[2].x<mid.position.x and bypass[3].x>mid.end.x,"A direct lead bypasses an unrelated middle terminal")
	var upper:=Rect2(230,660,388,110)
	var lower:=Rect2(48,790,570,110)
	var elbow:PackedVector2Array=p._wire_points(upper,lower,area,false)
	check(elbow[1].x>upper.end.x and elbow[2].x>lower.end.x,"A same-column cable stays outside seats of unequal widths")
	var direct:=[{"a":upper,"z":lower},{"a":lower,"z":load_seat},{"a":upper,"z":load_seat},{"a":lower,"z":mid}]
	p._arrange_links(direct,area,true,mid.end.y)
	var sockets:={}
	for link in direct:
		sockets[link.points[0]]=true
		sockets[link.points[-1]]=true
	check(sockets.size()==8,"Each cable has two distinct visible sockets")
	check(direct[1].points[2].y!=direct[2].points[2].y,"Direct leads keep separate lanes below a substation")

func compact_groups(w:World,b:Book)->void:
	# The same electrical proxy can stand for several installed designs.
	var p=b.powerinst
	var forecast:={"s":{"capacity":1.4,"reserve":[.80,.75],"diagnosis":{"draw":.4}},"bus":{"bank_in":0.}}
	check(p._reserve_phrase(w,forecast)=="Discharging","Positive bank draw stays visible when charge outlasts the forecast")
	forecast.s.reserve[1]=0.
	check(p._reserve_phrase(w,forecast).begins_with("Empty in "),"Show the time to projected depletion")
	p._select_grid(21)
	p._compact=true
	for id in range(21,25):w.site(id,"press",float(id)*16.,.3)
	w.works.sites[21].kind="hearth"
	w.works.sites[22].kind="air_plant"
	w.works.sites[21].label="West Hearth"
	var bus:={"members":[21,22,23,24],"sources":[],"cells":[],"stores":[]}
	var groups:Array=p._tracks(w,bus).load
	check(groups.size()==3 and groups[2].ids==[23,24],"Group like designs without merging different installed buildings")
	check(p._cluster_label(w,groups[1])=="021  West Hearth","Singletons show the installed name")
	check(p._pages_for(groups,p.COMPACT_ROWS)[0].size()==2,"Two compact groups fit on one page")
	p._compact=false
	p.activate_key(w,bus,"load:hearth")
	p.toggle_expand(w,bus,"load:press")
	p._track_pages.load=p._pages_for(groups)
	p._reveal_focus(w,bus)
	check(p._tp.load==1 and p._focus_id=="p/pick/23","An expanded group takes focus even when a different row was highlighted")
	p.toggle_expand(w,bus,"load:press")
	p._compact=true
	p.compact_page(w,bus,"load",1)
	check(p._cp_tp.load==1 and p._focus_id=="p/cluster/load:press","Paging selects a visible group")
	p.toggle_expand(w,bus,"load:press")
	p.page_visible(w,bus,1)
	check(p._child_ix.load==1 and p._focus_id=="p/pick/24","Member paging keeps focus on the visible terminal")
	p.toggle_expand(w,bus,"load:press")
	check(p._cp_tp.load==1 and p._focus_id=="p/cluster/load:press","Collapse restores the two-row parent page and group")

func exercise(w:World,b:Book)->void:
	w.site(1,"solar",0.)
	w.site(2,"press",16.,1.)
	w.site(11,"fission",100.)
	w.site(12,"pylon",116.)
	w.site(13,"press",132.,2.4)
	w.site(14,"press",148.,1.2)
	for endpoints in [[1,2],[11,12],[12,13],[14,12]]:
		check(w.net.wire(101+w.net.links.size(),"power",endpoints[0],endpoints[1])=="","Install test cable")
	w.dispatch()
	var p=b.powerinst
	b.open("grid")
	var rec:Dictionary=p._record(b)
	var near:bool=not rec.is_empty() and rec.anchor==1 and 13 not in rec.bus.members
	check(near,"Open the nearest circuit")
	if not near:return
	check(p.clock_array(w,rec.bus)==1,"The grid clock identifies the installed array")
	w.net.machines[1].enabled=false
	check(p.clock_array(w,rec.bus)==0 and p.clock_array(w,{})==0,"Do not redirect a stale clock to a nearby island")
	w.net.machines[1].enabled=true
	w.light=.25
	w.geo.revision+=1
	rec=p._record(b)
	check(is_equal_approx(rec.s.generation[0],rec.bus.generation) and rec.s.generation[1]<rec.s.generation[0],"Now uses dispatched generation while future samples use the forecast")

	b.accept("p/next")
	b.accept("p/change")
	w.actor.position=Vector3(132,0,0)
	b.rebuild()
	select_row(b,"13")
	rec=p._record(b)
	if rec.is_empty():
		check(false,"Chosen circuit needs a forecast")
		return
	check(rec.anchor==13 and 14 in rec.bus.members and 1 not in rec.bus.members,"Change grid follows the chosen remote terminal")
	check(p._cursor==0,"Changing islands resets to Now")
	w.actor.position=Vector3.ZERO
	b.update_nav(.1)
	b.rebuild()
	rec=p._record(b)
	check(rec.anchor==13 and b.current().id=="11","A different nearest row representative keeps the remote circuit")
	b.accept("p/next")
	b.accept("tab/1")
	rec=p._record(b)
	check(rec.anchor==13 and rec.horizon==2160 and p._cursor==1,"Full cycle retains the chosen island and forecast offset")
	p._focus_id="p/cursor"
	b.move_focus(Vector2i.RIGHT)
	check(p._cursor==2,"Directional input steps one sample")
	p._plot=Rect2(20,20,270,40)
	var press:=InputEventMouseButton.new()
	press.button_index=MOUSE_BUTTON_LEFT
	press.pressed=true
	press.position=Vector2(120,40)
	check(b.intercept(press) and p._cursor==100,"Plot click uses the plotted horizon")
	var drag:=InputEventMouseMotion.new()
	drag.button_mask=MOUSE_BUTTON_MASK_LEFT
	drag.position=Vector2(220,40)
	check(b.intercept(drag) and p._cursor==200,"Dragging moves the same cursor")
	b.accept("tab/0")
	rec=p._record(b)
	check(rec.anchor==13 and p._cursor==45 and not p._plot.has_area() and not b._grid_drag,"Short range clamps the cursor and ends the old drag")
	b.accept("tab/0")
	rec=p._record(b)
	check(rec.anchor==13 and p._cursor==45,"Selecting the same range retains the circuit")
	var previous_root:int=rec.bus.id
	w.net.machines[14].priority=0
	w.dispatch()
	rec=p._record(b)
	check(rec.bus.id!=previous_root and rec.anchor==13 and p._cursor==45,"A priority-only root change keeps the time offset")

	b.accept("p/pick/14")
	var path:Dictionary=p._path_edges(w,rec.bus,14)
	check(path.get("chain",[])==[11,12,14] and is_equal_approx(path.get("total",0.),1.2),"Selected terminal shows its paid dispatch route")
	diagram(w,b,rec.bus,path)
	b.accept("p/terminals")
	check(b.current().get("id")=="14","Terminals opens on the selected terminal")
	select_row(b,"14")
	check(b.page=="grid" and p._sel==14,"Confirm the same terminal from the list")
	p._compact=true
	p._switch=1
	b.accept("p/terminals")
	select_row(b,"14")
	check(p._switch==0 and p._focus_id=="p/pick/14" and p._child_ix.load==1,"Compact selection reveals the exact member")
	b.back()
	check(b.page=="grid" and p._sel==14,"Closing the compact branch keeps the selected terminal")
	p._compact=false

	b.accept("p/table")
	check(b.current().get("id")=="forecast_sample/45","Timeline table opens on the plotted cursor")
	select_row(b,"forecast_sample/0")
	check(b.page=="grid" and p._cursor==0,"Picking the Now row moves the plotted cursor")
	b.accept("p/next")
	b.accept("p/table")
	var before:String=b.rows[0].name
	w.net.machines[13].kw=3.4
	w.dispatch()
	b.rebuild()
	var expected:="Now   ·   Served %.2f kW"%w.net.grid.networks[rec.bus.id].served
	check(before!=expected and b.rows[0].name==expected,"Timeline readings follow dispatch while the circuit is stable")
	check(p._cursor==1,"Live refresh preserves the cursor offset")
	w.net.machines[12].enabled=false
	check(not p._path_edges(w,rec.bus,14).ok,"An open breaker invalidates the last paid route before the next dispatch")
	b.invoke("forecast_sample/1",false)
	check(b.page=="loads" and b.current().get("id")=="back" and p._cursor==0,"A stale sample is rejected while the breaker change awaits dispatch")
	w.dispatch()
	b.rebuild()
	check(b.current().get("id")=="back","The old table stays invalid after the grid splits")
	b.accept("")
	rec=p._record(b)
	if rec.is_empty():
		check(false,"Disconnected terminal needs an island forecast")
		return
	check(rec.anchor==13 and rec.bus.members==[13] and p._sel==0,"Forecast follows the chosen terminal and clears the departed selection")
	check(rec.s.generation[0]==0. and rec.s.served[0]==0. and p._cursor==0,"Disconnected load shows the new island at Now")

	b.accept("p/terminals")
	w.net.remove(13)
	w.dispatch()
	b.invoke("13",false)
	check(b.page=="loads","A vanished terminal cannot be selected from an old list")
	b.back()
	check(p._record(b).is_empty(),"A vanished anchor stays unavailable")
	b.accept("p/change")
	select_row(b,"1")
	rec=p._record(b)
	check(rec.get("anchor")==1 and p._cursor==0,"The grid picker recovers explicitly from a removed anchor")
	b.update_nav(.1)
	p._record(b)
	b.page_button(1)
	rec=p._record(b)
	check(rec.get("anchor",1)!=1,"Page navigation still selects a grid")
	b.close()
	b.open("grid")
	check(p._record(b).get("anchor")==1,"Reopening Power picks the nearest circuit")

func _initialize()->void:
	var w:=World.new()
	var b:=Book.new()
	b.w=w
	exercise(w,b)
	compact_groups(w,b)
	b.free()
	w.free()
	print("POWER INSTRUMENT   %d checks   %d failures"%[checks,failures])
	quit(int(failures>0))
