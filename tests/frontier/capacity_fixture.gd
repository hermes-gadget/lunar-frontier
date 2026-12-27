extends RefCounted
## A deterministic stress fixture, not a campaign save or a placement test.
## These yards bypass site survey and material spending, but use real
## industrial nodes, recipes, links, pressure zones and scheduled freight.
const Bed=preload("res://scripts/frontier/geo/bedrock.gd")
const SEED:=115810
const CENTRES:=[
	Vector2(14.,-16.),Vector2(-348.3466,-1368.296),Vector2(1250.,570.),Vector2(-2400.,930.),
	Vector2(-3250.,-1810.),Vector2(-1200.,2100.),Vector2(1800.,-950.),Vector2(2450.,2350.),
	Vector2(-4200.,-4200.),Vector2(3250.,350.)]
# A 20-machine unit. Four feed lines produce porous filters, frames, oxygen
# and hydrogen, and ceramic tiles. Extra feed stock starts each line primed.
const MACHINES:=[
	["digger","ore"],["press","ceramic"],["press","filter"],["depot"],["battery"],
	["digger","ore"],["press","press"],["depot"],["fission"],["radiator"],
	["digger","ice"],["purifier","purifier"],["tank"],["electrolyser","electrolyser"],["tank"],
	["digger","ore"],["press","tiles"],["depot"],["tank"],["tracking"]]
const LINKS:=[
	[0,1,"ore"],[1,2,"ceramic"],[2,3,"filter"],[5,6,"ore"],[6,7,"frame"],
	[10,11,"ice"],[11,12,"water"],[12,13,"water"],[13,14,"oxygen"],[13,18,"hydrogen"],
	[15,16,"ore"],[16,17,"tiles"]]
var w:Node
var homes:=[]
var stations:=[]
var views:=[]
var fault:=""
var first:int
var remote:int

func _install(kind:String,at:Vector3,recipe:="",yaw:=0)->int:
	var p:={"pos":at,"kind":kind,"yaw":yaw,"color":0}
	if kind=="digger":p.ore=recipe
	if recipe!="":p.recipe=recipe
	var id:int=w.works._install(p)
	if recipe!="" and w.net.machines[id].recipe!=recipe:fault="Unable to register "+recipe
	return id

func _wire(a:int,b:int,cargo:="")->void:
	if fault!="":return
	var type:="power"
	if cargo!="":type="pipe" if w.net.items[cargo].fluid else "belt"
	var reason:String=w.net.wire(w.allocate(),type,a,b,cargo,2 if cargo!="" else 1)
	if reason!="":fault="Wire %d to %d %s %s"%[a,b,cargo,reason]

func _grade(centre:Vector2,width:float,depth:float)->Vector3:
	var p:Vector3=w.geo.ground(centre)
	# Use the archive's brush path. The timed reload reconstructs the
	# edited surface and collision sectors from these persistent edits.
	w.geo.bed.add(Bed.prepare({"mode":"grade","pos":p,"size":Vector3(width,40.,depth)}))
	return p

func _unit(n:int)->void:
	var group:int=n%CENTRES.size()
	var slot:int=n/CENTRES.size()
	var centre:Vector2=CENTRES[group]+Vector2(26.+(slot%4)*64.,(slot/4)*68.)
	var pad:=_grade(centre,44.,36.)
	var ids:=[]
	for j in MACHINES.size():
		var row:Array=MACHINES[j]
		var column:=j%5
		if j>=5 and j<10:column=[2,3,4,0,1][column]
		var location:=pad+Vector3(16.-column*8.,0.,-12.+8.*(j/5))
		var id:=_install(row[0],location,row[1] if row.size()>1 else "",2)
		ids.append(id)
	# Stagger the starts. Do not force simultaneous completions in every
	# district or add production shortcuts to the timed simulation.
	w.works.timers[ids[8]]+=float(n%13)*.5
	for j in ids.size():
		if j!=8:_wire(ids[8],ids[j])
	for row in LINKS:_wire(ids[row[0]],ids[row[1]],row[2])
	for stock in [[1,"ore",3],[2,"ceramic",3],[6,"ore",5],[11,"ice",3],[12,"water",10],[16,"ore",3]]:
		if w.net.deposit(ids[stock[0]],stock[1],stock[2])!=stock[2]:fault="Cannot prime "+stock[1]
	if n>=2:return
	var origin:Vector3=w.geo.ground(CENTRES[group])
	var stop:=_install("station",origin)
	stations.append(stop)
	_wire(ids[8],stop)
	if n==0:
		first=ids[7]
		if w.net.deposit(first,"frame",228)!=228:fault="Load origin depot"
	else:remote=ids[7]
	var home:=_grade(centre+Vector2(0,34),19.,26.)+Vector3.UP*.9
	var room:=_install("hearth",home)
	homes.append(room)
	_wire(ids[8],room)
	# Keep the camera on the graded edge, outside station structure and
	# beyond the rows of plant, at ordinary EVA eye height.
	var point:=pad+Vector3(-11.,.12,-17.)
	views.append({"name":"near" if n==0 else "remote","pos":point,"target":pad+Vector3.UP*1.7})
	if n==1:views.append({"name":"interior","pos":home+Vector3(0,.08,-2.8),"target":home+Vector3(1.1,1.4,2.5)})

