extends SceneTree
## Isolated H01 cabin and press. The ordinary network supplies each display.
## Set LF_TRIAL=tests/frontier/telemetry.gd with tools/replay.sh for plates.
const Hab:=preload("res://scripts/frontier/hab/habitat.gd")
const HabView:=preload("res://scripts/frontier/hab/view.gd")
const Network:=preload("res://scripts/frontier/industry/network.gd")
const PlantView:=preload("res://scripts/frontier/industry/view.gd")
const HomeStatus:=preload("res://scripts/frontier/hab/home_status.gd")
var stage:=Node3D.new()
var net:=Network.new()
var hab:=Hab.new()
var view:=HabView.new()
var plant:=PlantView.new()
var cam:=Camera3D.new()
var folder:=""
var checks:=0
var failures:=0
var quality:=2

func _initialize()->void:_run.call_deferred()

func check(ok:bool,name:String)->void:
	checks+=1
	if ok:return
	failures+=1
	push_error(name)

func _aim(eye:Vector3,at:Vector3)->void:
	cam.position=eye
	cam.look_at(at)

func _capture(file:String)->void:
	if folder.is_empty():return
	RenderingServer.render_loop_enabled=true
	for i in 3:await RenderingServer.frame_post_draw
	var plate:=root.get_texture().get_image()
	check(plate.save_png(folder.path_join(file+".png"))==OK,"Save "+file)
	print("Plate ",file," ",plate.get_size())
	RenderingServer.render_loop_enabled=false

func _setup()->void:
	root.add_child(stage)
	stage.add_child(cam)
	stage.add_child(plant)
	cam.current=true
	cam.fov=66.
	cam.near=.05
	root.msaa_3d=Viewport.MSAA_2X if quality else Viewport.MSAA_DISABLED
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("0f1821")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("e5e1db")
	env.ambient_light_energy=.27
	env.tonemap_mode=Environment.TONE_MAPPER_AGX
	env.tonemap_exposure=1.21
	cam.environment=env
	hab.height_at=func(_p):return -.9
	hab.place({"id":2,"pos":Vector3.ZERO,"kind":"hearth","yaw":0,"color":0})
	hab.tick(15.,{2:true})
	hab.supply(2,"cartridge",2)
	hab.tick(60.,{2:true})
	check(hab.working(2),"Hearth sealed and supplied")
	net.consumer(2,Vector3.ZERO,1.076,0,Vector3(8.,4.,12.),{"kind":"hearth"})
	check(net.add(1,"oxy_station",Vector3.LEFT*12.,0.,"frost"),"Real frost intake")
	check(net.add(3,"solar",Vector3.BACK*12.,0.),"Solar")
	check(net.add(4,"battery",Vector3(-4.,0.,12.),0.),"Battery")
	for id in [1,2,4]:check(net.wire(10+id,"power",3,id)=="","Wire site")
	net.life_request(2,true)
	net.step(2.)
	stage.add_child(view)
	view.set_quality(quality)
	view.setup(hab,net)
	view.set_physics_process(false)
	_aim(Vector3(.85,1.57,-3.026),HomeStatus.OFFSET)
	view._observe_status()

func _phase(seconds:float)->void:
	for n in 470:
		if net.life_reading(2).seconds>=seconds:break
		net.step(.5)
	view._observe_status()
	var glass:=view._status.readout
	check(glass.live_seconds==mini(60,int(seconds)) and glass.bank_seconds==maxi(0,int(seconds)-60),"Timers at %d"%int(seconds))
	check(glass.online==(seconds==120.),"Readiness at %d"%int(seconds))

