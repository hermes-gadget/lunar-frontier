extends SceneTree
## Exercise live changes on real field models without loading a save.
const Hands:=preload("res://scripts/crew/field_hands.gd")
const View:=preload("res://scripts/frontier/industry/view.gd")
const Network:=preload("res://scripts/frontier/industry/network.gd")
const Launch:=preload("res://scripts/frontier/port/launch_hardware.gd")
const Finish:=View.Detail.Coatings
var _net:=Network.new()
var _view:=View.new()
var _checks:=0
var _failures:=0

class Survey extends Node3D:
	var geo:={"revision":0}
	var hab:={"revision":0}
	var grade:=0.
	var queries:=0

	func floor_at(_at:Vector3)->float:
		queries+=1
		return grade


func _initialize()->void:
	RenderingServer.render_loop_enabled=false
	_run.call_deferred()


func check(ok:bool,label:String)->void:
	_checks+=1
	if ok:return
	_failures+=1
	push_error(label)


func _first(part:MeshInstance3D)->int:
	for index in part.mesh.get_surface_count():
		var source:=part.mesh.surface_get_material(index)
		if source.resource_name in Finish.FINISHES:return index
	return -1


func _plants(survey:Survey)->void:
	var id:=0
	for kind:String in ["press","press","digger","smelter","assembler","tank"]:
		id+=1
		check(_net.add(id,kind,Vector3(id*8.,.37,0.),.37,"ore"),"Place "+kind)
	var original:=_net.snapshot()
	_view.setup(_net,0)
	_view.refresh(Vector3.ZERO)
	check(_view._mounts.visible and survey.queries==4*4,"Low surveys only the four nearby machines")
	check(_view._mounts._pieces.size()==4*4*2,"One compact shoe and stem per suspended Low foot")
	var plant:View.Plant=_view.stations[1].rig
	var other:View.Plant=_view.stations[2].rig
	var body:MeshInstance3D=plant.hinge.PressFrame
	var twin:MeshInstance3D=other.hinge.PressFrame
	var slot:=_first(body)
	check(slot>=0,"Authored frame has a supported finish")
	if slot<0:return
	var source:=body.get_active_material(slot)
	var lamp:Material=plant.lamp
	var colliders:=plant.find_children("*","CollisionShape3D",true,false)
	check(source is StandardMaterial3D and not plant.has_node(^"FixedServices"),"Low imports unchanged")
	var preview:=_view._station(_net.machines[1],true)
	check(not preview.has_node(^"FixedServices"),"No added preview silhouettes")
	check(not preview.has_node(^"ServiceLamp"),"No preview downlights")
	preview.free()
	var rim:=View.Rim.new()
	rim._set_layers(plant,true)
	plant.set_meta(&"in_terrain_shadow",true)
	_view.setup(_net,2)
	_view.refresh(Vector3.ZERO)
	var coated:=body.get_active_material(slot) as ShaderMaterial
	check(coated and coated.shader==Finish.HARD,"High coats the frame")
	check(coated==twin.get_active_material(slot),"Matching rigs share finish resources")
	check(body.mesh.surface_get_material(slot)==source,"No edits to source surfaces")
	for entry:Dictionary in _view.stations.values():
		var detail:=entry.rig.get_node_or_null(^"FixedServices") as MeshInstance3D
		check(detail and detail.mesh.get_surface_count()==1,"One hardware surface per near "+entry.model.kind)
		check(detail and detail.visibility_range_end<View.Detail.RANGE[2],"Cull before the distant shell")
		check(detail and detail.visibility_range_end>30.,"Continuous close hardware")
	check(plant.get_node("FixedServices").mesh==other.get_node("FixedServices").mesh,"Share hardware drawings")
	var tooling:=plant.hinge.Platen.get_node("DriveTools") as MeshInstance3D
	for part:MeshInstance3D in [plant.get_node("FixedServices"),tooling,plant.get_node("ServiceLamp")]:
		check((part.layers&View.Rim.INDIRECT)!=0 and (part.layers&View.Rim.DIRECT)==0,"Keep terrain shade after live upgrade")
	rim._set_layers(plant,false)
	plant.set_meta(&"in_terrain_shadow",false)
	check((tooling.layers&View.Rim.DIRECT)!=0 and (tooling.layers&View.Rim.INDIRECT)==0,"Keep the new drive on the daylight cycle")
	plant.sample(0.,0.,false,0.,"off")
	var height:=tooling.global_position.y
	plant.sample(1.,.5,true,0.,"live")
	check(is_equal_approx(height-tooling.global_position.y,.479),"The die retainers follow the full press stroke")
	check(tooling.mesh==other.hinge.Platen.get_node("DriveTools").mesh,"Pivots share hardware drawings")
	for name:String in View.Hardware.Fluids.TYPES:
		var mesh:=_view._hardware._fluids.drawing(name)
		check(mesh.get_surface_count()==1 and mesh.get_aabb().size.is_finite(),"Bounded skid "+name)
		check(mesh.surface_get_array_index_len(0)>300,"Physical skid features "+name)
	var reactor:=_view._hardware.drawing("fission")
	check(reactor.get_aabb().size.x<7.5 and reactor.get_aabb().position.y>.34,"Hydraulics stay above the feet")
	check(colliders==plant.find_children("*","CollisionShape3D",true,false),"Physical shapes preserved")
	check(_view._mounts.visible and survey.queries==id*4,"Measure each foot once")
	check(_view._mounts._pieces.size()==id*4*4,"Shoe, stem, flange and collar under each free foot")
	var first:Transform3D=_view._mounts._pieces[0]
	var anchor:=plant.transform*Vector3(-2.0269,0.,-1.572)
	check(first.origin.slide(Vector3.UP).distance_to(anchor.slide(Vector3.UP))<.002,"Yawed anchor position")
	check(absf(first.origin.y-.5*first.basis.y.length()+.085)<.001,"Shoe seats below grade")
	var reads:=survey.queries
	_view.refresh(Vector3(23.,1.,0.))
	check(survey.queries==reads,"Reuse measurements during streaming")
	survey.grade=.37
	survey.geo.revision+=1
	_view.refresh(Vector3(23.,1.,0.))
	check(not _view._mounts.visible,"Reseat after grading")
	survey.grade=-2.
	survey.hab.revision+=1
	_view.refresh(Vector3(23.,1.,0.))
	check(not _view._mounts.visible,"Do not span a shaft")
	survey.grade=0.
	survey.geo.revision+=1
	_view.setup(_net,3)
	_view.refresh(Vector3(23.,1.,0.))
	check(body.get_active_material(slot)==coated and _view._mounts.visible,"Ultra reuses High finishes")
	for level in [1,3,0]:
		_view.setup(_net,level)
		_view.refresh(Vector3.ZERO)
		check(plant.lamp==lamp,"Keep live pilot circuit")
		check(plant.get_node("FixedServices").visible==(level>=2),"Hardware follows tier")
		check(tooling.visible==(level>=2),"Moving parts follow tier")
		check(_view._mounts.visible,"Ground support survives a tier change")
		check(body.get_active_material(slot)==(coated if level>=2 else source),"Reversible surface override")
	check(_net.snapshot()==original,"Rendering leaves industrial state unchanged")
	_view.refresh(Vector3(10000.,0.,0.))
	check(_view.stations.is_empty(),"Release streamed hardware")


