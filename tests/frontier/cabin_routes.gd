extends SceneTree
## Rotate a measured station-to-cabin layout, then test the cable price
## boundary, an obstructed detour, paid rooms, templates and parcels.
const Design:=preload("res://scripts/frontier/sim/design.gd")
const Routing:=preload("res://scripts/frontier/sim/routing.gd")
const Layout:=preload("res://scripts/frontier/hab/layout.gd")
const Net:=preload("res://scripts/frontier/industry/network.gd")
const Sheet:=preload("res://scripts/frontier/ui/room_detour.gd")
var checks:=0
var errors:=0

class Bench extends Node:
	var net:=Net.new()
	var hab:=Layout.new()
	var works:={"plans":{},"sites":{}}
	var actor:={"position":Vector3.ZERO}
	var stone:=AABB()
	var freight:Node:
		get:return self
	var geo:Node:
		get:return self
	var transit:Node:
		get:return self
	func path_conflict(_data:Dictionary)->String:return ""
	func solid(p:Vector3)->bool:return stone.has_volume() and stone.has_point(p)
	func era()->int:return 0

func check(ok:bool,label:String)->bool:
	checks+=1
	if not ok:
		errors+=1
		print("FAIL ",label)
	return ok

func fixture(turn:int,offset:=114.)->Bench:
	var w:=Bench.new()
	var at:=Vector3(6.,1.,-2.)
	var origin:=at+Layout.turn(Vector3(-offset,-.87314,5.),turn)
	check(w.net.add(2,"oxy_station",origin,((1+turn)%4)*PI*.5,"frost"),"Ice station")
	w.net.consumer(3,at,.05,0,w.hab.catalog.hearth.size,{"kind":"hearth","yaw":(2+turn)%4})
	return w

func hose()->Dictionary:
	return {"a":2,"b":3,"kind":"pipe","via":[],"tier":1,"filter":"water"}

func track(w:Bench,route:Dictionary)->PackedVector3Array:
	return w.net.path(route.kind,route.a,route.b,route.via)

func old_hose(w:Bench)->Dictionary:
	var route:=hose()
	check(Routing.fit(w,w.net,route)=="","Reference pipe")
	return route

func cable(w:Bench,route:Dictionary)->int:
	return w.net.link_cost("pipe",2,3,1,route.via).cable

func room(w:Bench,kind:String)->Dictionary:
	var port:Dictionary=w.net.machines[3]
	var yaw:=roundi(port.yaw/(PI*.5))
	var pos:Vector3=port.pos+Layout.turn(Vector3.BACK*(5.+w.hab.catalog[kind].size.z*.5),yaw)
	return {"id":48,"kind":kind,"pos":pos,"yaw":yaw}

