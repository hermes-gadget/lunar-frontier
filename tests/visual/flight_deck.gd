extends "res://tests/visual/finish_line.gd"
## Bench fitting on the actual polar terrain. Demonstrates the assembly rig
## and sockets independently of the campaign's flight clearance checks.
const Vehicle:=preload("res://scripts/vehicles/flight_art.gd")
var apron:Node3D
var gallery:Node3D
var harrier
var halcyon


func showcase(pose:Transform3D,angle:float,key:String) -> void:
	var camera:Camera3D=game.camera
	var old:=camera.global_transform
	var fov:=camera.fov
	game.visor.hide()
	game.hands.hide()
	camera.global_transform=pose
	camera.fov=angle
	camera.force_update_transform()
	game.valley.lighting.contacts.update_camera(camera,game.valley.lighting.direction,.5)
	RenderingServer.camera_set_transform(camera.get_camera_rid(),camera.global_transform)
	capture(key)
	camera.global_transform=old
	camera.fov=fov
	camera.force_update_transform()
	game.visor.show()


func portrait(origin:Vector3,target:Vector3,angle:float,key:String) -> void:
	showcase(Transform3D(Basis.looking_at(target-origin),origin),angle,key)


func installation(asset:String,p:Vector3,folder:="launchpad") -> Node3D:
	var path:="res://assets/"+folder+"/"+asset
	var model:Node3D=(load(path+".glb") as PackedScene).instantiate()
	game.add_child(model)
	model.position=p
	var manifest:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path+".json"))
	for key:String in manifest.godot_markers:check(model.find_child(key,true,false)!=null,asset+" socket "+key)
	for box:Dictionary in manifest.godot_collision_boxes:
		var extent:=Vehicle.vector(box.size)
		check(extent.x>0. and extent.y>0. and extent.z>0.,"Positive box "+box.name)
	return model


func _run() -> void:
	await boot()
	root_app._start("unlimited")
	await wait_game()
	if not game:
		quit(1)
		return
	base=game.field.site("Departure Terrace")
	await eye(0.,-19.,Vector3(0.,6.,0.))
	await tick(140)
	apron=installation("launch",base)
	gallery=installation("gallery",base+Vector3(38.,0.,-22.))
	var gate:=installation("overpass",base+Vector3(0.,0.,-42.),"overpass")
	check(absf(gate.find_child("RailLeft",true,false).position.distance_to(gate.find_child("RailRight",true,false).position)-48.)<.0002,"48 m crossing")
	harrier=Vehicle.make("tanker")
	apron.add_child(harrier)
	harrier.position=apron.find_child("TankerRoot",true,false).position
	check(not harrier.parts.OxygenTank.visible and harrier.parts.Keel.visible,"Bare keel")
	for i in 25:
		harrier.assemble({"tank":1,"oxygen_liquid":i,"hydrogen_liquid":i,"engine":1})
		for n in range(1,9):
			check(harrier.parts["Oxygen%02d"%n].visible==(i>=n*3),"Calibrated tank")
			check(not harrier.parts["Hydrogen%02d"%n].visible,"No missing tank gauge")
	harrier.assemble(Vehicle.HOLD)
	for joint in ["OxygenPort","HydrogenPort","BellExit"]:
		var p:Vector3=apron.find_child(joint,true,false).global_position
		check(harrier.socket(joint).distance_to(p)<.001,"Shared datum "+joint)
	for i in 101:
		var t:=float(i)/100.
		harrier.command(t,t,t,0.)
		check(absf(harrier.parts.CaptureRing.position.y-14.38-.22*t)<.001,"Nose riser")
		check(absf(harrier.parts.CargoShutter.position.y-3.977-1.6*t)<.001,"Side loader")
		check(absf(harrier.parts.EngineVane02.rotation.x+harrier.parts.EngineVane05.rotation.x)<.001,"Paired heat doors")
	harrier.command(0.,0.,0.,0.)
	# Let the scene tree submit transforms for static siblings as well
	# as moving parts before the first forced render on this bench.
	await tick(5)
	portrait(base+Vector3(18.,8.6,-26.),base+Vector3(0.,6.85,.5),44.,"plate")
	portrait(base+Vector3(-21.,5.4,-21.),base+Vector3(0.,6.52,.2),49.,"apron")
	portrait(gate.position+Vector3(7.1,2.,-17.),gate.position+Vector3(0.,3.3,0.),40.,"bridge")
	harrier.command(1.,0.,0.,0.)
	await tick(3)
	portrait(base+Vector3(-7.17,5.21,-.74),base+Vector3(-4.,5.,-.05),53.,"loading")
	harrier.reparent(game)
	harrier.position=base+Vector3(0.,630.,0.)
	harrier.command(0.,.76,1.,0.)
	halcyon=Vehicle.make("halcyon")
	game.add_child(halcyon)
	halcyon.position=harrier.position+Vector3.UP*14.6
	for i in 101:
		halcyon.command(0.,0.,i*.01,0.)
		check(halcyon.socket("DockRing").distance_to(harrier.socket("CaptureRing"))<.0002,"Common capture plane")
	check(not halcyon.parts.CruiseHot.visible,"Shutdown for cargo")
	for key:String in halcyon.camera_mounts:
		check(halcyon.view(key).is_finite(),"Frame "+key)
	await tick(5)
	var at:Vector3=halcyon.position
	portrait(at+Vector3(25.,-7.,-33.),at+Vector3(0.,-.42,0.),48.,"handshake")
	showcase(halcyon.view("window"),halcyon.camera_mounts.window.vertical_fov_deg,"port")
	print("Flight deck fitting. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