func _controller_feedback()->void:
	var net:=Network.new()
	var view:=View.new()
	root.add_child(view)
	net.add(1,"pump",Vector3.ZERO,0.)
	net.add(2,"tank",Vector3.RIGHT*5.,.6)
	net.add(3,"press",Vector3.LEFT*6.,0.)
	var pump:Dictionary=net.machines[1]
	pump.powered=true
	var press:Dictionary=net.machines[3]
	press.recipe="tube"
	press.powered=true
	press.running=true
	press.progress=.31
	net._pending=.4
	view.setup(net,2)
	view.refresh(Vector3.ZERO)
	var a:MultiMeshInstance3D=view.stations[1].rig.bars
	var b:MultiMeshInstance3D=view.stations[2].rig.bars
	check(a.multimesh==b.multimesh and a.multimesh.instance_count==5,"Shared five-bar drawing")
	check(a.visible and not b.visible,"Idle powered pump beside a dark tank")
	net.machines[2].powered=true
	for flag:String in ["enabled","commissioned","powered","tripped"]:
		pump[flag]=flag=="tripped"
		view.refresh(Vector3.ZERO)
		check(not a.visible and b.visible,"Local power cut on "+flag)
		pump[flag]=flag!="tripped"
		view.refresh(Vector3.ZERO)
		check(a.visible and b.visible,"Local recovery on "+flag)
	var rig:View.Plant=view.stations[3].rig
	# The 12 s tube recipe takes 48 s at quarter pace and 6 s at boost 3.
	for drive:Array in [[25,0,48.],[100,3,6.],[100,0,12.]]:
		press.pace=drive[0]
		press.boost=drive[1]
		view.refresh(Vector3.ZERO)
		var fraction:float=.31+.4/drive[2]
		var travel:float=rig.rest.Platen.y-rig.hinge.Platen.position.y
		check(absf(travel-.479*smoothstep(.28,.435,fraction))<.0001,"Press travel at %s s"%drive[2])
	press.running=false
	pump.powered=false
	view.setup(net,0)
	view.refresh(Vector3.ZERO)
	check(not a.visible and b.visible,"Preserve individual lights on Low")
	var held:float=rig.hinge.Platen.position.y
	net._pending=.49
	view.refresh(Vector3.ZERO)
	check(held==rig.hinge.Platen.position.y,"Stationary press ignores fractional time")
	view.free()