func _production()->void:
	var line:=Network.new()
	var press:=Vector3(27.,0.,0.)
	check(line.add(11,"press",press,0.),"Metered sintering press")
	check(line.add(12,"solar",press+Vector3.BACK*12.,0.) and line.wire(13,"power",11,12)=="","Power the line")
	check(line.configure(11,"basalt_tiles")=="","Select known output")
	line.step(10.)
	line.machines[11].stock.basalt=5
	line.step(33.)
	plant.setup(line,quality)
	plant.refresh(press)
	var lamp:=DirectionalLight3D.new()
	stage.add_child(lamp)
	lamp.rotation_degrees=Vector3(-31.,145.,0.)
	lamp.shadow_enabled=true
	lamp.light_energy=1.94
	if not check_meter(line):return
	var meter=plant._meters[11]
	_aim(meter.global_position+Vector3(-.27,.223,-1.36),meter.global_position)
	await _capture("07-rate")
	_aim(meter.global_position+Vector3(-1.55,.49,-3.5),meter.global_position+Vector3(.28,0.,.56))
	await _capture("08-press")
	line.step(49.)
	plant._refresh_meters(press)
	check(meter.heading.text.contains("NO FEED"),"New work state appears on the existing display")
	var plate=meter.plate
	check(plate.serial.text=="PRESS  011" and plate.state.text=="NO FEED","A real site number on the other side of the press")
	check(plate.global_position.z>press.z+1.9 and plate.global_basis.z.is_equal_approx(Vector3.BACK),"Plate faces out from the service bay")
	check(not plate.visible,"No extra draws behind the cabinet")
	var m:Dictionary=line.machines[11]
	m.stock.basalt=m.capacity-m.stock.tiles
	line.step(.5)
	var eye:=press+Vector3.BACK*5.
	plant._refresh_meters(eye)
	check(plate.visible and plate.state.text=="BLOCKED" and plate.product.text=="Sintered\ntiles  ×10","Blocked basalt die identifies the actual output")
	line.withdraw(11,"tiles",10)
	plant._refresh_meters(eye)
	check(plate.product.text.ends_with("×0"),"Tray pickup updates independently of the production rate")
	line.withdraw(11,"basalt",m.capacity)
	check(line.enqueue(11,"press",1,1)=="","Queue one frame")
	m.stock.ore=2
	line.step(19.)
	plant._refresh_meters(eye)
	check(plate.product.text=="Structural\nframe  ×1" and plate.state.text=="COMPLETE","Changed product and completed order on the same plate")
	for i in 8:line.add(20+i,"press",press+Vector3.RIGHT*(i+1),0.)
	plant.refresh(press)
	plant._refresh_meters(press)
	check(plant._meters.size()==(4 if quality==0 else 6),"Nearby instrument count bounded")
	plant._refresh_meters(Vector3.ZERO)
	check(plant._meters.is_empty() and not is_instance_valid(plate),"Distant meters and nameplates released")

func check_meter(line:Network)->bool:
	check(plant._meters.has(11),"Display installed")
	if not plant._meters.has(11):return false
	var meter=plant._meters[11]
	var data:=line.meter_reading(11)
	check(data.rate>0. and meter.rate.text.contains("%.1f"%data.rate),"Actual primary output")
	check(meter.heading.text.contains("RUNNING") and meter.strip.instance_count==24,"Active strip and history")
	return true

func _run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--frames=") and DisplayServer.get_name()!="headless":folder=arg.trim_prefix("--frames=")
		if arg=="--low":quality=0
	_setup()
	check(view._status!=null,"Local status display")
	if not view._status:stage.free();quit(1);return
	check(view._status.readout.fault and view._status.readout.note.contains("water"),"Unconnected inlet supplies a local fault")
	await _capture("01-inlet")
	check(net.wire(20,"pipe",1,2,"water")=="","Connect inlet")
	_phase(31.)
	await _capture("02-grid")
	_phase(94.)
	await _capture("03-bank")
	_aim(Vector3(-.158,1.57,-2.19),HomeStatus.OFFSET+Vector3.UP*.24)
	await _capture("04-cabin")
	_aim(Vector3(.85,1.57,-3.026),HomeStatus.OFFSET)
	_phase(120.)
	await _capture("05-ready")
	view._status.sample(net.life_reading(2),true,true,true,3,1)
	check(view._status.readout.refuge and view._status.readout.online,"Refuge alarm independent of respirator")
	check(view._status.readout.note.contains("1 / 3 kits"),"Refuge shows the actual rack shortfall")
	await _capture("06-refuge")
	view._status.sample(net.life_reading(2),true,true,true,3,3)
	check(view._status.readout.note.contains("Restart"),"Serviceable refuge shows the restart action")
	net.machines[1].enabled=false
	net.step(1.)
	view._observe_status()
	check(view._status.readout.fault and not view._status.readout.online,"Loss of supply preserves proof, warns about berth")
	_aim(Vector3(500,1,0),Vector3.ZERO)
	view._observe_status()
	check(not view._status,"Distant screen released")
	await _production()
	stage.free()
	print("Telemetry ",checks," checks   ",failures," failures")
	quit(1 if failures else 0)