func rotated(turn:int)->void:
	var w:=fixture(turn)
	var shell:=Routing.rear_bay(w.hab,w.net.machines[3]).grow(.24)
	var old:=old_hose(w)
	var before:=track(w,old)
	check(Routing.cuts(shell,before) and cable(w,old)==6,"Old six-harness hose crosses the rear bay")
	var route:=hose()
	var err:=Design.validate(w,w.net,route)
	var path:=track(w,route)
	print("BAY ",turn," ",w.net.distance(before)," -> ",w.net.distance(path)," m ",err)
	check(err=="" and not Routing.cuts(shell,path),"Automatic bypass "+str(turn))
	check(cable(w,route)==6 and route.automatic,"No higher starter bill")
	check(w.net.links.is_empty(),"Preview creates no line")
	var manual:=old.duplicate(true)
	manual.automatic=false
	err=Design.validate(w,w.net,manual)
	check(err=="" and track(w,manual)==before,"A manual support is not silently moved")
	for kind in ["room","control","crew_wing","workshop","corridor","airlock","shaft","bend","crossway"]:
		var part:=room(w,kind)
		var bounds:=w.hab.bounds(part).grow(.24)
		check(Routing.cabin(w.hab,part) and not Routing.cuts(bounds,path),"Free socket for "+kind)
		if not Routing.cuts(bounds,before):continue
		var panels:=[]
		var boxes:=[]
		Design.pending_geometry(w,{"parts":[{},part],"built":{}},[0],panels,boxes)
		check(panels==[part],"Retain unpaid "+kind)
		err=Design.validate(w,w.net,manual,panels,0,boxes)
		check(err!="" and track(w,manual)==before,"Refuse manual crossing "+kind)
		w.hab.index_piece(part)
		err=Design.validate(w,w.net,manual)
		check(err!="","Refuse built crossing "+kind)
		var fresh:=hose()
		err=Design.validate(w,w.net,fresh)
		check(err=="" and not Routing.cuts(bounds,track(w,fresh)),"Route around built "+kind)
		w.hab.erase_piece(part)
	check(w.net.wire(4,"pipe",2,3,"water",1,old.via)=="","Legacy line fixture")
	var line:Dictionary=w.net.links[4]
	line.packets=[{"item":"water","sent":-1.,"duration":4.},{"item":"water","sent":-.2,"duration":4.}]
	line.enabled=false
	line.priority=2
	line.delivered=7
	line.history=[-18.,-3.]
	var saved:=line.duplicate(true)
	var quote:=w.net.route_change(line,false)
	err=Design.validate(w,w.net,quote,[],4,[],true)
	check(err=="" and w.net.preview_change(quote)=="","Rework review "+err)
	check(line==saved and quote.path==path,"No live changes on review")
	w.net.apply_change(quote)
	check(line.path==path and line.head>0. and line.filter=="water","Commission bypass")
	check(line.history==saved.history and line.delivered==7 and not line.enabled and line.priority==2,"Keep policy and deliveries")
	check(line.packets.size()==2 and line.packets[0].duration==line.transit,"Parcels retimed")
	for i in 2:
		var packet:Dictionary=line.packets[i]
		check(is_equal_approx(-packet.sent/packet.duration,[.25,.05][i]),"Packet fraction")
	var again:=w.net.route_change(line,false)
	err=Design.validate(w,w.net,again,[],4,[],true)
	check(err=="" and track(w,again)==line.path,"Repeated fit is stable")
	w.free()

func cost_and_grade()->void:
	var w:=fixture(0,106.)
	var old:=old_hose(w)
	var route:=hose()
	var err:=Design.validate(w,w.net,route)
	check(err=="" and track(w,route)==track(w,old) and cable(w,route)==5,"Keep the five-harness first connection")
	var priced:=hose()
	err=Design.validate(w,w.net,priced,[],0,[],true)
	var shell:=Routing.rear_bay(w.hab,w.net.machines[3]).grow(.24)
	check(err=="" and cable(w,priced)==6 and not Routing.cuts(shell,track(w,priced)),"Only the reviewed detour adds a harness")
	var built:=room(w,"crew_wing")
	w.hab.index_piece(built)
	var must:=hose()
	err=Design.validate(w,w.net,must)
	check(err=="" and track(w,must)==track(w,priced),"Installed wing is not optional")
	w.stone=AABB(Vector3(3.,-1.,-22.),Vector3(6.,8.,6.))
	err=Design.validate(w,w.net,hose())
	check("terrain" in err,"Blocked detour cannot cross a ridge")
	w.hab.erase_piece(built)
	var original:=hose()
	err=Design.validate(w,w.net,original)
	check(err=="" and track(w,original)==track(w,old),"Unbuilt bay does not prevent the first water line")
	err=Design.validate(w,w.net,hose(),[],0,[],true)
	check("terrain" in err and w.net.links.is_empty(),"Explain unworkable reroute")
	var too_high:=hose()
	too_high.via=[Vector3(0.,20.,0.)]
	check("12 m" in Design.validate(w,w.net,too_high),"Preserve early head limit")
	w.free()

func ramp(turn:int)->void:
	var w:=fixture(turn,40.)
	var bay:=Routing.rear_bay(w.hab,w.net.machines[3]).grow(.24)
	var width:=Layout.turn(Vector3(2.05,2.15,6.3),turn).abs()
	var centre:Vector3=w.net.machines[3].pos+Layout.turn(Vector3(0.,0.,11.75),turn)
	var step:=AABB(centre-width*.5,width)
	for review in [false,true]:
		var target:=hose()
		var reason:=Design.validate(w,w.net,target,[],0,[],review)
		var path:=track(w,target)
		print("RAMP ",turn," ",review," ",w.net.distance(path)," ",reason)
		check(reason=="" and cable(w,target)==3,"Preserve three-harness supply")
		check(not Routing.cuts(step.grow(.24),path),"Walkable front slope in orientation "+str(turn))
		check(not Routing.cuts(bay,path),"Rear space at the same price")
	w.free()