func _remote_power()->void:
	var net:=Network.new()
	var view:=View.new()
	root.add_child(view)
	check(net.add(1,"iris",Vector3.ZERO,0.),"Place concentrator")
	check(net.add(2,"receiver",Vector3.RIGHT*15.,0.),"Place receiver")
	view.setup(net,3)
	view.refresh(Vector3.ZERO)
	var collector:View.Iris=view.stations[1].rig
	var receiver:View.Receiver=view.stations[2].rig
	var shapes:=view.find_children("*","CollisionShape3D",true,false)
	for model:Dictionary in net.machines.values():
		var preview:=view._station(model,true)
		check(not preview.has_node(^"Range"),"Only the inspection mesh on the build ghost")
		check(preview.find_children("*","Light3D",true,false).is_empty(),"No preview lamps")
		check(preview.find_children("*","CollisionObject3D",true,false).is_empty(),"No preview solids")
		preview.free()
	for level:int in [3,0,1,2]:
		view.setup(net,level)
		view.refresh(Vector3.ZERO)
		for profile in collector._profiles:
			check(profile.visibility_range_begin==View.Iris.RANGES[level],"Live concentrator distance")
		check(receiver.find_children("*","SpotLight3D",true,false).size()==mini(2,level),"Live receiver light count")
		check(view.find_children("*","CollisionShape3D",true,false)==shapes,"Unchanged generation site collisions")
	view.free()


