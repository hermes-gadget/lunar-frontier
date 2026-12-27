extends "res://tests/frontier/rim_pack.gd"
## Field notes for this world seed. The eastern road follows the shoulders
## between two large bowls. Each bearing is a steering target, never a warp.
const NORTHINGS:=[
	10,10,20,70,40,-10,-60,-30,-50,-90,-80,-70,-110,-150,-180,
	-180,-190,-170,-120,-80,-30,-40,-70,-80,-80,-90,-100,-130,-170,-180,
	-220,-220,-260,-290,-280,-260,-210,-230,-200,-180,-180,-170,-150,-140,-100,
	-100,-100,-110,-70,-30,-30,-60,-80,-90,-120,-130,-140,-110,-90,-90,
	-60,-20,30,20,70,60,60,80,70,50,10,30,80]

func eastern_track()->Array:
	var points:=[Vector2(150,14),Vector2(177,10),Vector2(216,4),Vector2(250,10)]
	for i in NORTHINGS.size():points.append(Vector2(350+i*100,NORTHINGS[i]))
	return points

func section()->bool:
	var r=w.freight.rover
	if not verify(w.freight.driving and w.freight.cargo==GALLERY,"Fully loaded for Northglass"):return false
	var finish_x:=7550
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--east="):finish_x=int(arg.substr(7))
	var start:float=r.position.x
	if start<200.:
		# Back into the apron to clear the ice terminal on the left turn.
		key(KEY_S,true)
		for i in 300:
			await wait(3)
			if r.position.x<135.:break
		key(KEY_S,false)
		key(KEY_SPACE,true)
		await wait(130)
		key(KEY_SPACE,false)
		print("APRON ",_position(r))
	for goal in eastern_track():
		if goal.x<=start+5. and start>220.:continue
		# Slow on approach to the two off-camber bends. Turning hard
		# at full throttle on the near lip can put the rover on its roof.
		var marker:=roundi(goal.x)
		var speed:=4. if goal.x<220 else 5.2 if marker in [3850,3950,4050,4150] else 8.8
		var stop:bool=goal.x==finish_x
		if not await run_to(goal.x,goal.y,speed,stop):
			print("EAST STOP  ",r.position,"   ",r.rotation_degrees,"   ",r.obstacle_stop,"   ",r.high_centered,"   ",w.visor.road_warning,"  ",w.visor.road_offset)
			return false
		if marker in [550,850,2050,3750,5450,7050]:await capture("east-%04d"%marker)
		if stop:
			release()
			await wait(65)
			print("EAST CAMP ",r.position,"   ",r.speed_mps," m/s    ",w.freight.energy," charge    travel ",_drive_distance,"  reserve ",w.pilot.reserve)
			if not verify(r.load_kg==45. and w.freight.cargo==GALLERY and r.speed_mps<.45,"Park with the full kit"):return false
			await capture("park-%04d"%goal.x)
			return await reload()
	return verify(false,"Reach the designated pullout")

func exercise()->void:
	if not await join_campaign():finish();return
	await close_leg(await section())
