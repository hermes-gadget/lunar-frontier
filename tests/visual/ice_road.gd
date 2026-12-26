extends "res://tests/visual/first_order.gd"
## The quarry, rig and cabin persist between sessions. This test can continue
## a normal First Light save, or travel from an empty campaign.
const Road:=preload("res://tests/routes/crossing.gd")
var rover
var ice_miner:=0
var cold_panel:=0
var cold_bank:=0
var cold_depot:=0
var marks:=PackedVector2Array()
var marker:=0
var worst:=0.
var _braking:=false
var _inputs:={}


func axis(ax:JoyAxis,value:float) -> void:
	if is_equal_approx(value,_inputs.get(ax,-4.)):return
	_inputs[ax]=value
	var e:=InputEventJoypadMotion.new()
	e.device=0
	e.axis=ax
	e.axis_value=value
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func rear_button(value:bool,controller:bool) -> void:
	if controller:
		var button:=InputEventJoypadButton.new()
		button.device=0
		button.button_index=JOY_BUTTON_B
		button.pressed=value
		Input.parse_input_event(button)
	else:
		var mouse_button:=InputEventMouseButton.new()
		mouse_button.button_index=MOUSE_BUTTON_RIGHT
		mouse_button.pressed=value
		Input.parse_input_event(mouse_button)
	Input.flush_buffered_events()


func wait_game() -> void:
	await super.wait_game()
	# Quickload reconstructs the world, including the live vehicle.
	if game:rover=game.pilot.rover


func start_ice() -> void:
	if "--resume" in OS.get_cmdline_user_args():
		await boot()
		check(not root_app.menu.latest.is_empty(),"Existing first order save")
		if root_app.menu.latest.is_empty():return
		print("Continue ",root_app.menu.latest)
		tap(KEY_ENTER)
		await wait_game()
		if not game:
			fail("Could not resume")
			return
		await tick(59)
		home=game.yard.closest("hearth",Vector3.ZERO)
		array_a=game.yard.closest("solar",Vector3(29.,0.,-4.))
		array_b=game.yard.closest("solar",Vector3(29.,0.,-14.))
		depot=game.yard.closest("depot",Vector3.ZERO)
		battery=game.yard.closest("battery",Vector3.ZERO)
		mast=game.yard.closest("mast",Vector3.ZERO)
		miner=game.yard.closest("digger",game.field.site("Kiln Quarry"))
		press=game.yard.closest("press",game.field.site("Kiln Quarry"))
		ice_miner=game.yard.closest("digger",game.field.site("Cold Cut"),52.)
		cold_panel=game.yard.closest("solar",game.field.site("Cold Cut"),180.)
		cold_bank=game.yard.closest("battery",game.field.site("Cold Cut"),60.)
		cold_depot=game.yard.closest("depot",game.field.site("Cold Cut"),60.)
	else:
		await complete_order()
	if not game or failed:return
	check(game.yard.phase>=2 and game.pilot.unlocked,"Released Kestrel on return")
	print("Crew cabin ",game.camp.zone," time ",game.yard.time," site ",game.actor.position," kit ",game.frames," kit stock ",game.yard.units[press].stock)
	rover=game.pilot.rover


func open_remote(id:int) -> bool:
	if game.panel:tap(KEY_ESCAPE)
	await tick(3)
	tap(KEY_TAB)
	await tick(4)
	tap(KEY_E)
	await tick(3)
	if not await on_row("view:"+str(id)):return false
	if game.panel!=game.terminal:
		fail("Out of radio contact with "+str(id))
		return false
	return true


func align(id:int) -> void:
	var before:float=game.yard.units[id].sun_kw
	if not await open_remote(id):return
	await on_row("align")
	print("Align ",id," ",before," to ",game.yard.units[id].sun_kw," ",game.terminal.message)
	tap(KEY_ESCAPE)
	await tick(4)


func skip(seconds:int) -> void:
	tap(KEY_TAB)
	await tick(5)
	tap(KEY_Q)
	await tick(3)
	if not await on_row("time:"+str(seconds)):return
	var limit:=0
	while game.shift.remaining>0. and limit<1780:
		await tick(2)
		limit+=2
	print("Shift now ",game.yard.time,"   ",game.shift.reason,"   frames ",game.yard.units[press].stock,
		" / ",game.yard.grid.bus_for(home).balance," margin")
	tap(KEY_ESCAPE)
	await tick(4)


