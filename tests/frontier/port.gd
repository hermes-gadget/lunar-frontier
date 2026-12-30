extends SceneTree
const Network=preload("res://scripts/frontier/industry/network.gd")
const Port=preload("res://scripts/frontier/port/spaceport.gd")

class StaleSelection extends Control:
	var context:={"id":1}
	var message:=""
	func current()->Dictionary:return {"details":{"held":true}}
	func tip(description:String)->void:message=description

class Fixture extends Node3D:
	signal milestone(event:String)
	var net:=Network.new()
	var port:=Port.new()
	var works=self
	var timers:={}
	var geo=self
	var actor=self
	var camera:=Camera3D.new()
	var quality:=0
	var particles:=0
	var lighting:=preload("res://scripts/world/lighting.gd").new()
	var channel:=preload("res://scripts/audio/watch_channel.gd").new()
	var audio=self
	var career:={"crew":3,"staff_ok":true,"stable":0.,"era":7}
	var elapsed:=0.
	var sandbox:=false
	var unlimited:=false
	var events:=[]
	var message:=""
	var obstruction:=0
	func solid(point:Vector3)->bool:
		return obstruction>0 and is_equal_approx(point.y-port.stations[1].pos.y,float(obstruction))
	func height(_x:float,_z:float)->float:return 0.
	func texture()->Texture2D:return null
	func nearest(_key:String,_pos:Vector3)->int:return 0
	func mute_field()->void:pass
	func power(id:int)->bool:return net.machines[id].powered
	func report(label:String,detail:String)->void:message=label+" "+detail
	func _ready()->void:
		add_child(port)
		add_child(camera)
		add_child(channel)
		add_child(lighting)
		lighting.setup(ShaderMaterial.new(),0)
		lighting.direction=Vector3(1.,.1,0.).normalized()
		milestone.connect(func(event):events.append(event))
		port.setup(self)
		var i:=0
		for key:String in ["pad","assembly_hall","telemetry","depot","tank","tank"]:
			i+=1
			var pos:=Vector3(15.*i,0.,0.)
			if key in port.cards:port.install({"id":i,"kind":key,"pos":pos,"yaw":1})
			else:net.add(i,key,pos,0.)
			net.machines[i].powered=true
		net.deposit(4,"tanker",4)
		net.deposit(5,"oxygen_liquid",96)
		net.deposit(6,"hydrogen_liquid",96)

class DistrictYard extends Fixture:
	var districts:=preload("res://scripts/frontier/sim/districts.gd").new()
	var hab=self
	var survival=self
	var valve_open:=true
	var grace:=0.
	func proven(id:int)->bool:return id==11
	func usable(id:int)->bool:return id==11 and valve_open
	func working(id:int)->bool:return id==11
	var sites:={}
	var pieces:={}
	# A named flight apron also draws its landing district in the downlink.
	const SPAWNS:=["Landing Bench"]
	var survey:={"landings":[Vector3.ZERO]}
	func site_name(id:int)->String:return "Hearth H01" if id in pieces else ""
	var revision:=0

	func _ready()->void:
		super._ready()
		districts.setup(self)
		for id:int in [11,12]:
			var pos:=Vector3(-80 if id==11 else 40,0,30)
			pieces[id]={"id":id,"kind":"hearth","pos":pos}
			net.consumer(id,pos,1.,0,Vector3.ONE,pieces[id])
			districts._entry(id)

	func shelter(affected:Array,air_loss:=false)->void:
		sites=pieces.duplicate()
		sites.merge(port.stations)
		revision+=1
		districts.assignments.clear()
		for id:int in affected:districts.assignments[id]=11
		districts.homes[11].refuge=not air_loss and not affected.is_empty()
		districts.homes[11].air_stop=air_loss
		districts.refresh()