func _work_lights()->void:
	var net:=Network.new()
	var view:=View.new()
	root.add_child(view)
	var eye:=Vector3(0.,1.6,0.)
	var locations:=[Vector3(0,0,-5),Vector3(-6,0,-5),Vector3(6,0,5),Vector3(0,0,5),Vector3(8,0,-5)]
	var id:=0
	for kind:String in ["press","digger","smelter","assembler","press"]:
		id+=1
		check(net.add(id,kind,locations[id-1],0.,"ore"),"Work light on "+kind)
		net.machines[id].powered=true
	net.machines[1].status="Needs Steel billets"
	var before:=net.snapshot()
	view.setup(net,2)
	view.set_lighting(0)
	view.refresh(eye)
	var bank:=view._tasks
	var press:View.Plant=view.stations[1].rig
	var face:MeshInstance3D=press.hinge.PressFurnace
	var pilot:MeshInstance3D=press.hinge.PressStatus
	for level in 4:
		view.set_lighting(level)
		bank.update(view,eye,.3)
		check(bank._slots.size()==View.Lamps.CAP[level],"Bounded lamps at tier "+str(level))
		for lamp in bank._slots:
			check(lamp.visible and lamp.spot.light_energy>0.,"Occupied light slot")
			check(lamp.spot.shadow_enabled==(level>=2),"Local task shadows follow lighting")
			check(lamp.spot.light_cull_mask==lamp.mask and (lamp.mask&(lamp.mask-1))==0,"One private receiver bit")
			check((lamp.mask&pilot.layers)==0,"Preserve pilot state")
			check(lamp.spot.spot_range<2. and lamp.spot.global_basis.z.y>.8,"Shielded downward cone")
			check(lamp.fixture and lamp.spot.global_position.is_equal_approx(lamp.fixture.global_position),"Fixed to housing")
	check(net.snapshot()==before,"No simulated load from cosmetic illumination")
	if bank._slots.is_empty():
		view.free()
		return
	var lamp:=bank._slots[0]
	var full:=lamp.spot.light_energy
	var seated:=lamp.spot.global_transform
	check(lamp.fixture.machine.id==1 and full>0.,"Powered maintenance remains visible with no feed")
	check((face.layers&lamp.mask)!=0 and pilot.layers==1,"Local cabinet only")
	for shell:MeshInstance3D in press.find_children("DistanceShell","MeshInstance3D",true,false):
		check((shell.layers&lamp.mask)==0,"No duplicate distance receivers")
	for m:Dictionary in net.machines.values():m.enabled=m.id==1
	var far:float=View.Lamps.REACH[3]
	bank.update(view,seated.origin+Vector3.BACK*(far*.855),.3)
	check(absf(lamp.spot.light_energy-full*.5)<.001,"Half intensity halfway through falloff")
	check(lamp.spot.global_transform==seated,"The observer cannot steer a beam")
	face.layers=(face.layers&~1)|(1<<17)
	bank.update(view,seated.origin+Vector3.BACK*(far+.1),.3)
	check(not lamp.visible and face.layers==(1<<17),"Leave terrain shade intact when dropping the lamp")
	face.layers=1
	for flag:String in ["enabled","powered","commissioned","tripped"]:
		bank.update(view,eye,.3)
		check(lamp.visible,"Restore power after "+flag)
		net.machines[1][flag]=flag=="tripped"
		bank.update(view,eye,.01)
		check(not lamp.visible and lamp.spot.light_energy==0. and face.layers==1,"Immediate cut on "+flag)
		net.machines[1][flag]=flag!="tripped"
	view.set_lighting(0)
	net.machines[5].enabled=true
	bank.update(view,eye,.3)
	bank.update(view,seated.origin+Vector3.RIGHT*4.1,.1)
	check(lamp.fixture.machine.id==1,"Hysteresis holds a near tie")
	bank.update(view,seated.origin+Vector3.RIGHT*5.,.1)
	check(lamp.spot.light_energy>0. and lamp.spot.light_energy<full,"Fade before a hand-off")
	bank.update(view,seated.origin+Vector3.RIGHT*5.,.3)
	check(lamp.fixture.machine.id==5 and bank._slots.size()==1,"Recycle one Low fixture")
	view.refresh(Vector3(10000.,0.,0.))
	check(not lamp.visible and bank._fixtures.is_empty(),"Release streamed lamps")
	view.free()


func _landing()->void:
	# F40 on the transfer-order slope. The raised left feet need jacks,
	# the right-hand shoulders are embedded and the bells stay clear.
	var rig:=Node3D.new()
	rig.position=Vector3(208.,.3058384,36.)
	var mounts:=View.Mounts.new()
	var stations:={109:{"model":{"kind":"fission"},"rig":rig}}
	var cards:={"fission":{"art":"fission"}}
	var grade:=func(p:Vector3)->float:
		if p.x<208.:return .088 if p.z<36. else .0472
		return .5166 if p.z<36. else .5296
	for tier in [0,2]:
		mounts.rebuild(stations,cards,grade,Vector2i.ZERO,Vector3(205,1.596,43),tier)
		check(mounts._pieces.size()==(6 if tier==0 else 11),"Only four LandingFrame support groups")
		for side:float in [-1.,1.]:
			for end:float in [-1.,1.]:
				var at:=rig.position+Vector3(3.483*side,0.,3.428*end)
				var floor_y:float=grade.call(at)
				var touches:=false
				for part in mounts._pieces:
					if (part.origin-at).slide(Vector3.UP).length()>.001:continue
					var half:=part.basis.y.length()*.5
					var upper:=part.origin.y+half
					if part.origin.y-half<floor_y and upper>floor_y:touches=true
					check(upper<at.y+.291,"Keep the pin clear")
				check(touches,"Each F40 shoe intersects its local floor")
	mounts.free()
	rig.free()


