extends "res://tests/visual/first_light.gd"
## Render the working session at fixed 60 Hz, two simulation steps per
## film frame. The capture controls and camera never ship in the player.
const Scenario:=preload("res://scripts/profiling/scenarios.gd")
const FPS:=30
# Anchor, camera dolly in local metres, look target and vertical field.
# These cameras are restricted to this capture harness.
const SHOTS:={
	"ice":[19,Vector3(7,3,7.5),Vector3(2,2.2,8),Vector3(-1,1.5,0),47.],
	"rail":[22,Vector3(3,1.9,-2.6),Vector3(6.7,2.3,-1.6),Vector3(11,1.55,-6),56.],
	"glass":[33,Vector3(-6,2.2,7),Vector3(2,2.75,8),Vector3(0,2.,0),48.],
	"reactor":[78,Vector3(6,4,10),Vector3(12,5,5),Vector3(0,2.4,0),48.],
	"wires":[47,Vector3(-9,7,13),Vector3(-6,10,13),Vector3(0,4,0),55.],
	"yard":[12,Vector3(38,18,35),Vector3(25,24,45),Vector3(1,1.3,-5),54.],
	"tern":[59,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,48.]
}
var stage:Scenario
var dolly:Camera3D
var take:=""
var first:=0
var count:=30
var stride:=1
var drawn:=0
var began:=0
var fresh:=true
var render_from:=0
var _pitch_start:=0.
var _last_truck:=Vector3.INF
var _minimum_step:=INF
var _maximum_step:=0.


func setting(key:String,fallback:String) -> String:
	var prefix:="--"+key+"="
	for value in OS.get_cmdline_user_args():
		if value.begins_with(prefix):return value.trim_prefix(prefix)
	return fallback


func open_shot() -> bool:
	if take in ["hatch","ramp","crane","hearth","scan"]:
		await root_app._start("campaign")
		game=root_app.world
		if not game:return false
		await tick(86)
		if take=="hatch":return true
		tap(KEY_E)
		await tick(201)
		if take=="ramp":return true
		key(KEY_W,true)
		await tick(361)
		key(KEY_W,false)
		await tick(26)
		await walk_to(Vector3(12,0,-10),true)
		await face(Vector3(5.5,2.9,0))
		await tick(32)
		if take in ["hearth","scan"]:
			tap(KEY_E)
			await tick(456)
			await walk_to(Vector3(5.875,0,-2.42))
			await face(Vector3(5.63,1.,0))
			tap(KEY_E)
			await tick(468)
			await walk_to(Vector3(7.92,0,-2.47))
			await face(Vector3(7.94,1.,0))
			await tick(15)
			tap(KEY_E)
			await tick(95)
			if take=="scan":
				var focus:Vector3=game.field.site("Cold Cut")
				focus.y=game.camera.position.y-68.
				await face(focus)
				await tick(110)
				return game.frames==18 and game.free_look
			await aim_ground(17.,-8.)
			await tool(KEY_1)
			_pitch_start=game.actor.pitch
			return game.frames==18 and game.fabricator.mode=="hearth" and game.fabricator.valid
		return game.arrival.visited
	var key:String="factory" if take in SHOTS else take
	if take=="loadout":key="crossing"
	if take=="watch":key="habitat"
	if not key in Scenario.CASES:return false
	stage=Scenario.new()
	var snapshot:=stage.state(key,false)
	if snapshot.is_empty():return false
	if take=="watch":
		# Look back down the aisle as Noor takes the optics station.
		# Keep the saved crew routines, clock and station assignments.
		snapshot.actor.p=snapshot.yard.units[49].position+Vector3(.42,.907,3.08)
		snapshot.actor.yaw=.04
		snapshot.actor.pitch=-.12
	if take in SHOTS:
		var anchor:Vector3=snapshot.yard.units[SHOTS[take][0]].position
		snapshot.actor.p=anchor+Vector3(-6.,1.3,4.)
		if take=="tern":
			snapshot.yard.fleet[0].energy=4.8
			snapshot.actor.p=Vector3(5,1,-32)
	await root_app._start("restore",snapshot)
	game=root_app.world
	if game==null or not stage.prepare(game):return false
	if take in SHOTS:
		game.show_hands=false
		dolly=Camera3D.new()
		dolly.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
		dolly.near=game.camera.near
		dolly.far=game.camera.far
		dolly.cull_mask=game.camera.cull_mask
		dolly.fov=SHOTS[take][4]
		game.add_child(dolly)
		dolly.make_current()
	if take=="loadout":
		# Take one load off a stationary vehicle through the inventory.
		# The recorded shot then shows the final load going back aboard.
		await tick(95)
		tap(KEY_I)
		await tick(12)
		var view=game.inventory
		if game.panel!=view or view.partner!=view.ROVER:return false
		if view.side==0:tap(KEY_RIGHT)
		await tick(6)
		if view.product!="ice" or view.side!=1:return false
		tap(KEY_ENTER)
		await tick(11)
		if game.yard.truck.get("ice",0)!=9:return false
		tap(KEY_LEFT)
		await tick(6)
		for i in view.lists[0].size():
			if view.product=="ice":break
			tap(KEY_DOWN)
			await tick(4)
		await tick(152)
		return view.side==0 and view.product=="ice" and view.fits()>0
	if take=="crossing":
		game.chart.set_marker("Landing Bench",game.field.site("Landing Bench"))
	return true


