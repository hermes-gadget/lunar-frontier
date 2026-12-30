extends SceneTree
## Headless geology, field equipment and local hose placement. Fresh surveys
## only. No game save, automatic playthrough, or artificial material grants.
const Region:=preload("res://scripts/frontier/geo/region.gd")
const Network:=preload("res://scripts/frontier/industry/network.gd")
const View:=preload("res://scripts/frontier/industry/view.gd")
const Tap:=preload("res://scripts/frontier/industry/ice_tap.gd")
const Trim:=preload("res://scripts/frontier/geo/relief_case.gd")
const Readouts:=preload("res://scripts/frontier/ui/readouts.gd")
const Locator:=preload("res://scripts/frontier/ui/locator.gd")
const Design:=preload("res://scripts/frontier/sim/design.gd")
var errors:=0
var checks:=0
var sites_checked:=0
var maximum_rise:=0.
var tested_pairs:={}

class EmptySky:
	func flight_conflict(_bounds)->String:return ""
	func path_conflict(_line)->String:return ""

class EmptyCrew:
	func positions()->Array:return []

class Site extends Node:
	var geo:=Region.new()
	var net:=Network.new()
	var hab:=preload("res://scripts/frontier/hab/habitat.gd").new()
	var works:=preload("res://scripts/frontier/sim/works.gd").new()
	var crew:=EmptyCrew.new()
	var actor:={"position":Vector3.ZERO}
	var freight:={"carrier":null,"transit":EmptySky.new(),"cards":{}}
	var port:={"cards":{}}
	var caches:={}
	func era()->int:return 0
	func initialize()->void:
		geo.configure(7118,0)
		hab.height_at=geo.height_at
		hab.floor_at=geo.floor_at
		hab.solid=geo.solid
		works.setup(self)

func check(ok:bool,label:String)->void:
	checks+=1
	if ok:return
	errors+=1
	if errors<=18:push_error(label)

func _initialize()->void:_run.call_deferred()

func _powered_site(w:Site,rig:Dictionary,home:Dictionary)->bool:
	# Look for an ordinary local power bay clear of both pieces and the
	# airlock. Check each cable against the real tier-one route validator.
	for direction:float in [-1.,1.]:
		for reach:float in [9.,13.,17.]:
			var sun_at:Vector3=rig.pos+w.hab.turn(Vector3(0,0,reach*direction),rig.yaw)
			var bank_at:Vector3=sun_at+w.hab.turn(Vector3(7.,0,0),rig.yaw)
			sun_at.y=w.geo.height(sun_at.x,sun_at.z)
			bank_at.y=w.geo.height(bank_at.x,bank_at.z)
			var panel:=w.works.snap("solar",sun_at,rig.yaw,false,0)
			if w.works.check(panel,[rig,home])!="":continue
			var bank:=w.works.snap("battery",bank_at,rig.yaw,false,0)
			if w.works.check(bank,[rig,home,panel])!="":continue
			w.net.add(3,"solar",panel.pos,panel.yaw*PI*.5)
			w.net.add(4,"battery",bank.pos,bank.yaw*PI*.5)
			var ok:=true
			for terminal in [1,2,4]:
				var cable:={"kind":"power","a":3,"b":terminal,"tier":1,"filter":"","via":[]}
				if Design.validate(w,w.net,cable)!="":ok=false
			w.net.remove(4)
			w.net.remove(3)
			if ok:return true
	return false

func _pair(w:Site,source:Dictionary)->bool:
	w.net=Network.new()
	w.hab.pieces.clear()
	for yaw in 4:
		var rig:=w.works.snap("oxy_station",source.pos+Vector3.BACK*1.4,yaw,false,0)
		if rig.get("seam")!=source.id or w.works.check(rig)!="":continue
		w.net.add(1,"oxy_station",rig.pos,yaw*PI*.5,"frost")
		for span in [12.,16.,20.,24.]:
			w.hab.pieces.clear()
			var site:Vector3=rig.pos+w.hab.turn(Vector3.RIGHT*span,yaw)
			site.y=w.geo.height(site.x,site.z)
			var home:=w.works.snap("hearth",site,yaw,false,0)
			if w.works.check(home,[rig])!="":continue
			w.hab.pieces[2]=home
			w.net.consumer(2,home.pos,1.076,0,w.hab.catalog.hearth.size,home)
			var hose:={"kind":"pipe","a":1,"b":2,"tier":1,"filter":"water","via":[]}
			if Design.validate(w,w.net,hose)!="":continue
			if not _powered_site(w,rig,home):continue
			var route:=w.net.path("pipe",1,2,hose.via)
			for p in route:
				maximum_rise=maxf(maximum_rise,p.y-route[0].y)
			check(maximum_rise<=12.,"Hose rise respects the pump head")
			sites_checked+=1
			return true
		w.net.remove(1)
	return false