func _belt()->void:
	var path:=PackedVector3Array([Vector3(0,1.05,0),Vector3(8,1.05,0),Vector3(8,1.05,8)])
	var packet:={"sent":0.,"duration":16.,"item":"ore"}
	var line:={"id":20,"a":1,"b":2,"kind":"belt","path":path,"enabled":true,"length":16.,"packets":[packet]}
	var rig:=_view.tools.route(line,func(_p:Vector3)->float:return 0.,true)
	_view.add_child(rig)
	_view.setup(_net,2)
	View.Detail.configure(rig,2)
	_view._transport.route(rig,0)
	check(not rig.has_meta(&"rail_hardware"),"No Low guideway allocations")
	_view._transport.route(rig,2)
	var guide:MultiMeshInstance3D=rig.get_meta(&"rail_hardware")[0]
	check(guide.multimesh.instance_count==8 and guide.multimesh.mesh.get_surface_count()==1,"Eight span guideway batch")
	check(guide.multimesh.mesh.get_aabb().end.y<1.036,"Clear the running heads and tyres")
	_view._transport.route(rig,0)
	check(not guide.visible,"Hide the running gear on Low")
	_view._transport.route(rig,3)
	check(guide.visible and rig.get_meta(&"rail_hardware")[0]==guide,"Recycle hardware across tiers")
	var run:={"line":line,"rig":rig,"cars":[]}
	var feet:=0
	for batch:MultiMeshInstance3D in rig.find_children("*","MultiMeshInstance3D",true,false):
		if batch.multimesh.mesh!=_view.tools.meshes["support"]:continue
		feet+=batch.multimesh.instance_count
	check(feet==4,"Four rail shoes on the two eight metre spans")
	_net.clock=7.5
	_net._pending=.49
	_view._traffic(run,Vector3.ZERO)
	check(run.cars.size()==1,"One carrier for one dispatched parcel")
	if run.cars.is_empty():return
	var sled:View.Sled=run.cars[0]
	var cap:=sled.wheels[0].get_node("GreaseCaps") as MeshInstance3D
	check(cap.mesh==sled.wheels[1].get_node("GreaseCaps").mesh,"Shared rolling caps")
	_view._transport.car(sled,0)
	sled.observe(Vector3(34.,0.,0.))
	check(not cap.visible and sled.car[1].visible,"Use distant Low cargo between aisles")
	_view._transport.car(sled,2)
	sled.observe(Vector3(34.,0.,0.))
	check(cap.visible and sled.car[0].visible,"Restore the high carrier in place")
	var before:=sled.basis
	check(sled.transform.is_finite(),"Valid loaded carrier pose")
	check((sled.transform*(Vector3.UP*1.05)).distance_to(Vector3(7.99,1.05,0.))<.001,"Follow exact support path")
	check(sled.payload=="ore" and sled.boxes.size()==2,"Both near and distant cargo loaded")
	_net.clock=8.
	_net._pending=.01
	_view._traffic(run,Vector3.ZERO)
	check(sled.basis.z.dot(before.z)>.999,"Continuous heading around joint")
	var expected:=Basis(Vector3.RIGHT,-8.01/.095)
	check(sled.wheels[0].basis.y.dot(expected.y)>.9999,"Roll on absolute arc length")
	check(sled.wheels[0].basis==sled.wheels[1].basis,"Both axles roll")
	_net.held[2]=true
	_net._pending=.1
	_view._traffic(run,Vector3.ZERO)
	var held:=sled.transform
	_net._pending=.45
	_view._traffic(run,Vector3.ZERO)
	check(held==sled.transform,"Stationary carrier stays still on a held drive")
	_net.held.clear()
	line.enabled=false
	_view._traffic(run,Vector3.ZERO)
	check(held==sled.transform,"Closed belt also freezes between ticks")
	line.enabled=true
	_view._traffic(run,Vector3(80.,0.,0.))
	check(not sled.car[0].visible and sled.car[1].visible,"Switch to distant drawing")
	_view._traffic(run,Vector3(210.,0.,0.))
	check(not sled.visible,"Cull beyond the loading radius")
	_view._traffic(run,Vector3.ZERO)
	check(sled.visible and sled.car[0].visible and run.cars.size()==1,"Reuse the carrier")
	check(packet=={"sent":0.,"duration":16.,"item":"ore"},"Never move a manifest stamp")
	line.packets.clear()
	_view._traffic(run,Vector3.ZERO)
	check(not sled.visible,"Unload the pooled carrier")
	rig.free()
	var pipe:=_view.tools.route({"id":21,"kind":"pipe","path":path},Callable(),true)
	_view._transport.route(pipe,3)
	var couplings:MultiMeshInstance3D=pipe.get_meta(&"pipe_hardware")[0]
	check(couplings.multimesh.instance_count==8,"One coupling per authored pipe collar")
	pipe.free()