func simulate(frame:int) -> void:
	if take=="scan":
		if frame==1:key(KEY_G,true)
		if frame==56:tap(KEY_DOWN)
		if frame==135:key(KEY_G,false)
		if frame==251 and (game.scanner.resource_id!="ice" or game.scanner.hits.size()!=3):fail("Missing ice echoes")
	elif take=="loadout":
		if frame==93:tap(KEY_ENTER)
		if frame==175 and game.yard.truck.get("ice",0)!=10:fail("Missing cargo on deck")
	elif take=="watch":
		var pan:=smoothstep(492.,738.,float(frame))
		game.actor.yaw=lerpf(.04,.38,pan)
		game.actor.pitch=lerpf(-.12,-.17,pan)
		if frame==first*2 and (game.camp.cabin!=49 or game.crew.team.size()!=3):
			fail("Missing the staffed field laboratory")
	elif stage:
		stage.simulate(frame/60.-Scenario.WARM)
	elif take=="hatch" and frame==38:tap(KEY_E)
	elif take=="ramp":
		if frame==4:key(KEY_W,true)
		if frame==361:key(KEY_W,false)
	elif take=="crane" and frame==13:tap(KEY_E)
	elif take=="hearth":
		if frame==67:click()
		if frame==96 and (game.frames!=14 or game.yard.units.size()!=1):fail("No shelter at the selected point")
		if frame>74 and frame<321:
			var pitch:=lerpf(_pitch_start,.09,smoothstep(75.,317.,frame))
			mouse(0.,(game.actor.pitch-pitch)/root_app.controls.mouse_gain)


func field_camera(frame:int) -> void:
	var move:Array=SHOTS[take]
	var t:=float(frame-first)/maxi(1,count-1)
	var point:Vector3=game.yard.units[move[0]].position
	var eye:Vector3=point+move[1].lerp(move[2],t)
	var target:Vector3=point+move[3]
	if take=="tern":
		var fleet=game.yard.fleet
		var line:Dictionary=fleet.lines.values()[0]
		# Ride the displayed rig, including its fractional travel between
		# quarter-second dispatch updates. A timetable pose moves at 4 Hz.
		var truck:Node3D=game.camp.trucks[line.id]
		var rig:=truck.global_transform
		if _last_truck.is_finite() and stride==1:
			var delta:=rig.origin.distance_to(_last_truck)
			_minimum_step=minf(_minimum_step,delta)
			_maximum_step=maxf(_maximum_step,delta)
			if delta<.01 or delta>.45:fail("Discontinuous motion on the outbound Tern shot")
		_last_truck=rig.origin
		eye=rig*Vector3(7.7,4.+t*2.,6.5-7.*t)
		target=rig*Vector3(0.,1.25,-1.2)
		if frame==first or frame==first+count-1:print("Tern ",line.status," ",rig.origin)
	dolly.look_at_from_position(eye,target)
	# Manual frame capture takes place before deferred transforms flush.
	dolly.force_update_transform()
	RenderingServer.camera_set_transform(dolly.get_camera_rid(),dolly.global_transform)
	game.valley.update_view(eye,game.actor.position)
	game.visor.visible=false


func still(frame:int) -> void:
	between_frames()
	if take in SHOTS:field_camera(frame)
	drawn+=1
	if drawn<=2 or frame%10==0:
		print("TAKE %s %05d  %.3fs  %v"%[take,frame,.001*(Time.get_ticks_msec()-began),root.get_camera_3d().global_position])
	# A resumed take still runs all physics and the full camera path.
	# Its first new image warms the renderer in exactly the usual way.
	if not captures or frame<render_from:return
	var path:=out.path_join("%s_%05d.png"%[take,frame])
	RenderingServer.viewport_set_update_mode(root.get_viewport_rid(),RenderingServer.VIEWPORT_UPDATE_ALWAYS)
	if fresh or stride>1:
		for f in (4 if root.use_taa else 1):
			RenderingServer.force_draw(true,1./60.)
	fresh=false
	RenderingServer.force_draw(true,1./FPS)
	var pixels:=root.get_texture().get_image()
	RenderingServer.viewport_set_update_mode(root.get_viewport_rid(),RenderingServer.VIEWPORT_UPDATE_DISABLED)
	if pixels.save_png(path)!=OK:fail("Could not write "+path)


func _run() -> void:
	take=setting("take","hatch")
	first=setting("start","0").to_int()
	count=setting("length","30").to_int()
	stride=maxi(setting("every","1").to_int(),1)
	render_from=clampi(setting("render-from","0").to_int(),first,first+maxi(1,count)-1)
	began=Time.get_ticks_msec()
	await boot()
	if not "lf-replay-" in OS.get_user_data_dir() or not root_app.menu.latest.is_empty():
		fail("Use a fresh isolated lf-replay- profile")
	elif first<0 or count<1 or not await open_shot():
		fail("Unable to open "+take)
	else:
		for i in (first+count)*2:
			simulate(i)
			await tick(1)
			if i%2==0:continue
			var number:=i>>1
			if number>=first and (number-first)%stride==0:still(number)
			if failed:break
		if drawn!=ceili(float(count)/stride):fail("Missing frames")
	if take=="tern" and drawn>1 and stride==1:print("Tern step range ",_minimum_step," to ",_maximum_step," m per frame")
	if stage:stage.release()
	key(KEY_W,false)
	if captures:
		RenderingServer.viewport_set_update_mode(root.get_viewport_rid(),RenderingServer.VIEWPORT_UPDATE_DISABLED)
	print("WRAPPED %s %d frames  %.3fs  Errors %d"%[take,drawn,.001*(Time.get_ticks_msec()-began),failed])
	await root_app.shutdown(int(failed>0))
