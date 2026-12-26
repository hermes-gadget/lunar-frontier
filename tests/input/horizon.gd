extends "res://tests/visual/finish_line.gd"
## The static sweep uses the actual imported S6 opaque triangles. The
## integration pass settles the vehicle on an unmodified polar hillside.
const Pilot:=preload("res://scripts/session/pilot.gd")
const HILL:=Vector2(15.,336.)
const ANGLE:=PI/180.
var glass_frame:=TriangleMesh.new()
var rover
var driver:=Vector3.ZERO


func geometry() -> void:
	var opaque:=PackedVector3Array()
	var inverse: Transform3D=rover.global_transform.affine_inverse()
	driver=inverse*rover.art.eye.global_position
	for part: MeshInstance3D in rover.art.model.find_children("*","MeshInstance3D",true,false):
		if part.name in ["Windshield","Port_Pane","Starboard_Pane"]:continue
		if not part.is_visible_in_tree() or not part.mesh:continue
		var pose: Transform3D=inverse*part.global_transform
		var bounds:=pose*part.get_aabb()
		if bounds.position.z>driver.z or bounds.end.y<1.1:continue
		opaque.append_array(pose*part.mesh.get_faces())
	check(opaque.size()>9000 and glass_frame.create_from_faces(opaque),"S6 glass surround and command deck")
	check(not blocked(driver,Vector3.FORWARD),"Neutral sightline through windscreen")
	check(blocked(driver,Vector3.FORWARD.rotated(Vector3.RIGHT,-25.*ANGLE)),"Ray hits dashboard below glass")
	check(blocked(driver,Vector3.FORWARD.rotated(Vector3.RIGHT,15.*ANGLE)),"Ray hits headliner above glass")


func blocked(eye: Vector3, direction: Vector3) -> bool:
	return not glass_frame.intersect_segment(eye,eye+direction*4.).is_empty()


func sweep() -> void:
	# Pure roll and moderate pitch have the exact selected damping fraction,
	# including all values between the former 63% cap and 90%.
	for axis: Vector3 in [Vector3.FORWARD,Vector3.RIGHT]:
		for direction in [-1.,1.]:
			var tilt:=8.*ANGLE*float(direction)
			for slider in range(0,91,5):
				var value:=float(slider)*.01
				var basis:=Pilot.cabin_basis(Basis(axis,tilt),value)
				check(basis.is_equal_approx(Basis(axis,tilt*(1.-value))),"Measured response at %d%%"%slider)
	var samples:=0
	var worst:=0.
	for angle in range(-36,37,3):
		for bank in range(-27,28,3):
			var pose:=Basis.from_euler(Vector3(angle*ANGLE,2.66,bank*ANGLE))
			var last:=0.
			for slider in range(0,91,5):
				var value:=slider*.01
				var local:=pose.transposed()*Pilot.cabin_basis(pose,value)
				var travel:=local.get_rotation_quaternion().get_angle()
				if travel<last-.0003:
					fail("Damping reversed across a slider step")
					return
				last=travel
				var gaze:=local*Basis(Vector3.RIGHT,-.147)
				for spring in [-.044,0.,.044]:
					var at:=driver+gaze.y*float(spring)*(1.-value)
					if blocked(at,-gaze.z):
						fail("Gaze hits cab shell at %d° pitch, %d° roll and %d%% damping"%[angle,bank,slider])
						return
					# A 16 m look-ahead point on each wheel line should stay
					# visible even at the narrowest supported vertical FOV.
					for x in [-1.55,1.55]:
						var road:=at.direction_to(Vector3(x,0.,-16.))
						worst=maxf(worst,(-gaze.z).angle_to(road))
						if blocked(at,road):
							fail("Cockpit obstructs wheel line")
							return
					samples+=1
	check(samples==27075,"All cabin attitudes, supported slider stops and both spring extremes")
	check(worst<24.*ANGLE,"Both wheel lines stay inside 48° field of view")
	print("S6 windscreen ",samples," poses. Maximum approach angle %.2f°"%rad_to_deg(worst))


func grade(direction: Vector3, name: String) -> void:
	var site: Vector3=game.field.ground(HILL)
	var up: Vector3=game.field.up(HILL.x,HILL.y,4.)
	var road:=Basis.looking_at(direction.slide(up).normalized(),up)
	rover.recover(Transform3D(road,site+Vector3.UP*.06))
	game.pilot.reset_gaze()
	await tick(115)
	var nose: Vector3=-rover.global_basis.z
	var angle:=rad_to_deg(asin(nose.y))
	print("Polar hill ",name," pitch %.2f° roll %.2f° contact wheels %d"%[angle,rad_to_deg(rover.rotation.z),rover.grounded_wheels])
	check(rover.grounded_wheels>=4,"Suspension settled on the hillside")
	if name=="ascent":check(angle>19.,"Sustained climb")
	elif name=="descent":check(angle< -19.,"Sustained descent")
	else:check(absf(rad_to_deg(rover.rotation.z))>19.,"Sustained side slope")
	for fov: float in [71.,48.]:
		game.fov=fov
		await tick(7)
		var cabin: Transform3D=rover.global_transform.affine_inverse()*game.camera.global_transform
		check(not blocked(cabin.origin,-cabin.basis.z),"Default gaze through the actual windshield")
		var ahead: Vector3=rover.global_position+nose*16.
		var target: Vector3=game.field.ground(Vector2(ahead.x,ahead.z))
		check(game.camera.is_position_in_frustum(target),"Slope visible at %.0f°"%fov)
		capture(name+("_narrow" if fov<50. else ""))


func _run() -> void:
	await boot()
	root_app._start("unlimited")
	await wait_game()
	if not game:
		quit(1)
		return
	rover=game.pilot.rover
	game.actor.warp(rover.art.entry.global_position-rover.basis.x*1.12+Vector3.UP*.15)
	await tick(90)
	await face(rover.art.entry.global_position+Vector3.UP*.35)
	tap(KEY_E)
	await tick(82)
	check(game.pilot.driving and not game.pilot.chase,"Drive from the actual S6 seat")
	root_app.options.data.horizon=90
	root_app.options.world_effects(game)
	check(is_equal_approx(game.stabilise,.90),"Settings apply 90 percent cabin compensation")
	geometry()
	if not failed:sweep()
	if not failed:
		key(KEY_SPACE,true)
		await grade(Vector3.BACK,"ascent")
		await grade(Vector3.FORWARD,"descent")
		await grade(Vector3.RIGHT,"cross_slope")
		key(KEY_SPACE,false)
	print("Cabin stabilization. Checks ",checks,"  Errors ",failed)
	await root_app.shutdown(int(failed>0))
