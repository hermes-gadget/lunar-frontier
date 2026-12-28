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

func exercise(w:World,b:Book)->void:
	w.site(1,"solar",0.)
	w.site(2,"press",16.,1.)
	w.site(11,"fission",100.)
	w.site(12,"pylon",116.)
	w.site(13,"press",132.,2.4)
	w.site(14,"press",148.,1.2)
	for endpoints in [[1,2],[11,12],[12,13],[12,14]]:
		check(w.net.wire(101+w.net.links.size(),"power",endpoints[0],endpoints[1])=="","Install test cable")
	w.dispatch()
	var p=b.powerinst
	b.open("grid")
	var rec:Dictionary=p._record(b)
	var near:bool=not rec.is_empty() and rec.anchor==1 and 13 not in rec.bus.members
	check(near,"Open the nearest circuit")
	if not near:return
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
	b.free()
	w.free()
	print("POWER INSTRUMENT   %d checks   %d failures"%[checks,failures])
	quit(int(failures>0))