var failed:=0
var checks:=0
func check(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error(msg)

func _init()->void:call_deferred("run")

func _shelter(w:DistrictYard)->void:
	var port:=w.port
	var manifest:Dictionary=port.manifests[1]
	manifest.loading=true
	for id in [1,2,3]:
		w.shelter([id])
		var reason:String=port.flight_status(1).facility_hold
		check(reason.contains("Refuge at Hearth H01 · 011") and port.launch(1)==reason and not port.in_flight(),"Check the actual watch at pad, hall and control %d"%id)
		if id!=1:check(reason.begins_with("Hall 002" if id==2 else "Control 003"),"Identify the affected support site")
		port._fill(1)
		check(manifest.stock.is_empty() and manifest.paid.is_empty() and w.net.machines[4].stock.tanker==4,"Sheltered facilities never reserve a flight set")
	w.shelter([3],true)
	check(port._block(1).contains("Oxygen empty"),"An empty breathing reserve stops the control watch before supplies are spent")
	port.install({"id":7,"kind":"telemetry","pos":Vector3(126,0,0),"yaw":0})
	w.net.machines[7].powered=true
	check(port._block(1).contains("Control 003"),"A live dish outside 110 metres cannot cover the flight")
	port.install({"id":8,"kind":"telemetry","pos":Vector3(90,0,30),"yaw":0})
	port.install({"id":9,"kind":"assembly_hall","pos":Vector3(90,0,-30),"yaw":0})
	port.install({"id":10,"kind":"pad","pos":Vector3(80,0,0),"yaw":0})
	w.shelter([2,3])
	w.net.machines[8].powered=true
	w.net.machines[9].powered=false
	w.net.machines[10].powered=true
	check(port._block(1).contains("Hall 002"),"Unpowered substitute hall remains ineligible")
	w.net.machines[9].powered=true
	check(port._support(1,"assembly_hall")==9 and port._support(1,"telemetry")==8 and port._block(1)=="","Choose eligible alternate support buildings from a staffed district")
	w.shelter([1,2,3])
	check(port._block(1)!="" and port._block(10)=="" and port.ready_site(),"Only the affected departure is held")
	for id in [10,9,8,7]:
		port.remove(id)
		w.net.remove(id)
	w.shelter([])
	manifest.loading=false

func run()->void:
	var w:=DistrictYard.new()
	root.add_child(w)
	var port:=w.port
	_shelter(w)
	var pilot:=preload("res://scripts/frontier/sim/pilot_record.gd").new()
	pilot.checklist={"trip":{"item/tanker":1,"item/cell":1}}
	port.cargo_loaded.connect(pilot.credit)
	check(port.ready_site(),"Operational service buildings")
	w.obstruction=108
	check(port._obstruction(1)==108 and port._block(1).contains("above"),"Survey reports the same obstruction that blocks loading")
	w.obstruction=0
	var pad:Dictionary=w.net.machines[1]
	pad.enabled=false
	w.timers[1]=9.3
	check(port._block(1).contains("commissioning 10 s"),"Commissioning timer takes precedence over breaker")
	w.timers.clear()
	check(port._block(1).contains("breaker open"),"Report a user-isolated pad")
	pad.enabled=true
	pad.tripped=true
	pad.heat=77.
	check(port._launch_hold(1).contains("77 °C") and port._block(1).contains("<45 °C"),"Remote thermal hold even on the tick of a trip")
	check(port._service_note(1).contains("radiator"),"Suggest sustainable heat rejection")
	pad.tripped=false
	pad.heat=35.
	check(not port.loaded() and port.launch(1)!="","Block empty pad")
	port.manifests[1].loading=true
	check(pilot.checklist.trip["item/tanker"]==1,"Selecting a service is not a withdrawal")
	port.step(10.)
	check(pilot.checklist.trip=={"item/cell":1},"Paid tanker credited independently of other supplies")
	w.net.machines[2].powered=false
	check(port._block(1).begins_with("Hall 002"),"Identify the failed support station")
	port.step(10.)
	check(port.manifests[1].stock.oxygen_liquid==10 and not port.ready_site(),"Power loss stops service")
	w.net.machines[2].powered=true
	port.step(14.)
	var click:=StaleSelection.new()
	port.invoke(click,"launch",false)
	check(click.message.begins_with("Ready now") and not port.in_flight() and port.loaded(1),"A former Check hold selection requires explicit launch confirmation")
	click.free()
	w.shelter([3])
	check(port.launch(1).contains("Control 003") and not port.in_flight() and port.manifests[1].paid==Port.PARTS,"A loaded flight retains all paid cargo on a last-second control hold")
	w.shelter([])
	check(port.loaded() and port.launch(1)=="","Qualified for launch")
	w.shelter([1,2,3])
	check(port.in_flight() and port.can_remove(1)!="","Lock pad")
	port.step(6.)
	var snapshot:Dictionary=bytes_to_var(var_to_bytes(port.snapshot()))
	port.restore(snapshot)
	check(port.in_flight(),"Save preserves active flight")
	await process_frame
	port.step(18.)
	port.step(17.)
	port.skip()
	port.skip()
	check(port.flights==1 and w.events.size()==1 and not port.loaded(),"Shelter after launch and restore still delivers exactly one real docking")
	w.shelter([])
	await process_frame
	w.career.era=8
	# The flight director checks actual postings even between career polls.
	w.districts.roster={0:11,1:11,2:11}
	w.career.housing={"by_home":{11:{"bunk":11,"mess":11,"clinic":13,"lab":14,"greenhouse":15}}}
	w.net.machines[11].stock.life_kit=3
	port.manifests[1].loading=true
	port.step(24.)
	check(not port.loaded(),"Repeat requires automatic turnaround")
	port.manifests[1].automatic=true
	port.step(24.)
	w.valve_open=false
	check(port.launch(1).contains("Restore water and power at Hearth H01 · 011") and port.loaded() and not port.in_flight(),"Live valve state blocks launch without consuming the paid load")
	w.valve_open=true
	check(port.launch(1)=="","Service launch")
	port.skip()
	await process_frame
	port.step(24.)
	check(port.launch(1)!="","Hold Mars departure for crew")
	w.career.stable=300.
	check(port.launch(1)=="","Mars launch")
	for time:float in [16.,24.,36.,55.,69.,84.,96.,106.]:port.step(time-port._voyage.get("seconds",0.))
	check(port.flights==3 and w.events==["tanker_1","tanker_2","departure"],"Only one Mars departure")
	check(w.net.machines[4].stock.tanker==1 and w.net.machines[5].stock.oxygen_liquid==24,"Three paid flights")
	await process_frame
	check(port.launch(1,true)=="","Replay")
	port.skip()
	check(port.flights==3 and w.events.size()==3 and port.history.size()==3,"No credit on replay")
	port.step(24.)
	check(port.Trials.earned(port.history).is_empty(),"No challenge credit for flight three or its replay")
	await process_frame
	# Flight 03 delivered, but an interrupted watch has only just restarted.
	w.career.stable=52.
	w.elapsed=7100.
	check(port.loaded() and port.launch(1)=="","A fourth paid load can depart after the replay")
	port.skip()
	check(port.flights==4 and w.events.back()=="tanker_4" and port.history.back().spent==Port.PARTS,"One more real receipt")
	check(port.Trials.earned(port.history)==[0] and "Daybreak" in w.message,"Earn a single-pad speed print once")
	check(port.needs_watch_after_flight() and "crew watch" in w.message and "Orders" in w.message,
		"The print notice keeps the unfinished crew watch visible")
	w.message=""
	await process_frame
	var before:=port.history.duplicate(true)
	check(port.launch(1,true,4)=="","Review the record flight")
	port.skip()
	check(port.history==before and port.Trials.earned(port.history)==[0],"Replays never start a new window or add a second flight")
	check("Daybreak" not in w.message,"Record replay does not announce an already owned print")
	w.net.deposit(4,"tanker",1)
	w.net.deposit(5,"oxygen_liquid",24)
	w.net.deposit(6,"hydrogen_liquid",24)
	port.step(24.)
	check(port.remove(1)==Port.PARTS and port.remove(1)=={},"Return real fifth cargo once")
	# Allow the audio thread to consume stop requests before scene teardown.
	OS.delay_msec(150)
	w.queue_free()
	await process_frame
	print("Port: %d checks, %d failures"%[checks,failed])
	quit(int(failed>0))
