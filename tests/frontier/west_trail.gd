extends "res://tests/frontier/west_kit.gd"
## Haul a working extractor from the landing bench over the west ridge.
const ROAD_WEST:=[
	Vector2(126,32),Vector2(-53,42),Vector2(-240,52),Vector2(-430,89),
	Vector2(-512,95),Vector2(-630,86),Vector2(-820,86),Vector2(-1010,75),
	Vector2(-1210,112),Vector2(-1420,79),Vector2(-1620,127),Vector2(-1820,145),
	Vector2(-2020,129),Vector2(-2210,169),Vector2(-2390,218)]

func westbound()->bool:
	var r=w.freight.rover
	if not verify(w.freight.driving and not r.low_range,"Continue with the loaded vehicle"):return false
	if not verify(w.pilot.pin.get("item")=="ilmenite","Retain the selected deposit on boarding"):return false
	var target:Vector3=w.pilot.pin.pos
	var args:=OS.get_cmdline_user_args()
	var path:=ROAD_WEST+[Vector2(target.x+11.,target.z+13.)]
	for i in path.size():
		var dest:Vector2=path[i]
		if r.position.x<dest.x+5.:continue
		var halt:bool=i==path.size()-1 or (dest.x==-630 and "--bench" in args) or (dest.x==-1620 and "--ridge" in args)
		if not await run_to(dest.x,dest.y,4.5 if i==0 or dest.x==-630 else 9.,halt,4.):
			print("ROAD  ",r.position,"  lean ",r.rotation_degrees,"  wheel contacts ",r.grounded_wheels," stop ",r.obstacle_stop,"  ",w.visor.road_warning)
			return false
		if i in [1,6,10,13]:await capture("transit-%02d"%i)
		if halt:
			release()
			await wait(65)
			print("PARK  ",r.position,"   ",r.speed_mps," m/s    ",w.freight.energy," charge    travel ",_drive_distance)
			return await reload()
	return verify(false,"Reached end of the west traverse")

func exercise()->void:
	if not await join_campaign():finish();return
	rig()
	await close_leg(await westbound())
