extends "res://tests/visual/commission_apron.gd"
## Walk the 127 kg side shipment to the nearest surveyed shelf. Tap into
## the existing eastern transmission circuit for the lock and controls.
var dome_id:=0
var dome
const OUTLOOK:="East Shelf"


func unload_kit() -> void:
	await step_at(-3.17,-9.15,.9)
	if failed:return
	await step_at(-3.17,-10.82,.9)
	if failed:return
	await step_at(-8.75,-10.82,.045)
	if failed:return
	await head_to(1360.,836.)
	if failed:return
	tap(KEY_TAB)
	await tick(5)
	for i in 2:
		tap(KEY_E)
		await tick(3)
	tap(KEY_X)
	await tick(4)
	capture("transfer")
	for item:String in ["air_loop","glass","seal_kit"]:
		if not await on_row("carry:"+item):return
	var y=game.yard
	print("G01  ",rover.load_kg,"  ",y.pack,"  ",y.Line.mass(y.pack)," kg")
	check(y.Line.mass(y.pack)==127. and rover.load_kg==0.,"Fit G01 in the field pack")
	capture("on_foot")
	await dismiss()
	await dismiss()
	if not failed:await save_session()


func outset() -> void:
	var target:=game.field.ground(RangePlan.SHELVES[1]) as Vector3
	tap(KEY_M)
	await tick(5)
	var atlas=game.atlas
	for i in 5:
		if atlas.tab==0:break
		pad(JOY_BUTTON_RIGHT_SHOULDER)
		await tick(3)
	for i in atlas._list.size():
		if atlas._list[atlas.selected].label==OUTLOOK:break
		pad(JOY_BUTTON_DPAD_DOWN)
		await tick(2)
	capture("gallery_survey")
	check(atlas._list[atlas.selected].label==OUTLOOK,"Find the eastern shelf")
	if failed:return
	pad(JOY_BUTTON_A)
	await tick(12)
	check(game.chart.waypoint==OUTLOOK and game.chart.point.distance_to(target)<.15,"Pin the surveyed position")
	if failed:return
	await head_to(1384.,836.)
	if failed:return
	for v in [Vector2(1407.,842.),Vector2(1432.,849.),Vector2(1457.,856.),Vector2(1482.,863.),
			Vector2(1507.,870.),Vector2(1532.,874.),Vector2(1548.,877.)]:
		await head_to(v.x,v.y)
		if failed:return
	capture("view_approach")
	if not failed:await save_session()


func install_dome() -> void:
	var y=game.yard
	var t:=RangePlan.SHELVES[1] as Vector2
	var p:=game.field.ground(t) as Vector3
	var rack:int=game.frames
	dome_id=await build("gallery",p.x,p.z,"gallery_kit")
	if failed:return
	dome=game.camp.rigs[dome_id]
	var u:Dictionary=y.units[dome_id]
	await tick(530)
	print("G01 ",u.position,"   ",u.yaw,"   ",game.frames,"   span ",y.Catalog.span(u,y.units[east_end]),"   ",game.actor.position)
	check(game.chart.waypoint.is_empty(),"Retire the temporary survey pin")
	check(y.pack.is_empty() and game.frames==rack-y.Catalog.CARDS.gallery.cost,"Consume one G01 kit and the listed frame cost")
	capture("dark")
	if not failed:await save_session()


func connect_dome() -> void:
	var y=game.yard
	var u:Dictionary=y.units[dome_id]
	if u.bus!=y.units[east_end].bus:
		if not await link(dome_id,east_end,"long_lead","wire"):return
	for cycle in 60:
		if u.pressure>.99:break
		await tick(15)
	print("G01 ",u.powered,"    ",u.pressure,"  ",u.bus,"   ",u.flow,"  ",game.frames)
	check(u.powered and u.bus==y.units[east_end].bus and u.pressure>.99,"Working gallery at the end of a 3.73 km trunk")
	await face(dome.socket("ScopeEye"))
	capture("pressurised")
	if not failed:await save_session()


func east_shelf() -> void:
	if "--resume" in OS.get_cmdline_user_args():await road_state()
	else:await commission_pad()
	if failed or not game:return
	var y=game.yard
	apron_id=y.closest("launch",Vector3.ZERO)
	apron_rig=game.camp.rigs[apron_id]
	dome_id=y.closest("gallery",Vector3.ZERO)
	east_end=y.closest("pylon",EAST_CONTACT,30.)
	if rover.load_kg>0.:await unload_kit()
	if failed or "--kit" in OS.get_cmdline_user_args():return
	if game.actor.position.x<1400.:await outset()
	if failed or "--shelf" in OS.get_cmdline_user_args():return
	if not dome_id:await install_dome()
	if failed or "--install" in OS.get_cmdline_user_args():return
	dome=game.camp.rigs[dome_id]
	await connect_dome()


func _run() -> void:
	await east_shelf()
	print("Eastern shelf. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