func collect_kit() -> void:
	await align(array_a)
	await align(array_b)
	if failed:return
	await skip(180)
	if game.yard.units[press].stock.get("frame",0)<10:await skip(60)
	await walk_to(Vector3(17.,.45,-23.))
	print("Outside cabin ",game.actor.position)
	check(game.camp.zone=="","Leave station")
	await head_to(-3.,-26.)
	await head_to(-32.,-41.)
	await head_to(-62.,-46.)
	await head_to(-64.,-51.)
	await focus(press)
	tap(KEY_E)
	await tick(6)
	if not await on_row("take:frame"):return
	print("Collected ",game.frames," structural frames for the ice drive")
	check(game.frames>=8,"Take enough for remote plant")
	tap(KEY_ESCAPE)
	await tick(5)
	await head_to(-62.,-46.)
	await head_to(-32.,-41.)
	await head_to(-16.,-20.)
	await head_to(-14.,-6.)
	await board()


func board() -> void:
	var entry:Vector3=rover.art.entry.global_position
	if game.actor.position.distance_to(entry)>2.8:
		await walk_to(entry-rover.basis.x*.65)
	await face(entry+Vector3.UP*.35)
	print("Door ",entry," rover ",rover.position," suit ",game.actor.position," offer ",game.visor.offer)
	capture("boarding")
	tap(KEY_E)
	await tick(32)
	check(game.pilot.driving,"Board Kestrel")
	if not game.pilot.driving:return
	check(not game.hands.visible,"Cabin view hides wrist reader")
	capture("driver")
	pad(JOY_BUTTON_LEFT_SHOULDER)
	await tick(8)
	capture("drive_wheel")
	pad(JOY_BUTTON_B)
	await tick(4)
	check(game.free_look,"Wheel released")
	tap(KEY_F5)
	await tick(8)


func _target(p:Vector2, look:float) -> Vector2:
	var a:Vector2=marks[marker]
	var b:Vector2=marks[marker+1]
	while (p-b).dot(b-a)>0. and marker+2<marks.size():
		marker+=1
		a=b
		b=marks[marker+1]
	var q:=Geometry2D.get_closest_point_to_segment(p,a,b)
	worst=maxf(worst,p.distance_to(q))
	for i in range(marker+1,marks.size()):
		var next:=marks[i]
		if q.distance_to(next)>=look:return q.move_toward(next,look)
		look-=q.distance_to(next)
		q=next
	return marks[marks.size()-1]


func brake(on:bool) -> void:
	if _braking==on:return
	_braking=on
	var e:=InputEventJoypadButton.new()
	e.device=0
	e.button_index=JOY_BUTTON_A
	e.pressed=on
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func release() -> void:
	axis(JOY_AXIS_TRIGGER_RIGHT,0.)
	axis(JOY_AXIS_TRIGGER_LEFT,0.)
	axis(JOY_AXIS_LEFT_X,0.)
	brake(false)


func _chase() -> void:
	pad(JOY_BUTTON_DPAD_DOWN)
	await tick(4)