func build(world:Node,machines:int)->String:
	w=world
	w._descend(20.)
	# Independent yards have no cross-yard machine links. Validate and
	# index each batch locally, then join the finished routes in order.
	# This keeps fixture setup out of the quadratic one-link-at-a-time
	# editor path. Both measured loops use the full runtime graph.
	var all_links:Dictionary=w.net.links
	for i in range(machines/MACHINES.size()):
		w.net.links={}
		_unit(i)
		if fault!="":return fault
		all_links.merge(w.net.links)
	w.net.links=all_links
	w.net._index()
	w.works.revision+=1
	w.geo.survey.settle()
	var via:=[]
	for f in [.065,.35,.68]:
		var pos:Vector2=CENTRES[0].lerp(CENTRES[1],f)
		via.append(_install("signal",w.geo.ground(pos)))
	var d=w.freight.transit
	var error:String=d.create(stations[0],stations[1],"frame",via)
	if error!="":return error
	var id:int=d.lines.keys()[0]
	d.lines[id].interval=0
	error=d.add_vehicle(id)
	if error!="":return error
	for stop in stations:d.stops[stop].rail_kw=6.
	# Position the observer in the first district before the saved-world
	# reload. Travel between observed yards is measured separately.
	pose(views[0])
	return ""

func pose(view:Dictionary)->void:
	var look:Vector3=view.target-view.pos-Vector3.UP*1.65
	w.actor.warp(view.pos,atan2(-look.x,-look.z),atan2(look.y,Vector2(look.x,look.z).length()))
	w.camera.transform=w.actor.eye_transform()
	w.camera.reset_physics_interpolation()

func status()->Dictionary:
	var recipes:=0
	var running:=0
	var powered:=0
	var installed:=0
	var packets:=0
	var transferred:=0
	var moving:=0
	var loads:=0
	var travel:=0.
	var active_homes:=0
	var lights:=0
	var links:={}
	for machine in w.net.machines.values():
		if machine.kind=="consumer":continue
		installed+=1
		if machine.powered:powered+=1
		if machine.recipe!="":
			recipes+=1
			if machine.running:running+=1
	for link in w.net.links.values():
		links[link.kind]=int(links.get(link.kind,0))+1
		packets+=link.packets.size()
		transferred+=link.delivered
	for car in w.freight.transit.fleet.values():
		if car.speed>.01:moving+=1
		loads+=car.load
		travel+=car.s
	for id in homes:
		if w.hab.breathable(w.works.sites[id].pos+Vector3.UP*.1) and w.works.power(id):active_homes+=1
		if w.hab_view.models.has(id):
			for light in w.hab_view.models[id].find_children("*","Light3D",true,false):
				if light.visible and light.light_energy>.001:lights+=1
	var output:=0
	for n in w.net.produced.values():output+=n
	return {"machines":installed,"powered":powered,"processors":recipes,"running":running,
		"connections":links,"consumers":w.net.machines.size()-installed,
		"parcels_made":output,"in_transit":packets,"transferred":transferred,
		"trains":w.freight.transit.fleet.size(),"moving":moving,"train_cargo":loads,"train_offset_m":travel,
		"powered_homes":active_homes,"lamps":lights,"edits":w.geo.bed.edits.size(),"clock_s":w.net.clock}