func _launch()->void:
	var hardware:=Launch.new()
	var site:=Launch.Site.make("launch") as Launch.Site
	root.add_child(site)
	var shapes:=site.find_children("*","CollisionShape3D",true,false)
	hardware.configure(site,0)
	check(not site.has_node("CryoHeaders"),"No Low launch allocations")
	hardware.configure(site,2)
	var engine:=site.tanker.parts.Engine.get_node("FlightHardware") as MeshInstance3D
	var oxygen:=site.tanker.parts.OxygenTank.get_node("FlightHardware") as MeshInstance3D
	var hydrogen:=site.tanker.parts.HydrogenTank.get_node("FlightHardware") as MeshInstance3D
	var arm:=site.parts.OxygenBoom.get_node("Breakaway") as MeshInstance3D
	var at:=arm.global_position
	check(not engine.is_visible_in_tree() and not oxygen.is_visible_in_tree(),"No hardware ahead of the manifest")
	site.show_load({"tank":1},false,false)
	check(oxygen.is_visible_in_tree() and not hydrogen.is_visible_in_tree(),"Stage the two vessels separately")
	check(arm.global_position.is_equal_approx(at-Vector3.RIGHT*2.4),"Dry break travels with the installed arm")
	site.show_load({"tank":2,"engine":1},true,false)
	check(engine.is_visible_in_tree() and hydrogen.is_visible_in_tree(),"Modelled hardware on assembled ship")
	hardware.configure(site,0)
	check(not arm.visible and not engine.visible,"Reversible launch detail")
	check(shapes==site.find_children("*","CollisionShape3D",true,false),"No change to physical launch assembly")
	site.free()
	var hall:=View.Plant.new()
	hall.make("dispatch")
	hardware.configure(hall,3)
	check(hall.hinge.DispatchBridge.has_node("CraneBus") and hall.hinge.DispatchHoist.has_node("WinchDrive"),"Bridge and trolley remain independent")
	hall.free()


func _helmet()->void:
	var eye:=Camera3D.new()
	root.add_child(eye)
	var hands:=Hands.new()
	hands.setup(eye,0)
	var light:=hands.get_node("HelmetBounce") as OmniLight3D
	var scope:=hands.get_node("ScopeBounce") as OmniLight3D
	check(is_equal_approx(light.light_energy,Hands.EVA_SKY_RETURN),"Subtle daytime glove fill")
	hands.show()
	hands.set_illumination(1./60.,1.,false)
	check(light.light_energy>0. and light.light_energy<Hands.EVA_SKY_RETURN,"Fade under the lip")
	for i in 32:hands.set_illumination(1./60.,1.,false)
	check(light.light_energy==0. and not scope.visible,"No hidden source in an unlit gallery")
	hands.setup(eye,2)
	check(light.light_energy==0. and scope.visible,"Changing tier never relights the glove")
	for i in 32:hands.set_illumination(1./60.,1.,true)
	check(is_equal_approx(light.light_energy,Hands.EVA_LAMP_RETURN),"Weak lamp return on the sleeve")
	check(scope.light_energy==0.,"Lamp cannot drive the reader")
	hands.room(true)
	hands.set_illumination(.5,1.,false)
	check(is_equal_approx(light.light_energy,Hands.CABIN_RETURN),"Preserve cabin work light")
	hands.room(false)
	for i in 32:hands.set_illumination(1./60.,0.,false)
	check(is_equal_approx(light.light_energy,Hands.EVA_SKY_RETURN),"Recover open sky fill")
	eye.free()


func _run()->void:
	var survey:=Survey.new()
	root.add_child(survey)
	survey.add_child(_view)
	_view.support_height=survey.floor_at
	_plants(survey)
	await process_frame
	_remote_power()
	_controller_feedback()
	_work_lights()
	_landing()
	_belt()
	_launch()
	_helmet()
	survey.queue_free()
	await process_frame
	print("INDUSTRY FINISH   %d checks   %d failed"%[_checks,_failures])
	quit(int(_failures>0))