func _survey(w:Site,seed_value:int)->void:
	var g:=w.geo
	if seed_value!=7118:
		var bed:=Region.Bed.new()
		bed._map=g.bed._map
		bed._drift=g.bed._drift
		g.bed=bed
		g.survey=Region.Survey.new()
		g.survey.generate(bed,seed_value,{})
		g.deposits=g.survey.deposits
		g.caves=g.survey.caves
	var relief:=g.rescue_sites()
	check(relief.size()==5,"One supply site per district")
	for i in 5:
		var home:=g.survey.landings[i]
		g.spawn=home
		w.actor.position=home
		var label:="%s %d"%[Region.SPAWNS[i],seed_value]
		var box:=relief[i]
		check(box.is_finite() and box.distance_to(home)<160.,label+" reachable emergency case")
		check(g.nearest("",box,1)[0].pos.distance_to(box)>8.95,label+" case separated from resources")
		var hits:=g.nearest("frost",home,2,"frost")
		check(hits.size()==2,label+" two ice prospects")
		for hit in hits:
			var pos:Vector3=hit.pos
			var d:=pos.distance_to(home)
			check(d>=60. and d<=120.,label+" reachable lens at %.1fm"%d)
			check(hit.amount==-1 and hit.tier==0 and g.take(hit.id,30)==0,label+" permanent, never hand-mineable")
			check(g.nearest("",pos,1,"",{hit.id:true})[0].pos.distance_to(pos)>8.95,label+" clear of competing resources")
			var level:=home.y
			var grade:=0.
			var n:=ceili(Vector2(pos.x-home.x,pos.z-home.z).length())
			for step in range(1,n+1):
				var p:=home.lerp(pos,float(step)/n)
				var y:=g.height(p.x,p.z)
				grade=maxf(grade,absf(y-level))
				level=y
			check(grade<=.521 and absf(home.y-pos.y)<=7.,label+" EVA path")
			var footprint:=0.
			for j in 8:
				var p:=pos+Vector3.RIGHT.rotated(Vector3.UP,TAU*j/8.)*1.65
				footprint=maxf(footprint,absf(g.height(p.x,p.z)-pos.y))
			check(footprint<.181,label+" pump footprint")
			if pos not in tested_pairs:
				tested_pairs[pos]=_pair(w,hit)
			check(tested_pairs[pos],label+" reachable Hearth + hose + solar and bank "+str(pos))
		check(g.nearest("ice",home,1,"seam")[0].pos.distance_to(home)>760.,label+" no moved industrial ice")
		check(g.survey.taken.is_empty(),label+" no consumption by scanner or manual extraction")