func drive(points:PackedVector2Array, label:String, limit:=258, reverse:=false) -> bool:
	marks=points
	worst=0.
	marker=0
	var stopping:=false
	var last:Vector3=rover.position
	var close:=false
	print("Begin ",label," ",rover.position," -> ",points[-1])
	var photographed:={}
	var record:bool="--drive-log" in OS.get_cmdline_user_args()
	var marked:=false
	var ridge_gear:=false
	for i in range(0,limit*60,2):
		var at:Vector3=rover.position
		var p:=Vector2(at.x,at.z)
		var left:=p.distance_to(points[-1])
		var speed:float=rover.speed_mps
		var desired:=(_target(p,clampf(speed*1.52,5.25,11.))-p).normalized()
		var tangent:=Vector2(-rover.basis.z.x,-rover.basis.z.z).normalized()
		if reverse:tangent=-tangent
		var error:=tangent.angle_to(desired)
		var toward:=clampf(error*3.3,-1.,1.)
		var terrain_speed:=8.15 if marks[marker].distance_to(marks[marker+1])>82. else 5.25
		if absf(error)>.25:terrain_speed=4.05
		if label=="return" and marker<9:terrain_speed=2.82
		if label=="ridge_return":
			# Enter low range before the oblique rim, then shift back once
			# the vehicle is on the bench. Older builds use the same pace.
			var crawl:=p.x>-885. and p.x< -756.
			if crawl:terrain_speed=2.85
			if p.x> -550. and p.x< -443.:terrain_speed=4.5
			if crawl!=ridge_gear and "low_range" in rover:
				tap(KEY_SHIFT)
				ridge_gear=crawl
		if not reverse and game.chart.guided and label in ["glass","spur","return_spur","return_glass","transmission","terrestrial","empty_back","cold_up"]:
			var chart=game.chart
			terrain_speed=minf(terrain_speed,chart.guide.pace[chart.progress])
		if reverse:
			toward=-toward
			terrain_speed=2.68
		var goal:=minf(terrain_speed,sqrt(2.0*maxf(left-.4,0.)))
		var delta:=goal-speed
		if left<1.75 or stopping:
			stopping=true
			toward=0.
			delta=-40.
		axis(JOY_AXIS_LEFT_X,signf(toward)*(.16+.84*absf(toward)))
		axis(JOY_AXIS_TRIGGER_LEFT if reverse else JOY_AXIS_TRIGGER_RIGHT,(.16+.84*clampf(delta*.62,0.,1.)) if delta>0. else 0.)
		brake(stopping or delta<-.48)
		if record and (left<90. or label=="empty_back" and p.distance_to(Vector2(761.,413.))<27.):
			if not marked:
				tap(KEY_F5)
				marked=true
			if i%6==0:
				print("Struts ",i," at ",at," normal ",rover.basis.y," velocity ",rover.linear_velocity,
					" force ",rover.wheel_pressure,"   ",rover.grounded_wheels," wheels   cap ",rover.terrain_limit_mps)
		if i%600==0:
			print(label," ",i/60," s  ",marker,"  ",at,"  speed ",speed,"  worst ",worst,
				" error ",error," steering ",game.pilot.steering,"  traction ",game.pilot.throttle)
			if i and not stopping and at.distance_to(last)<1.:break
			last=at
		if i==360 or i==3400 or i==5210:
			capture(label+"_"+str(i))
			if i!=5210 and label!="delivery_lane":pad(JOY_BUTTON_DPAD_DOWN)
		if not close and left<42.:
			close=true
			capture(label+"_sight")
		if marker in [4,12,21] and not photographed.has(marker):
			photographed[marker]=true
			capture(label+"_sector"+str(marker))
		if stopping and speed<.18:
			await tick(43)
			break
		if worst>11. or rover.basis.y.y<.44:break
		await tick(2)
	release()
	var pos:=Vector2(rover.position.x,rover.position.z)
	var success:bool=pos.distance_to(marks[-1])<4.2 and rover.speed_mps<.48
	if not success:
		print("Stopped ",rover.basis.y, " traction ",game.pilot.throttle, " assist ",rover.assist_brake," grounded ",rover.grounded_wheels)
		for line:Dictionary in game.yard.fleet.lines.values():
			print("Freight ",game.yard.fleet.pose(line).origin,"  ",line.status)
	check(success,"Arrive "+label+" at "+str(pos)+"  station "+str(marker))
	print("Complete ",label," ",pos,"  worst ",worst," odometer ",game.chart.kilometres)
	capture(label+"_end")
	return success


func ice_points() -> PackedVector2Array:
	var route:=PackedVector2Array(Road.MARKERS)
	# Go around the operating quarry line built during First Light.
	route[2]=Vector2(-34.,-34.)
	route[3]=Vector2(-47.,-52.)
	route[4]=Vector2(-61.,-72.)
	route.insert(5,Vector2(-78.,-87.))
	route[-1]=Vector2(-579.,-699.)
	return route


func reach_ice() -> void:
	await start_ice()
	if failed:return
	if not game.pilot.driving:await collect_kit()
	if failed:return
	if "--board-only" in OS.get_cmdline_user_args():return
	if not await drive(ice_points(),"out"):return
	check(game.pilot.headlamps,"Automatic lights in the trench")
	tap(KEY_F)
	await tick(48)
	check(not game.pilot.headlamps and not game.pilot.automatic_lighting,"Driver can override darkness sensor")
	tap(KEY_F)
	await tick(4)
	check(game.orders.visited.has("Cold Cut"),"Drive requirement")
	check(game.chart.surveyed.has("Cold Cut") and game.chart.kilometres>.86,"Record rover survey")
	pad(JOY_BUTTON_DPAD_UP)
	await tick(4)
	capture("outbound_track")
	pad(JOY_BUTTON_B)
	await tick(3)
	tap(KEY_E)
	await tick(44)
	check(not game.pilot.driving,"Exit Kestrel at ice")
	check(game.lamp.visible,"Work light on in trench")
	print("Cold Cut dismount ",game.actor.position)
	capture("ice_walk")
	tap(KEY_F5)
	await tick(9)


func _run() -> void:
	await reach_ice()
	print("Ice road from First Light. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