func occupied()->void:
	var w:=fixture(0,102.)
	var old:=old_hose(w)
	var installed:=room(w,"room")
	w.hab.index_piece(installed)
	var shell:=w.hab.bounds(installed).grow(.24)
	check(Routing.cuts(shell,track(w,old)),"Reference pipe enters installed room")
	for stone in [AABB(),AABB(Vector3(3.,-1.,-22.),Vector3(6.,8.,6.))]:
		w.stone=stone
		var route:=hose()
		var err:=Design.validate(w,w.net,route,[],0,[],true)
		print("REPAIR ",w.net.distance(track(w,route))," ",err)
		check(err=="" and not Routing.cuts(shell,track(w,route)),"Repair a paid cabin")
		check(cable(w,route)==5,"An occupied socket needs no extra vacant bay")
	w.free()

func staging()->void:
	var w:=fixture(0)
	var first:=room(w,"room")
	var next:=first.duplicate()
	next.pos+=Vector3.FORWARD*8.
	var plan:={"built":{0:2,1:3},"parts":[{},{},first,next]}
	w.works.plans[19]=plan
	var panels:=[]
	var boxes:=[]
	var route:=hose()
	Design.pending_for_line(w,route,panels,boxes)
	check(panels==[first,next],"Find unfinished rooms through a paid endpoint")
	var err:=Design.validate(w,w.net,route,panels,0,boxes,true)
	check(err=="","Reroute around both stages "+err)
	for p in panels:
		check(not Routing.cuts(w.hab.bounds(p).grow(.24),track(w,route)),"Preserve later footprint")
	plan.built={0:12,1:13}
	panels.clear()
	Design.pending_for_line(w,route,panels,boxes)
	check(panels.is_empty(),"Independent outlines are not physical barriers")
	w.free()

func coverage(remote:bool)->void:
	var w:=fixture(0,60. if remote else 114.)
	var old:=old_hose(w)
	w.works.sites[9]={"pos":Vector3(-22.,1.,3.)}
	w.actor.position=Vector3(-51.,1.,4.)
	var area:=Design.work_area(w,9 if remote else 0,64.)
	var wide:=hose()
	check(Design.validate(w,w.net,wide)=="","Unconstrained hose")
	check(Design._in_reach(old.via,area) and not Design._in_reach(wide.via,area),"Only the detour exceeds reach")
	var near:=hose()
	var err:=Design.validate(w,w.net,near,[],0,[],false,area)
	check(err=="" and track(w,near)==track(w,old),"Optional bay never costs a working reach")
	var part:=room(w,"crew_wing")
	var required:=hose()
	err=Design.validate(w,w.net,required,[part],0,[],false,area)
	check(err=="" and track(w,required)==track(w,wide),"Mandatory detour remains subject to the real reach check")
	w.free()

func drawn_path()->void:
	var panel:=Rect2(17.,30.,300.,300.)
	var room:=Sheet.footprint(AABB(Vector3(-7900.,9.,7380.),Vector3(8.,4.,12.)))
	check(room.size==Vector2(8.,12.),"Plan uses the horizontal footprint")
	var scale:=Sheet.project(panel,room)
	var printed:Rect2=scale*room
	check(printed.get_center().distance_to(panel.get_center())<.05 and panel.encloses(printed),"Center a room near the edge of the colony")
	check(is_equal_approx(scale.x.x,scale.y.y) and scale.x.x>0.,"Same metres on both grid axes")
	var center:=panel.get_center()
	var delta:=Vector2.RIGHT*8100.
	var line:=Sheet.clipped(panel,center+delta,center-delta)
	check(line.size()==2 and line[0].is_equal_approx(center+Vector2.RIGHT*150.) and line[1].is_equal_approx(center-Vector2.RIGHT*150.),"Preserve the direction of a crossing from off the sheet")
	check(Sheet.clipped(panel,Vector2.ZERO,delta).is_empty(),"Clipped-out link cannot cover the bill")
	check(Sheet.clipped(panel,center,center).is_empty(),"A vertical lift has no horizontal projection")
	var partial:=Sheet.clipped(panel,center,center+Vector2(500.,500.))
	check(partial==PackedVector2Array([center,panel.end]),"Clip a diagonal exactly at the corner")

func _initialize()->void:
	drawn_path()
	for turn in 4:rotated(turn)
	cost_and_grade()
	for turn in 4:ramp(turn)
	occupied()
	staging()
	coverage(false)
	coverage(true)
	print("Cabin routing   ",checks," checks   ",errors," failures")
	quit(int(errors>0))