func _equipment(w:Site)->void:
	var n:=Network.new()
	var at:=Vector3(622.,14.,-937.)
	check(n.add(1,"oxy_station",at,PI*.5,"frost"),"Rotated station")
	var view:=View.new()
	root.add_child(view)
	view.setup(n,0)
	view.refresh(at)
	var rig:Tap=view.stations[1].rig
	var stencils:={}
	for face in rig.get_children():
		if face is MeshInstance3D and face.mesh is TextMesh:
			stencils[face.mesh.text]=face.transform*face.mesh.get_aabb()
	for word in ["HAND / DC","EVA","SUIT","CRANK"]:
		check(stencils.has(word) and stencils[word].size.y>.059,word+" legible console stencil")
	if stencils.has("SUIT") and stencils.has("CRANK") and stencils.has("HAND / DC"):
		check(stencils.SUIT.position.y>Tap.COUPLING.y+.213 and stencils.SUIT.end.y<Tap.DIAL.y-.278,"Suit legend between coupling and gauge")
		check(stencils.CRANK.end.y<Tap.SUPPLY_ROW-.0425 and stencils["HAND / DC"].position.y>Tap.SUPPLY_ROW+.0425,"Power lamps clear of both labels")
	check(view.valve_at(1).distance_to(rig.to_global(Tap.COUPLING))<.0002,"Rotated suit socket")
	check(n.port(1,"pipe",true).distance_to(rig.to_global(Tap.WATER))<.0002,"Hose outlet matches pipe")
	check(not rig._hose.visible and not rig._connected,"No unconnected hose")
	var endpoint:=view.valve_at(1)+Vector3(-1.4,.3,.2)
	view.dock(1,.5,endpoint)
	var arm:=rig._arm.rotation.z
	n.step(.3)
	view.refresh(at)
	check(not is_equal_approx(arm,rig._arm.rotation.z),"Moving hand drive")
	check(rig._hose.visible and is_zero_approx(rig._needle.rotation.z),"Gauge reads half a tank")
	view.dock(1,1.,endpoint)
	check(is_equal_approx(rig._needle.rotation.z,2.21),"Gauge reaches full")
	view.dock(0,0.,Vector3.ZERO)
	check(not rig._hose.visible and not rig._connected,"Disconnect retracts hose")
	var preview:=view._station(n.machines[1],true)
	check(preview is Tap and not preview.has_node("Footing") and not preview.has_node("SuitLine"),"Placement preview does not collide or run the pump")
	preview.free()
	view.free()
	w.caches={-10001:{"id":-10001,"pos":at,"rescue_cache":true,"stock":{"ration":2}},
		4:{"id":4,"pos":endpoint,"rescue":true,"stock":{"iron":4}},5:{"id":5,"pos":endpoint,"stock":{"plate":1}}}
	var rows:=Readouts.status(w,5)
	check(rows.size()==2 and rows[0].pin.id==4 and rows[1].pin.id==-10001,"Only marked cases in the map register, recovery first")
	check(rows[1].detail.contains("2 rations") and not rows[1].pin.name.contains("-"),"Case count and readable label")
	check(rows[0].detail=="4 × "+w.net.items.iron.name,"Lost pack uses the catalogue name and actual quantity")
	w.caches[4].stock={"plate":4,"iron":4,"ration":2}
	var multi:=Readouts.status(w,5)
	check(multi[0].detail==rows[0].detail+"   +2 more" and multi[0].pin==rows[0].pin,"Tied stacks have stable names without changing the marker")
	w.caches[4].stock.plate+=1
	check(Readouts.status(w,5)[0].detail=="5 × "+w.net.items.plate.name+"   +2 more","Map shows the largest remaining stack")
	w.caches[4].stock={"iron":4}
	var supply:=Locator.stock_pin(w,-10001,"Emergency ration")
	check(Locator._title(w,-10001)=="Emergency rations" and Readouts.source_number(w,-10001)=="001","Nearest stock and local holds share the map label")
	check(Readouts.source_number(w,4)=="004" and Readouts.source_number(w,10001)=="10001","Real IDs above 9999 keep their digits")
	check(supply==rows[1].pin and supply.name.ends_with("001"),"A supply case has the same pin from its item and the atlas")
	var pack:=Locator.stock_pin(w,4,"Iron")
	check(pack.id==4 and pack.name.begins_with(rows[0].pin.name) and pack.name.ends_with("Iron"),"A recovery pin names both the lost pack and the sought item")
	var plain:=Locator.stock_pin(w,5,"Pressed plate")
	check(plain.id==5 and plain.name=="Pressed plate · 005" and not plain.has("site"),"A dropped stack keeps the selected part and case identity")
	for id in w.caches:
		var node:=Node3D.new()
		Trim.decorate(node,w.caches[id])
		check((node.get_child_count()==1)==(id!=5),"Ordinary drops distinct from marked field cases")
		node.free()

func _run()->void:
	var w:=Site.new()
	w.initialize()
	var seeds:=[7118,931,17,142139,606183,2147483647,0,44324,305941,489,55182,613,337922,912,5543,86857]
	for number in seeds:_survey(w,number)
	_equipment(w)
	w.geo.free()
	w.free()
	print("%d seeded districts · %d distinct Hearth/station pairs · max hose rise %.2f m · %d checks, %d failures"%[seeds.size()*5,sites_checked,maximum_rise,checks,errors])
	quit(1 if errors else 0)
